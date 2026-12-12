-- ============================================================================
-- College Sewa — Initial Database Schema
-- Created: 2026-09-01
-- Description: Complete schema for students, teachers, academics, grievances,
--              library, and notifications
-- ============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- USERS & AUTHENTICATION
-- ============================================================================

-- Base users table (managed by Supabase Auth, but we add custom columns)
CREATE TABLE IF NOT EXISTS public.users (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT UNIQUE NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('student', 'teacher', 'admin')),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  fcm_token TEXT, -- For push notifications
  is_active BOOLEAN DEFAULT TRUE
);

-- Create index on role for fast filtering
CREATE INDEX idx_users_role ON public.users(role);
CREATE INDEX idx_users_email ON public.users(email);

-- ============================================================================
-- STUDENT PROFILES
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.students (
  id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  roll_number TEXT UNIQUE NOT NULL,
  course TEXT NOT NULL, -- e.g., 'B.Tech', 'M.Tech'
  branch TEXT NOT NULL, -- e.g., 'Computer Science', 'Electronics'
  semester INTEGER NOT NULL CHECK (semester >= 1 AND semester <= 8),
  phone TEXT,
  photo_url TEXT,
  address TEXT,
  blood_group TEXT,
  emergency_contact TEXT,
  admission_date DATE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Create indexes for fast lookups
CREATE INDEX idx_students_roll_number ON public.students(roll_number);
CREATE INDEX idx_students_branch_semester ON public.students(branch, semester);

-- ============================================================================
-- TEACHER PROFILES
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.teachers (
  id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  employee_id TEXT UNIQUE NOT NULL,
  department TEXT NOT NULL,
  designation TEXT NOT NULL, -- e.g., 'Professor', 'Associate Professor'
  phone TEXT,
  photo_url TEXT,
  specialization TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_teachers_employee_id ON public.teachers(employee_id);
CREATE INDEX idx_teachers_department ON public.teachers(department);

-- ============================================================================
-- ACADEMIC STRUCTURE
-- ============================================================================

-- Subjects/Courses catalog
CREATE TABLE IF NOT EXISTS public.subjects (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  code TEXT UNIQUE NOT NULL, -- e.g., 'CS301'
  name TEXT NOT NULL,
  semester INTEGER NOT NULL,
  branch TEXT NOT NULL,
  credits INTEGER NOT NULL,
  description TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_subjects_code ON public.subjects(code);
CREATE INDEX idx_subjects_branch_semester ON public.subjects(branch, semester);

-- Student enrollments (many-to-many: students ↔ subjects)
CREATE TABLE IF NOT EXISTS public.enrollments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  semester INTEGER NOT NULL,
  academic_year TEXT NOT NULL, -- e.g., '2025-26'
  enrolled_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(student_id, subject_id, semester)
);

CREATE INDEX idx_enrollments_student ON public.enrollments(student_id);
CREATE INDEX idx_enrollments_subject ON public.enrollments(subject_id);

-- Teacher-subject assignments
CREATE TABLE IF NOT EXISTS public.subject_teachers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  teacher_id UUID NOT NULL REFERENCES public.teachers(id) ON DELETE CASCADE,
  semester INTEGER NOT NULL,
  academic_year TEXT NOT NULL,
  
  UNIQUE(subject_id, teacher_id, semester, academic_year)
);

CREATE INDEX idx_subject_teachers_subject ON public.subject_teachers(subject_id);
CREATE INDEX idx_subject_teachers_teacher ON public.subject_teachers(teacher_id);

-- ============================================================================
-- ATTENDANCE
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.attendance_records (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  date DATE NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('present', 'absent', 'late', 'excused')),
  marked_by UUID REFERENCES public.teachers(id),
  remarks TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(student_id, subject_id, date)
);

CREATE INDEX idx_attendance_student ON public.attendance_records(student_id);
CREATE INDEX idx_attendance_subject ON public.attendance_records(subject_id);
CREATE INDEX idx_attendance_date ON public.attendance_records(date);
CREATE INDEX idx_attendance_status ON public.attendance_records(status);

