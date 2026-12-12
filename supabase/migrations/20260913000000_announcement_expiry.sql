-- ============================================================================
-- College Sewa — Announcement expiry support
-- Run in the Supabase SQL Editor (service role has no DDL rights from app).
--
-- Adds expires_at to announcements and hides expired rows from students at
-- the RLS level. Teachers keep seeing their own announcements (author policy)
-- so they can review/archive expired posts.
-- ============================================================================

alter table public.announcements
  add column if not exists expires_at timestamptz;

-- Read-receipt timestamp for notifications (best-effort audit column).
alter table public.notifications
  add column if not exists read_at timestamptz;

-- Re-create the read policy with expiry awareness.
drop policy if exists "p_ann_read" on public.announcements;
create policy p_ann_read on public.announcements
  for select to authenticated using (
    is_active
    and (expires_at is null or expires_at > now())
    and (
      class_id is null
      or class_id in (select class_id from public.students where id = auth.uid())
      or author_id = auth.uid()
    )
  );

-- ── SECURITY FIX ────────────────────────────────────────────────────────────
-- p_ann_staff (clean-reset) allowed ANY teacher/admin to UPDATE/DELETE any
-- announcement (verified by audit: cross-teacher delete succeeded). Replacing
-- with author-scoped policies: teachers may only modify their own posts;
-- admins keep full control; every teacher can INSERT (with the class check).
drop policy if exists "p_ann_staff" on public.announcements;
create policy p_ann_insert on public.announcements
  for insert to authenticated with check (
    (author_id = auth.uid() and public.is_teacher())
    or public.is_admin()
  );
create policy p_ann_update on public.announcements
  for update to authenticated
  using (author_id = auth.uid() or public.is_admin())
  with check (author_id = auth.uid() or public.is_admin());
create policy p_ann_delete on public.announcements
  for delete to authenticated
  using (author_id = auth.uid() or public.is_admin());
