-- ============================================================================
-- College Sewa — THREE-LAYER TIMETABLE
--   1. public.timetable                 (official — already exists)
--   2. personal views                   (derived in-app, no tables)
--   3. public.timetable_overrides       (temporary / daily changes — THIS FILE)
-- Run in Supabase SQL Editor. Idempotent.
-- ============================================================================

-- ── Permission: who may manage the OFFICIAL timetable ──────────────────────
-- Default: super_admin + admin. A coordinator teacher can be granted with:
--   update public.profiles set can_manage_official_timetable = true where id = '<uuid>';
create or replace function public.can_manage_official_timetable()
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin()
      or coalesce((select p.can_manage_official_timetable
                   from public.profiles p
                   where p.id = auth.uid()), false);
$$;

-- Add the flag column if the live profiles table lacks it (pre-migration safe).
alter table public.profiles
  add column if not exists can_manage_official_timetable boolean not null default false;

-- ============================================================================
-- 1) timetable_overrides — temporary daily changes on top of the official grid
-- ============================================================================
create table if not exists public.timetable_overrides (
  id                    uuid primary key default gen_random_uuid(),
  timetable_entry_id    uuid references public.timetable(id) on delete cascade,
  class_id              uuid not null references public.classes(id) on delete cascade,
  subject_id            uuid references public.subjects(id) on delete set null,
  original_teacher_id   uuid references public.profiles(id) on delete set null,
  substitute_teacher_id uuid references public.profiles(id) on delete set null,
  override_date         date not null,
  end_date              date,                          -- inclusive; null = single day
  new_start_time        time,
  new_end_time          time,
  new_room              text,
  change_type           text not null check (change_type in
                          ('room_change','time_change','cancelled','extra_class','substitution','note')),
  note                  text,
  reason                text,
  created_by            uuid references public.profiles(id) on delete set null,
  created_at            timestamptz not null default now()
);

create index if not exists idx_tto_date      on public.timetable_overrides(override_date, end_date);
create index if not exists idx_tto_class     on public.timetable_overrides(class_id, override_date);
create index if not exists idx_tto_teacher   on public.timetable_overrides(original_teacher_id, override_date);
create index if not exists idx_tto_sub       on public.timetable_overrides(substitute_teacher_id, override_date);

alter table public.timetable_overrides enable row level security;

-- Students: read overrides for THEIR class only
drop policy if exists p_tto_read_student on public.timetable_overrides;
create policy p_tto_read_student on public.timetable_overrides
  for select to authenticated using (
    exists (
      select 1 from public.students s
      where s.id = auth.uid() and s.class_id = class_id
    )
    or exists (
      select 1
      from public.student_section_memberships m
      where m.student_id = auth.uid() and m.class_id = class_id and m.is_current
    )
  );

-- Teachers: read overrides touching them (own classes or substituting)
drop policy if exists p_tto_read_teacher on public.timetable_overrides;
create policy p_tto_read_teacher on public.timetable_overrides
  for select to authenticated using (
    public.is_teacher()
    and (
      original_teacher_id = auth.uid()
      or substitute_teacher_id = auth.uid()
      or created_by = auth.uid()
      or exists (
        select 1 from public.teacher_class_assignments tca
        where tca.teacher_id = auth.uid() and tca.class_id = class_id
      )
      or public.is_admin()
    )
  );

-- Teachers may create overrides only for classes they are authorized to
-- manage (assigned via teacher_class_assignments, timetable slot, or admin).
drop policy if exists p_tto_insert_teacher on public.timetable_overrides;
create policy p_tto_insert_teacher on public.timetable_overrides
  for insert to authenticated with check (
    (public.is_teacher() and public.teacher_teaches_class(class_id))
    or public.is_admin()
  );

-- Overrides stay editable only by their creator (or admin) — students can
-- never modify them.
drop policy if exists p_tto_update_creator on public.timetable_overrides;
create policy p_tto_update_creator on public.timetable_overrides
  for update to authenticated using (
    created_by = auth.uid() or public.is_admin()
  )
  with check (created_by = auth.uid() or public.is_admin());

drop policy if exists p_tto_delete_creator on public.timetable_overrides;
create policy p_tto_delete_creator on public.timetable_overrides
  for delete to authenticated using (
    created_by = auth.uid() or public.is_admin()
  );

-- Realtime for instant updates
alter table public.timetable_overrides replica identity full;
do $$
declare t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    for t in
      select table_name from information_schema.tables
      where table_schema='public' and table_name='timetable_overrides'
    loop
      execute format('alter publication supabase_realtime add table public.%I', t);
    end loop;
  end if;
exception when duplicate_object then null;
end $$;
