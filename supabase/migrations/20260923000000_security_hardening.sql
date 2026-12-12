-- ============================================================================
-- College Sewa — SECURITY HARDENING (post-audit fixes)
-- Apply in the Supabase SQL Editor. Idempotent — safe to re-run.
--
-- Confirmed live vulnerabilities fixed here:
--   SEC-001 (CRITICAL) a signed-in student could set their OWN profiles.role
--                      = 'teacher' (via PATCH and via upsert), which unlocked
--                      all 74 student records in public.students.
--   SEC-002 (HIGH)     the same write path allowed flipping their own
--                      is_active flag (a suspended account could re-enable
--                      itself).
--   SEC-003 (HIGH)     the same path would also allow self-granting the
--                      optional can_manage_* staff permissions once those
--                      columns exist.
--   SEC-004 (MEDIUM)   public functions had a mutable search_path and several
--                      internal SECURITY DEFINER helpers were callable by anon.
--
-- Why the old policy was not enough:
--   A row-level WITH CHECK cannot compare the OLD row to the NEW one, so a
--   policy of the form `id = auth.uid()` still permits changing role and
--   is_active on your own row. Column-level protection therefore lives in a
--   BEFORE UPDATE trigger (section 1), with the RLS policy (section 2) as the
--   row-level boundary and column guards as a third layer (section 3).
-- ============================================================================

-- ── 1) Privileged-column guard ──────────────────────────────────────────────
-- Compares OLD vs NEW as jsonb, so it protects role + is_active today and
-- automatically protects the optional can_manage_* columns if/when those
-- migrations are applied. Only admins (and server/service_role contexts,
-- where auth.uid() is null) may change them.
create or replace function public.guard_profile_privileged_columns()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  old_j jsonb := to_jsonb(old);
  new_j jsonb := to_jsonb(new);
  protected text[] := array[
    'role',
    'is_active',
    'can_manage_fees',
    'can_manage_seating_plan',
    'can_manage_official_timetable',
    'can_manage_official_updates'
  ];
  k text;
begin
  -- SQL editor / migrations / auth trigger / service_role: no end-user identity
  if auth.uid() is null then
    return new;
  end if;

  -- admins keep full control (granted via BOOTSTRAP_ADMIN.sql in the SQL editor)
  if public.is_admin() then
    return new;
  end if;

  foreach k in array protected loop
    if new_j ? k and old_j ? k and (new_j ->> k) is distinct from (old_j ->> k) then
      raise exception 'profiles.% cannot be changed from the client', k
        using errcode = '42501';
    end if;
  end loop;

  return new;
end $$;

drop trigger if exists trg_guard_profile_privileged on public.profiles;
create trigger trg_guard_profile_privileged
  before update on public.profiles
  for each row execute function public.guard_profile_privileged_columns();

-- ── 2) Strict own-row UPDATE policy on profiles ────────────────────────────
-- Every existing UPDATE/ALL policy is dropped first: permissive policies are
-- OR-ed together, so leaving a loose one in place would keep the hole open.
do $$
declare r record;
begin
  for r in
    select policyname from pg_policies
    where schemaname = 'public' and tablename = 'profiles' and cmd in ('UPDATE', 'ALL')
  loop
    execute format('drop policy if exists %I on public.profiles', r.policyname);
  end loop;
end $$;

-- Students/teachers may edit their own row but never change their own role.
create policy p_profiles_update_self on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid() and role = public.my_role());

-- Admins keep full management.
create policy p_profiles_admin_all on public.profiles
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ── 3) Pin the self-INSERT path (signup) to the student role ───────────────
do $$
declare r record;
begin
  for r in
    select policyname from pg_policies
    where schemaname = 'public' and tablename = 'profiles' and cmd = 'INSERT'
  loop
    execute format('drop policy if exists %I on public.profiles', r.policyname);
  end loop;
end $$;

-- The app's signup inserts exactly this row (see AuthServiceSupabase.signUp).
create policy p_profiles_insert_self on public.profiles
  for insert to authenticated
  with check (id = auth.uid() and role = 'student' and is_active = true);

create policy p_profiles_insert_admin on public.profiles
  for insert to authenticated
  with check (public.is_admin());

-- ── 4) Role helpers: explicit, immutable search_path ───────────────────────
create or replace function public.my_role()
  returns text language sql stable security definer
  set search_path = public, pg_temp as $$
    select role from public.profiles where id = auth.uid();
  $$;

