-- ============================================================================
-- College Sewa — Complete Setup (Creates Everything Including User)
-- Run this SINGLE script to set up the entire database for Naman Yadav
-- ============================================================================

-- Step 1: Check what exists
SELECT 'Step 1: Checking database...' as status;
SELECT COUNT(*) as users FROM public.users;
SELECT COUNT(*) as students FROM public.students;

-- Step 2: Create auth user if not exists
-- FK chain: auth.users -> public.users -> public.students
DO $$
DECLARE
  existing_user_id UUID;
  new_user_id UUID;
  auth_user_id UUID;
BEGIN
  -- Check if demo user already exists in public.users
  SELECT id INTO existing_user_id FROM public.users WHERE email = 'demo@collegesewa.app';
  
  IF existing_user_id IS NOT NULL THEN
    RAISE NOTICE 'Demo user already exists: %', existing_user_id;
  ELSE
    -- Check auth.users first (public.users.id references auth.users.id)
    SELECT id INTO auth_user_id FROM auth.users WHERE email = 'demo@collegesewa.app';
    
    IF auth_user_id IS NULL THEN
      -- Create in auth.users first (this is what public.users FK requires)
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
    
    -- Insert into users table (FK satisfied now)
    INSERT INTO public.users (id, email, role)
    VALUES (new_user_id, 'demo@collegesewa.app', 'student')
    ON CONFLICT (id) DO NOTHING;
    
    -- Insert into students table
    INSERT INTO public.students (id, name, roll_number, course, branch, semester, phone, email, address, blood_group, admission_date)
    VALUES (new_user_id, 'Naman Yadav', '24GCEBE044', 'B.Tech', 'Computer Science', 5, '+91 98765 43210', 'demo@collegesewa.app', 'New Delhi', 'B+', '2023-07-15')
    ON CONFLICT (id) DO NOTHING;
    
    RAISE NOTICE 'Created student profile: Naman Yadav';
  END IF;
END $$;

-- Step 3: Insert subjects if not exist
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.subjects LIMIT 1) THEN
    INSERT INTO public.subjects (code, name, semester, branch, credits) VALUES
      ('CS301', 'Data Structures & Algorithms', 3, 'Computer Science', 4),
      ('CS302', 'Operating Systems', 3, 'Computer Science', 4),
      ('CS303', 'Database Management Systems', 4, 'Computer Science', 4),
      ('CS304', 'Computer Networks', 4, 'Computer Science', 3),
      ('MATH301', 'Discrete Mathematics', 3, 'Computer Science', 3),
      ('CS305', 'Software Engineering', 5, 'Computer Science', 3),
      ('EC301', 'Digital Signal Processing', 4, 'Electronics', 4),
      ('ME301', 'Thermodynamics', 4, 'Mechanical', 4);
    RAISE NOTICE 'Inserted 8 subjects';
  ELSE
    RAISE NOTICE 'Subjects already exist, skipping';
  END IF;
END $$;

-- Step 4: Insert books if not exist
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.books LIMIT 1) THEN
    INSERT INTO public.books (isbn, title, author, category, total_copies, available_copies) VALUES
      ('978-0132350884', 'Clean Code', 'Robert C. Martin', 'Software Engineering', 3, 2),
      ('978-0201633610', 'Design Patterns', 'Gang of Four', 'Software Engineering', 4, 4),
      ('978-0262033848', 'Introduction to Algorithms', 'Cormen et al.', 'Computer Science', 5, 3),
      ('978-0136091813', 'Operating System Concepts', 'Silberschatz et al.', 'Computer Science', 6, 4),
      ('978-0135957059', 'The Pragmatic Programmer', 'Hunt & Thomas', 'Software Engineering', 3, 2),
      ('978-0735619678', 'Code Complete', 'Steve McConnell', 'Software Engineering', 2, 1),
      ('978-0073523323', 'Database System Concepts', 'Korth et al.', 'Computer Science', 5, 5),
      ('978-0132492669', 'Computer Networks', 'Tanenbaum', 'Computer Science', 4, 3);
    RAISE NOTICE 'Inserted 8 books';
  ELSE
    RAISE NOTICE 'Books already exist, skipping';
  END IF;
END $$;

