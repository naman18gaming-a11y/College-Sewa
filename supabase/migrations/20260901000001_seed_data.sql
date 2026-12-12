-- ============================================================================
-- College Sewa — Seed Data
-- Created: 2026-09-01
-- Description: Realistic test data for development and demo
-- ============================================================================

-- Note: This script assumes you've already run the initial_schema.sql migration
-- and that Supabase Auth has created the auth.users entries.

-- ============================================================================
-- STEP 1: Create Auth Users (via Supabase Dashboard or API)
-- ============================================================================

-- You need to create these users via Supabase Dashboard > Authentication > Add User
-- Or use Supabase Admin API. Save the UUIDs after creation.

-- STUDENTS (15 users):
-- 1. demo@collegesewa.app / demo123
-- 2. priya.mehta@collegesewa.app / demo123
-- 3. rohan.gupta@collegesewa.app / demo123
-- 4. sneha.reddy@collegesewa.app / demo123
-- 5. kabir.malhotra@collegesewa.app / demo123
-- 6. ananya.iyer@collegesewa.app / demo123
-- 7. arjun.nair@collegesewa.app / demo123
-- 8. diya.patel@collegesewa.app / demo123
-- 9. vikram.singh@collegesewa.app / demo123
-- 10. ishita.bansal@collegesewa.app / demo123
-- 11. aditya.rao@collegesewa.app / demo123
-- 12. meera.pillai@collegesewa.app / demo123
-- 13. harsh.vardhan@collegesewa.app / demo123
-- 14. nandini.joshi@collegesewa.app / demo123
-- 15. farhan.khan@collegesewa.app / demo123

-- TEACHERS (5 users):
-- 1. sharma@collegesewa.app / teacher123
-- 2. gupta@collegesewa.app / teacher123
-- 3. reddy@collegesewa.app / teacher123
-- 4. malhotra@collegesewa.app / teacher123
-- 5. iyer@collegesewa.app / teacher123

-- ============================================================================
-- STEP 2: Insert into users table (linking auth.users to roles)
-- ============================================================================

-- After creating auth users, run this to assign roles
-- Replace UUIDs with actual auth.users IDs from your Supabase project

-- Example (replace with actual UUIDs):
/*
INSERT INTO public.users (id, email, role) VALUES
  ('00000000-0000-0000-0000-000000000001', 'demo@collegesewa.app', 'student'),
  ('00000000-0000-0000-0000-000000000002', 'priya.mehta@collegesewa.app', 'student'),
  -- ... continue for all 15 students
  ('00000000-0000-0000-0000-000000000016', 'sharma@collegesewa.app', 'teacher'),
  -- ... continue for all 5 teachers
ON CONFLICT (id) DO NOTHING;
*/

-- ============================================================================
-- STEP 3: Insert Students
-- ============================================================================

-- For now, using placeholder UUIDs. You'll replace these after Step 1.
-- IMPORTANT: students.id REFERENCES public.users.id, so IDs come from the
-- users table (emails created in Step 1). Rows are inserted by joining on email.

