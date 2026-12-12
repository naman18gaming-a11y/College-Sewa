-- ============================================================================
-- College Sewa — EXAM-WISE ATTENDANCE ELIGIBILITY (CUTOFF SNAPSHOT MODEL)
--   exam_eligibility_rules    teacher-defined criteria (draft → finalized)
--   exam_eligibility_results  immutable per-student snapshot at finalization
-- Run in Supabase SQL Editor. Idempotent.
-- ============================================================================

-- ── Rules: exam + subject + section + threshold + cutoff ────────────────────
create table if not exists public.exam_eligibility_rules (
  id                uuid primary key default gen_random_uuid(),
  class_id          uuid not null references public.classes(id) on delete cascade,
  subject_id        uuid not null references public.subjects(id) on delete cascade,
  exam_type         text not null,                       -- CAE-1 | CAE-2 | Semester Exam | Practical Exam | Detained Exam | Other
  teacher_id        uuid not null references public.profiles(id) on delete cascade,
  min_percentage    numeric(5,2) not null check (min_percentage >= 0 and min_percentage <= 100),
  cutoff_date       date not null,
  status            text not null default 'draft' check (status in ('draft','finalized')),
  finalized_at      timestamptz,
  finalized_by      uuid references public.profiles(id) on delete set null,
  reopened_at       timestamptz,
  reopened_by       uuid references public.profiles(id) on delete set null,
  reopen_reason     text,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  unique (class_id, subject_id, exam_type)               -- one rule per exam+subject+class
);
create index if not exists idx_elig_rules_class  on public.exam_eligibility_rules(class_id);
create index if not exists idx_elig_rules_teacher on public.exam_eligibility_rules(teacher_id);

-- ── Results: snapshot rows written once at finalization ─────────────────────
create table if not exists public.exam_eligibility_results (
  id                uuid primary key default gen_random_uuid(),
  rule_id           uuid not null references public.exam_eligibility_rules(id) on delete cascade,
  student_id        uuid not null references public.students(id) on delete cascade,
  subject_id        uuid not null references public.subjects(id) on delete cascade,
  class_id          uuid not null references public.classes(id)  on delete cascade,
  attendance_percentage numeric(5,2) not null,           -- percentage AS OF cutoff (frozen)
  min_required_percentage numeric(5,2) not null,
  total_classes     int not null default 0,
  present_classes   int not null default 0,
  absent_classes    int not null default 0,
  eligibility_status text not null check (eligibility_status in ('eligible','detained')),
  finalized_at      timestamptz not null default now(),
  finalized_by      uuid references public.profiles(id) on delete set null,
  unique (rule_id, student_id)
);
create index if not exists idx_elig_res_student on public.exam_eligibility_results(student_id);
create index if not exists idx_elig_res_rule    on public.exam_eligibility_results(rule_id);

-- ── RLS ──────────────────────────────────────────────────────────────────────
alter table public.exam_eligibility_rules  enable row level security;
alter table public.exam_eligibility_results enable row level security;

-- Teacher authorized for a class (assignment table or timetable ownership):
create or replace function public.teacher_manages_class(cls uuid, uid uuid default auth.uid())
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.teacher_class_assignments tca
      where tca.class_id = cls and tca.teacher_id = uid
  ) or exists (
    select 1 from public.timetable tt
      where tt.class_id = cls and tt.teacher_id = uid and tt.is_active
  );
$$;

-- Rules: teachers manage their own classes' rules; admins everything.
drop policy if exists p_elig_rules_read on public.exam_eligibility_rules;
create policy p_elig_rules_read on public.exam_eligibility_rules
  for select using (
    public.is_admin()
    or public.teacher_manages_class(class_id)
  );

drop policy if exists p_elig_rules_write on public.exam_eligibility_rules;
create policy p_elig_rules_write on public.exam_eligibility_rules
  for all using (
    public.is_admin()
    or (public.is_teacher() and public.teacher_manages_class(class_id))
  )
  with check (
    public.is_admin()
    or (public.is_teacher() and public.teacher_manages_class(class_id))
  );

-- Results: the student reads their own snapshots; teachers read results for
-- classes they manage; admins read all. Writes only at finalization by an
-- authorized teacher (or admin). Students can NEVER modify results.
drop policy if exists p_elig_res_read on public.exam_eligibility_results;
create policy p_elig_res_read on public.exam_eligibility_results
  for select using (
    public.is_admin()
    or student_id = auth.uid()
    or public.teacher_manages_class(class_id)
  );

drop policy if exists p_elig_res_write on public.exam_eligibility_results;
create policy p_elig_res_write on public.exam_eligibility_results
  for all using (
    public.is_admin()
    or (public.is_teacher() and public.teacher_manages_class(class_id))
  )
  with check (
    public.is_admin()
    or (public.is_teacher() and public.teacher_manages_class(class_id))
  );