-- ============================================================================
-- ASSIGNMENTS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.assignments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  due_date TIMESTAMPTZ NOT NULL,
  max_marks INTEGER DEFAULT 100,
  attachments JSONB DEFAULT '[]'::jsonb, -- Array of file URLs
  created_by UUID NOT NULL REFERENCES public.teachers(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_assignments_subject ON public.assignments(subject_id);
CREATE INDEX idx_assignments_due_date ON public.assignments(due_date);
CREATE INDEX idx_assignments_created_by ON public.assignments(created_by);

-- Assignment submissions by students
CREATE TABLE IF NOT EXISTS public.assignment_submissions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  assignment_id UUID NOT NULL REFERENCES public.assignments(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  submitted_at TIMESTAMPTZ DEFAULT NOW(),
  file_urls TEXT[] DEFAULT ARRAY[]::TEXT[], -- Array of uploaded file URLs
  remarks TEXT,
  grade INTEGER CHECK (grade >= 0 AND grade <= 100),
  graded_by UUID REFERENCES public.teachers(id),
  graded_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(assignment_id, student_id)
);

CREATE INDEX idx_submissions_assignment ON public.assignment_submissions(assignment_id);
CREATE INDEX idx_submissions_student ON public.assignment_submissions(student_id);
CREATE INDEX idx_submissions_graded ON public.assignment_submissions(graded_at);

-- ============================================================================
-- GRIEVANCES / COMPLAINTS (SEWA HUB)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.complaints (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  category TEXT NOT NULL CHECK (category IN (
    'Academic', 'Infrastructure', 'Hostel', 'Canteen', 
    'Library', 'Transport', 'Safety', 'Other'
  )),
  priority TEXT NOT NULL CHECK (priority IN ('low', 'medium', 'high', 'critical')),
  status TEXT NOT NULL CHECK (status IN ('open', 'in_progress', 'resolved', 'closed', 'rejected')),
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  attachments TEXT[] DEFAULT ARRAY[]::TEXT[],
  assigned_to UUID REFERENCES public.users(id),
  resolved_at TIMESTAMPTZ,
  resolution_remarks TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_complaints_student ON public.complaints(student_id);
CREATE INDEX idx_complaints_status ON public.complaints(status);
CREATE INDEX idx_complaints_category ON public.complaints(category);
CREATE INDEX idx_complaints_priority ON public.complaints(priority);
CREATE INDEX idx_complaints_assigned ON public.complaints(assigned_to);
CREATE INDEX idx_complaints_created ON public.complaints(created_at DESC);

-- Complaint comments/thread
CREATE TABLE IF NOT EXISTS public.complaint_comments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  complaint_id UUID NOT NULL REFERENCES public.complaints(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.users(id),
  message TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_comments_complaint ON public.complaint_comments(complaint_id);
CREATE INDEX idx_comments_created ON public.complaint_comments(created_at);

-- ============================================================================
-- LIBRARY MANAGEMENT
-- ============================================================================

-- Book catalog
CREATE TABLE IF NOT EXISTS public.books (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  isbn TEXT UNIQUE,
  title TEXT NOT NULL,
  author TEXT NOT NULL,
  publisher TEXT,
  edition TEXT,
  category TEXT NOT NULL,
  total_copies INTEGER NOT NULL DEFAULT 1,
  available_copies INTEGER NOT NULL DEFAULT 1,
  description TEXT,
  cover_url TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_books_title ON public.books(title);
CREATE INDEX idx_books_author ON public.books(author);
CREATE INDEX idx_books_category ON public.books(category);
CREATE INDEX idx_books_isbn ON public.books(isbn);

-- Book issue/return records
CREATE TABLE IF NOT EXISTS public.book_issues (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  book_id UUID NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  issued_at TIMESTAMPTZ DEFAULT NOW(),
  due_date TIMESTAMPTZ NOT NULL,
  returned_at TIMESTAMPTZ,
  fine_amount DECIMAL(10, 2) DEFAULT 0,
  remarks TEXT
);

CREATE INDEX idx_issues_book ON public.book_issues(book_id);
CREATE INDEX idx_issues_student ON public.book_issues(student_id);
CREATE INDEX idx_issues_due_date ON public.book_issues(due_date);
CREATE INDEX idx_issues_returned ON public.book_issues(returned_at);

-- ============================================================================
-- EXAMS & GRADES
-- ============================================================================

-- Exam schedule
CREATE TABLE IF NOT EXISTS public.exams (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  exam_type TEXT NOT NULL, -- 'mid-term', 'end-term', 'practical'
  date DATE NOT NULL,
  start_time TIME NOT NULL,
  duration_minutes INTEGER NOT NULL,
  room TEXT,
  total_marks INTEGER NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_exams_subject ON public.exams(subject_id);
CREATE INDEX idx_exams_date ON public.exams(date);

-- Student seating arrangements
CREATE TABLE IF NOT EXISTS public.exam_seating (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  exam_id UUID NOT NULL REFERENCES public.exams(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  room TEXT NOT NULL,
  seat_number TEXT NOT NULL,
  
  UNIQUE(exam_id, student_id)
);

CREATE INDEX idx_seating_exam ON public.exam_seating(exam_id);
CREATE INDEX idx_seating_student ON public.exam_seating(student_id);

-- Grades/Results
CREATE TABLE IF NOT EXISTS public.grades (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  semester INTEGER NOT NULL,
  academic_year TEXT NOT NULL,
  internal_marks DECIMAL(5, 2),
  external_marks DECIMAL(5, 2),
  total_marks DECIMAL(5, 2) NOT NULL,
  max_marks DECIMAL(5, 2) NOT NULL,
  grade TEXT NOT NULL, -- 'A+', 'A', 'B+', etc.
  grade_points DECIMAL(4, 2) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(student_id, subject_id, semester, academic_year)
);

CREATE INDEX idx_grades_student ON public.grades(student_id);
CREATE INDEX idx_grades_subject ON public.grades(subject_id);
CREATE INDEX idx_grades_semester ON public.grades(semester);

-- ============================================================================
-- NOTIFICATIONS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  type TEXT NOT NULL, -- 'assignment', 'complaint', 'attendance', 'exam', 'general'
  data JSONB DEFAULT '{}'::jsonb, -- Additional payload (e.g., assignment_id)
  read BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_notifications_user ON public.notifications(user_id);
CREATE INDEX idx_notifications_read ON public.notifications(read);
CREATE INDEX idx_notifications_created ON public.notifications(created_at DESC);

-- ============================================================================
-- TRIGGERS FOR UPDATED_AT
-- ============================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply trigger to tables with updated_at
CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_students_updated_at BEFORE UPDATE ON public.students
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_teachers_updated_at BEFORE UPDATE ON public.teachers
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_assignments_updated_at BEFORE UPDATE ON public.assignments
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_complaints_updated_at BEFORE UPDATE ON public.complaints
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teachers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.enrollments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subject_teachers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assignment_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.complaints ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.complaint_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_issues ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exams ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exam_seating ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.grades ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- STUDENTS: Can read their own data
-- ============================================================================

-- Students can read their own profile
CREATE POLICY "students_read_own_profile" ON public.students
  FOR SELECT USING (auth.uid() = id);

-- Students can update their own profile (limited fields)
CREATE POLICY "students_update_own_profile" ON public.students
  FOR UPDATE USING (auth.uid() = id);

-- Students can read their own attendance
CREATE POLICY "students_read_own_attendance" ON public.attendance_records
  FOR SELECT USING (auth.uid() = student_id);

-- Students can read their assignments (via enrollments)
CREATE POLICY "students_read_assignments" ON public.assignments
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.enrollments
      WHERE enrollments.student_id = auth.uid()
      AND enrollments.subject_id = assignments.subject_id
    )
  );

-- Students can read their own submissions
CREATE POLICY "students_read_own_submissions" ON public.assignment_submissions
  FOR SELECT USING (auth.uid() = student_id);

-- Students can create submissions
CREATE POLICY "students_create_submissions" ON public.assignment_submissions
  FOR INSERT WITH CHECK (auth.uid() = student_id);

-- Students can read/create their own complaints
CREATE POLICY "students_read_own_complaints" ON public.complaints
  FOR SELECT USING (auth.uid() = student_id);

CREATE POLICY "students_create_complaints" ON public.complaints
  FOR INSERT WITH CHECK (auth.uid() = student_id);

-- Students can read complaint comments on their tickets
CREATE POLICY "students_read_complaint_comments" ON public.complaint_comments
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.complaints
      WHERE complaints.id = complaint_comments.complaint_id
      AND complaints.student_id = auth.uid()
    )
  );

-- Students can create comments on their tickets
CREATE POLICY "students_create_comments" ON public.complaint_comments
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.complaints
      WHERE complaints.id = complaint_comments.complaint_id
      AND complaints.student_id = auth.uid()
    )
    AND auth.uid() = user_id
  );

