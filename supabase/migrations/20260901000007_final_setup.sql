-- ============================================================================
-- College Sewa — Complete Setup for Naman Yadav
-- Run this SINGLE script to set up everything
-- ============================================================================

-- Step 1: Check database
SELECT 'Step 1: Checking database...' as status;
SELECT COUNT(*) as users FROM public.users;
SELECT COUNT(*) as students FROM public.students;

-- Step 2: Create user if not exists
-- FK chain: auth.users -> public.users -> public.students
DO $$
DECLARE
  existing_user_id UUID;
  new_user_id UUID;
  auth_user_id UUID;
BEGIN
  SELECT id INTO existing_user_id FROM public.users WHERE email = 'demo@collegesewa.app';
  
  IF existing_user_id IS NOT NULL THEN
    RAISE NOTICE 'Demo user already exists: %', existing_user_id;
  ELSE
    -- Check auth.users first (public.users.id references auth.users.id)
    SELECT id INTO auth_user_id FROM auth.users WHERE email = 'demo@collegesewa.app';
    
    IF auth_user_id IS NULL THEN
      INSERT INTO auth.users (instance_id, id, aud, role, email, encrypted_password,
        email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
      VALUES ('00000000-0000-0000-0000-000000000000', gen_random_uuid(),
        'authenticated', 'authenticated', 'demo@collegesewa.app',
        crypt('demo123', gen_salt('bf')), now(),
        '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now())
      RETURNING id INTO new_user_id;
      RAISE NOTICE 'Created auth user: %', new_user_id;
    ELSE
      new_user_id := auth_user_id;
      RAISE NOTICE 'Reusing existing auth user: %', new_user_id;
    END IF;

    INSERT INTO public.users (id, email, role)
    VALUES (new_user_id, 'demo@collegesewa.app', 'student')
    ON CONFLICT (id) DO NOTHING;
    RAISE NOTICE 'Created user: %', new_user_id;
  END IF;
END $$;

-- Step 3: Create/update student profile
DO $$
DECLARE
  demo_id UUID;
BEGIN
  SELECT id INTO demo_id FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
  
  IF demo_id IS NULL THEN
    RAISE NOTICE 'ERROR: User not created!';
    RETURN;
  END IF;

  INSERT INTO public.students (id, name, roll_number, course, branch, semester, phone, address, blood_group, admission_date)
  VALUES (demo_id, 'Naman Yadav', '24GCEBE044', 'B.Tech', 'Computer Science', 5, '+91 98765 43210', 'New Delhi', 'B+', '2023-07-15')
  ON CONFLICT (id) DO UPDATE SET
    name = 'Naman Yadav',
    roll_number = '24GCEBE044',
    semester = 5,
    branch = 'Computer Science',
    course = 'B.Tech';

  RAISE NOTICE 'Student profile created: Naman Yadav';
END $$;

-- Step 4: Insert subjects
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.subjects LIMIT 1) THEN
    INSERT INTO public.subjects (code, name, semester, branch, credits) VALUES
      ('CS301', 'Data Structures & Algorithms', 3, 'Computer Science', 4),
      ('CS302', 'Operating Systems', 3, 'Computer Science', 4),
      ('CS303', 'Database Management Systems', 4, 'Computer Science', 4),
      ('CS304', 'Computer Networks', 4, 'Computer Science', 3),
      ('MATH301', 'Discrete Mathematics', 3, 'Computer Science', 3);
    RAISE NOTICE 'Inserted 5 subjects';
  ELSE
    RAISE NOTICE 'Subjects exist, skipping';
  END IF;
END $$;

-- Step 5: Insert books
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.books LIMIT 1) THEN
    INSERT INTO public.books (isbn, title, author, category, total_copies, available_copies) VALUES
      ('978-0132350884', 'Clean Code', 'Robert C. Martin', 'Software Engineering', 3, 2),
      ('978-0201633610', 'Design Patterns', 'Gang of Four', 'Software Engineering', 4, 4),
      ('978-0262033848', 'Introduction to Algorithms', 'Cormen et al.', 'Computer Science', 5, 3),
      ('978-0136091813', 'Operating System Concepts', 'Silberschatz et al.', 'Computer Science', 6, 4),
      ('978-0135957059', 'The Pragmatic Programmer', 'Hunt & Thomas', 'Software Engineering', 3, 2);
    RAISE NOTICE 'Inserted 5 books';
  ELSE
    RAISE NOTICE 'Books exist, skipping';
  END IF;
