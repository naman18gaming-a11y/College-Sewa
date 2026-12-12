import 'dart:async';

import 'package:flutter/material.dart' show IconData, Icons;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/directory_entry.dart';

/// College Directory service — REAL Supabase-backed.
///
/// Single source of truth: the Student Directory reads the same
/// `profiles` table the Teacher Portal writes when a teacher edits their
/// profile. No duplicated teacher data anywhere.
///
/// Data flow:
/// ```
/// Teacher Profile edit → profiles table (Supabase)
///                              ↓
/// DirectoryService.loadFromDb() → Faculty/Department models
///                              ↓
/// Faculty/Department/Directory screens (refresh shows updates)
/// ```
///
/// The static department catalog (buildings, offices, hours) is presentation
/// data, not user data, so it stays as code; faculty come from the DB.
class DirectoryService {
  DirectoryService._() {
    _seedOffices();
  }
  static final DirectoryService instance = DirectoryService._();

  final List<Department> _departments = [];
  final List<Faculty> _faculty = [];
  final List<Office> _offices = [];

  final List<_SavedContact> _savedContacts = [];
  final List<_RecentContact> _recentlyViewed = [];

  final _controller = StreamController<void>.broadcast();
  Stream<void> get changes => _controller.stream;

  /// Static office catalog (presentation data — not user-editable).
  void _seedOffices() {
    if (_offices.isNotEmpty) return;
    _offices.addAll(const [
      Office(
        id: 'off_exam',
        name: 'Examination Cell',
        category: 'Examination',
        location: 'Block A, Ground Floor',
        building: 'A',
        room: 'A-002',
        officeHours: 'Mon–Fri 9:30 AM – 4:30 PM',
        officialEmail: 'examcell@gcet.ac.in',
        services: ['Admit cards', 'Re-evaluation', 'Transcripts'],
      ),
      Office(
        id: 'off_accounts',
        name: 'Accounts Section',
        category: 'Accounts',
        location: 'Block A, Ground Floor',
        building: 'A',
        room: 'A-004',
        officeHours: 'Mon–Fri 10:00 AM – 3:30 PM',
        officialEmail: 'accounts@gcet.ac.in',
        services: ['Fee payment', 'Refunds', 'Scholarship disbursal'],
      ),
      Office(
        id: 'off_placement',
        name: 'Training & Placement Cell',
        category: 'Placement',
        location: 'Block B, 1st Floor',
        building: 'B',
        room: 'B-104',
        officeHours: 'Mon–Sat 9:00 AM – 5:00 PM',
        officialEmail: 'tnp@gcet.ac.in',
        services: ['Internships', 'Campus drives', 'Resume review'],
      ),
      Office(
        id: 'off_library',
        name: 'Central Library',
        category: 'Library',
        location: 'Block L, Ground Floor',
        building: 'L',
        room: 'L-001',
        officeHours: 'Mon–Sat 8:00 AM – 8:00 PM',
        officialEmail: 'library@gcet.ac.in',
        services: ['Book issue/return', 'Reading room', 'Digital archives'],
      ),
      Office(
        id: 'off_hostel',
        name: 'Hostel Office',
        category: 'Hostel',
        location: 'Hostel Block H, Ground Floor',
        building: 'H',
        room: 'H-001',
        officeHours: 'Mon–Sat 10:00 AM – 5:00 PM',
        officialEmail: 'hostel@gcet.ac.in',
        services: ['Allotment', 'Mess queries', 'Gate passes'],
      ),
      Office(
        id: 'off_transport',
        name: 'Transport Office',
        category: 'Transport',
        location: 'Block T, Ground Floor',
        building: 'T',
        room: 'T-001',
        officeHours: 'Mon–Sat 8:00 AM – 4:00 PM',
        officialEmail: 'transport@gcet.ac.in',
        services: ['Bus routes', 'Pass renewal', 'Route change requests'],
      ),
    ]);
  }

  bool _loading = false;
  bool _loaded = false;

