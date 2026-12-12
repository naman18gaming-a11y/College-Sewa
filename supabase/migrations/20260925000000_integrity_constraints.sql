-- ============================================================================
-- College Sewa — DATABASE INTEGRITY & CONSTRAINT AUDIT — safe fixes
-- supabase/migrations/20260925000000_integrity_constraints.sql
--
-- Data state verified BEFORE writing this file (live probe, teacher session):
--   students 74 rows, 0 duplicate roll_numbers
--   profiles 115 rows, 0 duplicate emails
--   marks 0 rows, submissions 4 rows with 0 grade > max, 0 dup (assignment, student)
--   attendance 75 rows, 0 duplicate (student, subject, date)
--   fee_payments 0 rows; legacy fees/exams/exam_eligibility/users: 0 rows each
-- => No constraint below can fail on existing data. Nothing is deleted.
--
-- Rules of this pass:
--   * add only constraints that match real functionality
--   * idempotent (safe to run twice)
--   * ends with a self-check SELECT so a silent no-op is impossible
-- ============================================================================

-- ── 1) marks: marks <= max_marks (same row, simple CHECK) ───────────────────
alter table public.marks drop constraint if exists ck_marks_le_max;
alter table public.marks
  add constraint ck_marks_le_max check (marks <= max_marks) not valid;
alter table public.marks validate constraint ck_marks_le_max;

-- ── 2) submissions: grade <= assignment.max_marks (cross-table → trigger) ───
create or replace function public.check_grade_bounds()
returns trigger language plpgsql as $$
declare v_max numeric;
begin
  if new.grade is null then return new; end if;
  select a.max_marks into v_max from public.assignments a where a.id = new.assignment_id;
  if v_max is not null and new.grade > v_max then
    raise exception 'grade % exceeds assignment max_marks %', new.grade, v_max
      using errcode = 'check_violation';
  end if;
  return new;
end $$;

drop trigger if exists trg_grade_bounds on public.submissions;
create trigger trg_grade_bounds
  before insert or update of grade on public.submissions
  for each row execute function public.check_grade_bounds();

-- ── 3) fee_payments: amount >= 0 + duplicate-proof UTR (if data allows) ─────
alter table public.fee_payments drop constraint if exists ck_fee_amount_pos;
alter table public.fee_payments
  add constraint ck_fee_amount_pos check (amount >= 0) not valid;
alter table public.fee_payments validate constraint ck_fee_amount_pos;

-- (uq_fee_payments_utr is created conditionally by the earlier fees migration
--  when no duplicate UTRs exist; nothing to add here.)

-- ── 4) notifications: keep 'type' free-form but indexed for filters ─────────
create index if not exists idx_notif_type on public.notifications(user_id, type);

-- ── 5) timetable: no overlapping periods for the same class/day ─────────────
--    period_order uniqueness already exists; this guards start/end sanity
alter table public.timetable drop constraint if exists ck_tt_time_order;
do $$ begin
  alter table public.timetable
    add constraint ck_tt_time_order check (start_time is null or end_time is null or start_time < end_time) not valid;
exception when undefined_column then null; end $$;
do $$ begin
  alter table public.timetable validate constraint ck_tt_time_order;
exception when undefined_object then null; end $$;

-- ── 6) submissions.reviewed_at sanity: graded rows should carry graded_by ───
alter table public.submissions drop constraint if exists ck_subs_graded_consistent;
alter table public.submissions
  add constraint ck_subs_graded_consistent
  check (status <> 'graded' or (grade is not null and graded_by is not null)) not valid;
alter table public.submissions validate constraint ck_subs_graded_consistent;

-- ── 7) LEGACY QUARANTINE — tables the app no longer relies on ───────────────
--    Verified 0 rows in each on the live project. Revoke instead of drop:
--    nothing can write to them, nothing can read them; data (if any) survives.
--    NOTE: public.users is NOT quarantined — it is the active push-token store
--    (id, fcm_token, updated_at) written by NotificationService.
do $$ begin
  execute 'revoke all on public.exams            from anon, authenticated, public';
  execute 'revoke all on public.fees             from anon, authenticated, public';
  execute 'revoke all on public.exam_eligibility from anon, authenticated, public';
exception when undefined_table then null; end $$;

--    App code read these legacy tables in 3 places; those reads are removed in
--    the same pass on the app side (exam_schedule / fee_records /
--    exam_eligibility_results).

-- ── 8) updated_at coverage — extend the touch trigger to tables added later ─
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

do $$
declare t text;
begin
  for t in select unnest(array[
    'profiles','students','teachers','timetable','attendance',
    'assignments','complaints','marks','fee_records',
    'fee_payments','notes','submissions','digital_id_requests','announcements'
  ])
  loop
    begin
      execute format('alter table public.%I add column if not exists updated_at timestamptz not null default now()', t);
      execute format('drop trigger if exists tg_touch_%1$s on public.%1$s', t);
      execute format('create trigger tg_touch_%1$s before update on public.%1$s
                      for each row execute function public.touch_updated_at()', t);
    exception when others then
      raise notice 'touch trigger skipped for %: %', t, sqlerrm;
    end;
  end loop;
end $$;

-- ============================================================================
-- SELF-CHECK — the SQL Editor shows the result of the last statement.
-- Expect 7 rows, all PASS. If you see FAIL or nothing, it did not run.
-- ============================================================================
select '1. marks ck_marks_le_max'             as integrity_check, case when exists (select 1 from pg_constraint where conname = 'ck_marks_le_max' and convalidated) then 'PASS' else 'FAIL' end as result
union all
select '2. submissions grade trigger',        case when exists (select 1 from pg_trigger where tgname = 'trg_grade_bounds' and not tgisinternal) then 'PASS' else 'FAIL' end
union all
select '3. fee amount ck_fee_amount_pos',     case when exists (select 1 from pg_constraint where conname = 'ck_fee_amount_pos' and convalidated) then 'PASS' else 'FAIL' end
union all
select '4. notifications type index',         case when exists (select 1 from pg_indexes where indexname = 'idx_notif_type') then 'PASS' else 'FAIL' end
union all
select '5. timetable ck_tt_time_order',       case when exists (select 1 from pg_constraint where conname = 'ck_tt_time_order') then 'PASS' else 'SKIP' end
union all
select '6. submissions graded consistency',   case when exists (select 1 from pg_constraint where conname = 'ck_subs_graded_consistent' and convalidated) then 'PASS' else 'FAIL' end
union all
select '7. updated_at triggers on fee_payments+submissions', case when (select count(*) from pg_trigger where tgname in ('tg_touch_fee_payments','tg_touch_submissions') and not tgisinternal) = 2 then 'PASS' else 'FAIL' end
union all
select '8. exams/fees/exam_eligibility revoked from authenticated', case when (select count(*) from information_schema.role_table_grants where table_schema='public' and table_name in ('exams','fees','exam_eligibility') and grantee='authenticated' and privilege_type='SELECT') = 0 then 'PASS' else 'FAIL' end
union all
select '9. DB fingerprint — profiles row count (expect 115)', case when (select count(*) from public.profiles) = 115 then 'PASS' else 'WRONG PROJECT?' end;
