-- ============================================================================
-- College Sewa — OFFICIAL UPDATES (AKTU / COLLEGE CIRCULARS)
--   Teacher Announcements becomes the publishing center:
--     Announcement | AKTU Update | College Circular
--   `college_updates` is THE single source of truth the student
--   AKTU & College Updates screen already renders.
-- Idempotent. Run in Supabase SQL Editor (or via RUN_ALL_PENDING.sql).
-- ============================================================================

-- ── Permission: who may publish official AKTU/College updates ──────────────
-- Grant with:  update public.profiles set can_manage_official_updates = true where id = '<uuid>';
alter table public.profiles
  add column if not exists can_manage_official_updates boolean not null default false;

create or replace function public.can_manage_official_updates()
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin()
      or coalesce((select p.can_manage_official_updates
                   from public.profiles p
                   where p.id = auth.uid()), false);
$$;

-- ── Evolve college_updates (draft/publish lifecycle + direct-upload PDF) ───
alter table public.college_updates
  add column if not exists summary text,
  add column if not exists priority text not null default 'normal',
  add column if not exists status text not null default 'published',
  add column if not exists storage_path text,
  add column if not exists attachment_type text,
  add column if not exists external_url text,
  add column if not exists reference_number text,
  add column if not exists semesters text,
  add column if not exists created_by uuid references public.profiles(id) on delete set null,
  add column if not exists updated_at timestamptz not null default now();

-- Legacy rows keep their public visibility; new lifecycle values only.
update public.college_updates set status = 'published' where status is null;
update public.college_updates set priority = 'normal' where priority is null;

create index if not exists idx_cu_status on public.college_updates(status);
create index if not exists idx_cu_source on public.college_updates(source);

-- ── RLS: students/normal teachers see PUBLISHED only; managers see all ─────
alter table public.college_updates enable row level security;

drop policy if exists p_updates_read on public.college_updates;
create policy p_updates_read on public.college_updates
  for select to authenticated
  using (
    status = 'published'
    or public.can_manage_official_updates()
  );

drop policy if exists p_updates_admin on public.college_updates;
drop policy if exists p_updates_insert on public.college_updates;
create policy p_updates_insert on public.college_updates
  for insert to authenticated
  with check (public.can_manage_official_updates());

drop policy if exists p_updates_update on public.college_updates;
create policy p_updates_update on public.college_updates
  for update to authenticated
  using (public.can_manage_official_updates())
  with check (public.can_manage_official_updates());

drop policy if exists p_updates_delete on public.college_updates;
create policy p_updates_delete on public.college_updates
  for delete to authenticated
  using (public.can_manage_official_updates());

-- ── Storage: circulars bucket (already exists). Teachers with the
--    permission upload/replace; authenticated users read. ──────────────────
drop policy if exists "circulars read" on storage.objects;
create policy "circulars read" on storage.objects
  for select to authenticated
  using (bucket_id = 'circulars');

drop policy if exists "circulars upload" on storage.objects;
create policy "circulars upload" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'circulars' and public.can_manage_official_updates());

drop policy if exists "circulars update" on storage.objects;
create policy "circulars update" on storage.objects
  for update to authenticated
  using (bucket_id = 'circulars' and public.can_manage_official_updates());

drop policy if exists "circulars delete" on storage.objects;
create policy "circulars delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'circulars' and public.can_manage_official_updates());
