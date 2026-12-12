-- ============================================================================
-- College Sewa — Sample Notifications
-- Description: Add demo notifications for the demo student user
-- ============================================================================

-- First, get the demo user's UUID (Aarav Sharma / demo@collegesewa.app)
-- The ID was created during setup; insert notifications for that user.

DO $$
DECLARE
  demo_user_id UUID;
  user_count INT;
BEGIN
  -- Find the demo user's ID.
  SELECT id INTO demo_user_id
  FROM public.users
  WHERE email = 'demo@collegesewa.app'
  LIMIT 1;

  IF demo_user_id IS NULL THEN
    RAISE NOTICE 'Demo user not found, skipping notifications';
    RETURN;
  END IF;

  -- Check if notifications already exist for this user.
  SELECT COUNT(*) INTO user_count
  FROM public.notifications
  WHERE user_id = demo_user_id;

  IF user_count > 0 THEN
    RAISE NOTICE 'Demo user already has notifications, skipping';
    RETURN;
  END IF;

  -- Insert sample notifications.
  INSERT INTO public.notifications (user_id, title, message, type, read, created_at) VALUES
    (demo_user_id, 'Fee Deadline Tomorrow', 'Semester fee payment deadline is tomorrow at 11:59 PM. Pay now to avoid late fees.', 'general', false, NOW() - INTERVAL '1 hour'),
    (demo_user_id, 'Assignment Due in 2 Days', 'Data Structures assignment #3 on Binary Trees is due in 2 days.', 'assignment', false, NOW() - INTERVAL '3 hours'),
    (demo_user_id, 'Low Attendance Warning', 'Your Mathematics attendance has dropped below 75%. Attend tomorrow''s class to recover.', 'attendance', false, NOW() - INTERVAL '1 day'),
    (demo_user_id, 'Library Book Due', 'Clean Code is due in 4 days. Renew or return to avoid fines.', 'general', true, NOW() - INTERVAL '2 days'),
    (demo_user_id, 'Bus Route Update', 'Route 7 (Block B) will depart 15 minutes early on Friday due to traffic.', 'general', true, NOW() - INTERVAL '3 days');

  RAISE NOTICE 'Inserted 5 sample notifications for demo user';
END $$;

-- Also insert grades for the demo user so the CGPA calculator has data.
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

  IF demo_user_id IS NULL THEN
    RAISE NOTICE 'Demo user not found, skipping grades';
    RETURN;
  END IF;

  SELECT id INTO cs301_id FROM public.subjects WHERE code = 'CS301';
  SELECT id INTO cs302_id FROM public.subjects WHERE code = 'CS302';
  SELECT id INTO math301_id FROM public.subjects WHERE code = 'MATH301';
  SELECT id INTO cs303_id FROM public.subjects WHERE code = 'CS303';
  SELECT id INTO cs304_id FROM public.subjects WHERE code = 'CS304';

  -- Check if grades already exist.
  IF EXISTS (SELECT 1 FROM public.grades WHERE student_id = demo_user_id) THEN
    RAISE NOTICE 'Demo user already has grades, skipping';
    RETURN;
  END IF;

  -- Semester 3 grades
  INSERT INTO public.grades (student_id, subject_id, semester, academic_year, internal_marks, external_marks, total_marks, max_marks, grade, grade_points) VALUES
    (demo_user_id, cs301_id, 3, '2024-25', 18, 72, 90, 100, 'A+', 10.0),
    (demo_user_id, cs302_id, 3, '2024-25', 16, 65, 81, 100, 'A', 9.0),
    (demo_user_id, math301_id, 3, '2024-25', 17, 70, 87, 100, 'A', 9.0);

  -- Semester 4 grades (current)
  INSERT INTO public.grades (student_id, subject_id, semester, academic_year, internal_marks, external_marks, total_marks, max_marks, grade, grade_points) VALUES
    (demo_user_id, cs303_id, 4, '2025-26', 19, 78, 97, 100, 'A+', 10.0),
    (demo_user_id, cs304_id, 4, '2025-26', 18, 71, 89, 100, 'A+', 10.0);

  RAISE NOTICE 'Inserted 5 sample grades for demo user';
END $$;

-- Add attendance records for the demo user (last 14 days, ~85% attendance).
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

  IF demo_user_id IS NULL THEN
    RETURN;
  END IF;

  SELECT id INTO cs303_id FROM public.subjects WHERE code = 'CS303';
  SELECT id INTO cs304_id FROM public.subjects WHERE code = 'CS304';
  SELECT id INTO math301_id FROM public.subjects WHERE code = 'MATH301';

  -- Check if attendance already exists.
  IF EXISTS (SELECT 1 FROM public.attendance_records WHERE student_id = demo_user_id LIMIT 1) THEN
    RAISE NOTICE 'Demo user already has attendance, skipping';
    RETURN;
  END IF;

  -- Insert attendance for last 14 days, 2 subjects, ~85% present.
  FOR day IN 1..14 LOOP
    -- 85% chance present, 10% absent, 5% late
    CASE
      WHEN (RANDOM() * 100) < 85 THEN att_status := 'present';
      WHEN (RANDOM() * 100) < 95 THEN att_status := 'absent';
      ELSE att_status := 'late';
    END CASE;

    INSERT INTO public.attendance_records (student_id, subject_id, date, status, marked_by)
    VALUES
      (demo_user_id, cs303_id, CURRENT_DATE - day, att_status, NULL),
      (demo_user_id, cs304_id, CURRENT_DATE - day, att_status, NULL),
      (demo_user_id, math301_id, CURRENT_DATE - day, att_status, NULL);
  END LOOP;

  RAISE NOTICE 'Inserted 42 attendance records (14 days x 3 subjects) for demo user';
END $$;
