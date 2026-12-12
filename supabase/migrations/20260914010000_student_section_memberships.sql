-- ═══════════════════════════════════════════════════════════════════════════
-- STUDENT CLASS ARCHITECTURE — student_section_memberships
-- Run in Supabase SQL Editor (one paste, idempotent).
--
-- Architecture (already mostly in place):
--   auth.users → profiles(role = student | teacher | super_admin)
--                     ↓
--   students (ONE row per real student, roll_number unique)
--                     ↓
--   student_section_memberships  ← THE source of class belonging
--                     ↓
--   classes (sections: ECE-5B1 / ECE-5B2 with dept + semester)
--
-- Roles stay clean: role = 'student'. Class info is NEVER in the role.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 1) MEMBERSHIP TABLE ───────────────────────────────────────────────────
create table if not exists public.student_section_memberships (
  id               uuid primary key default gen_random_uuid(),
  student_id       uuid not null references public.students(id) on delete cascade,
  class_id         uuid not null references public.classes(id) on delete cascade,
  academic_session text  not null default '2026-27',
  is_current       boolean not null default true,
  created_at       timestamptz not null default now(),

  -- One membership per student + class + session (prevents duplicates)
  constraint uq_student_class_session unique (student_id, class_id, academic_session)
);

create index if not exists idx_ssm_student on public.student_section_memberships(student_id);
create index if not exists idx_ssm_class   on public.student_section_memberships(class_id) where is_current;
create index if not exists idx_ssm_current on public.student_section_memberships(is_current);

-- ── 2) SEED MEMBERSHIPS FROM EXISTING students.class_id ──────────────────
-- Every existing student gets a CURRENT membership for their class_id.
insert into public.student_section_memberships (student_id, class_id, academic_session, is_current)
select s.id, s.class_id, '2026-27', true
from public.students s
where s.class_id is not null
on conflict (student_id, class_id, academic_session) do nothing;

-- ── 3) RLS ────────────────────────────────────────────────────────────────
alter table public.student_section_memberships enable row level security;

drop policy if exists p_ssm_read_own on public.student_section_memberships;
create policy p_ssm_read_own on public.student_section_memberships
  for select to authenticated using (
    -- the student's own memberships
    exists (select 1 from public.students s where s.id = student_id and s.id = auth.uid())
    -- teachers assigned to that class may see its roster memberships
    or public.teacher_teaches_class(class_id)
    -- admins
    or public.is_admin()
  );

drop policy if exists p_ssm_admin on public.student_section_memberships;
create policy p_ssm_admin on public.student_section_memberships
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- ── 4) HELPER: current class of a student (used by policies + queries) ───
-- Membership first; legacy students.class_id as fallback so policies keep
-- working before AND after the data backfill.
create or replace function public.student_current_class(p_student uuid)
returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select m.class_id
       from public.student_section_memberships m
      where m.student_id = p_student and m.is_current
      order by m.created_at desc
      limit 1),
    (select s.class_id from public.students s where s.id = p_student)
  );
$$;

-- Set-based helper for RLS predicates (usable in `in (select ...)`).
create or replace function public.my_current_class_ids()
returns setof uuid
language sql stable security definer set search_path = public as $$
  select m.class_id
    from public.student_section_memberships m
   where m.student_id = auth.uid() and m.is_current
  union
  select s.class_id
    from public.students s
   where s.id = auth.uid() and s.class_id is not null;
$$;

-- ── 5) TIGHTEN students RLS — teachers only see THEIR classes ────────────
-- The old "p_students_read_class" allowed ANY teacher to read the whole
-- roster (or public.is_teacher()). Replaced: teacher access is derived from
-- teacher_class_assignments only.
drop policy if exists "p_students_read_class" on public.students;
drop policy if exists p_students_read_class on public.students;
create policy p_students_read_class on public.students
  for select to authenticated using (
    public.teacher_teaches_class(class_id)
    or public.is_admin()
  );

-- Note: students still read their own row (p_students_read_self).
-- Rosters now require a real teacher_class_assignments row (or admin).

-- ── 6) RE-SCOPE CONTENT RLS THROUGH MEMBERSHIPS ─────────────────────────
-- Assignments / Notes / Announcements now derive the student's class from
-- student_section_memberships via my_current_class_ids() (which unions the
-- legacy column for safety). Moving a student = flipping is_current in the
-- membership table — no code change, content follows instantly.

drop policy if exists p_assign_read on public.assignments;
create policy p_assign_read on public.assignments
  for select to authenticated using (
    (status = 'published' and class_id in (select public.my_current_class_ids()))
    or teacher_id = auth.uid()
    or public.is_admin()
    or public.teacher_teaches_class(class_id)
  );

drop policy if exists p_notes_read on public.notes;
create policy p_notes_read on public.notes
  for select to authenticated using (
    is_public
    or class_id in (select public.my_current_class_ids())
    or teacher_id = auth.uid()
    or public.is_admin()
    or public.teacher_teaches_class(class_id)
  );

drop policy if exists p_ann_read on public.announcements;
create policy p_ann_read on public.announcements
  for select to authenticated using (
    is_active and (
      class_id is null
      or class_id in (select public.my_current_class_ids())
    )
  );

-- Submissions insert: eligibility through the CURRENT membership
-- (a student can only submit to assignments of their active class).
drop policy if exists p_subs_insert_own on public.submissions;
create policy p_subs_insert_own on public.submissions
  for insert to authenticated with check (
    student_id = auth.uid()
    and exists (
      select 1 from public.assignments a
      where a.id = assignment_id
        and a.class_id in (select public.my_current_class_ids())
        and a.status = 'published'
    )
  );

-- ═══════════════════════════════════════════════════════════════════════════
-- END
-- ═══════════════════════════════════════════════════════════════════════════
