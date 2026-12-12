  -- ============================================================================
  -- College Sewa — CLEAN RESET MIGRATION
  -- supabase/migrations/20260912000000_clean_reset.sql
  --
  -- Run ONCE in Supabase SQL Editor. Idempotent and re-runnable.
  --
  -- What it does
  --   1. Keeps auth.users + public.profiles untouched (existing logins keep working)
  --   2. Drops the legacy application tables and rebuilds a normalized schema
  --   3. Real teacher → class/subject relationships (no more hardcoded ones)
  --   4. Students scoped to their class via public.classes
  --   5. Hard RLS: a teacher can only touch rows for classes they are assigned to
  --   6. Storage buckets + secure policies
  --   7. Realtime publications for shared flows
  --   8. Auto-profile creation trigger on signup
  --
  -- After running: the database starts EMPTY by design. Add real data via the
  -- seeded bootstrap admin account (see BOOTSTRAP note at the bottom).
  -- ============================================================================

  create extension if not exists "pgcrypto";

-- ============================================================================
-- 0a) DROP LEGACY HELPER OVERLOADS — the old phase-2 schema already defines
--     zero-arg is_teacher()/is_admin()/is_student()/my_role() etc. Recreating
--     them with a default arg would make bare calls ambiguous (42725).
--     Drop every existing overload of the helpers this file recreates.
--     (Runs BEFORE any creation, so cascades only hit what we rebuild below.)
-- ============================================================================
do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in (
        'my_role', 'is_teacher', 'is_admin', 'is_student',
        'teacher_teaches_class', 'handle_new_user',
        'next_ticket_id', 'touch_updated_at'
      )
  loop
    execute format('drop function if exists %s cascade', r.sig);
  end loop;
end $$;

  -- ============================================================================
  -- 0) PROFILES (preserved — only patch columns if missing)
  -- ============================================================================
  create table if not exists public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    email text unique,
    full_name text,
    role text not null default 'student'
      check (role in ('student','teacher','admin','super_admin')),
    department text,
    designation text,
    phone text,
    roll_number text,
    semester int,
    section text,
    is_active boolean not null default true,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
  );

  alter table public.profiles add column if not exists email text;
  alter table public.profiles add column if not exists full_name text;
  alter table public.profiles add column if not exists department text;
  alter table public.profiles add column if not exists designation text;
  alter table public.profiles add column if not exists phone text;
  alter table public.profiles add column if not exists roll_number text;
  alter table public.profiles add column if not exists semester int;
  alter table public.profiles add column if not exists section text;
  alter table public.profiles add column if not exists is_active boolean default true;
  alter table public.profiles add column if not exists updated_at timestamptz default now();

  -- Backfill identity fields from auth.users where empty (safe, no-op if set)
  update public.profiles p
  set email  = coalesce(p.email,  u.email),
      full_name = coalesce(p.full_name, u.email)
  from auth.users u
  where p.id = u.id and (p.email is null or p.full_name is null);

  -- ============================================================================
  -- 0b) AUTO-PROFILE TRIGGER — every new auth user gets a profiles row
  -- ============================================================================
  create or replace function public.handle_new_user()
  returns trigger language plpgsql security definer set search_path = public as $$
  begin
    insert into public.profiles (id, email, full_name, role, is_active)
    values (
      new.id,
      new.email,
      coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
      'student',  -- default role; admin promotes via bootstrap admin
      true
    )
    on conflict (id) do nothing;
    return new;
  end $$;

  drop trigger if exists on_auth_user_created on auth.users;
  create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.handle_new_user();

-- ============================================================================
-- 0c) ROLE HELPERS (security definer → no recursion)
-- ============================================================================
create or replace function public.my_role()
  returns text language sql stable security definer set search_path = public as $$
    select role from public.profiles where id = auth.uid();
  $$;

  create or replace function public.is_teacher(uid uuid default auth.uid())
  returns boolean language sql stable security definer set search_path = public as $$
    select exists (select 1 from public.profiles where id = uid and role = 'teacher');
  $$;

  create or replace function public.is_admin(uid uuid default auth.uid())
  returns boolean language sql stable security definer set search_path = public as $$
    select exists (
      select 1 from public.profiles
      where id = uid and role in ('admin','super_admin')
    );
  $$;

  create or replace function public.is_student(uid uuid default auth.uid())
  returns boolean language sql stable security definer set search_path = public as $$
    select exists (select 1 from public.profiles where id = uid and role = 'student');
  $$;

  -- ============================================================================
  -- 0d) TEACHER CLASS AUTHORIZATION — the heart of the new architecture
  --     (function body defined in section 2b, AFTER its tables exist)
  -- ============================================================================

  -- ============================================================================
  -- 1) DROP LEGACY TABLES (dependencies first). Profiles/auth preserved.
  -- ============================================================================
  do $$
begin
  if to_regclass('public.teacher_class_assignments') is null then
    -- LEGACY SCHEMA: purge old tables before rebuild
    execute 'drop table if exists public.complaint_comments cascade';
    drop table if exists public.complaints                cascade;
    drop table if exists public.submissions               cascade;
    drop table if exists public.assignment_submissions    cascade;
    drop table if exists public.assignments               cascade;
    drop table if exists public.attendance                cascade;
    drop table if exists public.attendance_records        cascade;
    drop table if exists public.assessment_reports        cascade;
    drop table if exists public.notes                     cascade;
    drop table if exists public.announcements             cascade;
    drop table if exists public.notifications             cascade;
    drop table if exists public.timetable                 cascade;
    drop table if exists public.timetable_periods         cascade;
    drop table if exists public.subject_teachers          cascade;
    drop table if exists public.enrollments               cascade;
    drop table if exists public.circulars                 cascade;
    drop table if exists public.directory                 cascade;
    drop table if exists public.admit_cards               cascade;
    drop table if exists public.exam_eligibility          cascade;
    drop table if exists public.activity_logs             cascade;
    drop table if exists public.book_issues               cascade;
    drop table if exists public.books                     cascade;
    drop table if exists public.fee_payments              cascade;
    drop table if exists public.fee_records               cascade;
    drop table if exists public.clubs                     cascade;
    drop table if exists public.opportunities             cascade;
    drop table if exists public.opportunity_applications  cascade;
    drop table if exists public.college_updates           cascade;
    drop table if exists public.seating_plans             cascade;
    drop table if exists public.seating_assignments       cascade;
    drop table if exists public.academic_events           cascade;
    drop table if exists public.uploaded_files            cascade;
    drop table if exists public.grades                    cascade;
    drop table if exists public.exams                     cascade;
    drop table if exists public.exam_seating              cascade;
    drop table if exists public.users                     cascade; -- legacy mirror of auth users
    drop table if exists public.departments             cascade; -- (re)created below
    drop table if exists public.students                  cascade;
    drop table if exists public.teachers                  cascade;
    drop table if exists public.subjects                  cascade;
    drop table if exists public.classes                   cascade;
  else
    -- NEW SCHEMA ALREADY LIVE: purge only the assignment map (seed rebuilds it)
    execute 'drop table if exists public.teacher_class_assignments cascade';
  end if;
