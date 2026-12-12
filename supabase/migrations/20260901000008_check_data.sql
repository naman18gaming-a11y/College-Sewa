-- Check what data actually exists
SELECT 'Users:' as table_name, COUNT(*) as count FROM public.users;
SELECT 'Students:' as table_name, COUNT(*) as count FROM public.students;
SELECT 'Subjects:' as table_name, COUNT(*) as count FROM public.subjects;
SELECT 'Books:' as table_name, COUNT(*) as count FROM public.books;
SELECT 'Notifications:' as table_name, COUNT(*) as count FROM public.notifications;
SELECT 'Grades:' as table_name, COUNT(*) as count FROM public.grades;
SELECT 'Attendance:' as table_name, COUNT(*) as count FROM public.attendance_records;
SELECT 'Complaints:' as table_name, COUNT(*) as count FROM public.complaints;

-- Show actual data
SELECT 'STUDENTS:' as info;
SELECT id, name, roll_number, semester FROM public.students LIMIT 5;

SELECT 'NOTIFICATIONS:' as info;
SELECT user_id, title, read FROM public.notifications LIMIT 10;

SELECT 'GRADES:' as info;
SELECT student_id, semester, grade, grade_points FROM public.grades LIMIT 10;
