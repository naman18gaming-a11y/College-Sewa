-- ============================================================================
-- College Sewa — Phase 2 Database Schema
-- Created: 2026-09-02
-- Description: Tables for all 20 Phase 2 features
-- ============================================================================

-- ============================================================================
-- TIMETABLE
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.timetable_periods (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  day TEXT NOT NULL CHECK (day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday')),
  period_number INT NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  subject_code TEXT NOT NULL,
  subject_name TEXT NOT NULL,
  faculty TEXT NOT NULL,
  room TEXT NOT NULL,
  type TEXT DEFAULT 'Lecture' CHECK (type IN ('Lecture', 'Lab', 'Tutorial', 'Library')),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_timetable_student_day ON public.timetable_periods(student_id, day);

-- ============================================================================
-- SYLLABUS TRACKING
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.syllabus_subjects (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  code TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  semester INT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.syllabus_units (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  subject_id UUID REFERENCES public.syllabus_subjects(id) ON DELETE CASCADE,
  unit_number INT NOT NULL,
  name TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.syllabus_topics (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  unit_id UUID REFERENCES public.syllabus_units(id) ON DELETE CASCADE,
  topic_number INT NOT NULL,
  name TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Student-specific topic completion
CREATE TABLE IF NOT EXISTS public.syllabus_progress (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  topic_id UUID REFERENCES public.syllabus_topics(id) ON DELETE CASCADE,
  is_completed BOOLEAN DEFAULT FALSE,
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(student_id, topic_id)
);

CREATE INDEX IF NOT EXISTS idx_syllabus_progress_student ON public.syllabus_progress(student_id);

-- ============================================================================
-- NOTES LIBRARY
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.notes (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  title TEXT NOT NULL,
  subject TEXT NOT NULL,
  file_type TEXT NOT NULL,
  file_url TEXT, -- Supabase Storage URL
  file_size_kb INT,
  uploaded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
  uploader_name TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notes_subject ON public.notes(subject);
CREATE INDEX IF NOT EXISTS idx_notes_created ON public.notes(created_at DESC);

-- ============================================================================
-- PLACEMENT DRIVES
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.placement_drives (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_name TEXT NOT NULL,
  role TEXT NOT NULL,
  package TEXT NOT NULL,
  location TEXT NOT NULL,
  eligibility TEXT NOT NULL,
  description TEXT,
  logo_url TEXT,
  application_deadline TIMESTAMPTZ NOT NULL,
  drive_date TIMESTAMPTZ NOT NULL,
  status TEXT DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'open', 'closed')),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.placement_applications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  drive_id UUID REFERENCES public.placement_drives(id) ON DELETE CASCADE,
  applied_at TIMESTAMPTZ DEFAULT NOW(),
  status TEXT DEFAULT 'applied' CHECK (status IN ('applied', 'shortlisted', 'rejected', 'selected')),
  UNIQUE(student_id, drive_id)
);

-- ============================================================================
-- INTERNSHIPS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.internships (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_name TEXT NOT NULL,
  role TEXT NOT NULL,
  duration TEXT NOT NULL,
  location TEXT NOT NULL,
  stipend TEXT NOT NULL,
  eligibility TEXT NOT NULL,
  deadline TIMESTAMPTZ NOT NULL,
  type TEXT NOT NULL CHECK (type IN ('summer', 'winter', 'ongoing')),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.internship_applications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  internship_id UUID REFERENCES public.internships(id) ON DELETE CASCADE,
  applied_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(student_id, internship_id)
);

-- ============================================================================
-- RESUME VAULT
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.resumes (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_url TEXT NOT NULL, -- Supabase Storage URL
  file_size_kb INT,
  version INT DEFAULT 1,
  is_primary BOOLEAN DEFAULT FALSE,
  uploaded_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_resumes_student ON public.resumes(student_id);

-- ============================================================================
-- FACULTY RATING
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.faculty_ratings (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  faculty_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  faculty_name TEXT NOT NULL,
  department TEXT,
  overall_rating INT NOT NULL CHECK (overall_rating BETWEEN 1 AND 5),
  teaching_quality INT CHECK (teaching_quality BETWEEN 1 AND 5),
  communication INT CHECK (communication BETWEEN 1 AND 5),
  feedback TEXT,
  is_anonymous BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(student_id, faculty_id) -- Prevent duplicate ratings
);

-- ============================================================================
-- CAMPUS POLLS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.polls (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  question TEXT NOT NULL,
  description TEXT,
  options JSONB NOT NULL, -- Array of {id, text, votes}
  closing_date TIMESTAMPTZ NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  created_by UUID REFERENCES public.users(id),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.poll_votes (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  poll_id UUID REFERENCES public.polls(id) ON DELETE CASCADE,
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  selected_option INT NOT NULL,
  voted_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(poll_id, student_id) -- Prevent multiple votes
);

-- ============================================================================
-- HOSTEL & MESS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.hostel_info (
  student_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  hostel_name TEXT NOT NULL,
  room_number TEXT NOT NULL,
  floor TEXT,
  wing TEXT,
  warden_name TEXT,
  warden_contact TEXT,
  caretaker_name TEXT,
  caretaker_contact TEXT,
  facilities JSONB DEFAULT '[]',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.mess_menus (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  hostel_name TEXT NOT NULL,
  day TEXT NOT NULL CHECK (day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')),
  breakfast JSONB NOT NULL, -- Array of items
  lunch JSONB NOT NULL,
  snacks JSONB,
  dinner JSONB NOT NULL,
  effective_from DATE DEFAULT CURRENT_DATE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_mess_hostel_day ON public.mess_menus(hostel_name, day);

-- ============================================================================
-- FEE PAYMENT
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.fee_records (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  total_amount DECIMAL(10, 2) NOT NULL,
  paid_amount DECIMAL(10, 2) DEFAULT 0,
  due_date DATE NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'overdue', 'partial')),
  category TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
  fee_record_id UUID REFERENCES public.fee_records(id) ON DELETE SET NULL,
  transaction_id TEXT UNIQUE NOT NULL, -- Our internal TXN ID
  external_ref TEXT, -- Bank/gateway reference
  amount DECIMAL(10, 2) NOT NULL,
  payment_method TEXT NOT NULL CHECK (payment_method IN ('UPI', 'Card', 'NetBanking', 'Cash')),
  status TEXT DEFAULT 'success' CHECK (status IN ('success', 'failed', 'pending')),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================================
-- ALUMNI NETWORK
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.alumni (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES public.users(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  graduation_year INT NOT NULL,
  department TEXT NOT NULL,
  current_company TEXT,
  job_role TEXT,
  location TEXT,
  linkedin_url TEXT,
  is_public BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_alumni_year ON public.alumni(graduation_year);
CREATE INDEX IF NOT EXISTS idx_alumni_dept ON public.alumni(department);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

-- Enable RLS on all new tables
DO $$
BEGIN
  ALTER TABLE public.timetable_periods ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.syllabus_progress ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.placement_applications ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.internship_applications ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.resumes ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.faculty_ratings ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.poll_votes ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.hostel_info ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.fee_records ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

-- Helper function: check if user is student
CREATE OR REPLACE FUNCTION public.is_student(uid UUID)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (SELECT 1 FROM public.users WHERE id = uid AND role = 'student');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Timetable: Students see their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'timetable_periods'
    AND policyname = 'Students see own timetable'
  ) THEN
    CREATE POLICY "Students see own timetable" ON public.timetable_periods
      FOR SELECT USING (auth.uid() = student_id);
  END IF;
END $$;

-- Syllabus progress: Students manage their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'syllabus_progress'
    AND policyname = 'Students manage own progress'
  ) THEN
    CREATE POLICY "Students manage own progress" ON public.syllabus_progress
      FOR ALL USING (auth.uid() = student_id);
  END IF;
END $$;

-- Notes: Everyone can read
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'notes'
    AND policyname = 'Notes are public'
  ) THEN
    CREATE POLICY "Notes are public" ON public.notes
      FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'notes'
    AND policyname = 'Teachers can upload notes'
  ) THEN
    CREATE POLICY "Teachers can upload notes" ON public.notes
      FOR INSERT WITH CHECK (
        EXISTS (SELECT 1 FROM public.users WHERE id = auth.uid() AND role IN ('teacher', 'admin'))
      );
  END IF;
END $$;

-- Placement applications: Students see their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'placement_applications'
    AND policyname = 'Students see own applications'
  ) THEN
    CREATE POLICY "Students see own applications" ON public.placement_applications
      FOR ALL USING (auth.uid() = student_id);
  END IF;
END $$;

-- Internship applications: Students see their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'internship_applications'
    AND policyname = 'Students see own internship apps'
  ) THEN
    CREATE POLICY "Students see own internship apps" ON public.internship_applications
      FOR ALL USING (auth.uid() = student_id);
  END IF;
END $$;

-- Resumes: Students manage their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'resumes'
    AND policyname = 'Students manage own resumes'
  ) THEN
    CREATE POLICY "Students manage own resumes" ON public.resumes
      FOR ALL USING (auth.uid() = student_id);
  END IF;
END $$;

-- Faculty ratings: Students see all, but only their own create
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'faculty_ratings'
    AND policyname = 'Anyone sees ratings'
  ) THEN
    CREATE POLICY "Anyone sees ratings" ON public.faculty_ratings
      FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'faculty_ratings'
    AND policyname = 'Students create own ratings'
  ) THEN
    CREATE POLICY "Students create own ratings" ON public.faculty_ratings
      FOR INSERT WITH CHECK (auth.uid() = student_id);
  END IF;
END $$;

-- Poll votes: Students see all, vote once
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'poll_votes'
    AND policyname = 'Anyone sees votes'
  ) THEN
    CREATE POLICY "Anyone sees votes" ON public.poll_votes
      FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'poll_votes'
    AND policyname = 'Students vote once'
  ) THEN
    CREATE POLICY "Students vote once" ON public.poll_votes
      FOR INSERT WITH CHECK (auth.uid() = student_id);
  END IF;
