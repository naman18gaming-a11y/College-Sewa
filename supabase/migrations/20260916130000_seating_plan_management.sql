-- ============================================================================
-- College Sewa — TEACHER-MANAGED SEATING PLAN
--   Authorized teacher (can_manage_seating_plan) uploads official PDF →
--   preview → publish → students see the latest published version.
-- Idempotent. Run in Supabase SQL Editor (or via RUN_ALL_PENDING.sql).
-- ============================================================================

-- ── Permission flag + function (mirrors can_manage_official_timetable) ─────
-- Grant with:  update public.profiles set can_manage_seating_plan = true where id = '<uuid>';
alter table public.profiles
  add column if not exists can_manage_seating_plan boolean not null default false;

create or replace function public.can_manage_seating_plan()
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin()
      or coalesce((select p.can_manage_seating_plan
                   from public.profiles p
                   where p.id = auth.uid()), false);
$$;

-- ── Evolve seating_plans (old admin-portal shape → teacher management) ─────
alter table public.seating_plans
  add column if not exists title text,
  add column if not exists exam_type text,
  add column if not exists class_id uuid references public.classes(id) on delete cascade,
  add column if not exists storage_path text,
  add column if not exists original_file_name text,
  add column if not exists file_size_bytes bigint,
  add column if not exists file_type text,
  add column if not exists version_number integer not null default 1,
  add column if not exists uploaded_by uuid references public.profiles(id) on delete set null,
  add column if not exists published_at timestamptz,
  add column if not exists updated_at timestamptz not null default now();

-- Backfill title for legacy rows (exam_name was the old title column).
update public.seating_plans set title = exam_name where title is null;

create index if not exists idx_seating_plans_status on public.seating_plans(status);
create index if not exists idx_seating_plans_class on public.seating_plans(class_id);

-- ── RLS ─────────────────────────────────────────────────────────────────────
alter table public.seating_plans enable row level security;

-- Read: authorized teachers see everything (incl. drafts);
-- everyone else (normal teachers + students) sees published only.
drop policy if exists p_seating_read on public.seating_plans;
create policy p_seating_read on public.seating_plans
  for select to authenticated
  using (
    public.can_manage_seating_plan()
    or status = 'published'
  );

-- Write: authorized teachers only.
drop policy if exists p_seating_insert on public.seating_plans;
create policy p_seating_insert on public.seating_plans
  for insert to authenticated
  with check (public.can_manage_seating_plan());

drop policy if exists p_seating_update on public.seating_plans;
create policy p_seating_update on public.seating_plans
  for update to authenticated
  using (public.can_manage_seating_plan())
  with check (public.can_manage_seating_plan());

drop policy if exists p_seating_delete on public.seating_plans;
create policy p_seating_delete on public.seating_plans
  for delete to authenticated
  using (public.can_manage_seating_plan());

-- seating_assignments (optional structured "MY SEAT" layer): read published-
-- plan seats by any authenticated user; write by authorized teachers.
drop policy if exists p_seating_assign_read on public.seating_assignments;
create policy p_seating_assign_read on public.seating_assignments
  for select to authenticated
  using (
    exists (
      select 1 from public.seating_plans sp
      where sp.id = seating_assignments.plan_id
        and (sp.status = 'published' or public.can_manage_seating_plan())
    )
  );

drop policy if exists p_seating_assign_write on public.seating_assignments;
create policy p_seating_assign_write on public.seating_assignments
  for insert to authenticated
  with check (public.can_manage_seating_plan());

drop policy if exists p_seating_assign_update on public.seating_assignments;
create policy p_seating_assign_update on public.seating_assignments
  for update to authenticated
  using (public.can_manage_seating_plan())
  with check (public.can_manage_seating_plan());

drop policy if exists p_seating_assign_delete on public.seating_assignments;
create policy p_seating_assign_delete on public.seating_assignments
  for delete to authenticated
  using (public.can_manage_seating_plan());

-- ── Storage: 'seating-plans' private bucket ────────────────────────────────
-- (Bucket is created via the Storage API. Policies here gate access.)
drop policy if exists "seating-plans read" on storage.objects;
create policy "seating-plans read" on storage.objects
  for select to authenticated
  using (bucket_id = 'seating-plans');

drop policy if exists "seating-plans upload" on storage.objects;
create policy "seating-plans upload" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'seating-plans' and public.can_manage_seating_plan());

drop policy if exists "seating-plans update" on storage.objects;
create policy "seating-plans update" on storage.objects
  for update to authenticated
  using (bucket_id = 'seating-plans' and public.can_manage_seating_plan());

drop policy if exists "seating-plans delete" on storage.objects;
create policy "seating-plans delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'seating-plans' and public.can_manage_seating_plan());