  /// Load teachers from the `profiles` table (role = teacher) and merge
  /// their assigned subjects from `teacher_class_assignments` → subjects.
  /// Called on directory open; idempotent and safe to call repeatedly.
  Future<void> loadFromDb() async {
    if (_loading) return;
    _loading = true;
    try {
      final db = Supabase.instance.client;
      // SEC-004: `profiles` no longer grants the email/phone columns, and a
      // view cannot be embedded via FK. So the teacher rows (with their subject
      // assignments) come from the table, while contact details come from the
      // caller-aware directory view and are merged by id.
      final rows = await db
          .from('profiles')
          .select(
              'id, full_name, department, designation, teacher_class_assignments(subject_id, subjects(name, code))')
          .eq('role', 'teacher')
          .eq('is_active', true)
          .order('full_name');

      final contacts = <String, Map<String, dynamic>>{};
      try {
        final cRows =
            await db.from('profiles_directory').select('id, email, phone');
        for (final c in (cRows as List)) {
          if (c is Map<String, dynamic>) {
            contacts[(c['id'] ?? '').toString()] = c;
          }
        }
      } catch (_) {
        // Contact details are optional — the directory renders without them.
      }

      final list = (rows as List).cast<Map<String, dynamic>>();
      final faculty = <Faculty>[];
      for (final r in list) {
        final contact = contacts[(r['id'] ?? '').toString()];
        // Collect distinct subject names across the teacher's assignments.
        final subjects = <String>{};
        final tca = (r['teacher_class_assignments'] as List?) ?? const [];
        for (final a in tca) {
          final s = a is Map<String, dynamic> ? a['subjects'] : null;
          final name = s is Map<String, dynamic>
              ? (s['name']?.toString() ?? '')
              : '';
          if (name.isNotEmpty) subjects.add(name);
        }

        faculty.add(Faculty(
          id: (r['id'] ?? '').toString(),
          name: (r['full_name'] ?? 'Faculty').toString(),
          designation: (r['designation'] ?? 'Faculty').toString(),
          departmentId: (r['department'] ?? '').toString(),
          subjects: subjects.toList(),
          room: '',
          building: '',
          officeHours: '',
          officialEmail: (contact?['email'] ?? '').toString(),
          officialPhone: (contact?['phone'] ?? '').toString().isEmpty
              ? null
              : (contact?['phone'] ?? '').toString(),
          bio: null,
          status: VerificationStatus.verified,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ));
      }

      _faculty
        ..clear()
        ..addAll(faculty);
      _ensureDepartments();
      _loaded = true;
      _controller.add(null);
    } catch (_) {
      // Network/RLS failure → keep whatever we had; screens show empty state.
    } finally {
      _loading = false;
    }
  }

  /// Kept for backward compatibility with existing screens — now triggers a
  /// DB load instead of inserting demo rows.
  Future<void> seedData() => loadFromDb();

  /// Departments are derived from the real teachers' `profiles.department`
  /// values, merged with the static building/office catalog below.
  void _ensureDepartments() {
    if (_departments.isNotEmpty) return;
    const catalog = {
      'CSE': ('Computer Science Engineering', 'Block A, 2nd Floor', 'A', 'A-201',
          'cse@gcet.ac.in'),
      'ECE': (
        'Electronics & Communication',
        'Block E, 1st Floor',
        'E',
        'E-101',
        'ece@gcet.ac.in'
      ),
      'ME': (
        'Mechanical Engineering',
        'Block M, Ground Floor',
        'M',
        'M-001',
        'me@gcet.ac.in'
      ),
      'CE': (
        'Civil Engineering',
        'Block C, Ground Floor',
        'C',
        'C-001',
        'ce@gcet.ac.in'
      ),
      'EE': ('Electrical Engineering', 'Block B, 1st Floor', 'B', 'B-101',
          'ee@gcet.ac.in'),
      'AS': (
        'Applied Sciences',
        'Block A, Ground Floor',
        'A',
        'A-001',
        'appliedsciences@gcet.ac.in'
      ),
    };

    // Departments that actually have teachers in the DB.
    final present =
        _faculty.map((f) => f.departmentId.toUpperCase()).toSet();

    _departments.addAll([
      for (final entry in catalog.entries)
        if (present.contains(entry.key))
          Department(
            id: entry.key,
            name: entry.value.$1,
            shortName: entry.key,
            officeLocation: entry.value.$2,
            building: entry.value.$3,
            room: entry.value.$4,
            officeHours: 'Mon–Fri 10:00 AM – 4:00 PM',
            officialEmail: entry.value.$5,
            description: null,
            status: VerificationStatus.verified,
          ),
    ]);
  }

  // ── Queries (sync, backed by the last DB load) ──────────────────────────

  List<Department> get departments => List.unmodifiable(_departments);
  List<Faculty> get faculty => List.unmodifiable(_faculty);
  List<Office> get offices => List.unmodifiable(_offices);

  /// Returns all faculty verified.
  List<Faculty> getFaculty({String? departmentId}) {
    var result =
        _faculty.where((f) => f.status == VerificationStatus.verified).toList();
    if (departmentId != null) {
      result = result.where((f) => f.departmentId == departmentId).toList();
    }
    return result;
  }

  Faculty? getFacultyById(String id) {
    try {
      return _faculty.firstWhere((f) => f.id == id);
    } catch (_) {
      return null;
    }
  }

  Department? getDepartmentById(String id) {
    try {
      return _departments.firstWhere((d) => d.id == id);
    } catch (_) {
      return null;
    }
  }

  Office? getOfficeById(String id) {
    try {
      return _offices.firstWhere((o) => o.id == id);
    } catch (_) {
      return null;
    }
  }

  List<Office> getOfficesByCategory(String category) {
    return _offices.where((o) => o.category == category).toList();
  }

