-- ============================================================================
-- College Sewa — Database Functions
-- Created: 2026-09-01
-- Description: Helper functions for atomic operations
-- ============================================================================

-- Function to atomically decrement a book's available copies.
-- Returns the new available count.
CREATE OR REPLACE FUNCTION decrement_book_copies(book_id_param UUID)
RETURNS INTEGER AS $$
DECLARE
  new_available INTEGER;
BEGIN
  UPDATE public.books
  SET available_copies = available_copies - 1
  WHERE id = book_id_param
    AND available_copies > 0
  RETURNING available_copies INTO new_available;

  IF new_available IS NULL THEN
    RAISE EXCEPTION 'No available copies for book %', book_id_param;
  END IF;

  RETURN new_available;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to atomically increment a book's available copies.
-- Returns the new available count.
CREATE OR REPLACE FUNCTION increment_book_copies(book_id_param UUID)
RETURNS INTEGER AS $$
DECLARE
  new_available INTEGER;
BEGIN
  UPDATE public.books
  SET available_copies = LEAST(available_copies + 1, total_copies)
  WHERE id = book_id_param
  RETURNING available_copies INTO new_available;

  IF new_available IS NULL THEN
    RAISE EXCEPTION 'Book % not found', book_id_param;
  END IF;

  RETURN new_available;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to calculate fine for an overdue book.
-- ₹2 per day past the due date (configurable).
CREATE OR REPLACE FUNCTION calculate_overdue_fine(issue_id_param UUID)
RETURNS DECIMAL(10, 2) AS $$
DECLARE
  issue_record RECORD;
  days_overdue INTEGER;
  fine DECIMAL(10, 2);
BEGIN
  SELECT due_date, returned_at
  INTO issue_record
  FROM public.book_issues
  WHERE id = issue_id_param;

  IF issue_record IS NULL THEN
    RETURN 0;
  END IF;

  -- Use returned_at if set, else now
  IF issue_record.returned_at IS NOT NULL THEN
    days_overdue := GREATEST(0, (issue_record.returned_at::date - issue_record.due_date::date));
  ELSE
    days_overdue := GREATEST(0, (CURRENT_DATE - issue_record.due_date::date));
  END IF;

  fine := days_overdue * 2.0; -- ₹2 per day
  RETURN fine;
END;
$$ LANGUAGE plpgsql STABLE;

-- Function to get overall attendance percentage for a student.
CREATE OR REPLACE FUNCTION get_student_attendance_percentage(student_id_param UUID)
RETURNS DECIMAL(5, 2) AS $$
DECLARE
  total_count INTEGER;
  present_count INTEGER;
  percentage DECIMAL(5, 2);
BEGIN
  SELECT COUNT(*), COUNT(*) FILTER (WHERE status = 'present')
  INTO total_count, present_count
  FROM public.attendance_records
  WHERE student_id = student_id_param;

  IF total_count = 0 THEN
    RETURN 0;
  END IF;

  percentage := (present_count::DECIMAL / total_count::DECIMAL) * 100;
  RETURN ROUND(percentage, 2);
END;
$$ LANGUAGE plpgsql STABLE;

-- Function to get a student's CGPA across all semesters.
CREATE OR REPLACE FUNCTION get_student_cgpa(student_id_param UUID)
RETURNS DECIMAL(4, 2) AS $$
DECLARE
  total_points DECIMAL(10, 2);
  total_credits INTEGER;
  cgpa DECIMAL(4, 2);
BEGIN
  SELECT
    COALESCE(SUM(g.grade_points * s.credits), 0),
    COALESCE(SUM(s.credits), 0)
  INTO total_points, total_credits
  FROM public.grades g
  JOIN public.subjects s ON s.id = g.subject_id
  WHERE g.student_id = student_id_param;

  IF total_credits = 0 THEN
    RETURN 0;
  END IF;

  cgpa := total_points / total_credits;
  RETURN ROUND(cgpa, 2);
END;
$$ LANGUAGE plpgsql STABLE;

-- Function to get a student's SGPA for a specific semester.
CREATE OR REPLACE FUNCTION get_student_sgpa(
  student_id_param UUID,
  semester_param INTEGER
)
RETURNS DECIMAL(4, 2) AS $$
DECLARE
  total_points DECIMAL(10, 2);
  total_credits INTEGER;
  sgpa DECIMAL(4, 2);
BEGIN
  SELECT
    COALESCE(SUM(g.grade_points * s.credits), 0),
    COALESCE(SUM(s.credits), 0)
  INTO total_points, total_credits
  FROM public.grades g
  JOIN public.subjects s ON s.id = g.subject_id
  WHERE g.student_id = student_id_param
    AND g.semester = semester_param;

  IF total_credits = 0 THEN
    RETURN 0;
  END IF;

  sgpa := total_points / total_credits;
  RETURN ROUND(sgpa, 2);
END;
$$ LANGUAGE plpgsql STABLE;

-- Grant execute on functions to authenticated users.
GRANT EXECUTE ON FUNCTION decrement_book_copies TO authenticated;
GRANT EXECUTE ON FUNCTION increment_book_copies TO authenticated;
GRANT EXECUTE ON FUNCTION calculate_overdue_fine TO authenticated;
GRANT EXECUTE ON FUNCTION get_student_attendance_percentage TO authenticated;
GRANT EXECUTE ON FUNCTION get_student_cgpa TO authenticated;
GRANT EXECUTE ON FUNCTION get_student_sgpa TO authenticated;
