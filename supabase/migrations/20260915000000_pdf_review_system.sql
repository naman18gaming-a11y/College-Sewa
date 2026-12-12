-- ═══════════════════════════════════════════════════════════════════════════
-- PDF REVIEW SYSTEM — teacher annotation workflow
-- Run in Supabase SQL Editor (one paste, idempotent).
--
-- Adds to public.submissions:
--   annotations jsonb          → per-page teacher annotations (pen/highlight/text)
--   annotated_file_urls text[] → reviewed copies in 'submissions' bucket
--                                (path: {assignment_id}/{student_id}/reviewed/...)
--   review_status text         → 'not_reviewed' | 'reviewed'
--
-- Storage:
--   • Student originals stay in their owner-first layout {uid}/{assignmentId}/…
--     (existing upload policy keeps enforcing that).
--   • Teachers write reviewed copies to {assignmentId}/{studentId}/reviewed/…
--     where studentId IS the student's auth uid (students.id = profiles.id).
--   • Students READ any submissions object whose 2nd folder is their uid
--     (their own originals + their reviewed copies) — never another's.
-- ═══════════════════════════════════════════════════════════════════════════

-- 1) Columns ────────────────────────────────────────────────────────────────
alter table public.submissions add column if not exists annotations jsonb not null default '{}'::jsonb;
alter table public.submissions add column if not exists annotated_file_urls text[] not null default '{}';
alter table public.submissions add column if not exists review_status text not null default 'not_reviewed';

-- 2) Review status constraint + sync ────────────────────────────────────────
alter table public.submissions drop constraint if exists submissions_review_status_check;
alter table public.submissions add constraint submissions_review_status_check
  check (review_status in ('not_reviewed','reviewed'));

update public.submissions
set review_status = case when status in ('graded','returned') then 'reviewed' else 'not_reviewed' end
where review_status = 'not_reviewed'
  and status in ('graded','returned');

create or replace function public.submissions_sync_review_status()
returns trigger language plpgsql as $$
begin
  if new.status in ('graded','returned') then
    new.review_status := 'reviewed';
  else
    new.review_status := 'not_reviewed';
  end if;
  return new;
end $$;

drop trigger if exists tg_submissions_review_status on public.submissions;
create trigger tg_submissions_review_status
  before insert or update of status on public.submissions
  for each row execute function public.submissions_sync_review_status();

-- 3) Storage policies ───────────────────────────────────────────────────────
-- Reviewed copies: teachers write/update/delete {assignmentId}/{studentId}/reviewed/…
-- storage.foldername('a/b/reviewed/f.pdf') = {a, b, reviewed} → 'reviewed' is [3].
drop policy if exists "teacher upload reviewed" on storage.objects;
create policy "teacher upload reviewed" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'submissions'
    and (storage.foldername(name))[3] = 'reviewed'
    and public.is_teacher()
  );

drop policy if exists "teacher manage reviewed" on storage.objects;
create policy "teacher manage reviewed" on storage.objects
  for update to authenticated using (
    bucket_id = 'submissions'
    and (storage.foldername(name))[3] = 'reviewed'
    and public.is_teacher()
  );

drop policy if exists "teacher delete reviewed" on storage.objects;
create policy "teacher delete reviewed" on storage.objects
  for delete to authenticated using (
    bucket_id = 'submissions'
    and (storage.foldername(name))[3] = 'reviewed'
    and public.is_teacher()
  );

-- Read: own uid-first folder (legacy originals) OR 2nd folder = own uid
-- (assignment-scoped reviewed copies). Teachers/admins read all.
drop policy if exists "auth read submissions" on storage.objects;
create policy "auth read submissions" on storage.objects
  for select to authenticated using (
    bucket_id = 'submissions'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or (storage.foldername(name))[2] = auth.uid()::text
      or public.is_teacher()
      or public.is_admin()
    )
  );

-- 4) Indexes for the review workflow
create index if not exists idx_subs_graded_by on public.submissions(graded_by);
create index if not exists idx_subs_status on public.submissions(status);