create or replace function public.is_teacher(uid uuid default auth.uid())
  returns boolean language sql stable security definer
  set search_path = public, pg_temp as $$
    select exists (select 1 from public.profiles where id = uid and role = 'teacher');
  $$;

create or replace function public.is_student(uid uuid default auth.uid())
  returns boolean language sql stable security definer
  set search_path = public, pg_temp as $$
    select exists (select 1 from public.profiles where id = uid and role = 'student');
  $$;

create or replace function public.is_admin(uid uuid default auth.uid())
  returns boolean language sql stable security definer
  set search_path = public, pg_temp as $$
    select exists (
      select 1 from public.profiles
      where id = uid and role in ('admin', 'super_admin')
    );
  $$;

-- ── 5) Harden search_path on every remaining public function ───────────────
do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and not exists (
        select 1
        from unnest(coalesce(p.proconfig, '{}'::text[])) c
        where c like 'search_path=%'
      )
  loop
    execute format('alter function %s set search_path = public, pg_temp', r.sig);
  end loop;
end $$;

-- ── 6) Internal SECURITY DEFINER helpers are not for anonymous callers ─────
-- (`authenticated` keeps EXECUTE where RLS policies or the app need it.)
revoke execute on function public.handle_new_user() from anon, authenticated;
revoke execute on function public.sync_profile_name() from anon, authenticated;
revoke execute on function public.is_teacher(uuid) from anon;
revoke execute on function public.is_student(uuid) from anon;
revoke execute on function public.is_admin(uuid) from anon;
revoke execute on function public.my_role() from anon;
revoke execute on function public.teacher_teaches_class(uuid) from anon;
revoke execute on function public.mark_channel_read(uuid, uuid) from anon;
revoke execute on function public.increment_book_copies(uuid) from anon;
revoke execute on function public.decrement_book_copies(uuid) from anon;

-- ── 7) Safety net: RLS enabled on every public table ───────────────────────
do $$
declare r record;
begin
  for r in
    select tablename from pg_tables
    where schemaname = 'public' and not rowsecurity
  loop
    execute format('alter table public.%I enable row level security', r.tablename);
  end loop;
end $$;

-- ============================================================================
-- 8) SELF-CHECK — read this before trusting the run.
--
-- The Supabase SQL Editor prints the result of the LAST statement. This block
-- therefore prints a PASS/FAIL table. If you do NOT see a table with every row
-- reading PASS, then this file did not actually execute (wrong project tab,
-- nothing selected, or an error banner above) — re-paste and run it again.
--
-- The last row is a fingerprint of THIS database. On the College Sewa project
-- it must read 115; a different number means you are in the wrong project.
-- ============================================================================
select item, result from (
  select 1 as ord, 'trigger trg_guard_profile_privileged' as item,
         case when exists (
           select 1 from pg_trigger
           where tgrelid = 'public.profiles'::regclass
             and tgname = 'trg_guard_profile_privileged'
             and not tgisinternal
         ) then 'PASS' else 'FAIL' end as result
  union all
  select 2, 'no permissive UPDATE policy left on profiles',
         case when not exists (
           select 1 from pg_policies
           where schemaname = 'public' and tablename = 'profiles'
             and cmd in ('UPDATE', 'ALL')
             and policyname not in ('p_profiles_update_self', 'p_profiles_admin_all')
         ) then 'PASS' else 'FAIL' end
  union all
  select 3, 'policy p_profiles_update_self present',
         case when exists (
           select 1 from pg_policies
           where schemaname = 'public' and tablename = 'profiles'
             and policyname = 'p_profiles_update_self'
         ) then 'PASS' else 'FAIL' end
  union all
  select 4, 'policy p_profiles_insert_self present',
         case when exists (
           select 1 from pg_policies
           where schemaname = 'public' and tablename = 'profiles'
             and policyname = 'p_profiles_insert_self'
         ) then 'PASS' else 'FAIL' end
  union all
  select 5, 'anon cannot execute public.my_role()',
         case when not has_function_privilege('anon', 'public.my_role()', 'execute')
              then 'PASS' else 'FAIL' end
  union all
  select 6, 'every public function has a pinned search_path',
         case when not exists (
           select 1 from pg_proc p
           join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public'
             and not exists (
               select 1 from unnest(coalesce(p.proconfig, '{}'::text[])) c
               where c like 'search_path=%'
             )
         ) then 'PASS' else 'FAIL' end
  union all
  select 7, 'DB fingerprint — profiles row count (expect 115)',
         (select count(*)::text from public.profiles)
) t
order by ord;
