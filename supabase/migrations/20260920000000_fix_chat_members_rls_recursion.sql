-- ═══════════════════════════════════════════════════════════════════════════
-- College Sewa — FIX: infinite recursion in the `chat_channel_members` RLS
-- Run in the Supabase SQL Editor. Idempotent / safe to re-run.
--
-- SYMPTOM (reproduced live against the deployed project):
--     GET /rest/v1/chat_channel_members  → 500  42P17
--     GET /rest/v1/chat_channels         → 500  42P17
--     GET /rest/v1/chat_messages         → 500  42P17
--       message: infinite recursion detected in policy for relation
--                "chat_channel_members"
--   Community Chat shows the raw Postgres error instead of conversations.
--   It takes all three tables down, because the SELECT policies on
--   `chat_channels` / `chat_messages` are written as
--   `exists (select 1 from chat_channel_members …)` and therefore cause that
--   table's policies to be evaluated as well.
--
-- ROOT CAUSE — `p_chat_mem_read`, created by
-- 20260913000000_restore_aux_tables.sql:
--
--     create policy p_chat_mem_read on public.chat_channel_members
--       for select using (
--         student_id = auth.uid()
--         or exists (select 1 from public.chat_channel_members m2
--                    where m2.channel_id = channel_id
--                      and m2.student_id = auth.uid())   -- ← its OWN table
--       );
--
--   Postgres cannot plan a policy on a table whose USING clause reads that
--   same table under RLS: evaluating the policy needs the policy. It refuses
--   at plan time with 42P17 rather than looping.
--
-- FIX — identical intent, no self-reference: a SECURITY DEFINER helper. Its
--   body runs with the privileges of the function owner, which owns the table
--   and therefore is not subject to its RLS, so the cycle is broken. This is
--   the documented Supabase pattern for membership-style policies.
--
-- WHY the co-member branch is kept rather than simply restricting the policy
--   to `student_id = auth.uid()`: ChatService.countMembers() reads the
--   channel's membership rows and uses `.length`, and
--   ChatConversationScreen renders "<n> members". Dropping the branch would
--   still compile and run, but would silently report "1 members" in every
--   channel — a worse bug than the one being fixed.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 1) Drop ANY self-referential policy on this table ─────────────────────
-- Deliberately wider than just `p_chat_mem_read`: if a policy was ever applied
-- by hand (or by another migration) outside the repo files, dropping only the
-- known name would leave the 500 in place. This removes every policy whose
-- expression mentions its own table, then step 3 re-creates the correct one.
do $$
declare
  pol record;
begin
  for pol in
    select p.policyname::text as name
      from pg_policies p
     where p.schemaname = 'public'
       and p.tablename  = 'chat_channel_members'
       and p.cmd        in ('SELECT', 'ALL')
       and coalesce(p.qual, '') like '%chat_channel_members%'
  loop
    execute format(
      'drop policy if exists %I on public.chat_channel_members', pol.name
    );
    raise notice 'dropped self-referential policy: %', pol.name;
  end loop;
end $$;

-- ── 2) Membership helper — recursion-free by construction ─────────────────
create or replace function public.is_chat_member(p_channel_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
      from public.chat_channel_members m
     where m.channel_id = p_channel_id
       and m.student_id = auth.uid()
  );
$$;

-- Not callable by anon; signed-in users only.
revoke all on function public.is_chat_member(uuid) from public;
grant execute on function public.is_chat_member(uuid) to authenticated;

-- ── 3) Re-create the SELECT policy without recursion ──────────────────────
drop policy if exists p_chat_mem_read on public.chat_channel_members;
create policy p_chat_mem_read on public.chat_channel_members
  for select to authenticated
  using (
    student_id = auth.uid()          -- always see your own membership row
    or public.is_chat_member(channel_id)  -- co-members of channels you're in
  );

-- ── 4) Make the same helper available to the sibling policies ─────────────
-- `p_chat_chan_read` / `p_chat_msg_read` / `p_chat_msg_insert` already work
-- once the recursion above is gone, because the user's own membership row is
-- always visible to them. Left untouched on purpose — no churn beyond the bug.
--
-- VERIFY after running (as a signed-in student, e.g. from the running app):
--   select id, name from chat_channels limit 5;           -- expect rows, not 500
--   select count(*) from chat_channel_members
--    where channel_id = '<a channel you belong to>';      -- expect the real count
--
-- OPTIONAL, unrelated hardening (NOT applied here — your call):
-- `p_chat_mem_insert` is `with check (auth.uid() is not null)`, which lets any
-- signed-in user add ANY other student to a channel. The app only ever inserts
-- its own row, so tightening it to self-only is safe if you want it:
--   drop policy if exists p_chat_mem_insert on public.chat_channel_members;
--   create policy p_chat_mem_insert on public.chat_channel_members
--     for insert to authenticated with check (student_id = auth.uid());
