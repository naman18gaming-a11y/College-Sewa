-- ============================================================================
-- College Sewa — RESTORE AUX TABLES (companion to 20260912000000_clean_reset)
-- supabase/migrations/20260913000000_restore_aux_tables.sql
--
-- The clean reset dropped 10 tables that the app still legitimately consumes
-- (chat, exams, fees, exam eligibility, assessment reports, activity logs,
-- push-token registry). This file recreates them idempotently, consistent
-- with the clean schema, with RLS enabled and grants for authenticated.
-- Safe to run repeatedly (drop ... if exists / create ... if not exists).
-- ============================================================================

-- ── 0) profiles: chat needs photo_url + a `name` column for embeds ──────────
-- NOTE: columns are added and backfilled BEFORE the trigger exists, so the
-- backfill UPDATE never fires a trigger referencing a missing column.
alter table public.profiles add column if not exists photo_url text;
alter table public.profiles add column if not exists name text;

-- Backfill existing rows (idempotent)
update public.profiles set full_name = coalesce(full_name, split_part(coalesce(email,''),'@',1), 'User')
  where full_name is null;
update public.profiles set name = coalesce(full_name, 'User') where name is null;

-- `name` mirrors full_name so embedded selects `sender:sender_id(id, name,
-- photo_url)` resolve. Plain column kept in sync by trigger.
create or replace function public.sync_profile_name() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.name := coalesce(new.full_name, split_part(coalesce(new.email, ''), '@', 1), 'User');
  return new;
end $$;

drop trigger if exists trg_profiles_name on public.profiles;
create trigger trg_profiles_name
  before insert or update of full_name, email on public.profiles
  for each row execute function public.sync_profile_name();

-- ── 1) Push-token registry ───────────────────────────────────────────────────
create table if not exists public.users (
  id         uuid primary key references auth.users(id) on delete cascade,
  fcm_token  text,
  updated_at timestamptz not null default now()
);
alter table public.users enable row level security;
drop policy if exists p_users_self on public.users;
create policy p_users_self on public.users
  for all using (id = auth.uid()) with check (id = auth.uid());

-- ── 2) Exams (college-wide schedule; feeds AI context) ───────────────────────
create table if not exists public.exams (
  id           uuid primary key default gen_random_uuid(),
  name         text not null,
  exam_date    date not null,
  subject_name text,
  class_id     uuid references public.classes(id) on delete cascade,
  created_at   timestamptz not null default now()
);
create index if not exists idx_exams_date on public.exams(exam_date);
alter table public.exams enable row level security;
drop policy if exists p_exams_read on public.exams;
create policy p_exams_read on public.exams
  for select to authenticated using (true);

-- ── 3) Fees (per-student; feeds AI context + finance screens) ────────────────
create table if not exists public.fees (
  id          uuid primary key default gen_random_uuid(),
  student_id  uuid not null references public.students(id) on delete cascade,
  title       text not null default 'Fee',
  amount      numeric(10,2) not null check (amount >= 0),
  status      text not null default 'pending' check (status in ('pending','paid','overdue','waived')),
  due_date    date,
  created_at  timestamptz not null default now()
);
create index if not exists idx_fees_student on public.fees(student_id);
alter table public.fees enable row level security;
drop policy if exists p_fees_read on public.fees;
create policy p_fees_read on public.fees
  for select using (student_id = auth.uid() or public.is_admin());

-- ── 4) Exam eligibility ──────────────────────────────────────────────────────
create table if not exists public.exam_eligibility (
  id              uuid primary key default gen_random_uuid(),
  student_id      uuid not null references public.students(id) on delete cascade,
  exam_name       text not null default 'Examination',
  assessment_type text,
  semester        int,
  branch          text,
  status          text not null default 'pending' check (status in ('pending','allowed','detained')),
  published       boolean not null default false,
  created_at      timestamptz not null default now()
);
create index if not exists idx_exam_elig_student on public.exam_eligibility(student_id);
alter table public.exam_eligibility enable row level security;
drop policy if exists p_exam_elig_read on public.exam_eligibility;
create policy p_exam_elig_read on public.exam_eligibility
  for select using (student_id = auth.uid() or public.is_admin());
drop policy if exists p_exam_elig_write on public.exam_eligibility;
create policy p_exam_elig_write on public.exam_eligibility
  for all using (public.is_teacher() or public.is_admin())
  with check (public.is_teacher() or public.is_admin());

-- ── 5) Assessment reports ────────────────────────────────────────────────────
create table if not exists public.assessment_reports (
  id         uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  exam_name  text not null default 'Examination',
  notes      text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index if not exists idx_assess_rep_student on public.assessment_reports(student_id);
alter table public.assessment_reports enable row level security;
drop policy if exists p_assess_rep_read on public.assessment_reports;
create policy p_assess_rep_read on public.assessment_reports
  for select using (student_id = auth.uid() or public.is_admin());
drop policy if exists p_assess_rep_write on public.assessment_reports;
create policy p_assess_rep_write on public.assessment_reports
  for all using (public.is_teacher() or public.is_admin())
  with check (public.is_teacher() or public.is_admin());

-- ── 6) Activity log (admin) ──────────────────────────────────────────────────
create table if not exists public.activity_logs (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  user_name  text,
  user_role  text,
  action     text not null,
  module     text not null default 'general',
  record_id  text,
  created_at timestamptz not null default now()
);
create index if not exists idx_activity_created on public.activity_logs(created_at desc);
alter table public.activity_logs enable row level security;
drop policy if exists p_activity_read on public.activity_logs;
create policy p_activity_read on public.activity_logs
  for select using (
    user_id = auth.uid()
    or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin'))
  );
