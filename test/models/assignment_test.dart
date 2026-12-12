import 'package:flutter_test/flutter_test.dart';
import 'package:college_sewa/data/models/assignment.dart';

void main() {
  group('Assignment model', () {
    test('fromJson parses snake_case columns', () {
      final json = {
        'id': 'assignment-uuid-1',
        'subject_id': 'subject-uuid-1',
        'title': 'Binary Tree Implementation',
        'description': 'Implement AVL tree with insert/delete/search',
        'due_date': '2024-09-30T23:59:00Z',
        'max_marks': 100,
        'attachments': ['specs.pdf', 'rubric.pdf'],
        'subjects': {
          'name': 'Data Structures',
          'code': 'CS301',
        },
      };

      final assignment = Assignment.fromJson(json);

      expect(assignment.id, 'assignment-uuid-1');
      expect(assignment.subjectId, 'subject-uuid-1');
      expect(assignment.title, 'Binary Tree Implementation');
      expect(assignment.dueDate.day, 30);
      expect(assignment.maxMarks, 100);
      expect(assignment.subjectName, 'Data Structures');
      expect(assignment.attachments.length, 2);
      expect(assignment.submittedAt, isNull);
      expect(assignment.grade, isNull);
    });

    test('fromJson handles submitted assignment with grade', () {
      final json = {
        'id': 'assignment-2',
        'subject_id': 'subject-2',
        'title': 'SQL Joins',
        'description': 'Practice all types of joins',
        'due_date': '2024-09-15T23:59:00Z',
        'max_marks': 50,
        'attachments': [],
        'submitted_at': '2024-09-14T10:30:00Z',
        'grade': 45,
        'file_urls': ['submission.pdf'],
        'remarks': 'Excellent work!',
        'subjects': {
          'name': 'Database Systems',
          'code': 'CS302',
        },
      };

      final assignment = Assignment.fromJson(json);

      expect(assignment.submittedAt, isNotNull);
      expect(assignment.grade, 45);
      expect(assignment.submittedFiles?.length, 1);
      expect(assignment.remarks, 'Excellent work!');
    });

    test('copyWith creates modified copy', () {
      final original = Assignment(
        id: 'a1',
        subjectId: 's1',
        subjectName: 'Data Structures',
        title: 'Trees',
        description: 'Tree ADT',
        dueDate: DateTime(2024, 9, 30),
        attachments: [],
        maxMarks: 100,
      );

      final updated = original.copyWith(
        submittedAt: DateTime(2024, 9, 14),
        grade: 85,
      );

      expect(updated.submittedAt, isNotNull);
      expect(updated.grade, 85);
      expect(updated.title, 'Trees'); // unchanged
    });
  });
}