END $$;

-- Hostel info: Students see their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'hostel_info'
    AND policyname = 'Students see own hostel'
  ) THEN
    CREATE POLICY "Students see own hostel" ON public.hostel_info
      FOR SELECT USING (auth.uid() = student_id);
  END IF;
END $$;

-- Fee records: Students see their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'fee_records'
    AND policyname = 'Students see own fees'
  ) THEN
    CREATE POLICY "Students see own fees" ON public.fee_records
      FOR SELECT USING (auth.uid() = student_id);
  END IF;
END $$;

-- Transactions: Students see their own
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'transactions'
    AND policyname = 'Students see own transactions'
  ) THEN
    CREATE POLICY "Students see own transactions" ON public.transactions
      FOR SELECT USING (auth.uid() = student_id);
  END IF;
END $$;

-- Public read tables (no RLS needed but enable for safety)
DO $$
BEGIN
  ALTER TABLE public.syllabus_subjects ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.syllabus_units ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.syllabus_topics ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.placement_drives ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.internships ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.faculty_ratings ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.polls ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.mess_menus ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  ALTER TABLE public.alumni ENABLE ROW LEVEL SECURITY;
EXCEPTION WHEN OTHERS THEN
  NULL; -- RLS already enabled, ignore
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'syllabus_subjects'
    AND policyname = 'Syllabus is public'
  ) THEN
    CREATE POLICY "Syllabus is public" ON public.syllabus_subjects FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'syllabus_units'
    AND policyname = 'Units are public'
  ) THEN
    CREATE POLICY "Units are public" ON public.syllabus_units FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'syllabus_topics'
    AND policyname = 'Topics are public'
  ) THEN
    CREATE POLICY "Topics are public" ON public.syllabus_topics FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'placement_drives'
    AND policyname = 'Placements are public'
  ) THEN
    CREATE POLICY "Placements are public" ON public.placement_drives FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'internships'
    AND policyname = 'Internships are public'
  ) THEN
    CREATE POLICY "Internships are public" ON public.internships FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'faculty_ratings'
    AND policyname = 'Faculty ratings public'
  ) THEN
    CREATE POLICY "Faculty ratings public" ON public.faculty_ratings FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'polls'
    AND policyname = 'Polls are public'
  ) THEN
    CREATE POLICY "Polls are public" ON public.polls FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'mess_menus'
    AND policyname = 'Mess menus are public'
  ) THEN
    CREATE POLICY "Mess menus are public" ON public.mess_menus FOR SELECT USING (TRUE);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = 'alumni'
    AND policyname = 'Alumni is public'
  ) THEN
    CREATE POLICY "Alumni is public" ON public.alumni FOR SELECT USING (is_public = TRUE);
  END IF;