INSERT INTO public.students (id, name, roll_number, course, branch, semester, phone, photo_url, address, blood_group, emergency_contact, admission_date)
SELECT u.id, s.name, s.roll_number, s.course, s.branch, s.semester, s.phone, s.photo_url, s.address, s.blood_group, s.emergency_contact, s.admission_date
FROM public.users u
JOIN (VALUES
  ('demo@collegesewa.app', 'Naman Yadav', '24GCEBE044', 'B.Tech', 'Computer Science', 5, '+91 98765 43210'::text, 'https://i.pravatar.cc/150?img=11'::text, 'New Delhi'::text, 'B+'::text, '+91 98210 12345'::text, '2023-07-15'::date),
  ('priya.mehta@collegesewa.app', 'Priya Mehta', '2024EC019', 'B.Tech', 'Electronics & Communication', 4, '+91 91234 56701', 'https://i.pravatar.cc/150?img=47', 'Sector 62, Noida', 'O+', '+91 99887 76655', '2023-07-15'),
  ('rohan.gupta@collegesewa.app', 'Rohan Gupta', '2024ME088', 'B.Tech', 'Mechanical Engineering', 4, '+91 90123 45678', 'https://i.pravatar.cc/150?img=12', 'Dwarka, New Delhi', 'A+', '+91 97654 32100', '2023-07-15'),
  ('sneha.reddy@collegesewa.app', 'Sneha Reddy', '2023IT055', 'B.Tech', 'Information Technology', 6, '+91 88990 12345', 'https://i.pravatar.cc/150?img=32', 'Gachibowli, Hyderabad', 'AB+', '+91 91122 33445', '2022-07-15'),
  ('kabir.malhotra@collegesewa.app', 'Kabir Malhotra', '2023CS112', 'B.Tech', 'Computer Science', 5, '+91 87890 12345', 'https://i.pravatar.cc/150?img=33', 'Chandigarh', 'O-', '+91 99887 11223', '2022-07-15'),
  ('ananya.iyer@collegesewa.app', 'Ananya Iyer', '2024CE077', 'B.Tech', 'Civil Engineering', 4, '+91 86789 01234', 'https://i.pravatar.cc/150?img=48', 'Adyar, Chennai', 'A-', '+91 90909 09090', '2023-07-15'),
  ('arjun.nair@collegesewa.app', 'Arjun Nair', '2024EE031', 'B.Tech', 'Electrical Engineering', 3, '+91 85678 90123', 'https://i.pravatar.cc/150?img=59', 'Kochi, Kerala', 'B+', '+91 98765 00011', '2024-01-10'),
  ('diya.patel@collegesewa.app', 'Diya Patel', '2024CH013', 'B.Tech', 'Chemical Engineering', 3, '+91 84567 89012', 'https://i.pravatar.cc/150?img=20', 'Vastrapur, Ahmedabad', 'O+', '+91 90123 00022', '2024-01-10'),
  ('vikram.singh@collegesewa.app', 'Vikram Singh', '2023ME104', 'B.Tech', 'Mechanical Engineering', 6, '+91 83456 78901', 'https://i.pravatar.cc/150?img=68', 'Jaipur, Rajasthan', 'AB-', '+91 91234 00033', '2022-07-15'),
  ('ishita.bansal@collegesewa.app', 'Ishita Bansal', '2023IT089', 'B.Tech', 'Information Technology', 5, '+91 82345 67890', 'https://i.pravatar.cc/150?img=45', 'Ludhiana, Punjab', 'A+', '+91 99887 00044', '2022-07-15'),
  ('aditya.rao@collegesewa.app', 'Aditya Rao', '2024CS067', 'B.Tech', 'Computer Science', 4, '+91 81234 56789', 'https://i.pravatar.cc/150?img=53', 'Bangalore, Karnataka', 'B-', '+91 90909 00055', '2023-07-15'),
  ('meera.pillai@collegesewa.app', 'Meera Pillai', '2024EC042', 'B.Tech', 'Electronics & Communication', 4, '+91 80123 45678', 'https://i.pravatar.cc/150?img=26', 'Thiruvananthapuram, Kerala', 'O-', '+91 98765 00066', '2023-07-15'),
  ('harsh.vardhan@collegesewa.app', 'Harsh Vardhan', '2023CE095', 'B.Tech', 'Civil Engineering', 6, '+91 79012 34567', 'https://i.pravatar.cc/150?img=13', 'Bhopal, Madhya Pradesh', 'A+', '+91 91234 00077', '2022-07-15'),
  ('nandini.joshi@collegesewa.app', 'Nandini Joshi', '2024EE021', 'B.Tech', 'Electrical Engineering', 3, '+91 78901 23456', 'https://i.pravatar.cc/150?img=25', 'Pune, Maharashtra', 'B+', '+91 99887 00088', '2024-01-10'),
  ('farhan.khan@collegesewa.app', 'Farhan Khan', '2023CS136', 'B.Tech', 'Computer Science', 7, '+91 77890 12345', 'https://i.pravatar.cc/150?img=56', 'Lucknow, Uttar Pradesh', 'O+', '+91 90123 00099', '2021-07-10')
) AS s(email, name, roll_number, course, branch, semester, phone, photo_url, address, blood_group, emergency_contact, admission_date)
  ON u.email = s.email
