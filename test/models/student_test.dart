import 'package:flutter_test/flutter_test.dart';
import 'package:college_sewa/data/models/student.dart';

void main() {
  group('Student model', () {
    test('fromJson parses snake_case (database row)', () {
      final json = {
        'id': 'user-uuid-123',
        'email': 'aarav@collegesewa.app',
        'name': 'Aarav Sharma',
        'roll_number': '2024CS042',
        'phone': '+91-9876543210',
        'address': 'H No 42, Block A, CCS Campus',
        'semester': 5,
        'course': 'B.Tech',
        'branch': 'Computer Science',
        'blood_group': 'B+',
        'emergency_contact': '+91-9988776655',
        'photo_url': 'https://example.com/photo.jpg',
        'created_at': '2024-01-15T10:30:00Z',
      };

      final student = Student.fromJson(json);

      expect(student.id, 'user-uuid-123');
      expect(student.name, 'Aarav Sharma');
      expect(student.rollNumber, '2024CS042');
      expect(student.email, 'aarav@collegesewa.app');
      expect(student.phone, '+91-9876543210');
      expect(student.semester, 5);
      expect(student.bloodGroup, 'B+');
    });

    test('fromJson falls back to camelCase (API row)', () {
      final json = {
        'id': 'user-uuid-456',
        'email': 'priya@collegesewa.app',
        'name': 'Priya Patel',
        'rollNumber': '2024EE015',
        'semester': 3,
        'course': 'B.Tech',
        'branch': 'Electronics',
        'created_at': '2024-06-01T08:00:00Z',
      };

      final student = Student.fromJson(json);

      expect(student.rollNumber, '2024EE015');
      expect(student.email, 'priya@collegesewa.app');
    });

    test('toJson produces camelCase keys', () {
      final student = Student(
        id: 'abc-123',
        name: 'Test User',
        rollNumber: '2024CS001',
        email: 'test@collegesewa.app',
        semester: 1,
        course: 'B.Tech',
        branch: 'CSE',
        admissionDate: DateTime.utc(2024, 8, 1),
      );

      final json = student.toJson();

      expect(json['rollNumber'], '2024CS001');
      expect(json['studentId'], isNull);
    });

    test('Student copyWith creates a modified copy', () {
      final original = Student(
        id: 'id-1',
        name: 'Original',
        rollNumber: 'R001',
        email: 'orig@collegesewa.app',
        semester: 1,
        course: 'B.Tech',
        branch: 'CSE',
        admissionDate: DateTime.utc(2024, 8, 1),
      );

      final modified = original.copyWith(name: 'Modified', semester: 3);

      expect(modified.name, 'Modified');
      expect(modified.semester, 3);
      expect(modified.rollNumber, 'R001'); // unchanged
    });
  });
}