drop policy if exists p_activity_insert on public.activity_logs;
create policy p_activity_insert on public.activity_logs
  for insert with check (user_id = auth.uid());

-- ── 7) Chat ──────────────────────────────────────────────────────────────────
-- Tables are ALL created first, then policies (policies reference chat_channel_members,
-- so it must exist before any chat policy is created).
create table if not exists public.chat_channels (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  description text not null default '',
  type        text not null default 'general'
              check (type in ('general','class','project','interest','subject','section','dm')),  -- matches the UI's channel-type chips
  created_by  uuid references public.profiles(id) on delete set null,
  created_at  timestamptz not null default now()
);

create table if not exists public.chat_channel_members (
  channel_id   uuid not null references public.chat_channels(id) on delete cascade,
  student_id   uuid not null references public.profiles(id)  on delete cascade,
  joined_at    timestamptz not null default now(),
  last_read_at timestamptz,
  primary key (channel_id, student_id)
);

create table if not exists public.chat_messages (
  id         uuid primary key default gen_random_uuid(),
  channel_id uuid not null references public.chat_channels(id) on delete cascade,
  sender_id  uuid not null references public.profiles(id)   on delete cascade,
  content    text not null check (length(content) between 1 and 4000),
  created_at timestamptz not null default now(),
  edited_at  timestamptz,
  deleted_at timestamptz
);
create index if not exists idx_chat_msg_channel on public.chat_messages(channel_id, created_at desc);

alter table public.chat_channels        enable row level security;
alter table public.chat_channel_members enable row level security;
alter table public.chat_messages        enable row level security;

drop policy if exists p_chat_chan_read on public.chat_channels;
create policy p_chat_chan_read on public.chat_channels
  for select using (
    exists (select 1 from public.chat_channel_members m
            where m.channel_id = id and m.student_id = auth.uid())
  );
drop policy if exists p_chat_chan_insert on public.chat_channels;
create policy p_chat_chan_insert on public.chat_channels
  for insert with check (auth.uid() is not null);

drop policy if exists p_chat_mem_read on public.chat_channel_members;
create policy p_chat_mem_read on public.chat_channel_members
  for select using (
    student_id = auth.uid()
    or exists (select 1 from public.chat_channel_members m2
               where m2.channel_id = channel_id and m2.student_id = auth.uid())
  );
drop policy if exists p_chat_mem_insert on public.chat_channel_members;
create policy p_chat_mem_insert on public.chat_channel_members
  for insert with check (auth.uid() is not null);

drop policy if exists p_chat_msg_read on public.chat_messages;
create policy p_chat_msg_read on public.chat_messages
  for select using (
    exists (select 1 from public.chat_channel_members m
            where m.channel_id = channel_id and m.student_id = auth.uid())
  );
drop policy if exists p_chat_msg_insert on public.chat_messages;
create policy p_chat_msg_insert on public.chat_messages
  for insert with check (
    sender_id = auth.uid()
    and exists (select 1 from public.chat_channel_members m
                where m.channel_id = channel_id and m.student_id = auth.uid())
  );

-- RPC used by ChatService.markAsRead
create or replace function public.mark_channel_read(p_channel_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public as $$
begin
  if p_user_id is distinct from auth.uid() then
    raise exception 'forbidden';
  end if;
  update public.chat_channel_members
     set last_read_at = now()
   where channel_id = p_channel_id and student_id = p_user_id;
end $$;

grant execute on function public.mark_channel_read(uuid, uuid) to authenticated;

-- ── 7b) Tighten submissions-bucket read access ──────────────────────────────
-- The clean-reset read policy exposed 'submissions' to every authenticated
-- user. Students must not read each other's submission files: split the
-- policy so submissions are readable only by the file's owner or staff.
drop policy if exists "auth read attachments" on storage.objects;
create policy "auth read attachments" on storage.objects
  for select to authenticated using (bucket_id in ('attachments','notes-files'));
drop policy if exists "auth read submissions" on storage.objects;
create policy "auth read submissions" on storage.objects
  for select to authenticated using (
    bucket_id = 'submissions'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.is_teacher()
      or public.is_admin()
    )
  );

-- ── 8) Grants (idempotent; ensures PostgREST exposes every table) ────────────
grant usage on schema public to anon, authenticated;
do $$
declare t text;
begin
  for t in select unnest(array[
    'users','exams','fees','exam_eligibility','assessment_reports','activity_logs',
    'chat_channels','chat_channel_members','chat_messages'
  ]) loop
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- Realtime for chat (guarded add — publication may already include it)
do $$
begin
  alter publication supabase_realtime add table public.chat_messages;
exception when duplicate_object then null;
end $$;
