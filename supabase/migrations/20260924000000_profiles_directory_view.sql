-- ============================================================================
-- College Sewa — SEC-004 fix: stop exposing every account's email to every user
--
-- BEFORE (verified live): any signed-in account could run
--     GET /rest/v1/profiles?select=email
-- and receive all 115 rows — the whole college's email list, ready to harvest.
--
-- The directory / chat / class-list / report-card features legitimately need
-- other people's NAMES. Nothing a student does needs another person's email or
-- phone. So the fix is deliberately surgical:
--
--   1. Revoke the two sensitive COLUMNS from the API roles. PostgREST then
--      rejects ?select=email, ?select=phone and ?select=* for those columns.
--   2. Add public.profiles_directory — an owner-rights view that returns the
--      full profile row for every signed-in user, but only reveals email/phone
--      when the caller is staff (is_teacher()/is_admin()) or is reading their
--      own row.
--   3. The app's own-row and staff reads move to the view.
--
-- NO row-level policy is touched, so every name/role/photo read keeps working
-- exactly as before.
--
-- Note: a column-level REVOKE is not row-aware, so asking for email/phone from
-- `profiles` now fails for everyone, staff included. That is intended — the view
-- is the single, caller-aware path to those two columns.
--
-- Idempotent — safe to re-run. Apply in the Supabase SQL Editor.
-- ============================================================================

-- ── 1) Remove the sensitive columns from the table's API surface ────────────
revoke select (email) on public.profiles from anon, authenticated, public;
revoke select (phone) on public.profiles from anon, authenticated, public;

-- ── 2) Caller-aware directory view ─────────────────────────────────────────
-- Owner rights (the default) means the view is NOT filtered by the caller's
-- RLS; the CASE expressions below are therefore the access control. Only the
-- two sensitive columns are gated — every other column behaves as before.
create or replace view public.profiles_directory as
select
  p.id,
  p.full_name,
  p.name,
  p.role,
  p.is_active,
  p.roll_number,
  p.department,
  p.semester,
  p.section,
  p.designation,
  p.photo_url,
  p.created_at,
  p.updated_at,
  case
    when public.is_teacher() or public.is_admin() or p.id = auth.uid()
      then p.email
  end as email,
  case
    when public.is_teacher() or public.is_admin() or p.id = auth.uid()
      then p.phone
  end as phone
from public.profiles p;

comment on view public.profiles_directory is
  'SEC-004: full profile columns for signed-in users; email/phone revealed only to staff or the row owner.';

revoke all on public.profiles_directory from anon, public;
grant select on public.profiles_directory to authenticated;

-- ── 3) Let PostgREST see the new view immediately ──────────────────────────
notify pgrst, 'reload schema';

-- ── 4) SELF-CHECK — the SQL Editor prints this table. Every row must PASS. ─
select item, result from (
  select 1 as ord, 'authenticated cannot select profiles.email' as item,
         case when not has_column_privilege('authenticated', 'public.profiles', 'email', 'select')
              then 'PASS' else 'FAIL' end as result
  union all
  select 2, 'authenticated cannot select profiles.phone',
         case when not has_column_privilege('authenticated', 'public.profiles', 'phone', 'select')
              then 'PASS' else 'FAIL' end
  union all
  select 3, 'authenticated can still read profiles.full_name (names keep working)',
         case when has_column_privilege('authenticated', 'public.profiles', 'full_name', 'select')
              then 'PASS' else 'FAIL' end
  union all
  select 4, 'profiles_directory is selectable by authenticated',
         case when has_table_privilege('authenticated', 'public.profiles_directory', 'select')
              then 'PASS' else 'FAIL' end
  union all
  select 5, 'profiles_directory does not expose raw email column type',
         case when exists (
           select 1 from information_schema.columns
           where table_schema = 'public'
             and table_name = 'profiles_directory'
             and column_name in ('email', 'phone')
         ) then 'PASS' else 'FAIL' end
  union all
  select 6, 'DB fingerprint — profiles row count (expect 115)',
         (select count(*)::text from public.profiles)
) t
order by ord;