END $$;

-- ============================================================================
-- TRIGGERS
-- ============================================================================

-- Update updated_at on row updates
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'update_timetable_updated_at') THEN
    CREATE TRIGGER update_timetable_updated_at
      BEFORE UPDATE ON public.timetable_periods
      FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
  END IF;
END $$;

-- Auto-mark fee as overdue
CREATE OR REPLACE FUNCTION public.check_fee_overdue()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'pending' AND NEW.due_date < CURRENT_DATE THEN
    NEW.status := 'overdue';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'check_fee_overdue_trigger') THEN
    CREATE TRIGGER check_fee_overdue_trigger
      BEFORE INSERT OR UPDATE ON public.fee_records
      FOR EACH ROW EXECUTE FUNCTION public.check_fee_overdue();
  END IF;
END $$;

-- Update poll vote counts
CREATE OR REPLACE FUNCTION public.increment_poll_vote()
RETURNS TRIGGER AS $$
DECLARE
  poll_options JSONB;
BEGIN
  SELECT options INTO poll_options FROM public.polls WHERE id = NEW.poll_id;

  poll_options := jsonb_set(
    poll_options,
    ARRAY[NEW.selected_option::text, 'votes']::text[],
    to_jsonb(COALESCE((poll_options->NEW.selected_option->>'votes')::int, 0) + 1)
  );

  UPDATE public.polls SET options = poll_options WHERE id = NEW.poll_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'increment_poll_vote_trigger') THEN
    CREATE TRIGGER increment_poll_vote_trigger
      AFTER INSERT ON public.poll_votes
      FOR EACH ROW EXECUTE FUNCTION public.increment_poll_vote();
  END IF;
END $$;

-- ============================================================================
-- DONE
-- ============================================================================
-- Total: 14 new tables, RLS policies, 3 triggers
-- Next: Run seed data migration