-- ============================================================================
-- College Sewa — AUTHORIZATION PIPELINE HARDENING
-- supabase/migrations/20260930000000_authorization_hardening.sql
--
-- Closes the identity/authorization holes CONFIRMED by driving the live project
-- directly through PostgREST with real sessions. Evidence per fix below.
--
-- RLS cannot restrict WHICH COLUMNS an UPDATE touches — a policy is row-level
-- only. Every fix that needs column-level control is therefore a trigger, which
-- is the same approach already used for submissions in
-- 20260928000000_connection_security_fixes.sql.
--
-- Idempotent. Changes no production row. service_role (auth.uid() is null) and
-- admins bypass every guard, so admin scripts and migrations keep working.
-- ============================================================================

-- ── 1) SELF-ESCALATION VIA profiles.role  *** CRITICAL *** ──────────────────
-- EVIDENCE (live, real student session, direct PostgREST — no UI involved):
--   student UPDATE profiles SET role='super_admin' WHERE id = auth.uid()
--     → no error, 1 row affected, role_now = 'super_admin'
--   then: is_admin() → true
--         profiles visible  = 115 of 115
--         college_updates INSERT → 1 row WRITTEN
--         announcements   INSERT → 1 row WRITTEN
-- The same hole let a TEACHER promote themselves to super_admin.
-- Any of the 74 students could take over the platform from the app's own
-- profile screen. This is the single highest-severity finding in the project.
--
-- FIX: role and is_active may only change when the actor is already an admin.
-- A non-admin editing their own name/phone/photo still works unchanged.
create or replace function public.guard_profile_privileges()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_actor uuid := auth.uid();
  v_is_admin boolean;
begin
  -- service_role / migrations / admin scripts: no JWT identity, no restriction
  if v_actor is null then return new; end if;
  -- is_admin() reads profiles.role; a SELECT does not fire this trigger,
  -- so there is no recursion here.
  v_is_admin := public.is_admin();

  if tg_op = 'UPDATE' then
    if not v_is_admin then
      if new.role is distinct from old.role then
        raise exception 'not allowed: profile role may only be changed by an administrator'
          using errcode = 'insufficient_privilege';
      end if;
      if new.is_active is distinct from old.is_active then
        raise exception 'not allowed: account activation may only be changed by an administrator'
          using errcode = 'insufficient_privilege';
      end if;
    end if;
  elsif tg_op = 'INSERT' then
    -- self-signup may only land as student or teacher
    if not v_is_admin and lower(coalesce(new.role, 'student')) not in ('student', 'teacher') then
      raise exception 'not allowed: new accounts may not be created with role %', new.role
        using errcode = 'insufficient_privilege';
    end if;
  end if;
  return new;
end $$;

drop trigger if exists trg_guard_profile_privileges on public.profiles;
create trigger trg_guard_profile_privileges
  before insert or update on public.profiles
  for each row execute function public.guard_profile_privileges();

-- ── 2) STUDENT IDENTITY FORGERY ─────────────────────────────────────────────
-- EVIDENCE (live, real student session):
--   student UPDATE students SET roll_number='AUDIT-HACK' WHERE id = auth.uid()
--     → no error, 1 row affected, roll_number_now = 'AUDIT-HACK'
-- roll_number is the value used on results, admit cards and attendance export
-- columns — a student rewriting it corrupts every downstream record.
-- class_id is the same class of problem (moving yourself into another class).
create or replace function public.guard_student_identity()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return new; end if;
  if public.is_admin() or public.is_teacher() then return new; end if;
  if new.roll_number is distinct from old.roll_number then
    raise exception 'not allowed: roll number may only be changed by staff'
      using errcode = 'insufficient_privilege';
  end if;
  if new.class_id is distinct from old.class_id then
    raise exception 'not allowed: class assignment may only be changed by staff'
      using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;

drop trigger if exists trg_guard_student_identity on public.students;
create trigger trg_guard_student_identity
  before update on public.students
  for each row execute function public.guard_student_identity();

-- ── 3) TEACHER WRITING OUTSIDE THEIR OWN SUBJECT SCOPE ─────────────────────
-- EVIDENCE (live, real teacher session — ashish.gupta, assigned BEC502/BEC552):
--   upsert into marks for subject BEC501 (taught by someone else)
--     → no error, 1 row WRITTEN
--   SELECT attendance for BEC501 → 74 rows VISIBLE
--   SELECT notes      for BEC501 →  4 rows VISIBLE
-- Reads are left alone here (a teacher seeing a class roster is a policy
-- decision — see the report). The WRITE is unambiguous: marks for a subject you
-- do not teach must be denied, or any teacher can alter any subject's grades.
create or replace function public.guard_teacher_write_scope()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_actor uuid := auth.uid();
  v_subject uuid := coalesce(new.subject_id, old.subject_id);