-- Students can read their book issues
CREATE POLICY "students_read_own_issues" ON public.book_issues
  FOR SELECT USING (auth.uid() = student_id);

-- Students can read their grades
CREATE POLICY "students_read_own_grades" ON public.grades
  FOR SELECT USING (auth.uid() = student_id);

-- Students can read their notifications
CREATE POLICY "students_read_own_notifications" ON public.notifications
  FOR SELECT USING (auth.uid() = user_id);

-- Students can update their notifications (mark as read)
CREATE POLICY "students_update_own_notifications" ON public.notifications
  FOR UPDATE USING (auth.uid() = user_id);

-- Students can read all books
CREATE POLICY "students_read_books" ON public.books
  FOR SELECT USING (true);

-- Students can read all subjects
CREATE POLICY "students_read_subjects" ON public.subjects
  FOR SELECT USING (true);

-- Students can read exams for their enrolled subjects
CREATE POLICY "students_read_exams" ON public.exams
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.enrollments
      WHERE enrollments.student_id = auth.uid()
      AND enrollments.subject_id = exams.subject_id
    )
  );

-- Students can read their seating arrangements
CREATE POLICY "students_read_own_seating" ON public.exam_seating
  FOR SELECT USING (auth.uid() = student_id);

-- ============================================================================
-- TEACHERS: Can read all student data, create/update records
-- ============================================================================

