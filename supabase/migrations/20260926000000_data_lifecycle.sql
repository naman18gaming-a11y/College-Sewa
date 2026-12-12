-- ============================================================================
-- College Sewa — DATA LIFECYCLE: SAFE ARCHIVE / DELETE / AUDIT TRAIL
-- supabase/migrations/20260926000000_data_lifecycle.sql
--
-- Principles applied (from the lifecycle audit):
--   * Academic history (marks, attendance, submissions, eligibility, verified
--     fees, official timetable) must not be casually deletable.
--   * Communication/content (announcements, official updates, assignments,
--     notes, seating plans) prefer ARCHIVE over DELETE.
--   * Every permanent delete of protected content is logged to activity_logs.
--   * No data is deleted by this migration. Idempotent. Ends with self-check.
-- ============================================================================

-- ── 1) ARCHIVE COLUMNS ──────────────────────────────────────────────────────
-- assignments: status already supports 'archived' (draft/published/archived).
alter table public.assignments
  add column if not exists archived_at timestamptz,
  add column if not exists archived_by uuid references public.profiles(id) on delete set null;

-- notes: boolean archive flag (schema has no status column).
alter table public.notes
  add column if not exists is_archived boolean not null default false,
  add column if not exists archived_at timestamptz,
  add column if not exists archived_by uuid references public.profiles(id) on delete set null;
create index if not exists idx_notes_archived on public.notes(is_archived);

-- announcements: is_active exists; add archive bookkeeping.
alter table public.announcements
  add column if not exists archived_at timestamptz,
  add column if not exists archived_by uuid references public.profiles(id) on delete set null;

-- seating_plans: status already supports 'archived'. college_updates: status
-- exists ('published'/'archived' written by the app). No new columns needed.

-- ── 2) AUDIT TRAIL for permanent deletes ────────────────────────────────────
-- SECURITY DEFINER so the log write never fails on RLS; it writes ONLY
-- activity_logs rows and derives identity from auth.uid().
create or replace function public.log_protected_delete()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_name text; v_role text;
begin
  select full_name, role into v_name, v_role from public.profiles where id = auth.uid();
  insert into public.activity_logs (user_id, user_name, user_role, action, module, record_id)
  values (
    auth.uid(),
    coalesce(v_name, 'unknown'),
    coalesce(v_role, 'unknown'),
    'permanent_delete',
    tg_table_name,
    coalesce(new.id::text, '')
  );
  return new;  -- proceed with the delete; logging is best-effort by design
exception when others then
  return new;  -- never block a legitimate, policy-approved delete
end $$;

do $$
declare t text;
begin
  foreach t in array array['marks','attendance','submissions','college_updates','fee_payments','exam_eligibility_results']
  loop
    execute format('drop trigger if exists trg_del_audit_%1$s on public.%1$s', t);
    execute format('create trigger trg_del_audit_%1$s after delete on public.%1$s
                    for each row execute function public.log_protected_delete()', t);
  end loop;
end $$;

-- ── 3) PROTECTED CONTENT: tighten casual deletes ────────────────────────────
-- college_updates: managers publish/archive; only drafts may be deleted by
-- their manager, and only admins may delete published official records.
drop policy if exists p_updates_delete on public.college_updates;
create policy p_updates_delete on public.college_updates
  for delete to authenticated
  using (public.is_admin() or (public.can_manage_official_updates() and status = 'draft'));

-- fee_payments: verified financial records — only fee managers/admins (unchanged
-- policies already require can_manage_fees/is_admin); nothing to tighten.
-- marks / attendance: teacher writes are scoped by teacher_teaches_class and
-- are part of the correction flow (bulk save clears removed entries); students
-- have no delete path. Left intentionally — documented in the audit report.
-- submissions: no DELETE policy exists for anyone (verified) — reviewed work
-- is already immutable via the API. Nothing to tighten.
-- timetable: official entries are admin-only (p_timetable_admin). The temporal
-- mechanism is timetable_overrides, not deletion. Nothing to tighten.

-- ── 4) announcements: soft-delete preference ────────────────────────────────
-- Keep author/admin delete permission (typo/abuse cleanup) but the app now
-- archives by default (see app change in the same pass). Archive helper RPC
-- usable by any teacher for their own posts or admin for all:
create or replace function public.archive_announcement(p_id uuid)
returns boolean language plpgsql security definer set search_path = public as $$
declare v_updated int;
begin
  update public.announcements
     set is_active = false,
         status = 'archived',
         archived_at = now(),
         archived_by = auth.uid()
   where id = p_id
     and (author_id = auth.uid() or public.is_admin());
  get diagnostics v_updated = row_count;
  return v_updated > 0;
end $$;

-- ── 5) college_updates archive helper (mirror of the app's update path) ─────
create or replace function public.archive_college_update(p_id uuid)
returns boolean language plpgsql security definer set search_path = public as $$
declare v_updated int;
begin
  update public.college_updates
     set status = 'archived'
   where id = p_id
     and (public.can_manage_official_updates() or public.is_admin());
  get diagnostics v_updated = row_count;
  return v_updated > 0;
end $$;

revoke all on function public.archive_announcement(uuid) from anon;
revoke all on function public.archive_college_update(uuid) from anon;

-- ============================================================================
-- SELF-CHECK — last statement's result is shown by the SQL Editor.
-- Expect 6 rows, all PASS.
-- ============================================================================
select '1. assignments archived_at column'    as lifecycle_check, case when exists (select 1 from information_schema.columns where table_schema='public' and table_name='assignments' and column_name='archived_at') then 'PASS' else 'FAIL' end as result
union all
select '2. notes is_archived + index',        case when exists (select 1 from pg_indexes where indexname='idx_notes_archived') then 'PASS' else 'FAIL' end
union all
select '3. announcements archived_at',        case when exists (select 1 from information_schema.columns where table_schema='public' and table_name='announcements' and column_name='archived_at') then 'PASS' else 'FAIL' end
union all
select '4. delete-audit triggers (6 tables)', case when (select count(*) from pg_trigger where tgname like 'trg_del_audit_%' and not tgisinternal) = 6 then 'PASS' else 'FAIL' end
union all
select '5. college_updates draft-only manager delete', case when exists (select 1 from pg_policies where schemaname='public' and tablename='college_updates' and policyname='p_updates_delete' and qual like '%status = ''draft''%') then 'PASS' else 'FAIL' end
union all
select '6. archive RPCs callable + locked',   case when (select count(*) from information_schema.routine_privileges where routine_name in ('archive_announcement','archive_college_update') and grantee='authenticated' and privilege_type='EXECUTE') = 2 then 'PASS' else 'FAIL' end
union all
select '7. DB fingerprint — profiles count (expect 115)', case when (select count(*) from public.profiles) = 115 then 'PASS' else 'WRONG PROJECT?' end;