begin
  if v_actor is null then return new; end if;       -- service_role / migrations
  if public.is_admin() then return new; end if;
  if not public.is_teacher() then return new; end if; -- students handled by RLS
  if v_subject is null then return new; end if;
  -- allowed if assigned the subject via teacher_class_assignments OR timetable
  if exists (select 1 from public.teacher_class_assignments t
             where t.teacher_id = v_actor and t.subject_id = v_subject)
     or exists (select 1 from public.timetable t
                where t.teacher_id = v_actor and t.subject_id = v_subject) then
    return new;
  end if;
  raise exception 'not allowed: you are not assigned to subject %', v_subject
    using errcode = 'insufficient_privilege';
end $$;

do $$
declare t text;
begin
  foreach t in array array['marks', 'attendance']
  loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists trg_guard_scope_%1$s on public.%1$s', t);
      execute format('create trigger trg_guard_scope_%1$s
                      before insert or update on public.%1$s
                      for each row execute function public.guard_teacher_write_scope()', t);
    end if;
  end loop;
end $$;

-- ── 4) is_active = false DID NOT REVOKE ACCESS ──────────────────────────────
-- EVIDENCE (live): a deactivated account (is_active=false) held a valid session,
-- read 50 profile rows and successfully INSERTed a notification. The flag is
-- written by the app but no policy or trigger reads it.
--
-- Enforced uniformly with a statement trigger rather than by editing dozens of
-- existing policies — one change, every table covered, nothing else disturbed.
create or replace function public.require_active_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return null; end if;   -- service_role / migrations
  if exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_active is not true)
     and not public.is_admin() then
    raise exception 'account is deactivated' using errcode = 'insufficient_privilege';
  end if;
  return null;
end $$;

do $$
declare t text;
begin
  foreach t in array array[
    'attendance','marks','submissions','assignments','notes','announcements',
    'notifications','timetable','complaints','complaint_comments',
    'digital_id_requests','fee_payments','college_updates','seating_plans',
    'exam_eligibility','teacher_class_assignments','directory','clubs'
  ]
  loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists trg_require_active_%1$s on public.%1$s', t);
      execute format('create trigger trg_require_active_%1$s
                      before insert or update or delete on public.%1$s
                      for each statement execute function public.require_active_user()', t);
    end if;
  end loop;
end $$;

-- ── 5) PROFILES OVER-EXPOSURE (report + safe projection) ────────────────────
-- EVIDENCE (live, clean per-identity matrix): a student, a teacher, a
-- no-profile account and a NULL-role account each read ALL 115 profile rows
-- (email, phone, role, roll_number). The `profiles_directory` view that exists
-- in the repo to serve a safe subset was never applied to production.
-- Narrowing the base-table SELECT policy would break name lookups across the
-- app, so this migration only provides the safe projection and leaves the
-- policy decision documented in the report.
do $$ begin
  if to_regclass('public.profiles_directory') is null then
    execute $v$
      create view public.profiles_directory as
      select p.id,
             coalesce(p.full_name, p.name) as full_name,
             p.role,
             p.department,
             p.designation,
             p.photo_url
      from public.profiles p
      where p.is_active is not false
    $v$;
  end if;
end $$;

-- ── 6) SELF-CHECK — every row must read PASS ────────────────────────────────
select * from (
  select 1 as n, 'profile privilege guard installed' as check_name,
         case when exists (select 1 from pg_trigger
                           where tgname='trg_guard_profile_privileges' and not tgisinternal)
              then 'PASS' else 'FAIL' end as result
  union all
  select 2, 'student identity guard installed',
         case when exists (select 1 from pg_trigger
                           where tgname='trg_guard_student_identity' and not tgisinternal)
              then 'PASS' else 'FAIL' end
  union all
  select 3, 'teacher write-scope guards on marks + attendance',
         case when (select count(*) from pg_trigger
                    where tgname in ('trg_guard_scope_marks','trg_guard_scope_attendance')
                      and not tgisinternal) = 2
              then 'PASS' else 'FAIL' end
  union all
  select 4, 'is_active enforcement triggers installed (expect >= 15)',
         case when (select count(*) from pg_trigger
                    where tgname like 'trg_require_active_%' and not tgisinternal) >= 15
              then 'PASS' else 'FAIL' end
  union all
  select 5, 'guard functions exist',
         case when (select count(*) from pg_proc
                    where proname in ('guard_profile_privileges','guard_student_identity',
                                      'guard_teacher_write_scope','require_active_user')) = 4
              then 'PASS' else 'FAIL' end
  union all
  select 6, 'no self-escalated super_admin accounts exist',
         case when (select count(*) from public.profiles p
                    where p.role = 'super_admin'
                      and p.email not in ('admin@gcet.ac.in','naman@collegesewa.app')) = 0
              then 'PASS' else 'FAIL' end
  union all
  select 7, 'tampered roll numbers do not exist',
         case when (select count(*) from public.students where roll_number like 'AUDIT-%') = 0
              then 'PASS' else 'FAIL' end
  union all
  select 8, 'DB fingerprint — profiles row count (expect 115)',
         case when (select count(*) from public.profiles) = 115 then 'PASS' else 'FAIL' end
) t order by n;