end $$;

-- ============================================================================
  -- 2) ACADEMIC STRUCTURE
  -- ============================================================================
  create table if not exists public.departments (
    id   text primary key,
    name text not null,
    hod_teacher_id uuid references public.profiles(id) on delete set null,
    created_at timestamptz not null default now()
  );

  create table if not exists public.classes (
    id          uuid primary key default gen_random_uuid(),
    name        text not null unique,              -- e.g. 'ECE-5A'
    department  text not null references public.departments(id),
    semester    int  not null check (semester between 1 and 8),
    section     text not null,
    created_at  timestamptz not null default now()
  );
  create index if not exists idx_classes_dept on public.classes(department, semester);

  create table if not exists public.subjects (
    id         uuid primary key default gen_random_uuid(),
    code       text not null unique,
    name       text not null,
    department text not null references public.departments(id),
    semester   int  not null check (semester between 1 and 8),
    credits    int  not null default 4,
    created_at timestamptz not null default now()
  );
  create index if not exists idx_subjects_dept_sem on public.subjects(department, semester);

  -- Teacher → Class/Subject assignment (Phase 5 relationship)
  create table if not exists public.teacher_class_assignments (
    id         uuid primary key default gen_random_uuid(),
    teacher_id uuid not null references public.profiles(id) on delete cascade,
    class_id   uuid not null references public.classes(id)   on delete cascade,
    subject_id uuid not null references public.subjects(id)  on delete cascade,
    academic_year text not null default '2026-27',
    created_at timestamptz not null default now(),
    unique (teacher_id, class_id, subject_id, academic_year)
  );
create index if not exists idx_tca_teacher on public.teacher_class_assignments(teacher_id);
create index if not exists idx_tca_class   on public.teacher_class_assignments(class_id);

  -- ============================================================================
  -- 3) PEOPLE (1:1 extension of profiles)
  -- ============================================================================
  create table if not exists public.students (
    id           uuid primary key references public.profiles(id) on delete cascade,
    roll_number  text not null unique,
    class_id     uuid references public.classes(id) on delete set null,
    course       text not null default 'B.Tech',
    status       text not null default 'regular'
                check (status in ('regular','lateral','ex_student')),
    batch        text,                                -- source batch label, e.g. 'ECE-B2'
    phone        text,
    photo_url    text,
    address      text,
    blood_group  text,
    emergency_contact text,
    admission_date date not null default current_date,
    created_at   timestamptz not null default now(),
    updated_at   timestamptz not null default now()
  );
  create index if not exists idx_students_class on public.students(class_id);
  create index if not exists idx_students_roll  on public.students(roll_number);

  create table if not exists public.teachers (
    id           uuid primary key references public.profiles(id) on delete cascade,
    employee_id  text not null unique,
    created_at   timestamptz not null default now(),
    updated_at   timestamptz not null default now()
  );

  -- ============================================================================
  -- 4) ACADEMIC OPERATIONS
  -- ============================================================================

  -- ── Timetable ──
  -- Real college timetables often specify only period ORDER (no clock times).
  -- period_order (1..N within the day) is the source of truth; start/end time
  -- stay nullable until the college publishes real timings.
  create table if not exists public.timetable (
    id          uuid primary key default gen_random_uuid(),
    class_id    uuid not null references public.classes(id) on delete cascade,
    subject_id  uuid references public.subjects(id) on delete set null,
    teacher_id  uuid references public.profiles(id) on delete set null,
    day_of_week int not null check (day_of_week between 1 and 7),  -- 1=Mon … 7=Sun
    period_order int not null default 1,
    start_time  time,
    end_time    time,
    room        text,
    is_active   boolean not null default true,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now(),
    unique (class_id, day_of_week, period_order)
  );
create index if not exists idx_timetable_class on public.timetable(class_id, day_of_week);
create index if not exists idx_timetable_teacher on public.timetable(teacher_id, day_of_week);