END $$;

-- Step 6: Insert demo data
DO $$
DECLARE
  demo_id UUID;
  cs301_id UUID;
  cs302_id UUID;
  math301_id UUID;
  cs303_id UUID;
  cs304_id UUID;
BEGIN
  SELECT id INTO demo_id FROM public.users WHERE email = 'demo@collegesewa.app' LIMIT 1;
  
  IF demo_id IS NULL THEN
    RAISE NOTICE 'ERROR: Demo user not found!';
    RETURN;
  END IF;

  RAISE NOTICE 'Inserting data for user: %', demo_id;

  -- Get subject IDs
  SELECT id INTO cs301_id FROM public.subjects WHERE code = 'CS301';
  SELECT id INTO cs302_id FROM public.subjects WHERE code = 'CS302';
  SELECT id INTO math301_id FROM public.subjects WHERE code = 'MATH301';
  SELECT id INTO cs303_id FROM public.subjects WHERE code = 'CS303';
  SELECT id INTO cs304_id FROM public.subjects WHERE code = 'CS304';

  -- Notifications
  DELETE FROM public.notifications WHERE user_id = demo_id;
  INSERT INTO public.notifications (user_id, title, message, type, read, created_at) VALUES
    (demo_id, 'Welcome!', 'Your College Sewa account is ready.', 'general', false, NOW()),
    (demo_id, 'Fee Deadline', 'Semester fee due tomorrow!', 'general', false, NOW() - INTERVAL '1 hour'),
    (demo_id, 'Assignment Due', 'DBMS assignment due in 2 days.', 'assignment', false, NOW() - INTERVAL '3 hours'),
    (demo_id, 'Attendance Warning', 'Attendance below 75%!', 'attendance', false, NOW() - INTERVAL '1 day'),
    (demo_id, 'Library Book Due', 'Clean Code due in 4 days.', 'general', true, NOW() - INTERVAL '2 days');
  RAISE NOTICE 'Inserted 5 notifications';

  -- Grades
  DELETE FROM public.grades WHERE student_id = demo_id;
  INSERT INTO public.grades (student_id, subject_id, semester, academic_year, internal_marks, external_marks, total_marks, max_marks, grade, grade_points) VALUES
    (demo_id, cs301_id, 3, '2024-25', 18, 72, 90, 100, 'A+', 10.0),
    (demo_id, cs302_id, 3, '2024-25', 16, 65, 81, 100, 'A', 9.0),
    (demo_id, math301_id, 3, '2024-25', 17, 70, 87, 100, 'A', 9.0),
    (demo_id, cs303_id, 4, '2025-26', 19, 78, 97, 100, 'A+', 10.0),
    (demo_id, cs304_id, 4, '2025-26', 18, 71, 89, 100, 'A+', 10.0);
  RAISE NOTICE 'Inserted 5 grades';

  -- Attendance (14 days, 3 subjects)
  DELETE FROM public.attendance_records WHERE student_id = demo_id;
  FOR i IN 1..14 LOOP
    INSERT INTO public.attendance_records (student_id, subject_id, date, status) VALUES
      (demo_id, cs303_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END),
      (demo_id, cs304_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END),
      (demo_id, math301_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END);
  END LOOP;
  RAISE NOTICE 'Inserted 42 attendance records';

END $$;

-- Step 7: Verification
SELECT '========== RESULTS ==========' as status;
SELECT 'Users:' as table_name, COUNT(*) as count FROM public.users;
SELECT 'Students:' as table_name, COUNT(*) as count FROM public.students;
SELECT 'Notifications:' as table_name, COUNT(*) as count FROM public.notifications;
SELECT 'Grades:' as table_name, COUNT(*) as count FROM public.grades;
SELECT 'Attendance:' as table_name, COUNT(*) as count FROM public.attendance_records;
SELECT 'Books:' as table_name, COUNT(*) as count FROM public.books;
SELECT '========== SUCCESS ==========' as status;