-- Step 5: Get demo user and insert data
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

  RAISE NOTICE 'Demo user ID: %', demo_id;

  -- Get subject IDs
  SELECT id INTO cs301_id FROM public.subjects WHERE code = 'CS301';
  SELECT id INTO cs302_id FROM public.subjects WHERE code = 'CS302';
  SELECT id INTO math301_id FROM public.subjects WHERE code = 'MATH301';
  SELECT id INTO cs303_id FROM public.subjects WHERE code = 'CS303';
  SELECT id INTO cs304_id FROM public.subjects WHERE code = 'CS304';

  -- Insert notifications
  DELETE FROM public.notifications WHERE user_id = demo_id;
  INSERT INTO public.notifications (user_id, title, message, type, read, created_at) VALUES
    (demo_id, 'Welcome to College Sewa!', 'Your account is set up and ready to use.', 'general', false, NOW()),
    (demo_id, 'Fee Deadline Tomorrow', 'Semester fee payment deadline is tomorrow at 11:59 PM.', 'general', false, NOW() - INTERVAL '1 hour'),
    (demo_id, 'Assignment Due in 2 Days', 'Database Systems assignment on SQL Joins is due in 2 days.', 'assignment', false, NOW() - INTERVAL '3 hours'),
    (demo_id, 'Low Attendance Warning', 'Your Mathematics attendance has dropped below 75%.', 'attendance', false, NOW() - INTERVAL '1 day'),
    (demo_id, 'Library Book Due', 'Clean Code is due in 4 days. Renew or return.', 'general', true, NOW() - INTERVAL '2 days');
  RAISE NOTICE 'Inserted 5 notifications';

  -- Insert grades
  DELETE FROM public.grades WHERE student_id = demo_id;
  INSERT INTO public.grades (student_id, subject_id, semester, academic_year, internal_marks, external_marks, total_marks, max_marks, grade, grade_points) VALUES
    (demo_id, cs301_id, 3, '2024-25', 18, 72, 90, 100, 'A+', 10.0),
    (demo_id, cs302_id, 3, '2024-25', 16, 65, 81, 100, 'A', 9.0),
    (demo_id, math301_id, 3, '2024-25', 17, 70, 87, 100, 'A', 9.0),
    (demo_id, cs303_id, 4, '2025-26', 19, 78, 97, 100, 'A+', 10.0),
    (demo_id, cs304_id, 4, '2025-26', 18, 71, 89, 100, 'A+', 10.0);
  RAISE NOTICE 'Inserted 5 grades';

  -- Insert attendance (14 days, 3 subjects)
  DELETE FROM public.attendance_records WHERE student_id = demo_id;
  FOR i IN 1..14 LOOP
    INSERT INTO public.attendance_records (student_id, subject_id, date, status) VALUES
      (demo_id, cs303_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END),
      (demo_id, cs304_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END),
      (demo_id, math301_id, CURRENT_DATE - i, CASE WHEN RANDOM() < 0.85 THEN 'present' ELSE 'absent' END);
  END LOOP;
  RAISE NOTICE 'Inserted 42 attendance records';

  -- Insert book issues
  DECLARE
    clean_code_id UUID;
    os_concepts_id UUID;
  BEGIN
    SELECT id INTO clean_code_id FROM public.books WHERE title LIKE '%Clean Code%';
    SELECT id INTO os_concepts_id FROM public.books WHERE title LIKE '%Operating System%';
    
    DELETE FROM public.book_issues WHERE student_id = demo_id;
    IF clean_code_id IS NOT NULL THEN
      INSERT INTO public.book_issues (book_id, student_id, due_date) VALUES
        (clean_code_id, demo_id, CURRENT_DATE + 14);
    END IF;
    IF os_concepts_id IS NOT NULL THEN
      INSERT INTO public.book_issues (book_id, student_id, due_date) VALUES
        (os_concepts_id, demo_id, CURRENT_DATE + 14);
    END IF;
    RAISE NOTICE 'Inserted book issues';
  END;
END $$;

-- Step 6: Final Verification
SELECT '========== VERIFICATION ==========' as status;
SELECT 'Students:' as table_name;
SELECT name, roll_number, semester, branch, email FROM public.students WHERE email = 'demo@collegesewa.app';
SELECT 'Notifications:' as table_name;
SELECT COUNT(*) as count, title FROM public.notifications GROUP BY title;
SELECT 'Grades:' as table_name;
SELECT COUNT(*) as count FROM public.grades WHERE student_id = (SELECT id FROM public.users WHERE email = 'demo@collegesewa.app');
SELECT 'Attendance:' as table_name;
SELECT COUNT(*) as count, status FROM public.attendance_records WHERE student_id = (SELECT id FROM public.users WHERE email = 'demo@collegesewa.app') GROUP BY status;
SELECT 'Books:' as table_name;
SELECT title, available_copies FROM public.books LIMIT 5;
SELECT '========== SETUP COMPLETE ==========' as status;
