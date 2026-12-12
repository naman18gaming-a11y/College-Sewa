-- ============================================================================
-- College Sewa — Combined Data Setup
-- Description: Single script to populate demo data for Naman Yadav
-- ============================================================================

DO $$
DECLARE
  demo_user_id UUID;
BEGIN
  -- Find demo user (Aarav/Naman's user)
  SELECT id INTO demo_user_id
  FROM public.users
  WHERE email = 'demo@collegesewa.app'
  LIMIT 1;

  IF demo_user_id IS NULL THEN
    RAISE NOTICE 'Demo user not found, skipping data setup';
    RETURN;
  END IF;

  -- Update student profile to Naman Yadav
  UPDATE public.students
  SET 
    name = 'Naman Yadav',
    roll_number = '24GCEBE044',
    semester = 5,
    course = 'B.Tech',
    branch = 'Computer Science',
    address = 'New Delhi',
    phone = '+91 98765 43210',
    blood_group = 'B+'
  WHERE id = demo_user_id;

  RAISE NOTICE 'Updated student profile to Naman Yadav';
END $$;

-- Insert sample notifications
DO $$
DECLARE
  demo_user_id UUID;
BEGIN
  SELECT id INTO demo_user_id
  FROM public.users
  WHERE email = 'demo@collegesewa.app'
  LIMIT 1;

  IF demo_user_id IS NULL THEN RETURN; END IF;

  DELETE FROM public.notifications WHERE user_id = demo_user_id;

  INSERT INTO public.notifications (user_id, title, message, type, read, created_at) VALUES
    (demo_user_id, 'Fee Deadline Tomorrow', 'Semester fee payment deadline is tomorrow at 11:59 PM.', 'general', false, NOW() - INTERVAL '1 hour'),
    (demo_user_id, 'Assignment Due in 2 Days', 'Data Structures assignment on Binary Trees is due in 2 days.', 'assignment', false, NOW() - INTERVAL '3 hours'),
    (demo_user_id, 'Low Attendance Warning', 'Your Mathematics attendance has dropped below 75%.', 'attendance', false, NOW() - INTERVAL '1 day'),
    (demo_user_id, 'Library Book Due', 'Clean Code is due in 4 days. Renew or return to avoid fines.', 'general', true, NOW() - INTERVAL '2 days'),
    (demo_user_id, 'Bus Route Update', 'Route 7 will depart 15 minutes early on Friday.', 'general', true, NOW() - INTERVAL '3 days');

  RAISE NOTICE 'Inserted 5 sample notifications';
END $$;

-- Insert sample grades
DO $$
DECLARE
  demo_user_id UUID;
  cs301_id UUID;
  cs302_id UUID;
  math301_id UUID;
  cs303_id UUID;
  cs304_id UUID;
BEGIN
  SELECT id INTO demo_user_id
  FROM public.users
  WHERE email = 'demo@collegesewa.app'
  LIMIT 1;

  IF demo_user_id IS NULL THEN RETURN; END IF;

  SELECT id INTO cs301_id FROM public.subjects WHERE code = 'CS301';
  SELECT id INTO cs302_id FROM public.subjects WHERE code = 'CS302';
  SELECT id INTO math301_id FROM public.subjects WHERE code = 'MATH301';
  SELECT id INTO cs303_id FROM public.subjects WHERE code = 'CS303';
  SELECT id INTO cs304_id FROM public.subjects WHERE code = 'CS304';

  DELETE FROM public.grades WHERE student_id = demo_user_id;

  INSERT INTO public.grades (student_id, subject_id, semester, academic_year, internal_marks, external_marks, total_marks, max_marks, grade, grade_points) VALUES
    (demo_user_id, cs301_id, 3, '2024-25', 18, 72, 90, 100, 'A+', 10.0),
    (demo_user_id, cs302_id, 3, '2024-25', 16, 65, 81, 100, 'A', 9.0),
    (demo_user_id, math301_id, 3, '2024-25', 17, 70, 87, 100, 'A', 9.0),
    (demo_user_id, cs303_id, 4, '2025-26', 19, 78, 97, 100, 'A+', 10.0),
    (demo_user_id, cs304_id, 4, '2025-26', 18, 71, 89, 100, 'A+', 10.0);

  RAISE NOTICE 'Inserted 5 sample grades';
END $$;

-- Insert sample attendance (14 days, 3 subjects, 85% present)
DO $$
DECLARE
  demo_user_id UUID;
  cs303_id UUID;
  cs304_id UUID;
  math301_id UUID;
  day INT;
  att_status TEXT;
BEGIN
  SELECT id INTO demo_user_id
  FROM public.users
  WHERE email = 'demo@collegesewa.app'
  LIMIT 1;

  IF demo_user_id IS NULL THEN RETURN; END IF;

  SELECT id INTO cs303_id FROM public.subjects WHERE code = 'CS303';
  SELECT id INTO cs304_id FROM public.subjects WHERE code = 'CS304';
  SELECT id INTO math301_id FROM public.subjects WHERE code = 'MATH301';

  DELETE FROM public.attendance_records WHERE student_id = demo_user_id;

  FOR day IN 1..14 LOOP
    CASE
      WHEN (RANDOM() * 100) < 85 THEN att_status := 'present';
      WHEN (RANDOM() * 100) < 95 THEN att_status := 'absent';
      ELSE att_status := 'late';
    END CASE;

    INSERT INTO public.attendance_records (student_id, subject_id, date, status, marked_by) VALUES
      (demo_user_id, cs303_id, CURRENT_DATE - day, att_status, NULL),
      (demo_user_id, cs304_id, CURRENT_DATE - day, att_status, NULL),
      (demo_user_id, math301_id, CURRENT_DATE - day, att_status, NULL);
  END LOOP;

  RAISE NOTICE 'Inserted 42 attendance records';
END $$;

-- Summary
SELECT 'Setup complete!' AS status;
SELECT name, roll_number, semester, branch FROM public.students WHERE id = (SELECT id FROM public.users WHERE email = 'demo@collegesewa.app');
SELECT COUNT(*) AS notification_count FROM public.notifications WHERE user_id = (SELECT id FROM public.users WHERE email = 'demo@collegesewa.app');
SELECT COUNT(*) AS grade_count FROM public.grades WHERE student_id = (SELECT id FROM public.users WHERE email = 'demo@collegesewa.app');
SELECT COUNT(*) AS attendance_count FROM public.attendance_records WHERE student_id = (SELECT id FROM public.users WHERE email = 'demo@collegesewa.app');
