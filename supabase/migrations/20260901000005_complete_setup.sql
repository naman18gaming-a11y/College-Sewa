-- ============================================================================
-- College Sewa — COMPLETE Setup for Naman Yadav
-- Run this SINGLE script to set up everything
-- ============================================================================

-- Step 1: Check what exists
SELECT 'Checking existing data...' as status;
SELECT COUNT(*) as users_count FROM public.users;
SELECT COUNT(*) as students_count FROM public.students;

-- Step 2: Create auth user (demo@collegesewa.app)
-- Note: This requires the auth.users to be created first via Supabase Dashboard
-- If auth user doesn't exist, create it manually in Supabase > Authentication

-- Step 3: Try to find existing demo user
DO $$
DECLARE
  demo_user_id UUID;
BEGIN
  -- Check if user exists in auth (via users table)
  SELECT id INTO demo_user_id
  FROM public.users
  WHERE email = 'demo@collegesewa.app'
  LIMIT 1;

  IF demo_user_id IS NOT NULL THEN
    RAISE NOTICE 'Found demo user: %', demo_user_id;
  ELSE
    RAISE NOTICE 'Demo user NOT found in users table';
  END IF;
END $$;

-- Step 4: Insert students (if users table is empty, this will fail)
-- We need to manually create a student record

DO $$
DECLARE
  new_student_id UUID;
BEGIN
  -- Check if any user exists
  SELECT id INTO new_student_id FROM public.users LIMIT 1;
  
  IF new_student_id IS NULL THEN
    RAISE NOTICE 'No users found. You need to create auth users first in Supabase Dashboard > Authentication';
    RETURN;
  END IF;

  -- Try to insert or update student
  INSERT INTO public.students (id, name, roll_number, course, branch, semester, phone, email, address, blood_group, admission_date)
  SELECT 
    id, 
    'Naman Yadav', 
    '24GCEBE044', 
    'B.Tech', 
    'Computer Science', 
    5, 
    '+91 98765 43210', 
    'demo@collegesewa.app',
    'New Delhi',
    'B+',
    '2023-07-15'
  FROM public.users 
  WHERE email = 'demo@collegesewa.app'
  ON CONFLICT (id) DO UPDATE SET
    name = 'Naman Yadav',
    roll_number = '24GCEBE044',
    semester = 5,
    branch = 'Computer Science',
    course = 'B.Tech';

  RAISE NOTICE 'Student record created/updated';
END $$;

-- Step 5: Get the demo student ID
DO $$
DECLARE
  demo_id UUID;
BEGIN
  SELECT id INTO demo_id FROM public.users WHERE email = 'demo@collegesewa.app';
  
  IF demo_id IS NULL THEN
    -- Try any user
    SELECT id INTO demo_id FROM public.users LIMIT 1;
    RAISE NOTICE 'Using first available user as demo user';
  END IF;

  IF demo_id IS NOT NULL THEN
    -- Insert notifications
    DELETE FROM public.notifications WHERE user_id = demo_id;
    INSERT INTO public.notifications (user_id, title, message, type, read, created_at) VALUES
      (demo_id, 'Fee Deadline Tomorrow', 'Semester fee payment deadline is tomorrow at 11:59 PM.', 'general', false, NOW() - INTERVAL '1 hour'),
      (demo_id, 'Assignment Due in 2 Days', 'Database Systems assignment on SQL Joins is due in 2 days.', 'assignment', false, NOW() - INTERVAL '3 hours'),
      (demo_id, 'Low Attendance Warning', 'Your Mathematics attendance has dropped below 75%. Attend tomorrow''s class.', 'attendance', false, NOW() - INTERVAL '1 day'),
      (demo_id, 'Library Book Due', 'Clean Code is due in 4 days. Renew or return to avoid fines.', 'general', true, NOW() - INTERVAL '2 days'),
      (demo_id, 'Bus Route Update', 'Route 7 will depart 15 minutes early on Friday.', 'general', true, NOW() - INTERVAL '3 days');
    RAISE NOTICE 'Notifications inserted';

    -- Get subject IDs
    DECLARE
      cs301_id UUID;
      cs302_id UUID;
      math301_id UUID;
      cs303_id UUID;
      cs304_id UUID;
    BEGIN
      SELECT id INTO cs301_id FROM public.subjects WHERE code = 'CS301';
      SELECT id INTO cs302_id FROM public.subjects WHERE code = 'CS302';
      SELECT id INTO math301_id FROM public.subjects WHERE code = 'MATH301';
      SELECT id INTO cs303_id FROM public.subjects WHERE code = 'CS303';
      SELECT id INTO cs304_id FROM public.subjects WHERE code = 'CS304';

      -- Insert grades
      DELETE FROM public.grades WHERE student_id = demo_id;
      INSERT INTO public.grades (student_id, subject_id, semester, academic_year, internal_marks, external_marks, total_marks, max_marks, grade, grade_points) VALUES
        (demo_id, cs301_id, 3, '2024-25', 18, 72, 90, 100, 'A+', 10.0),
        (demo_id, cs302_id, 3, '2024-25', 16, 65, 81, 100, 'A', 9.0),
        (demo_id, math301_id, 3, '2024-25', 17, 70, 87, 100, 'A', 9.0),
        (demo_id, cs303_id, 4, '2025-26', 19, 78, 97, 100, 'A+', 10.0),
        (demo_id, cs304_id, 4, '2025-26', 18, 71, 89, 100, 'A+', 10.0);
      RAISE NOTICE 'Grades inserted';

      -- Insert attendance
      DELETE FROM public.attendance_records WHERE student_id = demo_id;
      FOR i IN 1..14 LOOP
        INSERT INTO public.attendance_records (student_id, subject_id, date, status) VALUES
          (demo_id, cs303_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END),
          (demo_id, cs304_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END),
          (demo_id, math301_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END);
      END LOOP;
      RAISE NOTICE 'Attendance records inserted';
    END;
  ELSE
    RAISE NOTICE 'NO USERS FOUND - Cannot insert data. Create users in Supabase Dashboard > Authentication first.';
  END IF;
END $$;

-- Step 6: Verify
SELECT 'VERIFICATION RESULTS:' as status;
SELECT name, roll_number, semester FROM public.students LIMIT 5;
SELECT COUNT(*) as notifications FROM public.notifications;
SELECT COUNT(*) as grades FROM public.grades;
SELECT COUNT(*) as attendance FROM public.attendance_records;
SELECT COUNT(*) as books FROM public.books;
SELECT COUNT(*) as subjects FROM public.subjects;