  /// Search across faculty, departments, offices.
  Map<String, List<dynamic>> search(String query) {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) {
      return {'faculty': [], 'departments': [], 'offices': []};
    }

    final faculty = _faculty
        .where((f) =>
            f.name.toLowerCase().contains(q) ||
            f.designation.toLowerCase().contains(q) ||
            f.subjects.any((s) => s.toLowerCase().contains(q)) ||
            f.room.toLowerCase().contains(q) ||
            f.building.toLowerCase().contains(q) ||
            f.officialEmail.toLowerCase().contains(q))
        .toList();

    final departments = _departments
        .where((d) =>
            d.name.toLowerCase().contains(q) ||
            d.shortName.toLowerCase().contains(q) ||
            (d.description?.toLowerCase().contains(q) ?? false) ||
            d.officeLocation.toLowerCase().contains(q) ||
            d.room.toLowerCase().contains(q))
        .toList();

    final offices = _offices
        .where((o) =>
            o.name.toLowerCase().contains(q) ||
            o.category.toLowerCase().contains(q) ||
            (o.description?.toLowerCase().contains(q) ?? false) ||
            o.location.toLowerCase().contains(q))
        .toList();

    return {'faculty': faculty, 'departments': departments, 'offices': offices};
  }

  // ── Saved / recently viewed (session-scoped, UI niceties) ────────────────

  bool isSaved(String type, String id) =>
      _savedContacts.any((c) => c.id == '$type:$id');

  void toggleSave(String type, String id) {
    final key = '$type:$id';
    if (_savedContacts.any((c) => c.id == key)) {
      _savedContacts.removeWhere((c) => c.id == key);
    } else {
      _savedContacts
          .add(_SavedContact(id: key, name: _displayName(type, id)));
    }
    _controller.add(null);
  }

  List<Map<String, dynamic>> getSavedContacts() =>
      _savedContacts.map(_contactMap).toList();

  void addToRecent(String type, String id) {
    final key = '$type:$id';
    _recentlyViewed.removeWhere((c) => c.id == key);
    _recentlyViewed.insert(
        0,
        _RecentContact(
            id: key, name: _displayName(type, id), at: DateTime.now()));
    if (_recentlyViewed.length > 10) _recentlyViewed.removeLast();
    _controller.add(null);
  }

  List<Map<String, dynamic>> getRecentlyViewed() =>
      _recentlyViewed.map(_contactMap).toList();

  /// Resolves a display name for a saved/recent contact at save time.
  String _displayName(String type, String id) {
    switch (type) {
      case 'faculty':
        return getFacultyById(id)?.name ?? 'Faculty';
      case 'department':
        return getDepartmentById(id)?.name ?? 'Department';
      default:
        return getOfficeById(id)?.name ?? 'Office';
    }
  }

  Map<String, dynamic> _contactMap(dynamic c) {
    final parts = c.id.split(':');
    final type = parts.first;
    final id = parts.length > 1 ? parts.sublist(1).join(':') : '';
    final subtitle = switch (type) {
      'faculty' =>
        getFacultyById(id)?.designation ?? 'Faculty member',
      'department' => getDepartmentById(id)?.officeLocation ?? 'Department',
      _ => getOfficeById(id)?.location ?? 'Office',
    };
    return {'type': type, 'id': id, 'name': c.name, 'subtitle': subtitle};
  }

  /// Quick-access problem offices shown on the directory home
  /// (id → office profile). Office ids match the catalog below.
  static const List<({IconData icon, String label, String officeId})>
      problems = [
    (icon: Icons.fact_check_rounded, label: 'Examination Cell', officeId: 'off_exam'),
    (icon: Icons.account_balance_rounded, label: 'Accounts', officeId: 'off_accounts'),
    (icon: Icons.work_rounded, label: 'Placement Cell', officeId: 'off_placement'),
    (icon: Icons.local_library_rounded, label: 'Library', officeId: 'off_library'),
    (icon: Icons.hotel_rounded, label: 'Hostel Office', officeId: 'off_hostel'),
    (icon: Icons.directions_bus_rounded, label: 'Transport', officeId: 'off_transport'),
  ];

  void dispose() => _controller.close();
}

class _SavedContact {
  final String id;
  final String name;
  const _SavedContact({required this.id, required this.name});
}

class _RecentContact {
  final String id;
  final String name;
  final DateTime at;
  const _RecentContact({required this.id, required this.name, required this.at});
}

// office category icons (kept from the original catalog)
const Map<String, IconData> kOfficeCategoryIcons = {
  'Administration': Icons.business_center_rounded,
  'Examination': Icons.quiz_rounded,
  'Accounts': Icons.account_balance_rounded,
  'Library': Icons.local_library_rounded,
  'Placement': Icons.work_rounded,
  'Hostel': Icons.hotel_rounded,
  'Transport': Icons.directions_bus_rounded,
};
