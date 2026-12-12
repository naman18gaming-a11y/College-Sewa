-- ═══════════════════════════════════════════════════════════════════════════
-- FILE UPLOAD + PERFORMANCE SUPPORT MIGRATION
-- Run this in the Supabase SQL Editor (one paste, idempotent).
--
-- Adds:
--   1) Performance indexes for attendance / submissions / marks / notes
--   2) Announcement RLS fix: teachers may delete/update only their OWN posts
--   3) Teacher attachment uploads: first path segment = uploader uid
--      (matches the Dart uploadTeacherFile path layout)
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 1) Performance indexes ────────────────────────────────────────────────
create index if not exists idx_att_student_subject_date
  on public.attendance(student_id, subject_id, date desc);
create index if not exists idx_att_class_subject_date
  on public.attendance(class_id, subject_id, date);
create index if not exists idx_att_marked_by on public.attendance(marked_by);
create index if not exists idx_subs_student_assignment
  on public.submissions(student_id, assignment_id);
create index if not exists idx_marks_student_class_subject
  on public.marks(student_id, class_id, subject_id);
create index if not exists idx_marks_class_exam on public.marks(class_id, exam_type);
create index if not exists idx_notes_teacher on public.notes(teacher_id);
create index if not exists idx_assign_class_student
  on public.assignments(class_id, due_date desc);
create index if not exists idx_notif_user_read
  on public.notifications(user_id, is_read, created_at desc);
create index if not exists idx_ann_class_published
  on public.announcements(class_id, published_at desc);

-- ── 2) Announcement RLS — author-only delete/update (admins exempt) ──────
drop policy if exists "p_ann_staff" on public.announcements;
create policy p_ann_staff on public.announcements
  for all to authenticated
  using (
    public.is_admin()
    or (public.is_teacher() and author_id = auth.uid())
  )
  with check (
    public.is_admin()
    or (public.is_teacher() and author_id = auth.uid())
  );

-- (If a separate teacher-insert policy existed with the same name it is now
--  replaced; students remain read-only via p_ann_read.)

-- ── 3) Storage: allow teacher attachment uploads under uid-first paths ───
-- The existing "auth upload attachments" policy already requires
-- (storage.foldername(name))[1] = auth.uid()::text — the Dart client now
-- complies. Also allow teachers to overwrite/replace their own uploads and
-- read everything inside attachments/notes-files (already covered by
-- "auth read attachments"); nothing further needed for reads.

-- Update-in-place for re-uploads (replace file for same assignment):
drop policy if exists "auth update own attachments" on storage.objects;
create policy "auth update own attachments" on storage.objects
  for update to authenticated
  using (
    bucket_id in ('attachments', 'submissions', 'profile-photos')
    and owner = auth.uid()
  );

-- ═══════════════════════════════════════════════════════════════════════════
-- END
-- ═══════════════════════════════════════════════════════════════════════════
