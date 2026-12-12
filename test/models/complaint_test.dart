import 'package:flutter_test/flutter_test.dart';
import 'package:college_sewa/data/models/complaint.dart';

void main() {
  group('Complaint model', () {
    test('fromJson parses snake_case (database row)', () {
      final json = {
        'id': 'complaint-uuid-1',
        'student_id': 'student-uuid-1',
        'title': 'Wi-Fi in Library',
        'description': 'Wi-Fi keeps dropping in the main library',
        'category': 'facility',
        'priority': 'high',
        'status': 'open',
        'created_at': '2024-09-01T10:30:00Z',
        'updated_at': '2024-09-01T10:30:00Z',
      };

      final complaint = Complaint.fromJson(json);

      expect(complaint.id, 'complaint-uuid-1');
      expect(complaint.studentId, 'student-uuid-1');
      expect(complaint.title, 'Wi-Fi in Library');
      expect(complaint.category, 'facility');
      expect(complaint.priority, 'high');
      expect(complaint.status, 'open');
    });

    test('copyWith allows updating status', () {
      final original = Complaint(
        id: 'c1',
        studentId: 's1',
        title: 'Bus delay',
        description: 'Route 7 was 30 minutes late',
        category: 'transport',
        priority: 'medium',
        status: 'open',
        attachments: const [],
        createdAt: DateTime(2024, 9, 1),
        updatedAt: DateTime(2024, 9, 1),
      );

      final updated = original.copyWith(status: 'resolved');

      expect(updated.status, 'resolved');
      expect(updated.title, 'Bus delay'); // unchanged
    });

    test('Complaint initializes with required fields', () {
      final complaint = Complaint(
        id: 'c2',
        studentId: 's2',
        title: 'Mess food',
        description: 'Lunch was cold',
        category: 'hostel',
        priority: 'low',
        status: 'in_progress',
        attachments: const [],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(complaint.title.isNotEmpty, true);
      expect(complaint.status, 'in_progress');
    });
  });
}