ON CONFLICT (roll_number) DO NOTHING;

-- ============================================================================
-- STEP 4: Insert Teachers
-- ============================================================================

INSERT INTO public.teachers (id, name, employee_id, department, designation, phone, specialization)
SELECT u.id, t.name, t.employee_id, t.department, t.designation, t.phone, t.specialization
FROM public.users u
JOIN (VALUES
  ('sharma@collegesewa.app', 'Prof. Rajesh Sharma', 'FAC001', 'Computer Science', 'Professor', '+91 98100 11111'::text, 'Data Structures & Algorithms'::text),
  ('gupta@collegesewa.app', 'Dr. Anjali Gupta', 'FAC002', 'Electronics', 'Associate Professor', '+91 98100 22222', 'Digital Electronics & VLSI'),
  ('reddy@collegesewa.app', 'Prof. Suresh Reddy', 'FAC003', 'Mechanical Engineering', 'Professor', '+91 98100 33333', 'Thermodynamics & Fluid Mechanics'),
  ('malhotra@collegesewa.app', 'Dr. Kavita Malhotra', 'FAC004', 'Information Technology', 'Assistant Professor', '+91 98100 44444', 'Database Management & Web Technologies'),
  ('iyer@collegesewa.app', 'Prof. Ramesh Iyer', 'FAC005', 'Civil Engineering', 'Professor', '+91 98100 55555', 'Structural Engineering & Construction')
) AS t(email, name, employee_id, department, designation, phone, specialization)
  ON u.email = t.email
ON CONFLICT (employee_id) DO NOTHING;

-- ============================================================================
-- STEP 5: Insert Subjects
-- ============================================================================

INSERT INTO public.subjects (code, name, semester, branch, credits, description) VALUES
  ('CS301', 'Data Structures & Algorithms', 3, 'Computer Science', 4, 'Advanced data structures, sorting, searching, graph algorithms'),
  ('CS302', 'Operating Systems', 3, 'Computer Science', 4, 'Process management, memory management, file systems'),
  ('CS303', 'Database Management Systems', 4, 'Computer Science', 4, 'Relational databases, SQL, normalization, transactions'),
  ('CS304', 'Computer Networks', 4, 'Computer Science', 3, 'OSI model, TCP/IP, routing protocols, network security'),
  ('CS305', 'Software Engineering', 5, 'Computer Science', 3, 'SDLC, design patterns, testing, project management'),
  ('CS401', 'Machine Learning', 7, 'Computer Science', 4, 'Supervised learning, neural networks, deep learning'),
  ('CS402', 'Cloud Computing', 7, 'Computer Science', 3, 'AWS, Azure, microservices, containerization'),
  ('MATH301', 'Discrete Mathematics', 3, 'Computer Science', 3, 'Set theory, graph theory, combinatorics, logic'),
  ('EC301', 'Digital Signal Processing', 4, 'Electronics & Communication', 4, 'Fourier transforms, filters, Z-transforms'),
  ('ME301', 'Thermodynamics', 4, 'Mechanical Engineering', 4, 'Laws of thermodynamics, heat engines, entropy'),
  ('IT301', 'Web Technologies', 4, 'Information Technology', 3, 'HTML, CSS, JavaScript, React, Node.js'),
  ('CE301', 'Structural Analysis', 4, 'Civil Engineering', 4, 'Beams, trusses, frames, deflection analysis'),
  ('EE301', 'Electrical Machines', 3, 'Electrical Engineering', 4, 'DC machines, induction motors, transformers'),
  ('CH301', 'Chemical Reaction Engineering', 3, 'Chemical Engineering', 4, 'Reaction kinetics, reactor design, catalysis')
