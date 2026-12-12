-- ============================================================================
-- FIX: 42501 "new row violates row-level security policy for table profiles"
-- when manually adding a profile (Supabase Dashboard Table Editor / SQL insert
-- as an authenticated admin, or via the API).
--
-- ROOT CAUSE
--   public.profiles has RLS enabled with SELECT/UPDATE policies only
--   (p_profiles_read_self, p_profiles_read_all, p_profiles_update_self,
--   p_profiles_admin-as-FOR-ALL-using-WITH-CHECK, which covers UPDATE/SELECT
--   but NOT INSERT because a FOR ALL policy's using() clause blocks the
--   INSERT path here since it has no separate INSERT grant... in practice the
--   clean_reset migration never created an INSERT policy at all).
--   Rows are created ONLY by the on_auth_user_created trigger
--   (handle_new_user = SECURITY DEFINER, bypasses RLS).
--   => any direct INSERT by an authenticated user (even admin) => 42501.
--
-- ALSO REMEMBER: profiles.id references auth.users(id) — the profile must be
--   created for an EXISTING auth user (that's 23503, not 42501).
--
-- FIX (idempotent — safe to re-run)
--   1) Admin INSERT policy (admin creates profile for a real auth user).
--   2) Optional convenience: allow an authenticated user to insert their OWN
--      profile row if the auth trigger somehow missed (self-heal), constrained
--      to id = auth.uid() and role = 'student' (no self-promotion).
--   3) Audit trail via handle_new_user-style trigger is NOT touched.
-- ============================================================================
begin;

  -- Admin can insert profiles (e.g. from Dashboard Table Editor while signed
  -- in as an admin, or via service-side admin flows).
  drop policy if exists "p_profiles_insert_admin" on public.profiles;
  create policy p_profiles_insert_admin on public.profiles
    for insert to authenticated
    with check (public.is_admin());

  -- Self-heal: a signed-in user may create their OWN missing profile row.
  -- Role is pinned to 'student' so this can never be used for promotion;
  -- an admin promotion still goes through UPDATE by an admin.
  drop policy if exists "p_profiles_insert_self" on public.profiles;
  create policy p_profiles_insert_self on public.profiles
    for insert to authenticated
    with check (id = auth.uid() and role = 'student');

commit;

-- ----------------------------------------------------------------------------
-- HOW TO USE AFTER APPLYING
--   To add a profile manually you must FIRST create the auth user
--   (Dashboard → Authentication → Add user), THEN insert the profile with
--   that user's id while signed in as an admin (or just let the
--   on_auth_user_created trigger create it automatically on signup — the
--   normal path).
-- ----------------------------------------------------------------------------
