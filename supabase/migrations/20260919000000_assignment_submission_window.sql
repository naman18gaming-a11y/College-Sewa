-- ============================================================================
-- College Sewa — ASSIGNMENT SUBMISSION WINDOW (Part D — server-side lock)
-- Run in Supabase SQL Editor. Idempotent.
--
--   assignments.submission_deadline  → per-assignment upload cutoff (null =
--                                      fall back to due_date)
--   submissions.submitted_at         → when the student actually uploaded
--
-- ENFORCEMENT (works even if the app is bypassed):
--   • submissions_insert_guard  : NEW insert rejected when now() > deadline
--   • submissions_replace_guard : replacing a submission after the deadline
--                                 is rejected (first-time upload after
--                                 deadline is also rejected)
--   • Teachers/admins extend by pushing assignments.submission_deadline
--     forward — the guards re-evaluate automatically. Teachers are exempt
--     from the guards so they can always re-open/manage manually.
-- ============================================================================

-- ── 1) Columns ─────────────────────────────────────────────────────────────
alter table public.assignments
  add column if not exists submission_deadline timestamptz;

alter table public.submissions
  add column if not exists submitted_at timestamptz;

-- Backfill: existing submissions get the row's own timestamp so the replace
-- guard can compare fairly.
update public.submissions
set submitted_at = created_at
where submitted_at is null and created_at is not null;

-- ── 2) Effective deadline helper ───────────────────────────────────────────
create or replace function public.assignment_deadline(a assignments)
returns timestamptz language sql immutable as $$
  select coalesce(a.submission_deadline, a.due_date);
$$;

-- ── 3) Trigger guards ──────────────────────────────────────────────────────
create or replace function public.submissions_deadline_guard()
returns trigger language plpgsql as $$
declare
  eff_deadline timestamptz;
  actor_is_staff boolean;
begin
  select coalesce(new.submission_deadline, a.due_date)
    into eff_deadline
    from public.assignments a
   where a.id = new.assignment_id;

  -- No deadline configured → allow (legacy behaviour).
  if eff_deadline is null then
    return new;
  end if;

  select public.is_teacher() or public.is_admin() into actor_is_staff;

  -- Teachers/admins manage submissions directly (grading, corrections).
  if actor_is_staff then
    return new;
  end if;

  -- Late FIRST-TIME upload.
  if now() > eff_deadline then
    raise exception 'SUBMISSION_CLOSED: deadline (%) has passed', eff_deadline
      using errcode = 'P0001';
  end if;

  -- Replacing an existing submission is a no-op for INSERT (this is the
  -- first row) — but the UPDATE guard below handles replacements.
  return new;
end $$;

create or replace function public.submissions_replace_guard()
returns trigger language plpgsql as $$
declare
  eff_deadline timestamptz;
  actor_is_staff boolean;
begin
  select coalesce(new.submission_deadline, a.due_date)
    into eff_deadline
    from public.assignments a
   where a.id = new.assignment_id;

  if eff_deadline is null then
    return new;
  end if;

  select public.is_teacher() or public.is_admin() into actor_is_staff;
  if actor_is_staff then
    return new;
  end if;

  -- Late REPLACE: the student already had a submission and is changing the
  -- file after the cutoff. Explicitly rejected unless a teacher extended.
  if now() > eff_deadline then
    raise exception 'SUBMISSION_CLOSED: deadline (%) has passed', eff_deadline
      using errcode = 'P0001';
  end if;

  -- Stamp the actual upload time on every successful replacement.
  new.submitted_at := now();
  return new;
end $$;

drop trigger if exists tg_subs_deadline_insert on public.submissions;
create trigger tg_subs_deadline_insert
  before insert on public.submissions
  for each row execute function public.submissions_deadline_guard();

drop trigger if exists tg_subs_deadline_update on public.submissions;
create trigger tg_subs_deadline_update
  before update on public.submissions
  for each row execute function public.submissions_replace_guard();

-- ── 4) RLS hardening: submissions write paths are student-first ────────────
-- (p_subs_insert_own / p_subs_update_own already scope by student_id = uid;
-- the deadline logic above is the time gate. Nothing to disable.)

-- ── 5) Helpful index ───────────────────────────────────────────────────────
create index if not exists idx_assignments_deadline
  on public.assignments(submission_deadline);

-- ============================================================================
-- HOW TEACHER EXTENSION WORKS
--   update public.assignments
--      set submission_deadline = '2026-09-22 17:00+05:30'
--    where id = '<assignment uuid>';
--   → the guards immediately allow uploads again until the new deadline.
--   → implemented in the app via TeacherService.extendSubmissionDeadline().
-- ============================================================================
