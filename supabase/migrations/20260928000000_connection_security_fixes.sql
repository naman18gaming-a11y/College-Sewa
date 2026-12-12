-- ============================================================================
-- College Sewa — CONNECTION AUDIT: SECURITY FIXES (2026-09-28)
--
-- Two holes below were PROVEN LIVE by supabase/setup/_audit_isolation.mjs
-- (read-back verified, not inferred from policy text), and neither is fixed
-- by any existing migration — including RUN_ALL_PENDING.sql:
--
--   SEC-101 (CRITICAL)  A student could UPDATE their own submission row and
--     set `grade`, `feedback`, `graded_by`, `graded_at` and `status='graded'`.
--     Proof: grade 12 → 99 written by the student token, value read back.
--     Cause: p_subs_update_own is `for update ... using (student_id = uid)`.
--     RLS cannot restrict COLUMNS, so the guard must be a trigger.
--
--   SEC-102 (CRITICAL)  A student could INSERT an announcement authored by
--     themselves (college-wide). Proof: insert with author_id = own uid
--     succeeded against the live p_ann_staff policy, whose WITH CHECK
--     read `(author_id = auth.uid() or is_admin() or is_teacher())`.
--     RUN_ALL_PENDING.sql already replaces it with p_ann_insert; this file
--     re-applies the same, correct rule idempotently so the hole closes even
--     if only this file is run.
--
--   SEC-103 (defensive) Students are already denied marks writes by
--     p_marks_write_teacher (verified live: 0 rows, 42501 on insert). A
--     trigger guard is added so a future policy change cannot silently
--     re-open academic-record tampering.
--
-- Re-runnable in any order and safe on a fresh database.
-- Apply in the Supabase SQL Editor. Self-check at the bottom must read PASS.
-- ============================================================================

-- ── 1) SEC-102 — only teaching staff may publish announcements ─────────────
drop policy if exists p_ann_staff  on public.announcements;
drop policy if exists p_ann_insert on public.announcements;
create policy p_ann_insert on public.announcements
  for insert to authenticated
  with check (
    (author_id = auth.uid() and (public.is_teacher() or public.is_admin()))
    or public.is_admin()
  );

drop policy if exists p_ann_update on public.announcements;
create policy p_ann_update on public.announcements
  for update to authenticated
  using  (author_id = auth.uid() or public.is_admin())
  with check (author_id = auth.uid() or public.is_admin());

drop policy if exists p_ann_delete on public.announcements;
create policy p_ann_delete on public.announcements
  for delete to authenticated
  using (author_id = auth.uid() or public.is_admin());

-- ── 2) SEC-101 — a student may replace their own FILE, never their marks ───
-- Grading columns are writable only by the assignment's teacher or an admin.
-- Ordinary re-submission (status → 'submitted'/'late', file_urls, remarks)
-- stays allowed, so the extend-deadline → re-upload flow keeps working.
create or replace function public.guard_submission_grade()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  actor_can_grade boolean;
begin
  -- SQL editor / migrations / service_role / auth trigger: no end-user identity.
  if auth.uid() is null then
    return new;
  end if;

  actor_can_grade := public.is_admin()
    or exists (
      select 1 from public.assignments a
      where a.id = new.assignment_id
        and (a.teacher_id = auth.uid() or public.teacher_teaches_class(a.class_id))
    );

  if actor_can_grade then
    return new;
  end if;

  if new.student_id    is distinct from old.student_id
     or new.assignment_id is distinct from old.assignment_id
     or new.grade        is distinct from old.grade
     or new.feedback     is distinct from old.feedback
     or new.graded_by    is distinct from old.graded_by
     or new.graded_at    is distinct from old.graded_at
     or (new.status = 'graded' and old.status is distinct from 'graded')
  then
    raise exception
      'Only the assigned teacher can review or mark this submission'
      using errcode = '42501';
  end if;

  -- A replaced upload is re-stamped, never back-dated by the client.
  new.submitted_at := now();
  return new;
end $$;

drop trigger if exists trg_guard_submission_grade on public.submissions;
create trigger trg_guard_submission_grade
  before update on public.submissions
  for each row execute function public.guard_submission_grade();

-- ── 3) SEC-103 — academic records: teachers only ──────────────────────────
create or replace function public.guard_marks_write()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  target_class uuid;
begin
  if auth.uid() is null then
    return coalesce(new, old);
  end if;

  if tg_op = 'DELETE' then
    target_class := old.class_id;
  else
    target_class := new.class_id;
  end if;

  if public.is_admin() or public.teacher_teaches_class(target_class) then
    return coalesce(new, old);
  end if;

  raise exception
    'Only the assigned teacher can change marks'
    using errcode = '42501';
end $$;

drop trigger if exists trg_guard_marks on public.marks;
create trigger trg_guard_marks
  before insert or update or delete on public.marks
  for each row execute function public.guard_marks_write();

-- ── 4) Self-check — every row must read PASS ──────────────────────────────
select item, result from (
  select 1 as ord, 'SEC-102 students cannot insert announcements (policy present)' as item,
         case when exists (
           select 1 from pg_policies
           where schemaname = 'public' and tablename = 'announcements'
             and policyname = 'p_ann_insert'
         ) then 'PASS' else 'FAIL' end as result
  union all
  select 2, 'SEC-102 permissive p_ann_staff policy is gone',
         case when not exists (
           select 1 from pg_policies
           where schemaname = 'public' and tablename = 'announcements'
             and policyname = 'p_ann_staff'
         ) then 'PASS' else 'FAIL' end
  union all
  select 3, 'SEC-101 submission grade guard trigger installed',
         case when exists (
           select 1 from pg_trigger
           where tgname = 'trg_guard_submission_grade' and not tgisinternal
         ) then 'PASS' else 'FAIL' end
  union all
  select 4, 'SEC-101 guard function exists',
         case when exists (
           select 1 from pg_proc where proname = 'guard_submission_grade'
         ) then 'PASS' else 'FAIL' end
  union all
  select 5, 'SEC-103 marks guard trigger installed',
         case when exists (
           select 1 from pg_trigger
           where tgname = 'trg_guard_marks' and not tgisinternal
         ) then 'PASS' else 'FAIL' end
  union all
  select 6, 'DB fingerprint — profiles row count (expect 115)',
         (select count(*)::text from public.profiles)
) t
order by ord;
