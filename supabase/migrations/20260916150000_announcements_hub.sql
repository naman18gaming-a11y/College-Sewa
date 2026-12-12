-- ============================================================================
-- College Sewa — Announcements & Updates hub (Section 9)
--   • announcements.status  ('draft' | 'published' | 'archived')
--   • announcements.subject (optional subject name for class announcements)
--   • Read policy gains status = 'published' so drafts NEVER reach students.
-- Idempotent. Run in Supabase SQL Editor (staged in RUN_ALL_PENDING.sql).
-- ============================================================================

alter table public.announcements
  add column if not exists status text not null default 'published';
alter table public.announcements
  add column if not exists subject text;

-- Existing rows are live published content.
update public.announcements set status = 'published' where status is null;

-- Students see ONLY published, active, non-expired rows scoped to their class.
-- The AUTHOR (drafting teacher) always sees their own rows — otherwise the
-- Drafts tab would show nothing. Everyone else gets published content only.
drop policy if exists "p_ann_read" on public.announcements;
create policy p_ann_read on public.announcements
  for select to authenticated using (
    author_id = auth.uid()
    or (
      status = 'published'
      and is_active
      and (expires_at is null or expires_at > now())
      and (
        class_id is null
        or class_id in (select class_id from public.students where id = auth.uid())
      )
    )
  );

-- Teachers write their own rows (insert/update/delete policies already exist
-- from 20260913000000_announcement_expiry.sql and remain valid; update also
-- lets the author flip status draft→published→archived).