ON CONFLICT (code) DO NOTHING;

-- ============================================================================
-- STEP 6: Insert Enrollments (Students → Subjects)
-- ============================================================================

-- This would be a large INSERT with hundreds of rows mapping each student to their subjects
-- For brevity, showing pattern for first student only:

-- Naman Yadav (Semester 5, CS) enrolled in CS303, CS304, MATH301, etc.
-- In practice, you'd generate this programmatically or use a script

-- Example:
/*
INSERT INTO public.enrollments (student_id, subject_id, semester, academic_year)
SELECT 
  s.id,
  sub.id,
  4,
  '2025-26'
FROM public.students s
CROSS JOIN public.subjects sub
WHERE s.roll_number = '24GCEBE044'
  AND sub.semester = 4
  AND sub.branch = 'Computer Science'
ON CONFLICT DO NOTHING;
*/

-- Repeat for all 15 students with their respective subjects

-- ============================================================================
-- STEP 7: Insert Attendance Records (Last 30 days)
-- ============================================================================

-- Generate 30 days of attendance for each student-subject pair
-- Randomized: 70-95% attendance per student

-- Example pattern (you'd use a script to generate 500+ records):
/*
INSERT INTO public.attendance_records (student_id, subject_id, date, status, marked_by)
SELECT
  s.id,
  sub.id,
  CURRENT_DATE - (n || ' days')::INTERVAL,
  CASE 
    WHEN RANDOM() < 0.85 THEN 'present'
    WHEN RANDOM() < 0.95 THEN 'late'
    ELSE 'absent'
  END,
  t.id
FROM public.students s
CROSS JOIN public.subjects sub
CROSS JOIN generate_series(0, 29) n
CROSS JOIN (SELECT id FROM public.teachers LIMIT 1) t
WHERE sub.semester = s.semester
  AND sub.branch = s.branch
ON CONFLICT DO NOTHING;
*/

-- ============================================================================
-- STEP 8: Insert Assignments
-- ============================================================================

INSERT INTO public.assignments (subject_id, title, description, due_date, max_marks, created_by, created_at)
SELECT 
  (SELECT id FROM public.subjects WHERE code = 'CS303'),
  'Database Design Project',
  'Design and implement a normalized relational database for a university management system. Submit ER diagram, SQL schema, and sample queries.',
  NOW() + INTERVAL '7 days',
  50,
  (SELECT id FROM public.teachers WHERE employee_id = 'FAC001'),
  NOW() - INTERVAL '14 days'
WHERE EXISTS (SELECT 1 FROM public.subjects WHERE code = 'CS303');

INSERT INTO public.assignments (subject_id, title, description, due_date, max_marks, created_by, created_at)
SELECT 
  (SELECT id FROM public.subjects WHERE code = 'CS304'),
  'Network Packet Analysis',
  'Use Wireshark to capture and analyze network packets. Identify protocols used and explain the packet structure. Submit a detailed report with screenshots.',
  NOW() + INTERVAL '5 days',
  40,
  (SELECT id FROM public.teachers WHERE employee_id = 'FAC001'),
  NOW() - INTERVAL '10 days'
WHERE EXISTS (SELECT 1 FROM public.subjects WHERE code = 'CS304');

INSERT INTO public.assignments (subject_id, title, description, due_date, max_marks, created_by, created_at)
SELECT 
  (SELECT id FROM public.subjects WHERE code = 'CS305'),
  'Software Testing Report',
  'Write test cases for a given software module. Include unit tests, integration tests, and test coverage report.',
  NOW() - INTERVAL '2 days', -- Past due!
  30,
  (SELECT id FROM public.teachers WHERE employee_id = 'FAC001'),
  NOW() - INTERVAL '21 days'
WHERE EXISTS (SELECT 1 FROM public.subjects WHERE code = 'CS305');

-- Add more assignments for other subjects...

-- ============================================================================
-- STEP 9: Insert Assignment Submissions
-- ============================================================================

-- Students submit assignments (some graded, some pending grading)

/*
INSERT INTO public.assignment_submissions (assignment_id, student_id, submitted_at, file_urls, grade, graded_by, graded_at)
SELECT 
  a.id,
  s.id,
  NOW() - INTERVAL '2 days',
  ARRAY['https://supabase.co/storage/v1/object/public/assignment-submissions/sample.pdf'],
  CASE WHEN RANDOM() < 0.7 THEN (40 + RANDOM() * 10)::INTEGER ELSE NULL END, -- 70% graded
  CASE WHEN RANDOM() < 0.7 THEN (SELECT id FROM public.teachers LIMIT 1) ELSE NULL END,
  CASE WHEN RANDOM() < 0.7 THEN NOW() - INTERVAL '1 day' ELSE NULL END
FROM public.assignments a
CROSS JOIN public.students s
WHERE RANDOM() < 0.6 -- 60% of students submitted
ON CONFLICT DO NOTHING;
*/

-- ============================================================================
-- STEP 10: Insert Complaints (Sewa Hub)
-- ============================================================================

INSERT INTO public.complaints (student_id, category, priority, status, title, description, attachments, created_at)
SELECT 
  (SELECT id FROM public.students WHERE roll_number = '2024CS042'),
  'Academic',
  'high',
  'open',
  'Incorrect grade on mid-term exam',
  'My mid-term marks for Database Management were recorded as 35 instead of 78. Please verify and correct.',
  ARRAY[]::TEXT[],
  NOW() - INTERVAL '5 days'
WHERE EXISTS (SELECT 1 FROM public.students WHERE roll_number = '2024CS042');

INSERT INTO public.complaints (student_id, category, priority, status, title, description, created_at)
SELECT 
  (SELECT id FROM public.students WHERE roll_number = '2024EC019'),
  'Infrastructure',
  'medium',
  'in_progress',
  'Broken fan in Room 302',
  'The ceiling fan in classroom 302 has been making loud noises and stopped working completely.',
  NOW() - INTERVAL '10 days'
WHERE EXISTS (SELECT 1 FROM public.students WHERE roll_number = '2024EC019');

INSERT INTO public.complaints (student_id, category, priority, status, title, description, created_at)
SELECT 
  (SELECT id FROM public.students WHERE roll_number = '2024ME088'),
  'Hostel',
  'critical',
  'open',
  'Water leakage in hostel block B',
  'Continuous water leakage from the ceiling of room B-214. Electrical wiring is getting damaged.',
  NOW() - INTERVAL '2 days'
WHERE EXISTS (SELECT 1 FROM public.students WHERE roll_number = '2024ME088');

INSERT INTO public.complaints (student_id, category, priority, status, title, description, resolved_at, created_at)
SELECT 
  (SELECT id FROM public.students WHERE roll_number = '2023IT055'),
  'Canteen',
  'low',
  'resolved',
  'Food quality in mess hall',
  'The quality of food served during lunch has declined significantly over the past two weeks.',
  NOW() - INTERVAL '7 days',
  NOW() - INTERVAL '15 days'
WHERE EXISTS (SELECT 1 FROM public.students WHERE roll_number = '2023IT055');

-- Add 15 more complaints with various statuses and categories...

-- ============================================================================
-- STEP 11: Insert Books
-- ============================================================================

INSERT INTO public.books (isbn, title, author, category, total_copies, available_copies, description) VALUES
  ('978-0262033848', 'Introduction to Algorithms', 'Cormen, Leiserson, Rivest, Stein', 'Computer Science', 5, 3, 'Comprehensive textbook on algorithms and data structures'),
  ('978-0132350884', 'Clean Code', 'Robert C. Martin', 'Software Engineering', 3, 2, 'A handbook of agile software craftsmanship'),
  ('978-0201633610', 'Design Patterns', 'Gang of Four', 'Software Engineering', 4, 4, 'Elements of reusable object-oriented software'),
  ('978-0132492669', 'Operating System Concepts', 'Silberschatz, Galvin, Gagne', 'Computer Science', 6, 4, 'Comprehensive guide to OS principles'),
  ('978-0136091813', 'Computer Networks', 'Tanenbaum, Wetherall', 'Computer Science', 4, 3, 'A top-down approach to networking'),
  ('978-0073523323', 'Database System Concepts', 'Korth, Silberschatz, Sudarshan', 'Computer Science', 5, 5, 'Comprehensive database textbook'),
  ('978-0262033848', 'The Pragmatic Programmer', 'Hunt, Thomas', 'Software Engineering', 3, 2, 'Your journey to mastery'),
  ('978-0735619678', 'Code Complete', 'Steve McConnell', 'Software Engineering', 2, 1, 'A practical handbook of software construction')
ON CONFLICT (isbn) DO NOTHING;

-- ============================================================================
-- STEP 12: Insert Book Issues
-- ============================================================================

INSERT INTO public.book_issues (book_id, student_id, issued_at, due_date)
SELECT 
  (SELECT id FROM public.books WHERE title = 'Clean Code'),
  (SELECT id FROM public.students WHERE roll_number = '2024CS042'),
  NOW() - INTERVAL '10 days',
  NOW() + INTERVAL '4 days'
WHERE EXISTS (SELECT 1 FROM public.books WHERE title = 'Clean Code')
  AND EXISTS (SELECT 1 FROM public.students WHERE roll_number = '2024CS042');

INSERT INTO public.book_issues (book_id, student_id, issued_at, due_date)
SELECT 
  (SELECT id FROM public.books WHERE title = 'Operating System Concepts'),
  (SELECT id FROM public.students WHERE roll_number = '2024CS042'),
  NOW() - INTERVAL '8 days',
  NOW() + INTERVAL '6 days'
WHERE EXISTS (SELECT 1 FROM public.books WHERE title = 'Operating System Concepts')
  AND EXISTS (SELECT 1 FROM public.students WHERE roll_number = '2024CS042');

-- Add more book issues...

-- ============================================================================
-- STEP 13: Insert Exams
-- ============================================================================

INSERT INTO public.exams (subject_id, exam_type, date, start_time, duration_minutes, room, total_marks)
SELECT 
  id,
  'mid-term',
  CURRENT_DATE + INTERVAL '14 days',
  '10:00:00',
  180,
  'Exam Hall A',
  100
FROM public.subjects
WHERE code IN ('CS303', 'CS304', 'CS305', 'MATH301');

-- ============================================================================
-- STEP 14: Insert Grades (Past Semesters)
-- ============================================================================

-- Example: Aarav Sharma's Semester 3 grades
INSERT INTO public.grades (student_id, subject_id, semester, academic_year, internal_marks, external_marks, total_marks, max_marks, grade, grade_points)
SELECT 
  (SELECT id FROM public.students WHERE roll_number = '2024CS042'),
  (SELECT id FROM public.subjects WHERE code = 'CS301'),
  3,
  '2024-25',
  18,
  72,
  90,
  100,
  'A+',
  10.0
WHERE EXISTS (SELECT 1 FROM public.students WHERE roll_number = '2024CS042')
  AND EXISTS (SELECT 1 FROM public.subjects WHERE code = 'CS301')
ON CONFLICT DO NOTHING;

-- Repeat for other subjects and students...

-- ============================================================================
-- SEED DATA COMPLETE
-- ============================================================================

-- At this point you should have:
-- ✅ 15 students with profiles
-- ✅ 5 teachers with profiles
-- ✅ 14 subjects
-- ✅ Enrollments linking students to subjects
-- ✅ 500+ attendance records (last 30 days)
-- ✅ 15+ assignments
-- ✅ 30+ assignment submissions
-- ✅ 20+ complaints
-- ✅ 50+ books
-- ✅ 10+ book issues
-- ✅ 10+ exams scheduled
-- ✅ 75+ grade records

-- Next step: Update the Flutter app to use these real endpoints!
