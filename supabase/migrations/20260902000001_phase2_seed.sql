-- ============================================================================
-- College Sewa — Phase 2 Seed Data
-- Description: Sample data for all Phase 2 tables
-- ============================================================================

-- ============================================================================
-- MOCK TEACHER + CLASS SEED (CLEARLY MARKED - for Teacher Portal demo)
-- Department: ECE | Classes: ECE-A, ECE-B
-- NOTE: public.teachers.id REFERENCES public.users.id, and public.users.id
-- REFERENCES auth.users.id. Inserts MUST go in that order or the FK fails.
-- ============================================================================

-- 1) Create auth.users (login accounts) for mock teachers if missing
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE email = 'arjun.mehta@collegesewa.app') THEN
    INSERT INTO auth.users (instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    VALUES ('00000000-0000-0000-0000-000000000000', '10000000-0000-0000-0000-000001000001',
      'authenticated', 'authenticated', 'arjun.mehta@collegesewa.app',
      crypt('teacher123', gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE email = 'kavita.rao@collegesewa.app') THEN
    INSERT INTO auth.users (instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    VALUES ('00000000-0000-0000-0000-000000000000', '10000000-0000-0000-0000-000001000002',
      'authenticated', 'authenticated', 'kavita.rao@collegesewa.app',
      crypt('teacher123', gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE email = 'ritesh.verma@collegesewa.app') THEN
    INSERT INTO auth.users (instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    VALUES ('00000000-0000-0000-0000-000000000000', '10000000-0000-0000-0000-000001000003',
      'authenticated', 'authenticated', 'ritesh.verma@collegesewa.app',
      crypt('teacher123', gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());
  END IF;
END $$;

-- 2) Create public.users rows (FK: auth.users -> public.users)
INSERT INTO public.users (id, email, role)
SELECT id, email, 'teacher'::text FROM auth.users
WHERE email IN ('arjun.mehta@collegesewa.app', 'kavita.rao@collegesewa.app', 'ritesh.verma@collegesewa.app')
ON CONFLICT (id) DO NOTHING;

-- 3) Create teachers rows (FK: public.users -> public.teachers)
INSERT INTO public.teachers (id, name, employee_id, department, designation, specialization)
SELECT u.id, t.name, t.employee_id, t.department, t.designation, t.specialization
FROM public.users u
JOIN (VALUES
  ('arjun.mehta@collegesewa.app', 'Dr. Arjun Mehta', 'T-ECE-01', 'ECE', 'Professor', 'Digital Electronics'),
  ('kavita.rao@collegesewa.app', 'Dr. Kavita Rao', 'T-ECE-02', 'ECE', 'Associate Professor', 'Analog Circuits'),
  ('ritesh.verma@collegesewa.app', 'Dr. Ritesh Verma', 'T-ECE-03', 'ECE', 'Professor', 'VLSI Design')
) AS t(email, name, employee_id, department, designation, specialization)
  ON u.email = t.email
ON CONFLICT (employee_id) DO NOTHING;

-- 4) Mirror into profiles (if that table exists - Admin Portal schema)
DO $$
BEGIN
  IF to_regclass('public.profiles') IS NOT NULL THEN
    INSERT INTO public.profiles (id, email, full_name, role, department, designation, employee_id)
    SELECT u.id, u.email, t.name, 'teacher', t.department, t.designation, t.employee_id
    FROM public.users u
    JOIN public.teachers t ON t.id = u.id
    WHERE u.email IN ('arjun.mehta@collegesewa.app', 'kavita.rao@collegesewa.app', 'ritesh.verma@collegesewa.app')
    ON CONFLICT (id) DO NOTHING;
  END IF;
END $$;

-- ECE subjects for classes
INSERT INTO public.subjects (code, name, semester, branch, credits, description) VALUES
  ('EC301', 'Digital Electronics', 4, 'Electronics & Communication', 4, 'Mock seed subject for ECE-B'),
  ('EC302', 'Analog Circuits', 4, 'Electronics & Communication', 4, 'Mock seed subject for ECE-B'),
  ('EC303', 'Signals and Systems', 4, 'Electronics & Communication', 4, 'Mock seed subject for ECE-A')
ON CONFLICT (code) DO NOTHING;

-- ============================================================================
-- MOCK STUDENT DATA (CLEARLY MARKED — Shams / Badmaas from ZIP reference)
-- NOTE: public.students.id REFERENCES public.users.id (-> auth.users.id), so
-- auth + users rows are created first, mirroring the mock teacher seed above.
-- ============================================================================

-- 1) Create auth.users (login accounts) for mock students if missing
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE email = 'shams.ahmed@collegesewa.app') THEN
    INSERT INTO auth.users (instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    VALUES ('00000000-0000-0000-0000-000000000000', '10000000-0000-0000-0000-000002000001',
      'authenticated', 'authenticated', 'shams.ahmed@collegesewa.app',
      crypt('student123', gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE email = 'badmaas.khan@collegesewa.app') THEN
    INSERT INTO auth.users (instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    VALUES ('00000000-0000-0000-0000-000000000000', '10000000-0000-0000-0000-000002000002',
      'authenticated', 'authenticated', 'badmaas.khan@collegesewa.app',
      crypt('student123', gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());
  END IF;
END $$;

-- 2) Create public.users rows (FK: auth.users -> public.users)
INSERT INTO public.users (id, email, role)
SELECT id, email, 'student'::text FROM auth.users
WHERE email IN ('shams.ahmed@collegesewa.app', 'badmaas.khan@collegesewa.app')
ON CONFLICT (id) DO NOTHING;

-- 3) Create students rows (FK: public.users -> public.students)
INSERT INTO public.students (id, name, roll_number, course, branch, semester, admission_date)
SELECT u.id, s.name, s.roll_number, s.course, s.branch, s.semester, s.admission_date
FROM public.users u
JOIN (VALUES
  ('shams.ahmed@collegesewa.app', 'Shams Ahmed', 'ECE-B-101', 'B.Tech', 'Electronics & Communication', 4, '2023-07-15'::date),
  ('badmaas.khan@collegesewa.app', 'Badmaas Khan', 'ECE-B-102', 'B.Tech', 'Electronics & Communication', 4, '2023-07-15'::date)
) AS s(email, name, roll_number, course, branch, semester, admission_date)
  ON u.email = s.email
ON CONFLICT (roll_number) DO NOTHING;

-- ============================================================================
-- TIMETABLE SEED (Naman Yadav - 24GCEBE044)
-- ============================================================================
DO $$
DECLARE
  naman_id UUID;
BEGIN
  -- Get Naman's user ID
  SELECT id INTO naman_id FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
  
  IF naman_id IS NOT NULL THEN
    -- Monday
    INSERT INTO public.timetable_periods (student_id, day, period_number, start_time, end_time, subject_code, subject_name, faculty, room, type) VALUES
    (naman_id, 'Monday', 1, '09:00', '09:50', 'CS501', 'Data Structures', 'Dr. Sharma', 'A-301', 'Lecture'),
    (naman_id, 'Monday', 2, '10:00', '10:50', 'CS502', 'Database Management', 'Prof. Kumar', 'A-302', 'Lecture'),
    (naman_id, 'Monday', 3, '11:00', '11:50', 'CS503', 'Operating Systems', 'Dr. Verma', 'A-303', 'Lecture'),
    (naman_id, 'Monday', 5, '13:00', '13:50', 'CS504', 'Computer Networks', 'Prof. Singh', 'A-304', 'Lecture'),
    (naman_id, 'Monday', 6, '14:00', '14:50', 'CS505', 'Software Engineering', 'Dr. Patel', 'A-305', 'Lecture');
    
    -- Tuesday
    INSERT INTO public.timetable_periods (student_id, day, period_number, start_time, end_time, subject_code, subject_name, faculty, room, type) VALUES
    (naman_id, 'Tuesday', 1, '09:00', '09:50', 'CS502', 'Database Management', 'Prof. Kumar', 'A-302', 'Lecture'),
    (naman_id, 'Tuesday', 2, '10:00', '10:50', 'CS503', 'Operating Systems', 'Dr. Verma', 'A-303', 'Tutorial'),
    (naman_id, 'Tuesday', 3, '11:00', '12:50', 'CS501L', 'DSA Lab', 'Dr. Sharma', 'Lab-201', 'Lab'),
    (naman_id, 'Tuesday', 5, '13:00', '13:50', 'CS504', 'Computer Networks', 'Prof. Singh', 'A-304', 'Tutorial');
    
    -- Wednesday, Thursday, Friday, Saturday
    INSERT INTO public.timetable_periods (student_id, day, period_number, start_time, end_time, subject_code, subject_name, faculty, room, type) VALUES
    (naman_id, 'Wednesday', 1, '09:00', '09:50', 'CS501', 'Data Structures', 'Dr. Sharma', 'A-301', 'Lecture'),
    (naman_id, 'Wednesday', 2, '10:00', '10:50', 'CS505', 'Software Engineering', 'Dr. Patel', 'A-305', 'Lecture'),
    (naman_id, 'Wednesday', 3, '11:00', '12:50', 'CS502L', 'DBMS Lab', 'Prof. Kumar', 'Lab-202', 'Lab'),
    (naman_id, 'Wednesday', 5, '13:00', '13:50', 'CS503', 'Operating Systems', 'Dr. Verma', 'A-303', 'Lecture'),
    (naman_id, 'Thursday', 1, '09:00', '09:50', 'CS504', 'Computer Networks', 'Prof. Singh', 'A-304', 'Lecture'),
    (naman_id, 'Thursday', 2, '10:00', '10:50', 'CS501', 'Data Structures', 'Dr. Sharma', 'A-301', 'Tutorial'),
    (naman_id, 'Thursday', 3, '11:00', '11:50', 'CS502', 'Database Management', 'Prof. Kumar', 'A-302', 'Lecture'),
    (naman_id, 'Thursday', 5, '13:00', '13:50', 'CS505', 'Software Engineering', 'Dr. Patel', 'A-305', 'Tutorial'),
    (naman_id, 'Friday', 1, '09:00', '09:50', 'CS503', 'Operating Systems', 'Dr. Verma', 'A-303', 'Lecture'),
    (naman_id, 'Friday', 2, '10:00', '10:50', 'CS504', 'Computer Networks', 'Prof. Singh', 'A-304', 'Lecture'),
    (naman_id, 'Friday', 3, '11:00', '12:50', 'CS503L', 'OS Lab', 'Dr. Verma', 'Lab-203', 'Lab'),
    (naman_id, 'Saturday', 1, '09:00', '09:50', 'CS505', 'Software Engineering', 'Dr. Patel', 'A-305', 'Lecture'),
    (naman_id, 'Saturday', 2, '10:00', '10:50', 'CS501', 'Data Structures', 'Dr. Sharma', 'A-301', 'Lecture'),
    (naman_id, 'Saturday', 3, '11:00', '11:50', 'LIB001', 'Library Period', 'Self Study', 'Library', 'Library');
  END IF;
END $$;

-- ============================================================================
-- SYLLABUS SEED
-- ============================================================================
INSERT INTO public.syllabus_subjects (code, name, semester) VALUES
  ('CS501', 'Data Structures', 5),
  ('CS502', 'Database Management', 5),
  ('CS503', 'Operating Systems', 5),
  ('CS504', 'Computer Networks', 5),
  ('CS505', 'Software Engineering', 5)
ON CONFLICT (code) DO NOTHING;

-- DSA units and topics
DO $$
DECLARE
  dsa_id UUID;
  unit1_id UUID;
  unit2_id UUID;
  unit3_id UUID;
BEGIN
  SELECT id INTO dsa_id FROM public.syllabus_subjects WHERE code = 'CS501';
  
  IF dsa_id IS NOT NULL THEN
    INSERT INTO public.syllabus_units (subject_id, unit_number, name) VALUES
      (dsa_id, 1, 'Unit 1: Arrays & Linked Lists') RETURNING id INTO unit1_id;
    INSERT INTO public.syllabus_units (subject_id, unit_number, name) VALUES
      (dsa_id, 2, 'Unit 2: Stacks & Queues') RETURNING id INTO unit2_id;
    INSERT INTO public.syllabus_units (subject_id, unit_number, name) VALUES
      (dsa_id, 3, 'Unit 3: Trees') RETURNING id INTO unit3_id;
    
    INSERT INTO public.syllabus_topics (unit_id, topic_number, name) VALUES
      (unit1_id, 1, 'Introduction to Arrays'),
      (unit1_id, 2, 'Singly Linked List'),
      (unit1_id, 3, 'Doubly Linked List'),
      (unit1_id, 4, 'Circular Linked List'),
      (unit2_id, 1, 'Stack Operations'),
      (unit2_id, 2, 'Queue Operations'),
      (unit2_id, 3, 'Circular Queue'),
      (unit3_id, 1, 'Binary Trees'),
      (unit3_id, 2, 'BST Operations');
  END IF;
END $$;

-- ============================================================================
-- NOTES SEED
-- ============================================================================
INSERT INTO public.notes (title, subject, file_type, file_size_kb, uploader_name) VALUES
  ('DSA Unit 1 Handwritten Notes', 'Data Structures', 'PDF', 850, 'Dr. Sharma'),
  ('DBMS ER Diagram Examples', 'Database Management', 'PDF', 620, 'Prof. Kumar'),
  ('OS Process Management Notes', 'Operating Systems', 'PDF', 1240, 'Dr. Verma'),
  ('CN Protocol Cheat Sheet', 'Computer Networks', 'PDF', 480, 'Prof. Singh'),
  ('Software Engineering Case Studies', 'Software Engineering', 'DOC', 920, 'Dr. Patel'),
  ('DSA Practice Problems Set 3', 'Data Structures', 'PDF', 560, 'Dr. Sharma'),
  ('DBMS Normalization Worksheet', 'Database Management', 'DOC', 340, 'Prof. Kumar'),
  ('OS Deadlock Examples', 'Operating Systems', 'PDF', 720, 'Dr. Verma');

-- ============================================================================
-- PLACEMENT DRIVES SEED
-- ============================================================================
INSERT INTO public.placement_drives (company_name, role, package, location, eligibility, description, application_deadline, drive_date, status) VALUES
  ('TCS', 'Software Engineer', '7.0 LPA', 'Pan India', 'B.Tech 2025, 75% and above', 'Join TCS as a Software Engineer. Strong training program and global exposure.', NOW() + INTERVAL '15 days', NOW() + INTERVAL '20 days', 'open'),
  ('Infosys', 'System Engineer', '5.0 LPA', 'Bangalore', 'B.Tech 2025, 70% and above', 'Join Infosys as a System Engineer with excellent learning opportunities.', NOW() + INTERVAL '30 days', NOW() + INTERVAL '35 days', 'upcoming'),
  ('Wipro', 'Project Engineer', '6.5 LPA', 'Hyderabad', 'B.Tech 2025, 65% and above', 'Join Wipro as a Project Engineer working on cutting-edge projects.', NOW() + INTERVAL '7 days', NOW() + INTERVAL '12 days', 'open'),
  ('Cognizant', 'Programmer Analyst', '4.5 LPA', 'Chennai', 'B.Tech 2025, 60% and above', 'Join Cognizant as a Programmer Analyst. Great work culture.', NOW() + INTERVAL '45 days', NOW() + INTERVAL '50 days', 'upcoming'),
  ('Microsoft', 'SDE Intern', '1.2 LPA/month', 'Hyderabad', 'B.Tech 2026, 80% and above', 'Summer internship at Microsoft. Work on real products.', NOW() + INTERVAL '10 days', NOW() + INTERVAL '60 days', 'open');

-- ============================================================================
-- INTERNSHIPS SEED
-- ============================================================================
INSERT INTO public.internships (company_name, role, duration, location, stipend, eligibility, deadline, type) VALUES
  ('Google', 'Summer Intern', '8-12 weeks', 'Bangalore', '₹1,00,000/month', 'B.Tech 2026, 80% and above', NOW() + INTERVAL '10 days', 'summer'),
  ('Microsoft', 'SDE Intern', '6 months', 'Hyderabad', '₹80,000/month', 'B.Tech 2026, 75% and above', NOW() + INTERVAL '20 days', 'ongoing'),
  ('Amazon', 'Frontend Developer', '3 months', 'Remote', '₹50,000/month', 'B.Tech 2025-26, React experience', NOW() + INTERVAL '5 days', 'summer'),
  ('Flipkart', 'Backend Developer', '6 months', 'Bangalore', '₹60,000/month', 'B.Tech 2026, Node.js/Python', NOW() + INTERVAL '15 days', 'ongoing'),
  ('Razorpay', 'Full Stack Intern', '4 months', 'Bangalore', '₹40,000/month', 'B.Tech 2025-26', NOW() + INTERVAL '25 days', 'summer');

-- ============================================================================
-- PLACEMENT/INTERNSHIP APPLICATIONS (Naman has applied to a few)
-- ============================================================================
DO $$
DECLARE
  naman_id UUID;
  tcs_id UUID;
  wipro_id UUID;
  google_id UUID;
BEGIN
  SELECT id INTO naman_id FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
  SELECT id INTO tcs_id FROM public.placement_drives WHERE company_name = 'TCS' LIMIT 1;
  SELECT id INTO wipro_id FROM public.placement_drives WHERE company_name = 'Wipro' LIMIT 1;
  SELECT id INTO google_id FROM public.internships WHERE company_name = 'Google' LIMIT 1;
  
  IF naman_id IS NOT NULL AND tcs_id IS NOT NULL THEN
    INSERT INTO public.placement_applications (student_id, drive_id) VALUES (naman_id, tcs_id) ON CONFLICT (student_id, drive_id) DO NOTHING;
  END IF;
  IF naman_id IS NOT NULL AND wipro_id IS NOT NULL THEN
    INSERT INTO public.placement_applications (student_id, drive_id) VALUES (naman_id, wipro_id) ON CONFLICT (student_id, drive_id) DO NOTHING;
  END IF;
  IF naman_id IS NOT NULL AND google_id IS NOT NULL THEN
    INSERT INTO public.internship_applications (student_id, internship_id) VALUES (naman_id, google_id) ON CONFLICT (student_id, internship_id) DO NOTHING;
  END IF;
END $$;

-- ============================================================================
-- RESUMES SEED (Naman's resume)
-- ============================================================================
INSERT INTO public.resumes (student_id, file_name, file_url, file_size_kb, version, is_primary)
SELECT id, 'Naman_Yadav_Resume_v3.pdf', 'https://college-sewa.s3.amazonaws.com/resumes/naman_v3.pdf', 245, 3, TRUE
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;

-- ============================================================================
-- POLLS SEED
-- ============================================================================
INSERT INTO public.polls (question, description, options, closing_date, is_active) VALUES
  ('Which cafeteria food do you prefer?', 'Vote for your favorite cafe on campus', 
   '[{"id": 0, "text": "Cafe Coffee Day", "votes": 0}, {"id": 1, "text": "Haldirams", "votes": 0}, {"id": 2, "text": "Subway", "votes": 0}, {"id": 3, "text": "Local Tiffin", "votes": 0}]'::jsonb,
   NOW() + INTERVAL '7 days', TRUE),
  ('Should we have a 4-day work week?', 'Vote on the new academic schedule proposal',
   '[{"id": 0, "text": "Yes, absolutely", "votes": 0}, {"id": 1, "text": "No, keep 5 days", "votes": 0}, {"id": 2, "text": "Need more info", "votes": 0}]'::jsonb,
   NOW() + INTERVAL '3 days', TRUE),
  ('Best fest of the year?', 'Which college fest should we support?',
   '[{"id": 0, "text": "Antaragni", "votes": 0}, {"id": 1, "text": "Riviera", "votes": 0}, {"id": 2, "text": "Kurukshetra", "votes": 0}]'::jsonb,
   NOW() - INTERVAL '2 days', FALSE);

-- ============================================================================
-- HOSTEL INFO SEED (Naman)
-- ============================================================================
INSERT INTO public.hostel_info (student_id, hostel_name, room_number, floor, wing, warden_name, warden_contact, caretaker_name, caretaker_contact, facilities)
SELECT id, 'Block A - Boys Hostel', 'A-204', '2nd Floor', 'East Wing', 
       'Mr. Rajesh Kumar', '+91 98765 43210', 'Mr. Suresh', '+91 98765 43211',
       '["Wi-Fi", "Laundry", "Mess", "Common Room", "24/7 Security", "Gym"]'::jsonb
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1
ON CONFLICT (student_id) DO NOTHING;

-- ============================================================================
-- MESS MENU SEED
-- ============================================================================
INSERT INTO public.mess_menus (hostel_name, day, breakfast, lunch, snacks, dinner) VALUES
  ('Block A - Boys Hostel', 'Monday', 
   '["Idli", "Sambhar", "Chutney", "Coffee"]'::jsonb,
   '["Rice", "Dal Fry", "Paneer Butter Masala", "Roti", "Salad"]'::jsonb,
   '["Samosa", "Tea"]'::jsonb,
   '["Chole Bhature", "Curd", "Sweet"]'::jsonb),
  ('Block A - Boys Hostel', 'Tuesday',
   '["Poha", "Sev", "Banana", "Tea"]'::jsonb,
   '["Jeera Rice", "Rajma", "Mixed Veg", "Roti"]'::jsonb,
   '["Pakora", "Coffee"]'::jsonb,
   '["Veg Biryani", "Raita", "Cucumber Raita"]'::jsonb),
  ('Block A - Boys Hostel', 'Wednesday',
   '["Upma", "Coconut Chutney", "Coffee"]'::jsonb,
   '["Rice", "Sambar", "Aloo Gobi", "Papad", "Buttermilk"]'::jsonb,
   '["Bread Pakora", "Tea"]'::jsonb,
   '["Dosa", "Sambar", "Chutney"]'::jsonb),
  ('Block A - Boys Hostel', 'Thursday',
   '["Paratha", "Curd", "Pickle", "Tea"]'::jsonb,
   '["Rice", "Kadhi Pakora", "Mutter Paneer", "Roti"]'::jsonb,
   '["Vada Pav", "Coffee"]'::jsonb,
   '["Veg Pulao", "Dal Tadka", "Curd"]'::jsonb),
  ('Block A - Boys Hostel', 'Friday',
   '["Aloo Paratha", "Curd", "Lassi"]'::jsonb,
   '["Rice", "Chana Dal", "Mix Veg", "Roti", "Sweet"]'::jsonb,
   '["Dhokla", "Tea"]'::jsonb,
   '["Roti", "Paneer Bhurji", "Dal Makhani"]'::jsonb),
  ('Block A - Boys Hostel', 'Saturday',
   '["Puri", "Chole", "Halwa"]'::jsonb,
   '["Jeera Rice", "Dal Fry", "Kashmiri Dum Aloo"]'::jsonb,
   '["Biscuits", "Coffee"]'::jsonb,
   '["Fried Rice", "Noodles", "Manchurian"]'::jsonb),
  ('Block A - Boys Hostel', 'Sunday',
   '["Masala Dosa", "Sambar", "Chutney"]'::jsonb,
   '["Biryani", "Raita", "Salad", "Ice Cream"]'::jsonb,
   '["Samosa", "Chai"]'::jsonb,
   '["Paneer Tikka", "Naan", "Dal Fry"]'::jsonb);

-- ============================================================================
-- FEE RECORDS SEED
-- ============================================================================
INSERT INTO public.fee_records (student_id, title, total_amount, paid_amount, due_date, status, category)
SELECT id, 'Tuition Fee - Sem 5', 75000.00, 50000.00, CURRENT_DATE + INTERVAL '20 days', 'partial', 'Tuition'
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
INSERT INTO public.fee_records (student_id, title, total_amount, paid_amount, due_date, status, category)
SELECT id, 'Library Fee', 2000.00, 2000.00, CURRENT_DATE - INTERVAL '30 days', 'paid', 'Library'
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
INSERT INTO public.fee_records (student_id, title, total_amount, paid_amount, due_date, status, category)
SELECT id, 'Exam Fee', 3000.00, 0.00, CURRENT_DATE - INTERVAL '5 days', 'overdue', 'Exam'
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
INSERT INTO public.fee_records (student_id, title, total_amount, paid_amount, due_date, status, category)
SELECT id, 'Lab Fee', 5000.00, 5000.00, CURRENT_DATE - INTERVAL '60 days', 'paid', 'Lab'
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;

-- ============================================================================
-- TRANSACTIONS SEED
-- ============================================================================
INSERT INTO public.transactions (student_id, transaction_id, amount, payment_method, status, created_at)
SELECT id, 'TXN' || EXTRACT(EPOCH FROM NOW())::bigint, 2000.00, 'UPI', 'success', NOW() - INTERVAL '30 days'
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
INSERT INTO public.transactions (student_id, transaction_id, amount, payment_method, status, created_at)
SELECT id, 'TXN' || (EXTRACT(EPOCH FROM NOW())::bigint - 1), 5000.00, 'Card', 'success', NOW() - INTERVAL '60 days'
FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;

-- ============================================================================
-- ALUMNI SEED
-- ============================================================================
INSERT INTO public.alumni (name, graduation_year, department, current_company, job_role, location) VALUES
  ('Rahul Sharma', 2020, 'CSE', 'Google', 'Software Engineer', 'Bangalore'),
  ('Priya Singh', 2019, 'IT', 'Microsoft', 'Product Manager', 'Hyderabad'),
  ('Amit Patel', 2021, 'CSE', 'Amazon', 'SDE-2', 'Bangalore'),
  ('Sneha Gupta', 2020, 'ECE', 'Tesla', 'Hardware Engineer', 'California'),
  ('Vikram Kumar', 2018, 'Mechanical', 'Tata Motors', 'Design Engineer', 'Pune'),
  ('Ananya Verma', 2022, 'CSE', 'Flipkart', 'Data Scientist', 'Bangalore'),
  ('Karan Mehta', 2021, 'CSE', 'Uber', 'SDE-1', 'Bangalore'),
  ('Riya Joshi', 2020, 'IT', 'Goldman Sachs', 'Analyst', 'Mumbai');

-- ============================================================================
-- FACULTY RATINGS SEED (anonymous)
-- ============================================================================
INSERT INTO public.faculty_ratings (faculty_name, department, overall_rating, teaching_quality, communication, feedback, is_anonymous)
SELECT 'Dr. Sharma', 'CSE', 5, 5, 4, 'Excellent teaching style, very helpful in labs.', TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.faculty_ratings WHERE faculty_name = 'Dr. Sharma');

INSERT INTO public.faculty_ratings (faculty_name, department, overall_rating, teaching_quality, communication, feedback, is_anonymous)
SELECT 'Prof. Kumar', 'CSE', 4, 4, 5, 'Great at explaining complex database concepts.', TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.faculty_ratings WHERE faculty_name = 'Prof. Kumar');

-- ============================================================================
-- DONE
-- ============================================================================
-- Total: 23 timetable periods, 9 syllabus topics, 8 notes, 5 placements, 
-- 5 internships, 1 resume, 3 polls, 7 mess menus, 4 fee records, 8 alumni