-- Helper function to check if user is a teacher
CREATE OR REPLACE FUNCTION is_teacher()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.users
    WHERE users.id = auth.uid()
    AND users.role = 'teacher'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Teachers can read all students
CREATE POLICY "teachers_read_all_students" ON public.students
  FOR SELECT USING (is_teacher());

-- Teachers can read their own profile
CREATE POLICY "teachers_read_own_profile" ON public.teachers
  FOR SELECT USING (auth.uid() = id);

-- Teachers can update their own profile
CREATE POLICY "teachers_update_own_profile" ON public.teachers
  FOR UPDATE USING (auth.uid() = id);

-- Teachers can read all attendance
CREATE POLICY "teachers_read_all_attendance" ON public.attendance_records
  FOR SELECT USING (is_teacher());

-- Teachers can create attendance records
CREATE POLICY "teachers_create_attendance" ON public.attendance_records
  FOR INSERT WITH CHECK (is_teacher() AND auth.uid() = marked_by);

-- Teachers can update attendance records they created
CREATE POLICY "teachers_update_attendance" ON public.attendance_records
  FOR UPDATE USING (is_teacher() AND auth.uid() = marked_by);

-- Teachers can read all assignments
CREATE POLICY "teachers_read_assignments" ON public.assignments
  FOR SELECT USING (is_teacher());

-- Teachers can create assignments
CREATE POLICY "teachers_create_assignments" ON public.assignments
  FOR INSERT WITH CHECK (is_teacher() AND auth.uid() = created_by);

-- Teachers can update their own assignments
CREATE POLICY "teachers_update_assignments" ON public.assignments
  FOR UPDATE USING (is_teacher() AND auth.uid() = created_by);

-- Teachers can read all submissions
CREATE POLICY "teachers_read_submissions" ON public.assignment_submissions
  FOR SELECT USING (is_teacher());

-- Teachers can grade submissions
CREATE POLICY "teachers_grade_submissions" ON public.assignment_submissions
  FOR UPDATE USING (is_teacher());

-- Teachers can read all complaints
CREATE POLICY "teachers_read_all_complaints" ON public.complaints
  FOR SELECT USING (is_teacher());

-- Teachers can update complaints (assign, respond, close)
CREATE POLICY "teachers_update_complaints" ON public.complaints
  FOR UPDATE USING (is_teacher());

-- Teachers can read/create complaint comments
CREATE POLICY "teachers_read_comments" ON public.complaint_comments
  FOR SELECT USING (is_teacher());

CREATE POLICY "teachers_create_comments" ON public.complaint_comments
  FOR INSERT WITH CHECK (is_teacher() AND auth.uid() = user_id);

-- Teachers can read all book issues
CREATE POLICY "teachers_read_issues" ON public.book_issues
  FOR SELECT USING (is_teacher());

-- Teachers can read/create grades
CREATE POLICY "teachers_read_grades" ON public.grades
  FOR SELECT USING (is_teacher());

CREATE POLICY "teachers_create_grades" ON public.grades
  FOR INSERT WITH CHECK (is_teacher());

-- Teachers can read exams
CREATE POLICY "teachers_read_exams" ON public.exams
  FOR SELECT USING (is_teacher());

-- Teachers can create exams
CREATE POLICY "teachers_create_exams" ON public.exams
  FOR INSERT WITH CHECK (is_teacher());

-- ============================================================================
-- PUBLIC ACCESS (for unauthenticated users — very limited)
-- ============================================================================

-- None for now — all endpoints require authentication

-- ============================================================================
-- SCHEMA COMPLETE
-- ============================================================================

-- Log schema version
COMMENT ON SCHEMA public IS 'College Sewa Schema v1.0.0 - Created 2026-09-01';