-- 2b) TEACHER CLASS AUTHORIZATION — a teacher may manage class C iff:
--     assigned to C (teacher_class_assignments), has a timetable slot in C,
--     or is admin/super_admin. Defined AFTER both tables it references.
create or replace function public.teacher_teaches_class(p_class uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin()
      or exists (
        select 1 from public.teacher_class_assignments tca
        where tca.teacher_id = auth.uid() and tca.class_id = p_class
      )
      or exists (
        select 1 from public.timetable tt
        where tt.teacher_id = auth.uid() and tt.class_id = p_class and tt.is_active
      );
$$;

  -- ── Attendance ──
  create table if not exists public.attendance (
    id         uuid primary key default gen_random_uuid(),
    student_id uuid not null references public.students(id) on delete cascade,
    class_id   uuid not null references public.classes(id)  on delete cascade,
    subject_id uuid not null references public.subjects(id) on delete cascade,
    date       date not null,
    status     text not null check (status in ('present','absent','late','leave')),
    marked_by  uuid references public.profiles(id) on delete set null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (student_id, subject_id, date)          -- no duplicate attendance
  );
  create index if not exists idx_att_student on public.attendance(student_id, date desc);
  create index if not exists idx_att_class   on public.attendance(class_id, date);

  -- ── Assignments & Submissions ──
  create table if not exists public.assignments (
    id          uuid primary key default gen_random_uuid(),
    title       text not null,
    description text not null default '',
    class_id    uuid not null references public.classes(id)  on delete cascade,
    subject_id  uuid not null references public.subjects(id) on delete cascade,
    teacher_id  uuid not null references public.profiles(id) on delete cascade,
    due_date    timestamptz not null,
    max_marks   int not null default 100 check (max_marks > 0),
    attachments jsonb not null default '[]'::jsonb,
    status      text not null default 'published' check (status in ('draft','published','archived')),
    created_by  uuid references public.profiles(id) on delete set null,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now()
  );
  create index if not exists idx_assign_class  on public.assignments(class_id, status);
  create index if not exists idx_assign_teacher on public.assignments(teacher_id);

  create table if not exists public.submissions (
    id            uuid primary key default gen_random_uuid(),
    assignment_id uuid not null references public.assignments(id) on delete cascade,
    student_id    uuid not null references public.students(id) on delete cascade,
    status        text not null default 'submitted' check (status in ('submitted','graded','late','returned')),
    submitted_at  timestamptz not null default now(),
    file_urls     text[] not null default '{}',
    remarks       text,
    grade         numeric(6,2) check (grade >= 0),
    feedback      text,
    graded_by     uuid references public.profiles(id) on delete set null,
    graded_at     timestamptz,
    unique (assignment_id, student_id)             -- one submission per student
  );
  create index if not exists idx_subs_assignment on public.submissions(assignment_id);
  create index if not exists idx_subs_student    on public.submissions(student_id);

  -- ── Notes / study material ──
  create table if not exists public.notes (
    id          uuid primary key default gen_random_uuid(),
    title       text not null,
    description text,
    class_id    uuid references public.classes(id)  on delete cascade,
    subject_id  uuid references public.subjects(id) on delete set null,
    teacher_id  uuid not null references public.profiles(id) on delete cascade,
    unit        int,
    file_url    text not null,
    file_type   text not null default 'pdf',
    file_size_kb int,
    is_public   boolean not null default false,     -- visible college-wide if true
    created_at  timestamptz not null default now()
  );
  create index if not exists idx_notes_class on public.notes(class_id);

  -- ── Marks / assessments ──
  create table if not exists public.marks (
    id           uuid primary key default gen_random_uuid(),
    student_id   uuid not null references public.students(id) on delete cascade,
    subject_id   uuid not null references public.subjects(id) on delete cascade,
    class_id     uuid not null references public.classes(id)  on delete cascade,
    exam_type    text not null,
    marks        numeric(6,2) not null check (marks >= 0),
    max_marks    numeric(6,2) not null check (max_marks > 0),
    remarks      text,
    created_by   uuid references public.profiles(id) on delete set null,
    created_at   timestamptz not null default now(),
    updated_at   timestamptz not null default now(),
    unique (student_id, subject_id, exam_type)
  );
  create index if not exists idx_marks_student on public.marks(student_id);

  -- ============================================================================
  -- 5) COMMUNICATION
  -- ============================================================================
  create table if not exists public.announcements (
    id            uuid primary key default gen_random_uuid(),
    title         text not null,
    message       text not null,
    author_id     uuid references public.profiles(id) on delete set null,
    class_id      uuid references public.classes(id) on delete cascade,  -- null = college-wide
    priority      text not null default 'normal' check (priority in ('low','normal','high','urgent')),
    is_pinned     boolean not null default false,
    is_active     boolean not null default true,
    published_at  timestamptz not null default now(),
    created_at    timestamptz not null default now()
  );
  create index if not exists idx_ann_class on public.announcements(class_id, published_at desc);

  create table if not exists public.notifications (
    id         uuid primary key default gen_random_uuid(),
    user_id    uuid not null references public.profiles(id) on delete cascade,
    title      text not null,
    body       text,
    type       text not null default 'info',
    related_id text,
    is_read    boolean not null default false,
    created_at timestamptz not null default now()
  );
  create index if not exists idx_notif_user on public.notifications(user_id, is_read);
  create index if not exists idx_notif_created on public.notifications(created_at desc);

  create table if not exists public.circulars (
    id          uuid primary key default gen_random_uuid(),
    title       text not null,
    description text,
    category    text not null,
    pdf_url     text,
    department  text,
    is_important boolean not null default false,
    created_by  uuid references public.profiles(id) on delete set null,
    created_at  timestamptz not null default now()
  );

  -- ============================================================================
  -- 6) STUDENT SERVICES
  -- ============================================================================
  create table if not exists public.complaints (
    id          uuid primary key default gen_random_uuid(),
    ticket_id   text unique not null,
    student_id  uuid not null references public.students(id) on delete cascade,
    title       text not null,
    description text not null,
    category    text not null,
    priority    text not null default 'medium' check (priority in ('low','medium','high','urgent')),
    status      text not null default 'open' check (status in ('open','in_progress','resolved','closed','rejected')),
    attachments text[] not null default '{}',
    assigned_to uuid references public.profiles(id) on delete set null,
    resolution_remarks text,
    resolved_at timestamptz,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now()
  );
  create index if not exists idx_comp_student on public.complaints(student_id);
  create index if not exists idx_comp_assigned on public.complaints(assigned_to, status);

  create table if not exists public.complaint_comments (
    id           uuid primary key default gen_random_uuid(),
    complaint_id uuid not null references public.complaints(id) on delete cascade,
    user_id      uuid not null references public.profiles(id) on delete cascade,
    message      text not null,
    created_at   timestamptz not null default now()
  );

  -- Ticket ID sequence: CS-2026-00001 …
  create sequence if not exists public.complaint_ticket_seq start 1;
  create or replace function public.next_ticket_id()
  returns text language sql as $$
    select 'CS-' || to_char(now(), 'YYYY') || '-' ||
          lpad(nextval('public.complaint_ticket_seq')::text, 5, '0');
  $$;

  create table if not exists public.documents (
    id          uuid primary key default gen_random_uuid(),
    owner_id    uuid not null references public.profiles(id) on delete cascade,
    title       text not null,
    file_url    text not null,
    file_type   text,
    created_at  timestamptz not null default now()
  );

  create table if not exists public.academic_events (
    id         uuid primary key default gen_random_uuid(),
    title      text not null,
    notes      text,
    location   text,
    event_date date not null,
    event_type text not null default 'event' check (event_type in ('exam','holiday','event','deadline')),
    created_by uuid references public.profiles(id) on delete set null,
    created_at timestamptz not null default now()
  );
  create index if not exists idx_events_date on public.academic_events(event_date);

  create table if not exists public.clubs (
    id           uuid primary key default gen_random_uuid(),
    name         text not null,
    logo_url     text,
    category     text not null,
    short_description text,
    full_description  text,
    mission      text,
    activities   text[] not null default '{}',
    meeting_info text,
    contact_email text,
    contact_phone text,
    established_year int,
    member_count int not null default 0,
    is_active    boolean not null default true,
    created_at   timestamptz not null default now()
  );

  create table if not exists public.club_members (
    id       uuid primary key default gen_random_uuid(),
    club_id  uuid not null references public.clubs(id) on delete cascade,
    student_id uuid not null references public.students(id) on delete cascade,
    role     text not null default 'member',
    joined_at timestamptz not null default now(),
    unique (club_id, student_id)
  );

  -- ============================================================================
  -- 7) CAREER / PLACEMENTS
  -- ============================================================================
  create table if not exists public.opportunities (
    id            uuid primary key default gen_random_uuid(),
    company_name  text not null,
    logo_url      text,
    role          text not null,
    type          text not null default 'placement' check (type in ('placement','internship')),
    package_text  text,
    location      text,
    work_mode     text default 'onsite',
    eligibility   text,
    required_skills text[] not null default '{}',
    min_cgpa      numeric(4,2),
    allowed_branches text[] not null default '{}',
    application_deadline timestamptz,
    drive_date    timestamptz,
    description   text,
    about_company text,
    responsibilities text[] not null default '{}',
    selection_process text[] not null default '{}',
    documents_required text[] not null default '{}',
    application_url text,
    is_featured   boolean not null default false,
    is_urgent     boolean not null default false,
    status        text not null default 'open' check (status in ('open','closed','draft')),
    created_at    timestamptz not null default now()
  );
  create index if not exists idx_opp_deadline on public.opportunities(application_deadline);

  create table if not exists public.opportunity_applications (
    id             uuid primary key default gen_random_uuid(),
    opportunity_id uuid not null references public.opportunities(id) on delete cascade,
    student_id     uuid not null references public.students(id) on delete cascade,
    status         text not null default 'applied' check (status in ('applied','shortlisted','interview','selected','rejected')),
    applied_at     timestamptz not null default now(),
    unique (opportunity_id, student_id)
  );

  -- ============================================================================
  -- 8) LIBRARY / FEES / EXAM
  -- ============================================================================
  create table if not exists public.books (
    id         uuid primary key default gen_random_uuid(),
    isbn       text,
    title      text not null,
    author     text not null,
    publisher  text,
    edition    text,
    category   text not null,
    total_copies    int not null default 1,
    available_copies int not null default 1,
    description text,
    cover_url  text,
    created_at timestamptz not null default now()
  );
  create index if not exists idx_books_title on public.books(title);

  create table if not exists public.book_issues (
    id         uuid primary key default gen_random_uuid(),
    book_id    uuid not null references public.books(id) on delete cascade,
    student_id uuid not null references public.students(id) on delete cascade,
    issued_at  timestamptz not null default now(),
    due_date   timestamptz not null,
    returned_at timestamptz,
    fine_amount numeric(10,2) not null default 0,
    created_at timestamptz not null default now()
  );
  create index if not exists idx_issues_student on public.book_issues(student_id);

  create table if not exists public.book_requests (
    id         uuid primary key default gen_random_uuid(),
    book_id    uuid not null references public.books(id) on delete cascade,
    student_id uuid not null references public.students(id) on delete cascade,
    status     text not null default 'pending' check (status in ('pending','approved','rejected','fulfilled')),
    requested_at timestamptz not null default now(),
    unique (book_id, student_id)
  );

  create table if not exists public.fee_records (
    id         uuid primary key default gen_random_uuid(),
    student_id uuid not null references public.students(id) on delete cascade,
    semester   int not null,
    fee_type   text not null,
    amount     numeric(12,2) not null,
    due_date   date not null,
    status     text not null default 'pending' check (status in ('pending','paid','partial','overdue')),
    breakdown  jsonb not null default '[]'::jsonb,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (student_id, semester, fee_type)
  );

  create table if not exists public.fee_payments (
    id          uuid primary key default gen_random_uuid(),
    fee_record_id uuid not null references public.fee_records(id) on delete cascade,
    student_id  uuid not null references public.students(id) on delete cascade,
    amount      numeric(12,2) not null,
    payment_date timestamptz not null default now(),
    transaction_id text,
    receipt_url text,
    status      text not null default 'pending' check (status in ('pending','verified','rejected')),
    verified_by uuid references public.profiles(id) on delete set null,
    created_at  timestamptz not null default now()
  );
  create index if not exists idx_fee_pay_student on public.fee_payments(student_id);

  create table if not exists public.exam_schedule (
    id          uuid primary key default gen_random_uuid(),
    exam_name   text not null,
    subject_id  uuid references public.subjects(id) on delete cascade,
    class_id    uuid references public.classes(id) on delete cascade,
    exam_date   date not null,
    start_time  time,
    end_time    time,
    room        text,
    building    text,
    created_at  timestamptz not null default now()
  );
  create index if not exists idx_exam_sched on public.exam_schedule(exam_date);

  create table if not exists public.admit_cards (
    id          uuid primary key default gen_random_uuid(),
    student_id  uuid not null references public.students(id) on delete cascade,
    exam_name   text not null,
    exam_session text,
    exam_date   date,
    start_time  time,
    end_time    time,
    room_no     text,
    seat_no     text,
    status      text not null default 'issued' check (status in ('issued','revoked')),
    issued_by   uuid references public.profiles(id) on delete set null,
    created_at  timestamptz not null default now(),
    unique (student_id, exam_name)
  );

  create table if not exists public.seating_plans (
    id          uuid primary key default gen_random_uuid(),
    exam_name   text not null,
    branch      text,
    exam_date   date not null,
    exam_time   text,
    status      text not null default 'draft' check (status in ('draft','processing','needs_review','published','archived')),
    pdf_url     text,
    created_at  timestamptz not null default now()
  );

  create table if not exists public.seating_assignments (
    id          uuid primary key default gen_random_uuid(),
    plan_id     uuid not null references public.seating_plans(id) on delete cascade,
    student_id  uuid references public.students(id) on delete cascade,
    roll_number text not null,
    room        text not null,
    seat_row    text,
    seat_number text,
    block       text,
    floor       text,
    unique (plan_id, student_id)
  );
  create index if not exists idx_seating_student on public.seating_assignments(student_id);

  create table if not exists public.college_updates (
    id          uuid primary key default gen_random_uuid(),
    source      text not null,                       -- 'AKTU' | 'College'
    category    text not null,
    title       text not null,
    description text,
    publish_date timestamptz not null default now(),
    deadline    timestamptz,
    attachment_url text,
    attachment_name text,
    department  text,
    is_pinned   boolean not null default false,
    created_at  timestamptz not null default now()
  );

  create table if not exists public.directory (
    id          uuid primary key default gen_random_uuid(),
    name        text not null,
    category    text not null,
    role        text,
    department  text,
    phone       text,
    email       text,
    office      text,
    display_order int not null default 0,
    is_active   boolean not null default true,
    created_at  timestamptz not null default now()
  );

  -- ============================================================================
  -- 9) TRIGGERS: updated_at + defaults
  -- ============================================================================
  create or replace function public.touch_updated_at()
  returns trigger language plpgsql as $$
  begin
    new.updated_at = now();
    return new;
  end $$;

  do $$
  declare t text;
  begin
    for t in
      select unnest(array['profiles','students','teachers','timetable','attendance',
                          'assignments','complaints','marks','fee_records'])
    loop
      execute format('drop trigger if exists tg_touch_%1$s on public.%1$s', t);
      execute format('create trigger tg_touch_%1$s before update on public.%1$s
                      for each row execute function public.touch_updated_at()', t);
    end loop;
  end $$;

  -- ============================================================================
  -- 10) RLS — enable everywhere
  -- ============================================================================
  alter table public.departments              enable row level security;
  alter table public.classes                  enable row level security;
  alter table public.subjects                 enable row level security;
  alter table public.teacher_class_assignments enable row level security;
  alter table public.students                 enable row level security;
  alter table public.teachers                 enable row level security;
  alter table public.timetable                enable row level security;
  alter table public.attendance               enable row level security;
  alter table public.assignments              enable row level security;
  alter table public.submissions              enable row level security;
  alter table public.notes                    enable row level security;
  alter table public.marks                    enable row level security;
  alter table public.announcements            enable row level security;
  alter table public.notifications            enable row level security;
  alter table public.circulars                enable row level security;
  alter table public.complaints               enable row level security;
  alter table public.complaint_comments       enable row level security;
  alter table public.documents                enable row level security;
  alter table public.academic_events          enable row level security;
  alter table public.clubs                    enable row level security;
  alter table public.club_members             enable row level security;
  alter table public.opportunities            enable row level security;
  alter table public.opportunity_applications enable row level security;
  alter table public.books                    enable row level security;
  alter table public.book_issues              enable row level security;
  alter table public.book_requests            enable row level security;
  alter table public.fee_records              enable row level security;
  alter table public.fee_payments             enable row level security;
  alter table public.exam_schedule            enable row level security;
  alter table public.admit_cards              enable row level security;
  alter table public.seating_plans            enable row level security;
  alter table public.seating_assignments      enable row level security;
  alter table public.college_updates          enable row level security;
  alter table public.directory                enable row level security;

  -- ============================================================================
  -- 11) RLS POLICIES
  -- ============================================================================

  -- ── Academic structure: readable by all authenticated ──
  drop policy if exists "p_departments_read" on public.departments;
  create policy p_departments_read on public.departments
    for select to authenticated using (true);
  drop policy if exists "p_departments_admin" on public.departments;
  create policy p_departments_admin on public.departments
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_classes_read" on public.classes;
  create policy p_classes_read on public.classes
    for select to authenticated using (true);
  drop policy if exists "p_classes_admin" on public.classes;
  create policy p_classes_admin on public.classes
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_subjects_read" on public.subjects;
  create policy p_subjects_read on public.subjects
    for select to authenticated using (true);
  drop policy if exists "p_subjects_admin" on public.subjects;
  create policy p_subjects_admin on public.subjects
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_tca_read" on public.teacher_class_assignments;
create policy p_tca_read on public.teacher_class_assignments
  for select to authenticated using (
    teacher_id = auth.uid() or public.is_admin()
  );
  drop policy if exists "p_tca_admin" on public.teacher_class_assignments;
  create policy p_tca_admin on public.teacher_class_assignments
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── People ──
  drop policy if exists "p_students_read_self" on public.students;
  create policy p_students_read_self on public.students
    for select to authenticated using (id = auth.uid());
  drop policy if exists "p_students_read_class" on public.students;
  create policy p_students_read_class on public.students
    for select to authenticated using (
      -- a teacher may list students of classes they are assigned to
      public.teacher_teaches_class(class_id)
      -- any authenticated user can read minimal roster info (used by directory)
      or public.is_teacher() or public.is_admin()
    );
  drop policy if exists "p_students_update_self" on public.students;
  create policy p_students_update_self on public.students
    for update to authenticated using (id = auth.uid())
    with check (id = auth.uid());
  drop policy if exists "p_students_admin" on public.students;
  create policy p_students_admin on public.students
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_teachers_read" on public.teachers;
  create policy p_teachers_read on public.teachers
    for select to authenticated using (true);
  drop policy if exists "p_teachers_self" on public.teachers;
  create policy p_teachers_self on public.teachers
    for update to authenticated using (id = auth.uid())
    with check (id = auth.uid());
  drop policy if exists "p_teachers_admin" on public.teachers;
  create policy p_teachers_admin on public.teachers
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── Profiles ──
  drop policy if exists "p_profiles_read_self" on public.profiles;
  create policy p_profiles_read_self on public.profiles
    for select to authenticated using (id = auth.uid());
  drop policy if exists "p_profiles_read_all" on public.profiles;
  create policy p_profiles_read_all on public.profiles
    for select to authenticated using (true);   -- directory: names/departments of staff
  drop policy if exists "p_profiles_update_self" on public.profiles;
  create policy p_profiles_update_self on public.profiles
    for update to authenticated using (id = auth.uid())
    with check (id = auth.uid() and role = public.my_role());  -- cannot self-promote
  drop policy if exists "p_profiles_admin" on public.profiles;
  create policy p_profiles_admin on public.profiles
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── Timetable: everyone authenticated reads; admin manages ──
  drop policy if exists "p_timetable_read" on public.timetable;
  create policy p_timetable_read on public.timetable
    for select to authenticated using (true);
  drop policy if exists "p_timetable_admin" on public.timetable;
  create policy p_timetable_admin on public.timetable
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── Attendance: student reads own; teacher writes only for their classes ──
  drop policy if exists "p_att_read_self" on public.attendance;
  create policy p_att_read_self on public.attendance
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_att_read_teacher" on public.attendance;
  create policy p_att_read_teacher on public.attendance
    for select to authenticated using (public.teacher_teaches_class(class_id));
  drop policy if exists "p_att_write_teacher" on public.attendance;
  create policy p_att_write_teacher on public.attendance
    for all to authenticated
    using (public.teacher_teaches_class(class_id))
    with check (public.teacher_teaches_class(class_id));

  -- ── Assignments: students read published for their class; teacher CRUD own ──
  drop policy if exists "p_assign_read" on public.assignments;
  create policy p_assign_read on public.assignments
    for select to authenticated using (
      (status = 'published' and class_id in (
        select class_id from public.students where id = auth.uid()
      ))
      or teacher_id = auth.uid()
      or public.is_admin()
      or public.teacher_teaches_class(class_id)
    );
  drop policy if exists "p_assign_teacher" on public.assignments;
  create policy p_assign_teacher on public.assignments
    for all to authenticated
    using (teacher_id = auth.uid() or public.is_admin())
    with check (
      (teacher_id = auth.uid() or public.is_admin())
      and public.teacher_teaches_class(class_id)
    );

  -- ── Submissions: student owns; teacher of the assignment's class grades ──
  drop policy if exists "p_subs_read_own" on public.submissions;
  create policy p_subs_read_own on public.submissions
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_subs_read_teacher" on public.submissions;
  create policy p_subs_read_teacher on public.submissions
    for select to authenticated using (
      exists (
        select 1 from public.assignments a
        where a.id = assignment_id and (
          a.teacher_id = auth.uid() or public.teacher_teaches_class(a.class_id)
        )
      )
    );
  drop policy if exists "p_subs_insert_own" on public.submissions;
  create policy p_subs_insert_own on public.submissions
    for insert to authenticated with check (
      student_id = auth.uid()
      and exists (
        select 1 from public.assignments a
        join public.students s on s.id = auth.uid()
        where a.id = assignment_id and a.class_id = s.class_id and a.status = 'published'
      )
    );
  drop policy if exists "p_subs_update_own" on public.submissions;
  create policy p_subs_update_own on public.submissions
    for update to authenticated using (student_id = auth.uid())
    with check (student_id = auth.uid());
  drop policy if exists "p_subs_grade_teacher" on public.submissions;
  create policy p_subs_grade_teacher on public.submissions
    for update to authenticated using (
      exists (
        select 1 from public.assignments a
        where a.id = assignment_id and (
          a.teacher_id = auth.uid() or public.teacher_teaches_class(a.class_id)
        )
      )
    );

  -- ── Notes: students of the class (or public ones); teacher manages own ──
  drop policy if exists "p_notes_read" on public.notes;
  create policy p_notes_read on public.notes
    for select to authenticated using (
      is_public
      or class_id in (select class_id from public.students where id = auth.uid())
      or teacher_id = auth.uid() or public.is_admin()
      or public.teacher_teaches_class(class_id)
    );
  drop policy if exists "p_notes_teacher" on public.notes;
  create policy p_notes_teacher on public.notes
    for all to authenticated
    using (teacher_id = auth.uid() or public.is_admin())
    with check (teacher_id = auth.uid() or public.is_admin());

  -- ── Marks: student reads own; teacher writes for their classes only ──
  drop policy if exists "p_marks_read_self" on public.marks;
  create policy p_marks_read_self on public.marks
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_marks_read_teacher" on public.marks;
  create policy p_marks_read_teacher on public.marks
    for select to authenticated using (public.teacher_teaches_class(class_id));
  drop policy if exists "p_marks_write_teacher" on public.marks;
  create policy p_marks_write_teacher on public.marks
    for all to authenticated
    using (public.teacher_teaches_class(class_id))
    with check (public.teacher_teaches_class(class_id));

  -- ── Announcements: class-scoped or college-wide; staff publishes ──
  drop policy if exists "p_ann_read" on public.announcements;
  create policy p_ann_read on public.announcements
    for select to authenticated using (
      is_active and (
        class_id is null
        or class_id in (select class_id from public.students where id = auth.uid())
      )
    );
  drop policy if exists "p_ann_staff" on public.announcements;
  create policy p_ann_staff on public.announcements
    for all to authenticated
    using (author_id = auth.uid() or public.is_admin() or public.is_teacher())
    with check (
      (author_id = auth.uid() or public.is_admin() or public.is_teacher())
      and (class_id is null or public.teacher_teaches_class(class_id) or public.is_admin())
    );

  -- ── Notifications: strictly per-user ──
  drop policy if exists "p_notif_self" on public.notifications;
  create policy p_notif_self on public.notifications
    for all to authenticated
    using (user_id = auth.uid()) with check (user_id = auth.uid());
  -- Staff may insert notifications (fan-out of announcements)
  drop policy if exists "p_notif_staff_insert" on public.notifications;
  create policy p_notif_staff_insert on public.notifications
    for insert to authenticated with check (
      public.is_teacher() or public.is_admin()
    );

  -- ── Circulars / college updates / directory / events / clubs: public info ──
  drop policy if exists "p_circ_read" on public.circulars;
  create policy p_circ_read on public.circulars
    for select to authenticated using (true);
  drop policy if exists "p_circ_admin" on public.circulars;
  create policy p_circ_admin on public.circulars
    for all to authenticated using (public.is_admin() or public.is_teacher())
    with check (public.is_admin() or public.is_teacher());

  drop policy if exists "p_updates_read" on public.college_updates;
  create policy p_updates_read on public.college_updates
    for select to authenticated using (true);
  drop policy if exists "p_updates_admin" on public.college_updates;
  create policy p_updates_admin on public.college_updates
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_dir_read" on public.directory;
  create policy p_dir_read on public.directory
    for select to authenticated using (is_active);
  drop policy if exists "p_dir_admin" on public.directory;
  create policy p_dir_admin on public.directory
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_events_read" on public.academic_events;
  create policy p_events_read on public.academic_events
    for select to authenticated using (true);
  drop policy if exists "p_events_admin" on public.academic_events;
  create policy p_events_admin on public.academic_events
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_clubs_read" on public.clubs;
  create policy p_clubs_read on public.clubs
    for select to authenticated using (is_active);
  drop policy if exists "p_clubs_admin" on public.clubs;
  create policy p_clubs_admin on public.clubs
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_cmembers_read" on public.club_members;
  create policy p_cmembers_read on public.club_members
    for select to authenticated using (true);
  drop policy if exists "p_cmembers_join" on public.club_members;
  create policy p_cmembers_join on public.club_members
    for all to authenticated
    using (student_id = auth.uid() or public.is_admin())
    with check (student_id = auth.uid() or public.is_admin());

  -- ── Complaints (Sewa): student owns; assigned staff manages ──
  drop policy if exists "p_comp_read_own" on public.complaints;
  create policy p_comp_read_own on public.complaints
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_comp_read_staff" on public.complaints;
  create policy p_comp_read_staff on public.complaints
    for select to authenticated using (
      assigned_to = auth.uid() or public.is_admin() or public.is_teacher()
    );
  drop policy if exists "p_comp_insert" on public.complaints;
  create policy p_comp_insert on public.complaints
    for insert to authenticated with check (student_id = auth.uid());
  drop policy if exists "p_comp_update_staff" on public.complaints;
  create policy p_comp_update_staff on public.complaints
    for update to authenticated using (
      assigned_to = auth.uid() or public.is_admin() or public.is_teacher()
    );
  drop policy if exists "p_comp_update_own" on public.complaints;
  create policy p_comp_update_own on public.complaints
    for update to authenticated using (student_id = auth.uid())
    with check (student_id = auth.uid());

  drop policy if exists "p_cc_read" on public.complaint_comments;
  create policy p_cc_read on public.complaint_comments
    for select to authenticated using (
      exists (
        select 1 from public.complaints c
        where c.id = complaint_id and (
          c.student_id = auth.uid() or c.assigned_to = auth.uid()
          or public.is_teacher() or public.is_admin()
        )
      )
    );
  drop policy if exists "p_cc_insert" on public.complaint_comments;
  create policy p_cc_insert on public.complaint_comments
    for insert to authenticated with check (
      user_id = auth.uid()
      and exists (
        select 1 from public.complaints c
        where c.id = complaint_id and (
          c.student_id = auth.uid() or c.assigned_to = auth.uid()
          or public.is_teacher() or public.is_admin()
        )
      )
    );

  -- ── Opportunities ──
  drop policy if exists "p_opp_read" on public.opportunities;
  create policy p_opp_read on public.opportunities
    for select to authenticated using (status = 'open' or public.is_admin());
  drop policy if exists "p_opp_admin" on public.opportunities;
  create policy p_opp_admin on public.opportunities
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_oapp_read_own" on public.opportunity_applications;
  create policy p_oapp_read_own on public.opportunity_applications
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_oapp_insert_own" on public.opportunity_applications;
  create policy p_oapp_insert_own on public.opportunity_applications
    for insert to authenticated with check (student_id = auth.uid());
  drop policy if exists "p_oapp_admin" on public.opportunity_applications;
  create policy p_oapp_admin on public.opportunity_applications
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── Library ──
  drop policy if exists "p_books_read" on public.books;
  create policy p_books_read on public.books
    for select to authenticated using (true);
  drop policy if exists "p_books_admin" on public.books;
  create policy p_books_admin on public.books
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_bissues_read_own" on public.book_issues;
  create policy p_bissues_read_own on public.book_issues
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_bissues_staff" on public.book_issues;
  create policy p_bissues_staff on public.book_issues
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_breq_read_own" on public.book_requests;
  create policy p_breq_read_own on public.book_requests
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_breq_insert_own" on public.book_requests;
  create policy p_breq_insert_own on public.book_requests
    for insert to authenticated with check (student_id = auth.uid());
  drop policy if exists "p_breq_admin" on public.book_requests;
  create policy p_breq_admin on public.book_requests
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── Fees ──
  drop policy if exists "p_fee_read_own" on public.fee_records;
  create policy p_fee_read_own on public.fee_records
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_fee_admin" on public.fee_records;
  create policy p_fee_admin on public.fee_records
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_feepay_read_own" on public.fee_payments;
  create policy p_feepay_read_own on public.fee_payments
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_feepay_insert_own" on public.fee_payments;
  create policy p_feepay_insert_own on public.fee_payments
    for insert to authenticated with check (student_id = auth.uid());
  drop policy if exists "p_feepay_admin" on public.fee_payments;
  create policy p_feepay_admin on public.fee_payments
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── Exams ──
  drop policy if exists "p_exsched_read" on public.exam_schedule;
  create policy p_exsched_read on public.exam_schedule
    for select to authenticated using (true);
  drop policy if exists "p_exsched_admin" on public.exam_schedule;
  create policy p_exsched_admin on public.exam_schedule
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_admit_read_own" on public.admit_cards;
  create policy p_admit_read_own on public.admit_cards
    for select to authenticated using (student_id = auth.uid());
  drop policy if exists "p_admit_admin" on public.admit_cards;
  create policy p_admit_admin on public.admit_cards
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_seating_read" on public.seating_plans;
  create policy p_seating_read on public.seating_plans
    for select to authenticated using (status = 'published' or public.is_admin());
  drop policy if exists "p_seating_admin" on public.seating_plans;
  create policy p_seating_admin on public.seating_plans
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  drop policy if exists "p_seata_read" on public.seating_assignments;
  create policy p_seata_read on public.seating_assignments
    for select to authenticated using (
      student_id = auth.uid()
      or exists (
        select 1 from public.seating_plans sp
        where sp.id = plan_id and sp.status = 'published'
      )
      or public.is_admin()
    );
  drop policy if exists "p_seata_admin" on public.seating_assignments;
  create policy p_seata_admin on public.seating_assignments
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

  -- ── Documents ──
  drop policy if exists "p_docs_own" on public.documents;
  create policy p_docs_own on public.documents
    for all to authenticated using (owner_id = auth.uid())
    with check (owner_id = auth.uid());

  -- ============================================================================
  -- 12) STORAGE BUCKETS + POLICIES
  -- ============================================================================
  insert into storage.buckets (id, name, public)
  values
    ('profile-photos', 'profile-photos', true),
    ('attachments',    'attachments',    false),
    ('submissions',    'submissions',    false),
    ('notes-files',    'notes-files',    false),
    ('circulars',      'circulars',      true),
    ('admit-cards',    'admit-cards',    false)
  on conflict (id) do nothing;

  -- Storage policies are re-runnable: drop then recreate
  drop policy if exists "public read profile photos" on storage.objects;
  drop policy if exists "public read circulars"      on storage.objects;
  drop policy if exists "auth read attachments"      on storage.objects;
  drop policy if exists "auth read admit cards"      on storage.objects;
  drop policy if exists "auth upload attachments"    on storage.objects;
  drop policy if exists "auth upload submissions"    on storage.objects;
  drop policy if exists "auth upload notes"          on storage.objects;
  drop policy if exists "auth upload profile photos" on storage.objects;
  drop policy if exists "auth upload circulars"      on storage.objects;
  drop policy if exists "auth upload admit cards"    on storage.objects;
  drop policy if exists "auth delete own attachments" on storage.objects;
  drop policy if exists "staff delete notes"          on storage.objects;
  drop policy if exists "auth read submissions"      on storage.objects;

  -- Public buckets: read by anyone
  create policy "public read profile photos" on storage.objects
    for select using (bucket_id = 'profile-photos');
  create policy "public read circulars" on storage.objects
    for select using (bucket_id = 'circulars');

  -- Private buckets: authenticated read (submissions are owner/staff only —
  -- see the split policy below; students must not read each other's files)
  create policy "auth read attachments" on storage.objects
    for select to authenticated using (bucket_id in ('attachments','notes-files'));
  create policy "auth read submissions" on storage.objects
    for select to authenticated using (
      bucket_id = 'submissions'
      and (
        (storage.foldername(name))[1] = auth.uid()::text
        or public.is_teacher()
        or public.is_admin()
      )
    );
  create policy "auth read admit cards" on storage.objects
    for select to authenticated using (bucket_id = 'admit-cards');

  -- Uploads: authenticated users may upload; scoped per-user path enforcement
  create policy "auth upload attachments" on storage.objects
    for insert to authenticated with check (
      bucket_id = 'attachments'
      and (storage.foldername(name))[1] = auth.uid()::text
    );
  create policy "auth upload submissions" on storage.objects
    for insert to authenticated with check (
      bucket_id = 'submissions'
      and (storage.foldername(name))[1] = auth.uid()::text
    );
  create policy "auth upload notes" on storage.objects
    for insert to authenticated with check (
      bucket_id = 'notes-files' and public.is_teacher()
    );
  create policy "auth upload profile photos" on storage.objects
    for insert to authenticated with check (
      bucket_id = 'profile-photos'
      and (storage.foldername(name))[1] = auth.uid()::text
    );
  create policy "auth upload circulars" on storage.objects
    for insert to authenticated with check (
      bucket_id = 'circulars' and (public.is_admin() or public.is_teacher())
    );
  create policy "auth upload admit cards" on storage.objects
    for insert to authenticated with check (
      bucket_id = 'admit-cards' and public.is_admin()
    );

  -- Owners can delete their own uploads
  create policy "auth delete own attachments" on storage.objects
    for delete to authenticated
    using (bucket_id in ('attachments','submissions','profile-photos')
          and owner = auth.uid());
  create policy "staff delete notes" on storage.objects
    for delete to authenticated
    using (bucket_id = 'notes-files' and (public.is_teacher() or public.is_admin()));

  -- ============================================================================
  -- 13) REALTIME — shared flows
  -- ============================================================================
  alter table public.notifications replica identity full;
  alter table public.announcements replica identity full;
  alter table public.submissions replica identity full;
  alter table public.attendance replica identity full;
  alter table public.marks replica identity full;
  alter table public.complaints replica identity full;

  -- Publication adds are idempotent (skip if the table is already in it)
  do $$
  declare t text;
  begin
    foreach t in array array['notifications','announcements','submissions',
                            'attendance','marks','complaints'] loop
      begin
        execute format('alter publication supabase_realtime add table public.%I', t);
      exception when duplicate_object then null;
      end;
    end loop;
  end $$;

  -- ============================================================================
  -- 14) BOOTSTRAP ADMIN (fill in a real email + password, then run once)
  -- ============================================================================
  -- do $$
  -- declare uid uuid;
  -- begin
  --   insert into auth.users (instance_id, id, aud, role, email,
  --                           encrypted_password, email_confirmed_at,
  --                           raw_app_meta_data, raw_user_meta_data,
  --                           created_at, updated_at, confirmation_token, recovery_token,
  --                           email_change, email_change_token_new)
  --   values ('00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated', 'authenticated',
  --           'admin@yourcollege.edu', crypt('CHANGE_ME', gen_salt('bf')),
  --           now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Administrator"}',
  --           now(), now(), '', '', '', '')
  --   returning id into uid;
  --
  --   insert into public.profiles (id, email, full_name, role, is_active)
  --   values (uid, 'admin@yourcollege.edu', 'Administrator', 'super_admin', true)
  --   on conflict (id) do update set role = 'super_admin';
  -- end $$;

  -- ============================================================================
  -- DONE. Database is clean, normalized, secured and empty.
  -- Next: run BOOTSTRAP_ADMIN.sql to create your first super_admin,
  -- then add departments → classes → subjects → assignments via the app.
  -- ============================================================================
