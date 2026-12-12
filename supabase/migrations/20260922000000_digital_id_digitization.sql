-- ============================================================================
-- College Sewa — DIGITAL ID (SIMPLE, STUDENT-CONTROLLED)
-- Run in Supabase SQL Editor. Idempotent. Supersedes the earlier
-- verification-based draft (never applied; cleanup section below removes any
-- of its artifacts if they were).
--
--   Students photograph their REAL physical college ID (front + back) and
--   save it as their Digital ID — available IMMEDIATELY. No teacher
--   verification, no approval queue, no status fields.
--
--   Images live in the PRIVATE 'digital-ids' storage bucket, scoped
--   digital-ids/{student_uid}/{requestId}_front|back.jpg. Students can only
--   ever touch their own row and their own storage folder (RLS).
-- ============================================================================

-- ── 0) Legacy cleanup (in case an older draft was ever applied) ────────────
drop function if exists public.review_digital_id(uuid, text, text);
drop function if exists public.can_verify_digital_ids();
alter table public.profiles drop column if exists can_verify_digital_ids;

-- ── 1) Table — one Digital ID per student; replace = UPDATE of the same row ─
create table if not exists public.digital_id_requests (
  id                  uuid primary key default gen_random_uuid(),
  student_id          uuid not null references public.profiles(id) on delete cascade,
  front_storage_path  text not null,
  back_storage_path   text not null,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

-- One row per student (upsert target for create + replace).
create unique index if not exists uq_digital_id_student
  on public.digital_id_requests(student_id);

-- Simplify legacy drafts that carried verification columns.
alter table public.digital_id_requests drop column if exists status;
alter table public.digital_id_requests drop column if exists submission_count;
alter table public.digital_id_requests drop column if exists rejection_reason;
alter table public.digital_id_requests drop column if exists verified_at;
alter table public.digital_id_requests drop column if exists verified_by;

-- ── 2) RLS — strictly own-row access; RLS stays ENABLED ─────────────────────
alter table public.digital_id_requests enable row level security;

drop policy if exists "digital id student read" on public.digital_id_requests;
create policy "digital id student read" on public.digital_id_requests
  for select to authenticated
  using (student_id = auth.uid());

drop policy if exists "digital id student insert" on public.digital_id_requests;
create policy "digital id student insert" on public.digital_id_requests
  for insert to authenticated
  with check (student_id = auth.uid());

drop policy if exists "digital id student update" on public.digital_id_requests;
create policy "digital id student update" on public.digital_id_requests
  for update to authenticated
  using (student_id = auth.uid())
  with check (student_id = auth.uid());

drop policy if exists "digital id student delete" on public.digital_id_requests;
create policy "digital id student delete" on public.digital_id_requests
  for delete to authenticated
  using (student_id = auth.uid());

-- ── 3) Storage: PRIVATE 'digital-ids' bucket, own-folder-only policies ──────
-- Path scheme: digital-ids/{student_uid}/{requestId}_front.jpg / _back.jpg
insert into storage.buckets (id, name, public)
values ('digital-ids', 'digital-ids', false)
on conflict (id) do nothing;

drop policy if exists "digital-ids read" on storage.objects;
create policy "digital-ids read" on storage.objects
  for select to authenticated
  using (bucket_id = 'digital-ids'
         and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "digital-ids upload" on storage.objects;
create policy "digital-ids upload" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'digital-ids'
         and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "digital-ids update" on storage.objects;
create policy "digital-ids update" on storage.objects
  for update to authenticated
  using (bucket_id = 'digital-ids'
         and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "digital-ids delete" on storage.objects;
create policy "digital-ids delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'digital-ids'
         and (storage.foldername(name))[1] = auth.uid()::text);

-- ── Done. Students manage their own Digital ID; nothing to grant. ──────────
-- ============================================================================
