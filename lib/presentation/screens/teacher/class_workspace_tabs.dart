import 'package:flutter/material.dart';

import '../../widgets/teacher_file_upload.dart';
import '../storage_file_viewer_screen.dart' show openStorageFile;

import '../../../core/data/entities.dart';
import '../../../core/design/design_system.dart';
import '../../../data/services/eligibility_service.dart';
import '../../controllers/teacher/teacher_service.dart';
import 'eligibility_sheets.dart';
import 'official_updates_center.dart';
import 'student_performance_screen.dart';
import 'teacher_review_annotate_screen.dart';

// =========================================================================
// OVERVIEW TAB
// =========================================================================
class OverviewTab extends StatelessWidget {
  final ClassEntity cls;
  final String subject;
  final String teacherName;
  final List<StudentEntity> students;

  /// Called when a quick action is tapped so the parent can switch tabs.
  final void Function(int tabIndex)? onQuickAction;

  const OverviewTab({
    super.key,
    required this.cls,
    required this.subject,
    required this.teacherName,
    required this.students,
    this.onQuickAction,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final assignments =
        svc.myAssignments.where((a) => a.classId == cls.id).toList();
    final activeAssignments =
        assignments.where((a) => a.status == 'published').length;
    final totalSlots =
        assignments.fold<int>(0, (sum, a) => sum + a.totalStudents);
    final submissionPct = totalSlots == 0
        ? 0
        : ((assignments.fold<num>(0, (sum, a) => sum + a.submittedCount) /
                    totalSlots) *
                100)
            .round();

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card — dark: neutral hero material with accent edge.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: isDark
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1A2130), Color(0xFF151A21)],
                      )
                    : LinearGradient(
                        colors: [
                          DS.secondary.withValues(alpha: 0.10),
                          DS.accent.withValues(alpha: 0.04),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                borderRadius: BorderRadius.circular(DS.rLg),
                border: Border.all(
                  color: isDark
                      ? DS.primaryFor(isDark).withValues(alpha: 0.18)
                      : DS.secondary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: DS.secondary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6)),
                      child: Text(cls.name,
                          style: const TextStyle(
                              color: DS.secondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    if (subject.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: DS.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text(subject,
                            style: const TextStyle(
                                color: DS.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                      ),
                  ]),
                  const SizedBox(height: 10),
                  Text(
                      '${cls.department} • Sec ${cls.section} • Sem ${cls.semester}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: DS.textMuted)),
                  const SizedBox(height: 12),
                  Row(children: [
                    _miniStat('Students', '${students.length}',
                        Icons.people_rounded, DS.secondary),
                    const SizedBox(width: 16),
                    _miniStat('Attendance',
                        '${(svc.classAttendancePct[cls.id] ?? 0).toStringAsFixed(0)}%',
                        Icons.fact_check_rounded, DS.success),
                    const SizedBox(width: 16),
                    _miniStat('Tasks', '$activeAssignments',
                        Icons.assignment_rounded, DS.accent),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // KPIs
            Row(children: [
              Expanded(
                child: _kpi(
                  'Active Tasks',
                  '$activeAssignments',
                  DS.info,
                  Icons.assignment_rounded,
                  isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpi(
                  'Submissions',
                  '$submissionPct%',
                  submissionPct >= 70 ? DS.success : DS.warning,
                  Icons.upload_rounded,
                  isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpi(
                  'Students',
                  '${students.length}',
                  DS.secondary,
                  Icons.people_rounded,
                  isDark,
                ),
              ),
            ]),
            const SizedBox(height: 16),
            // Quick actions
            DS.card(
              dark: isDark,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Quick Class Actions',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _qa(Icons.fact_check_rounded, 'Take Attendance',
                          DS.success, () {
                        onQuickAction?.call(2);
                      }),
                      _qa(Icons.add_task_rounded, 'New Assignment', DS.info, () {
                        onQuickAction?.call(3);
                      }),
                      _qa(Icons.upload_file_rounded, 'Upload Notes',
                          DS.secondary, () {
                        onQuickAction?.call(4);
                      }),
                      _qa(Icons.campaign_rounded, 'Post Notice', DS.warning, () {
                        onQuickAction?.call(5);
                      }),
                      _qa(Icons.grade_rounded, 'Enter Marks', DS.danger, () {
                        onQuickAction?.call(6);
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value, IconData icon, Color color) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: color, size: 14),
      ),
      const SizedBox(width: 6),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w800)),
          Text(label,
              style: const TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w600, color: DS.textMuted)),
        ],
      ),
    ]);
  }

  Widget _kpi(String label, String value, Color color, IconData icon, bool isDark) {
    return DS.card(
      dark: isDark,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: color)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: DS.textMuted)),
        ],
      ),
    );
  }

  Widget _qa(IconData icon, String label, Color color, VoidCallback onTap) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: color)),
          ]),
        ),
      ),
    );
  }
}

// =========================================================================
// STUDENTS TAB
// =========================================================================
class StudentsTab extends StatefulWidget {
  final ClassEntity cls;
  final List<StudentEntity> students;
  const StudentsTab({super.key, required this.cls, required this.students});
  @override
  State<StudentsTab> createState() => _StudentsTabState();
}

class _StudentsTabState extends State<StudentsTab> {
  String _filter = 'all';

  /// Case-insensitive alphabetical roster — names must scan in order.
  List<StudentEntity> get _roster {
    final list = [...widget.students];
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final roster = _roster;
    final filtered = _filter == 'all'
        ? roster
        : roster.where((s) {
            return s.rollNumber.toLowerCase().contains(_filter.toLowerCase()) ||
                s.name.toLowerCase().contains(_filter.toLowerCase());
          }).toList();

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search name or roll number',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onChanged: (v) => setState(() => _filter = v),
                ),
              ),
              const SizedBox(width: 8),
              DS.badge('${roster.length} total', fg: DS.info),
            ]),
          ),
          Expanded(
            child: filtered.isEmpty
                ? DS.emptyState(
                    dark: isDark,
                    icon: Icons.people_outline_rounded,
                    title: roster.isEmpty ? 'No students enrolled' : 'No matches',
                    subtitle: roster.isEmpty
                        ? 'Students assigned to this class in the database will appear here.'
                        : 'Try a different search.')
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final s = filtered[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: DS.card(
                          dark: isDark,
                          padding: const EdgeInsets.all(12),
                          onTap: () => _showStudentDetails(s, isDark),
                          child: Row(children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor:
                                  DS.secondary.withValues(alpha: 0.15),
                              child: Text(
                                  s.name.isNotEmpty
                                      ? s.name.substring(0, 1).toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                      color: DS.secondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.name,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800)),
                                  Text('Roll No: ${s.rollNumber}',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: DS.textMuted)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded,
                                size: 18, color: DS.textMuted),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// Opens the full-screen performance profile. Shows a loading sheet while
  /// the real data (attendance + submissions + marks) is aggregated.
  void _showStudentDetails(StudentEntity s, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => FutureBuilder<StudentPerformance>(
        future: TeacherService.instance.studentPerformance(
          student: s,
          cls: widget.cls,
        ),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError || snap.data == null) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: DS.danger, size: 32),
                  const SizedBox(height: 10),
                  const Text('Could not load performance data.'),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            );
          }
          // Success — push the full profile screen.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            Navigator.of(ctx).pop();
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) =>
                  StudentPerformanceScreen(data: snap.data!),
            ));
          });
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _infoLine(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(icon, size: 18, color: DS.textMuted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: DS.textMuted)),
              Text(value,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ]),
    );
  }
}

// =========================================================================
// ATTENDANCE TAB
// =========================================================================
class AttendanceTab extends StatefulWidget {
  final ClassEntity cls;
  final String subject;
  final List<StudentEntity> students;
  const AttendanceTab(
      {super.key,
      required this.cls,
      required this.subject,
      required this.students});
  @override
  State<AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<AttendanceTab> {
  final Map<String, String> _draft = {};
  DateTime _date = DateTime.now();
  bool _loading = true;
  bool _saving = false;
  String _search = '';
  String? _subjectId;

  /// Case-insensitive alphabetical roster — attendance must always scan
  /// in name order, never insertion order.
  List<StudentEntity> get _sorted {
    final list = [...widget.students];
    list.sort((a, b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (_search.isEmpty) return list;
    final q = _search.toLowerCase();
    return list
        .where((s) =>
            s.name.toLowerCase().contains(q) ||
            s.rollNumber.toLowerCase().contains(q))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final svc = TeacherService.instance;
    _subjectId = await _resolveSubjectId();
    if (_subjectId != null) {
      final existing = await svc.loadAttendanceForDate(
        classId: widget.cls.id,
        subjectId: _subjectId!,
        date: _date,
      );
      for (final s in widget.students) {
        _draft[s.id] = existing[s.id] ?? 'present';
      }
    } else {
      for (final s in widget.students) {
        _draft[s.id] = 'present';
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<String?> _resolveSubjectId() async {
    try {
      final svc = TeacherService.instance;
      final rows = await svc.db
          .from('subjects')
          .select('id, name, code')
          .eq('department', widget.cls.department)
          .eq('semester', widget.cls.semester);
      final subject = widget.subject.toLowerCase();
      for (final r in rows as List) {
        final name = (r['name'] as String?)?.toLowerCase() ?? '';
        final code = (r['code'] as String?)?.toLowerCase() ?? '';
        if (name == subject || code == subject || name.contains(subject)) {
          return r['id']?.toString();
        }
      }
      // Fall back to the first subject of the class department+semester.
      if ((rows as List).isNotEmpty) {
        return rows.first['id']?.toString();
      }
    } catch (_) {}
    return null;
  }

  int _count(String s) => _draft.values.where((v) => v == s).length;
  int get _present => _count('present');
  int get _absent => _count('absent');
  int get _leave => _count('leave');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pct = widget.students.isEmpty
        ? 0
        : ((_present / widget.students.length) * 100).round();
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: isDark ? DS.cardDark : Colors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.event_rounded,
                            size: 16, color: DS.secondary),
                        const SizedBox(width: 6),
                        Text(
                            'Date: ${_date.day}/${_date.month.toString().padLeft(2, '0')}/${_date.year}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w800)),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.edit_calendar_rounded,
                              size: 14),
                          label: const Text('Change',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        _stat('Present', _present, DS.success),
                        const SizedBox(width: 6),
                        _stat('Absent', _absent, DS.danger),
                        const SizedBox(width: 6),
                        _stat('Leave', _leave, DS.warning),
                        const SizedBox(width: 6),
                        _stat('Total', widget.students.length, DS.info),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                              color: pct >= 75
                                  ? DS.success.withValues(alpha: 0.12)
                                  : DS.warning.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8)),
                          child: Text('$pct%',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      pct >= 75 ? DS.success : DS.warning)),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      // Bulk actions + search — fast roll call.
                      Row(children: [
                        Expanded(
                          child: TextField(
                            onChanged: (v) => setState(() => _search = v),
                            decoration: InputDecoration(
                              hintText: 'Search student…',
                              prefixIcon: const Icon(Icons.search_rounded,
                                  size: 16),
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _bulkBtn('All P', () => _markAll('present'), DS.success),
                        const SizedBox(width: 4),
                        _bulkBtn('All A', () => _markAll('absent'), DS.danger),
                        const SizedBox(width: 4),
                        _bulkBtn('Reset', () {
                          setState(() => _draft.clear());
                          for (final s in widget.students) {
                            _draft[s.id] = 'present';
                          }
                        }, DS.info),
                      ]),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (widget.students.isEmpty)
                        DS.emptyState(
                            dark: isDark,
                            icon: Icons.people_outline_rounded,
                            title: 'No students enrolled',
                            subtitle:
                                'This class has no students in the database yet.')
                      else if (_sorted.isEmpty)
                        DS.emptyState(
                            dark: isDark,
                            icon: Icons.search_off_rounded,
                            title: 'No matches',
                            subtitle: 'Try a different name or roll number.')
                      else
                        ..._sorted.map((s) => Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              child: DS.card(
                                dark: isDark,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(s.name,
                                            style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight:
                                                    FontWeight.w800)),
                                        Text(s.rollNumber,
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: DS.textMuted)),
                                      ],
                                    ),
                                  ),
                                  _btn(s.id, 'P', 'present', DS.success),
                                  const SizedBox(width: 6),
                                  _btn(s.id, 'A', 'absent', DS.danger),
                                  const SizedBox(width: 6),
                                  _btn(s.id, 'L', 'leave', DS.warning),
                                ]),
                              ),
                            )),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? DS.cardDark : Colors.white,
                    border: Border(
                        top: BorderSide(
                            color:
                                isDark ? DS.borderDark : DS.borderLight)),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: DS.pillButton(
                          label: 'Mark All Present',
                          icon: Icons.check_circle_outline_rounded,
                          onTap: _markAll),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DS.pillButton(
                          label: _saving ? 'Saving…' : 'Save Attendance',
                          icon: Icons.save_rounded,
                          primary: true,
                          onTap: _saving ? null : _save),
                    ),
                  ]),
                ),
              ],
            ),
    );
  }

  Widget _btn(String id, String label, String status, Color color) {
    final active = _draft[id] == status;
    return InkWell(
      onTap: () => setState(() => _draft[id] = status),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: active ? color : Colors.transparent,
          border: Border.all(color: active ? color : DS.borderLight),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Center(
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : DS.textSecondary)),
        ),
      ),
    );
  }

  Widget _stat(String label, int count, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color)),
        Text('$count',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: color)),
      ],
    );
  }

  void _markAll([String status = 'present']) {
    setState(() {
      for (final s in widget.students) {
        _draft[s.id] = status;
      }
    });
  }

  Widget _bulkBtn(String label, VoidCallback onTap, Color color) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w800, color: color)),
      ),
    );
  }

  void _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        _date = picked;
        _loading = true;
      });
      await _init();
    }
  }

  Future<void> _save() async {
    final subjectId = _subjectId;
    if (subjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Could not resolve subject for this class. Ask your admin to add subjects.'),
        duration: Duration(seconds: 3),
      ));
      return;
    }
    setState(() => _saving = true);
    try {
      await TeacherService.instance.saveAttendance(
        classId: widget.cls.id,
        subjectId: subjectId,
        date: _date,
        statuses: Map.of(_draft),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Attendance saved successfully'),
          duration: Duration(seconds: 2),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to save attendance: $e'),
          duration: const Duration(seconds: 3),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

// =========================================================================
// ASSIGNMENTS TAB
// =========================================================================
class AssignmentsTab extends StatefulWidget {
  final ClassEntity cls;
  final String subject;
  const AssignmentsTab(
      {super.key, required this.cls, required this.subject});
  @override
  State<AssignmentsTab> createState() => _AssignmentsTabState();
}

class _AssignmentsTabState extends State<AssignmentsTab> {
  bool _loading = true;
  String? _subjectId;

  /// Students of the tab's class, loaded from the database for the
  /// submissions sheet.
  List<StudentEntity> _tabStudents = const [];
  List<StudentEntity> get students => _tabStudents;

  @override
  void initState() {
    super.initState();
    _resolveSubjectId().then((v) {
      if (mounted) setState(() => _subjectId = v);
    });
    TeacherService.instance.studentsForClass(widget.cls).then((list) {
      if (mounted) setState(() => _tabStudents = list);
    });
  }

  Future<String?> _resolveSubjectId() async {
    try {
      final rows = await TeacherService.instance.db
          .from('subjects')
          .select('id, name, code')
          .eq('department', widget.cls.department)
          .eq('semester', widget.cls.semester);
      final subject = widget.subject.toLowerCase();
      for (final r in rows as List) {
        final name = (r['name'] as String?)?.toLowerCase() ?? '';
        final code = (r['code'] as String?)?.toLowerCase() ?? '';
        if (name == subject || code == subject || name.contains(subject)) {
          return r['id']?.toString();
        }
      }
      if ((rows as List).isNotEmpty) return rows.first['id']?.toString();
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final assignments =
        svc.myAssignments.where((a) => a.classId == widget.cls.id).toList();
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: assignments.isEmpty
          ? DS.emptyState(
              dark: isDark,
              icon: Icons.assignment_rounded,
              title: 'No assignments yet',
              subtitle: 'Create your first assignment for this class.',
              action: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: DS.pillButton(
                    label: 'Create Assignment',
                    icon: Icons.add_rounded,
                    primary: true,
                    onTap: () => _createAssignment(isDark)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                  Expanded(
                    child: Text('Assignments (${assignments.length})',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? DS.textOnDark
                                : DS.textPrimary)),
                  ),
                  DS.pillButton(
                      label: 'Create',
                      icon: Icons.add_rounded,
                      primary: true,
                      onTap: () => _createAssignment(isDark)),
                ]),
                const SizedBox(height: 12),
                ...assignments.map((a) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: DS.card(
                        dark: isDark,
                        padding: const EdgeInsets.all(14),
                        onTap: () => _showSubmissions(a, isDark),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                width: 4,
                                height: 40,
                                decoration: BoxDecoration(
                                    color: a.status == 'published'
                                        ? DS.success
                                        : DS.warning,
                                    borderRadius:
                                        BorderRadius.circular(2)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(a.title,
                                        style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight:
                                                FontWeight.w800)),
                                    Text(
                                      'Due ${_fmt(a.dueDate)}',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: DS.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              DS.badge(a.status.toUpperCase(),
                                  fg: a.status == 'published'
                                      ? DS.success
                                      : DS.warning),
                            ]),
                            const SizedBox(height: 10),
                            Row(children: [
                              Icon(Icons.people_outline_rounded,
                                  size: 14, color: DS.textMuted),
                              const SizedBox(width: 4),
                              Text(
                                  '${a.submittedCount}/${a.totalStudents} Submitted',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const Spacer(),
                              if (a.description.isNotEmpty)
                                Flexible(
                                  child: Text(
                                    a.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: DS.textMuted),
                                  ),
                                ),
                            ]),
                          ],
                        ),
                      ),
                    )),
              ],
            ),
    );
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// Human-readable cutoff line under the submission-window chips.
  String _fmtCutoff(
      DateTime due,
      List<(String, Duration)> windows,
      int windowIdx,
      DateTime? customDeadline) {
    final dt = customDeadline ?? due.add(windows[windowIdx].$2);
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${_fmt(dt)} $h:$m';
  }

  void _createAssignment(bool isDark) {
    final title = TextEditingController();
    final desc = TextEditingController();
    final maxMarks = TextEditingController(text: '20');
    PickedFileData? picked;
    bool uploading = false;
    DateTime due = DateTime.now().add(const Duration(days: 7));
    String status = 'published';
    // Quick submission-window selection: index into [_windows]; -1 = custom.
    // Null deadline → the due date/time IS the cutoff.
    const windows = <(String, Duration)>[
      ('24 Hours', Duration(hours: 24)),
      ('48 Hours', Duration(hours: 48)),
      ('3 Days', Duration(days: 3)),
      ('7 Days', Duration(days: 7)),
    ];
    int windowIdx = 1; // default 48 hours (2 days) per spec
    DateTime? customDeadline;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return Padding(
          padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Create Assignment',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              const SizedBox(height: 4),
              Text('For ${widget.cls.name} • ${widget.subject}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted)),
              const SizedBox(height: 14),
              TextField(
                controller: title,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: desc,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description / Questions',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event_rounded, size: 16),
                    label: Text('Due: ${_fmt(due)}'),
                    onPressed: () async {
                      final p = await showDatePicker(
                        context: ctx,
                        initialDate: due,
                        firstDate: DateTime.now()
                            .subtract(const Duration(days: 30)),
                        lastDate: DateTime.now()
                            .add(const Duration(days: 365)),
                      );
                      if (p != null) setSheet(() => due = p);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                ToggleButtons(
                  isSelected: [status == 'draft', status == 'published'],
                  onPressed: (i) => setSheet(() =>
                      status = i == 0 ? 'draft' : 'published'),
                  borderRadius: BorderRadius.circular(8),
                  children: const [
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text('Draft')),
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text('Publish')),
                  ],
                ),
              ]),
              const SizedBox(height: 12),
              // ── Submission window (Part D) — quick chips + custom ──────
              Text('Submission window',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? DS.textMuted : DS.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < windows.length; i++)
                    ChoiceChip(
                      label: Text(windows[i].$1,
                          style: const TextStyle(fontSize: 12)),
                      selected: windowIdx == i && customDeadline == null,
                      onSelected: (_) =>
                          setSheet(() {
                            windowIdx = i;
                            customDeadline = null;
                          }),
                    ),
                  ChoiceChip(
                    label: const Text('Custom',
                        style: TextStyle(fontSize: 12)),
                    selected: customDeadline != null,
                    onSelected: (_) async {
                      final now = DateTime.now();
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: now.add(const Duration(days: 2)),
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 365)),
                      );
                      if (d == null) return;
                      if (!ctx.mounted) return;
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: TimeOfDay.fromDateTime(
                            now.add(const Duration(hours: 48))),
                      );
                      if (t == null) return;
                      setSheet(() => customDeadline =
                          DateTime(d.year, d.month, d.day, t.hour, t.minute));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Students can submit until: ${_fmtCutoff(due, windows, windowIdx, customDeadline)}',
                style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? DS.textMuted : DS.textSecondary),
              ),
              const SizedBox(height: 10),
              // Optional attachment — direct device upload, no URL paste.
              FilePickRow(
                picked: picked,
                uploading: uploading,
                onPick: () async {
                  final f = await pickTeacherFile(ctx);
                  if (f != null) setSheet(() => picked = f);
                },
                onClear: () => setSheet(() => picked = null),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: maxMarks,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Maximum Marks',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: DS.secondary),
                    onPressed: () async {
                      if (title.text.trim().isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                              content: Text('Please enter a title')),
                        );
                        return;
                      }
                      if (_subjectId == null) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Could not resolve subject for this class. Ask your admin to add subjects.')),
                        );
                        return;
                      }
                      final max = int.tryParse(maxMarks.text.trim());
                      if (max == null || max <= 0 || max > 1000) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Maximum marks must be a number from 1 to 1000')),
                        );
                        return;
                      }
                      // Upload attachment (if any) before creating the row so
                      // the DB record is complete on publish.
                      List<Map<String, dynamic>> attachments = const [];
                      if (picked != null) {
                        setSheet(() => uploading = true);
                        final up = await TeacherService.instance
                            .uploadTeacherFile(
                          bucket: 'attachments',
                          folder: title.text.trim().hashCode
                                  .toRadixString(36) +
                              DateTime.now()
                                  .millisecondsSinceEpoch
                                  .toRadixString(36),
                          fileName: picked!.name,
                          bytes: picked!.bytes,
                        );
                        setSheet(() => uploading = false);
                        if (up == null) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Attachment upload failed — try again.')),
                          );
                          return;
                        }
                        attachments = [
                          {
                            'path': up.path,
                            'name': up.name,
                            'type': up.type,
                            'bucket': 'attachments',
                          }
                        ];
                      }
                      try {
                        await TeacherService.instance.createAssignment(
                          classId: widget.cls.id,
                          subjectId: _subjectId!,
                          title: title.text.trim(),
                          description: desc.text.trim(),
                          dueDate: due,
                          status: status,
                          maxMarks: max,
                          attachments: attachments,
                          submissionDeadline: customDeadline ??
                              due.add(windows[windowIdx].$2),
                        );
                        if (mounted) Navigator.of(ctx).pop();
                        if (mounted) setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Assignment ${status == 'published' ? 'published' : 'saved as draft'}'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      } catch (e) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Failed: $e')),
                        );
                      }
                    },
                    child: Text(
                        status == 'published' ? 'Publish' : 'Save Draft',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }

  void _showSubmissions(AssignmentEntity a, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        expand: false,
        builder: (ctx, scroll) => FutureBuilder<List<SubmissionEntity>>(
          future: TeacherService.instance.submissionsForAssignment(a.id),
          builder: (ctx, snap) {
            final subs = snap.data ?? const <SubmissionEntity>[];
            final students = this.students;
            final submittedIds = subs.map((s) => s.studentId).toSet();
            final pending =
                students.where((s) => !submittedIds.contains(s.id)).toList();

            return Padding(
              padding: const EdgeInsets.all(20),
              child: ListView(
                controller: scroll,
                children: [
                  Text(a.title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? DS.textOnDark
                              : DS.textPrimary)),
                  Text('${subs.length} submissions • ${pending.length} pending',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: DS.textMuted)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: _stat('Submitted', subs.length, DS.success),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _stat('Pending', pending.length, DS.warning),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _stat('Graded',
                          subs.where((s) => s.status == 'graded').length,
                          DS.info),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  // Extend the submission window (Part D) — students can
                  // submit until the new cutoff; existing subs untouched.
                  OutlinedButton.icon(
                    icon: const Icon(Icons.update_rounded, size: 16),
                    label: const Text('Extend Deadline'),
                    onPressed: () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: now.add(const Duration(days: 1)),
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 60)),
                      );
                      if (d == null || !ctx.mounted) return;
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime:
                            TimeOfDay.fromDateTime(now.add(const Duration(hours: 24))),
                      );
                      if (t == null || !ctx.mounted) return;
                      final newDeadline =
                          DateTime(d.year, d.month, d.day, t.hour, t.minute);
                      final ok = await TeacherService.instance
                          .extendAssignmentDeadline(a.id, newDeadline);
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(ok
                            ? 'Deadline extended to '
                                '${newDeadline.day}/${newDeadline.month} '
                                '${newDeadline.hour.toString().padLeft(2, '0')}:${newDeadline.minute.toString().padLeft(2, '0')}'
                            : 'Could not extend the deadline. Try again.'),
                        backgroundColor:
                            ok ? DS.success : DS.danger,
                      ));
                      if (ok) Navigator.of(ctx).pop();
                    },
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),
                  ...subs.map((s) {
                    StudentEntity? stu;
                    for (final st in students) {
                      if (st.id == s.studentId) {
                        stu = st;
                        break;
                      }
                    }
                    final name = stu?.name ?? 'Student';
                    final roll = stu?.rollNumber ?? '—';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: DS.card(
                        dark: isDark,
                        padding: const EdgeInsets.all(12),
                        onTap: () => _evaluateSubmission(a, s, isDark),
                        child: Row(children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor:
                                DS.secondary.withValues(alpha: 0.15),
                            child: Text(
                                name.isNotEmpty
                                    ? name.substring(0, 1).toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                    color: DS.secondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800)),
                                Text(roll,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: DS.textMuted)),
                                if (s.fileUrls.isNotEmpty)
                                  Text(
                                      '${s.fileUrls.length} file(s) attached',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: DS.info)),
                              ],
                            ),
                          ),
                          if (s.status == 'graded' && s.grade != null)
                            Text('${s.grade}/${a.maxMarks}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800)),
                          if (s.annotatedFileUrls.isNotEmpty)
                            const Padding(
                              padding: EdgeInsets.only(left: 4),
                              child: Icon(Icons.draw_rounded,
                                  size: 16, color: Color(0xFF6366F1)),
                            ),
                          const SizedBox(width: 6),
                          DS.badge(s.status.toUpperCase(),
                              fg: s.status == 'graded'
                                  ? DS.success
                                  : DS.warning),
                        ]),
                      ),
                    );
                  }),
                  if (subs.isEmpty && !snap.hasData)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (subs.isEmpty)
                    DS.emptyState(
                        dark: isDark,
                        icon: Icons.inbox_rounded,
                        title: 'No submissions yet',
                        subtitle:
                            'Students will appear here once they submit.'),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _stat(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$count',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: color)),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color)),
        ],
      ),
    );
  }

  void _openReviewAnnotate(
      AssignmentEntity a, SubmissionEntity s, bool isDark) async {
    final saved = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ReviewAnnotateScreen(
          submissionId: s.id,
          assignmentId: a.id,
          assignmentTitle: a.title,
          studentId: s.studentId,
          studentName: _studentName(s.studentId),
          studentRoll: _studentRoll(s.studentId),
          originalPath: s.fileUrls.first,
          fileName: s.fileUrls.first.split('/').last,
          maxMarks: a.maxMarks,
          existingGrade: s.grade,
          existingFeedback: s.feedback,
          existingAnnotations: s.annotations,
          existingReviewedUrls: s.annotatedFileUrls,
        ),
      ),
    );
    if (saved == true && mounted) {
      await TeacherService.instance.refreshScoped();
      setState(() {});
    }
  }

  String _studentName(String studentId) {
    for (final st in students) {
      if (st.id == studentId) return st.name;
    }
    return 'Student';
  }

  String _studentRoll(String studentId) {
    for (final st in students) {
      if (st.id == studentId) return st.rollNumber;
    }
    return '—';
  }

  void _evaluateSubmission(
      AssignmentEntity a, SubmissionEntity s, bool isDark) {
    final grade = TextEditingController(text: s.grade?.toString() ?? '');
    final feedback = TextEditingController(text: s.feedback ?? '');
    bool saving = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDlg) {
        return AlertDialog(
          title: const Text('Evaluate Submission'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (s.fileUrls.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FilledButton.icon(
                    onPressed: () => _openReviewAnnotate(a, s, isDark),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        backgroundColor: const Color(0xFF6366F1)),
                    icon: const Icon(Icons.draw_rounded, size: 18),
                    label: const Text('Review & Annotate',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: OutlinedButton.icon(
                    onPressed: () => openStorageFile(context,
                        bucket: 'submissions',
                        pathOrUrl: s.fileUrls.first,
                        title: 'Submission — ${a.title}'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(40)),
                    icon: const Icon(Icons.picture_as_pdf_rounded,
                        size: 18, color: Color(0xFFDC2626)),
                    label: const Text('View File',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
              TextField(
                controller: grade,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Marks (out of ${a.maxMarks})',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: feedback,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Feedback (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: DS.secondary),
              onPressed: saving
                  ? null
                  : () async {
                      final g = num.tryParse(grade.text.trim());
                      if (g == null ||
                          g < 0 ||
                          g > a.maxMarks.toDouble()) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                            content: Text(
                                'Marks must be 0–${a.maxMarks}')));
                        return;
                      }
                      setDlg(() => saving = true);
                      try {
                        await TeacherService.instance.gradeSubmission(
                          submissionId: s.id,
                          grade: g,
                          feedback: feedback.text.trim(),
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Marks saved'),
                              duration: Duration(seconds: 2)),
                        );
                      } catch (e) {
                        setDlg(() => saving = false);
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Failed: $e')),
                        );
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save Review',
                      style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      }),
    );
  }
}

// =========================================================================
// NOTES TAB
// =========================================================================
class NotesTab extends StatefulWidget {
  final ClassEntity cls;
  final String subject;
  const NotesTab({super.key, required this.cls, required this.subject});
  @override
  State<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<NotesTab> {
  String? _subjectId;

  @override
  void initState() {
    super.initState();
    _resolveSubjectId().then((v) {
      if (mounted) setState(() => _subjectId = v);
    });
  }

  Future<String?> _resolveSubjectId() async {
    try {
      final rows = await TeacherService.instance.db
          .from('subjects')
          .select('id, name, code')
          .eq('department', widget.cls.department)
          .eq('semester', widget.cls.semester);
      final subject = widget.subject.toLowerCase();
      for (final r in rows as List) {
        final name = (r['name'] as String?)?.toLowerCase() ?? '';
        final code = (r['code'] as String?)?.toLowerCase() ?? '';
        if (name == subject || code == subject || name.contains(subject)) {
          return r['id']?.toString();
        }
      }
      if ((rows as List).isNotEmpty) return rows.first['id']?.toString();
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final notes =
        svc.myNotes.where((n) => n.classId == widget.cls.id).toList();
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(
                child: Text(
                    notes.isEmpty
                        ? 'No study material yet'
                        : '${notes.length} document${notes.length == 1 ? '' : 's'}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isDark ? DS.textOnDark : DS.textPrimary)),
              ),
              DS.pillButton(
                  label: 'Upload',
                  icon: Icons.upload_file_rounded,
                  primary: true,
                  onTap: () => _upload(isDark)),
            ]),
          ),
          Expanded(
            child: notes.isEmpty
                ? DS.emptyState(
                    dark: isDark,
                    icon: Icons.menu_book_rounded,
                    title: 'No study material yet',
                    subtitle:
                        'Upload PDF/PPT/DOC files for this class to share with your students.')
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: notes.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final n = notes[i];
                      return DS.card(
                        dark: isDark,
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                                color: DS.danger.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8)),
                            child: const Icon(Icons.picture_as_pdf_rounded,
                                color: DS.danger, size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(n.title,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800)),
                                Text(
                                    n.unit != null
                                        ? 'Unit ${n.unit} • ${n.fileType.toUpperCase()}'
                                        : n.fileType.toUpperCase(),
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: DS.textMuted)),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.open_in_new_rounded,
                                size: 18),
                            onPressed: () {
                              // file_url stores the Storage path — open the
                              // real viewer (signed URL generated on open).
                              openStorageFile(context,
                                  bucket: 'notes-files',
                                  pathOrUrl: n.fileUrl,
                                  title: n.title);
                            },
                          ),
                        ]),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _upload(bool isDark) {
    final title = TextEditingController();
    PickedFileData? picked;
    bool uploading = false;
    int unit = 1;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return Padding(
          padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Upload Notes',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              const SizedBox(height: 4),
              Text('For ${widget.cls.name} • ${widget.subject}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted)),
              const SizedBox(height: 14),
              TextField(
                controller: title,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              // Direct device upload — no URL paste.
              FilePickRow(
                picked: picked,
                uploading: uploading,
                onPick: () async {
                  final f = await pickTeacherFile(ctx);
                  if (f != null) setSheet(() => picked = f);
                },
                onClear: () => setSheet(() => picked = null),
              ),
              const SizedBox(height: 10),
              Row(children: [
                const Text('Unit: ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  onPressed: () =>
                      setSheet(() => unit = unit > 1 ? unit - 1 : 1),
                ),
                Text('$unit',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  onPressed: () => setSheet(() => unit++),
                ),
              ]),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                      onPressed: uploading
                          ? null
                          : () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: DS.secondary),
                    onPressed: uploading
                        ? null
                        : () async {
                            if (title.text.trim().isEmpty) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                    content: Text('Please enter a title')),
                              );
                              return;
                            }
                            if (picked == null) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Please choose a file from your device')),
                              );
                              return;
                            }
                            if (_subjectId == null) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Could not resolve subject for this class.')),
                              );
                              return;
                            }
                            setSheet(() => uploading = true);
                            try {
                              final up = await TeacherService.instance
                                  .uploadTeacherFile(
                                bucket: 'notes-files',
                                folder: widget.cls.id,
                                fileName: picked!.name,
                                bytes: picked!.bytes,
                              );
                              if (up == null) {
                                setSheet(() => uploading = false);
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                      content: Text(
                                          'Upload failed — try again.')),
                                );
                                return;
                              }
                              await TeacherService.instance.createNote(
                                classId: widget.cls.id,
                                subjectId: _subjectId!,
                                title: title.text.trim(),
                                unit: unit,
                                storagePath: up.path,
                                fileType: up.type,
                                fileSizeKb: up.sizeKb,
                              );
                              if (mounted) Navigator.of(ctx).pop();
                              if (mounted) setState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Note uploaded')),
                              );
                            } catch (e) {
                              setSheet(() => uploading = false);
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Failed: $e')),
                              );
                            }
                          },
                    child: const Text('Upload',
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}

// =========================================================================
// ANNOUNCEMENTS TAB
// =========================================================================
class AnnouncementsTab extends StatefulWidget {
  final ClassEntity cls;
  final String subject;
  const AnnouncementsTab(
      {super.key, required this.cls, required this.subject});
  @override
  State<AnnouncementsTab> createState() => _AnnouncementsTabState();
}

class _AnnouncementsTabState extends State<AnnouncementsTab> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final items = svc.myAnnouncements
        .where((a) => a.classId == null || a.classId == widget.cls.id)
        .toList();
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(
                child: Text(
                    items.isEmpty
                        ? 'No announcements'
                        : '${items.length} announcement${items.length == 1 ? '' : 's'}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isDark ? DS.textOnDark : DS.textPrimary)),
              ),
              // Manage Official Updates — visible only to authorized teachers.
              FutureBuilder<bool>(
                future: TeacherService.instance.canManageOfficialUpdates(),
                builder: (ctx, snap) => (snap.data == true)
                    ? IconButton(
                        tooltip: 'Manage Official Updates',
                        icon: Icon(Icons.settings_suggest_rounded,
                            size: 20,
                            color: isDark
                                ? DS.textOnDark
                                : DS.textPrimary),
                        onPressed: () => _manageUpdates(isDark),
                      )
                    : const SizedBox.shrink(),
              ),
              DS.pillButton(
                  label: 'New Post',
                  icon: Icons.add_rounded,
                  primary: true,
                  onTap: () => _newPost(isDark)),
            ]),
          ),
          Expanded(
            child: items.isEmpty
                ? DS.emptyState(
                    dark: isDark,
                    icon: Icons.campaign_rounded,
                    title: 'No announcements yet',
                    subtitle:
                        'Post updates directly to this class — students will see them in their portal.')
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final a = items[i];
                      return DS.card(
                        dark: isDark,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                    color: a.isExpired
                                        ? DS.textMuted.withValues(alpha: 0.15)
                                        : DS.info.withValues(alpha: 0.12),
                                    borderRadius:
                                        BorderRadius.circular(6)),
                                child: Text(a.isExpired
                                        ? 'EXPIRED'
                                        : a.priority.toUpperCase(),
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: a.isExpired
                                            ? DS.textMuted
                                            : DS.info,
                                        letterSpacing: 0.5)),
                              ),
                              const Spacer(),
                              Text(_relative(a.publishedAt),
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: DS.textMuted)),
                              // Delete (with confirmation) — RLS limits the
                              // delete to the author's own rows.
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Delete announcement',
                                icon: Icon(Icons.delete_outline_rounded,
                                    size: 18,
                                    color: DS.danger.withValues(alpha: 0.8)),
                                onPressed: () => _confirmDelete(a, isDark),
                              ),
                            ]),
                            const SizedBox(height: 8),
                            Text(a.title,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text(a.message,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: DS.textMuted,
                                    height: 1.4)),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// Publishing center: teacher picks Announcement | AKTU Update |
  /// College Circular. Normal teachers go straight to the announcement
  /// flow (unchanged); authorized teachers get the full picker.
  /// Manage Official Updates (authorized teachers): tabs + edit/publish/unpublish.
  Future<void> _manageUpdates(bool isDark) async {
    await OfficialUpdatesManageSheet.show(context, isDark);
    if (mounted) setState(() {});
  }

  Future<void> _newPost(bool isDark) async {
    final picked = await OfficialUpdatesSheet.showTypePicker(context, isDark);
    if (!mounted) return;
    if (picked == 'announcement' || picked == null) {
      _post(isDark);
      return;
    }
    // 'AKTU' or 'College' → dedicated form.
    final done = await OfficialUpdatesSheet.showForm(
      context,
      source: picked,
      isDark: isDark,
    );
    if (done == true && mounted) setState(() {});
  }

  String _relative(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }

  Future<void> _confirmDelete(AnnouncementEntity a, bool isDark) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? DS.cardDark : Colors.white,
        title: const Text('Delete this announcement?',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        content: Text(
            '"${a.title}" will be removed and students will no longer see it.',
            style: const TextStyle(fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DS.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final success =
        await TeacherService.instance.deleteAnnouncement(a.id);
    if (!mounted) return;
    if (success) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Announcement deleted')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not delete — you can only delete your own posts')),
      );
    }
  }

  void _post(bool isDark) {
    final title = TextEditingController();
    final body = TextEditingController();
    String priority = 'normal';
    String expiry = 'never'; // never | 24h | 3d | 7d | custom
    bool submitting = false; // guards double-tap → duplicate inserts

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return Padding(
          padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('New Announcement',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              const SizedBox(height: 4),
              Text('Audience: ${widget.cls.name}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted)),
              const SizedBox(height: 14),
              TextField(
                controller: title,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: body,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                const Text('Priority: ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                ToggleButtons(
                  isSelected: [
                    priority == 'normal',
                    priority == 'high',
                    priority == 'urgent'
                  ],
                  onPressed: (i) => setSheet(() => priority =
                      ['normal', 'high', 'urgent'][i]),
                  borderRadius: BorderRadius.circular(8),
                  children: const [
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('Normal')),
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('High')),
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('Urgent')),
                  ],
                ),
              ]),
              const SizedBox(height: 12),
              // Expiry: students stop seeing the post after this time.
              Row(children: [
                const Text('Expires: ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Expanded(
                  child: DropdownButton<String>(
                    value: expiry,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 'never', child: Text('Never')),
                      DropdownMenuItem(
                          value: '24h', child: Text('After 24 hours')),
                      DropdownMenuItem(
                          value: '3d', child: Text('After 3 days')),
                      DropdownMenuItem(
                          value: '7d', child: Text('After 7 days')),
                    ],
                    onChanged: (v) =>
                        setSheet(() => expiry = v ?? 'never'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                      onPressed: submitting
                          ? null
                          : () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor:
                            submitting ? DS.textMuted : DS.secondary,
                        disabledForegroundColor: Colors.white70,
                        disabledBackgroundColor: DS.textMuted),
                    // Double-submit guard: while the request is in flight the
                    // button is disabled AND the handler early-returns, so a
                    // rapid second tap can never create a second row.
                    onPressed: submitting
                        ? null
                        : () async {
                            if (submitting) return; // belt & braces
                            if (title.text.trim().isEmpty) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                    content: Text('Please enter a title.')),
                              );
                              return;
                            }
                            setSheet(() => submitting = true);
                            final now = DateTime.now();
                            final DateTime? expiresAt = switch (expiry) {
                              '24h' => now.add(const Duration(hours: 24)),
                              '3d' => now.add(const Duration(days: 3)),
                              '7d' => now.add(const Duration(days: 7)),
                              _ => null,
                            };
                            try {
                              await TeacherService.instance
                                  .createAnnouncement(
                                title: title.text.trim(),
                                message: body.text.trim(),
                                priority: priority,
                                classId: widget.cls.id,
                                expiresAt: expiresAt,
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (mounted) setState(() {});
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Row(children: [
                                    Icon(Icons.check_circle_rounded,
                                        color: Colors.white, size: 18),
                                    SizedBox(width: 8),
                                    Expanded(
                                        child: Text(
                                            'Announcement published successfully.')),
                                  ]),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } catch (e) {
                              // Re-enable so the teacher can retry — never
                              // leave the button stuck on "Publishing…".
                              if (ctx.mounted) {
                                setSheet(() => submitting = false);
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Row(children: [
                                      Icon(Icons.error_outline_rounded,
                                          color: Colors.white, size: 18),
                                      SizedBox(width: 8),
                                      Expanded(
                                          child: Text(
                                              'Announcement could not be published. Please try again.')),
                                    ]),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            }
                          },
                    icon: submitting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.campaign_rounded,
                            color: Colors.white, size: 18),
                    label: Text(submitting ? 'Publishing…' : 'Publish',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}

// =========================================================================
// MARKS TAB
// =========================================================================
class MarksTab extends StatefulWidget {
  final ClassEntity cls;
  final String subject;
  final List<StudentEntity> students;
  const MarksTab({
    super.key,
    required this.cls,
    required this.subject,
    required this.students,
  });
  @override
  State<MarksTab> createState() => _MarksTabState();
}

class _MarksTabState extends State<MarksTab> {
  String _exam = 'CAE 1';
  final Map<String, num> _draft = {};
  bool _loading = true;
  String? _subjectId;

  static const Map<String, num> _maxMarks = {
    'CAE 1': 30,
    'CAE 2': 30,
    'Practical/File': 25,
    'Assignment': 15,
    'Other Internal': 10,
  };

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final subjectId = await _resolveSubjectId();
    if (!mounted) return;
    setState(() {
      _subjectId = subjectId;
      _loading = false;
    });
    await _loadMarksFor(_exam);
  }

  Future<String?> _resolveSubjectId() async {
    try {
      final rows = await TeacherService.instance.db
          .from('subjects')
          .select('id, name, code')
          .eq('department', widget.cls.department)
          .eq('semester', widget.cls.semester);
      final subject = widget.subject.toLowerCase();
      for (final r in rows as List) {
        final name = (r['name'] as String?)?.toLowerCase() ?? '';
        final code = (r['code'] as String?)?.toLowerCase() ?? '';
        if (name == subject || code == subject || name.contains(subject)) {
          return r['id']?.toString();
        }
      }
      if ((rows as List).isNotEmpty) return rows.first['id']?.toString();
    } catch (_) {}
    return null;
  }

  Future<void> _loadMarksFor(String exam) async {
    await TeacherService.instance.loadMarks(
      classId: widget.cls.id,
      exam: exam,
    );
    if (!mounted) return;
    setState(() {
      _draft.clear();
      final svc = TeacherService.instance;
      for (final s in widget.students) {
        final m = svc.getMarks(
          classId: widget.cls.id,
          exam: exam,
          studentId: s.id,
        );
        if (m != null) _draft[s.id] = m;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxMark = _maxMarks[_exam] ?? 30;
    final entered = _draft.length;
    final pending = widget.students.length - entered;
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: isDark ? DS.cardDark : Colors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: DropdownButton<String>(
                            value: _exam,
                            underline: const SizedBox.shrink(),
                            isExpanded: true,
                            items: _maxMarks.keys
                                .map((k) => DropdownMenuItem(
                                    value: k,
                                    child: Text(
                                        '$k (Max ${_maxMarks[k]!.toInt()})',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13))))
                                .toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                _exam = v;
                                _loading = true;
                              });
                              _loadMarksFor(v).then((_) {
                                if (mounted) setState(() => _loading = false);
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                              color: DS.info.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8)),
                          child: Text('Entered $entered/$pending',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: DS.info)),
                        ),
                      ]),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (widget.students.isEmpty)
                        DS.emptyState(
                            dark: isDark,
                            icon: Icons.people_outline_rounded,
                            title: 'No students',
                            subtitle:
                                'No students enrolled in this class.')
                      else
                        ...widget.students.map((s) => Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              child: DS.card(
                                dark: isDark,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(s.name,
                                            style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight:
                                                    FontWeight.w800)),
                                        Text(s.rollNumber,
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: DS.textMuted)),
                                      ],
                                    ),
                                  ),
                                  // Per-student performance overview
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Performance breakdown',
                                    icon: Icon(
                                        Icons.insights_rounded,
                                        size: 18,
                                        color: DS.info),
                                    onPressed: () =>
                                        _showPerformance(s, isDark),
                                  ),
                                  SizedBox(
                                    width: 84,
                                    height: 38,
                                    child: TextField(
                                      controller: TextEditingController(
                                          text: _draft[s.id]?.toString() ??
                                              ''),
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      decoration: InputDecoration(
                                        hintText: '/ ${maxMark.toInt()}',
                                        isDense: true,
                                        fillColor: isDark
                                            ? DS.cardDark
                                            : DS.bgLight,
                                        filled: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(6)),
                                      ),
                                      onChanged: (v) {
                                        final n = num.tryParse(v);
                                        if (n != null &&
                                            n >= 0 &&
                                            n <= maxMark) {
                                          setState(() => _draft[s.id] = n);
                                        }
                                      },
                                    ),
                                  ),
                                ]),
                              ),
                            )),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? DS.cardDark : Colors.white,
                    border: Border(
                        top: BorderSide(
                            color:
                                isDark ? DS.borderDark : DS.borderLight)),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: DS.pillButton(
                          label: 'Save Marks',
                          icon: Icons.save_rounded,
                          primary: true,
                          onTap: _saveMarks),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _draft.clear();
                          TeacherService.instance.saveMarks(
                            classId: widget.cls.id,
                            subjectId: _subjectId ?? '',
                            exam: _exam,
                            marks: const {},
                          );
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Marks reset for this exam'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Reset'),
                    ),
                  ]),
                ),
              ],
            ),
    );
  }

  Future<void> _saveMarks() async {
    if (_subjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Could not resolve subject for this class. Ask your admin to add subjects.'),
        duration: Duration(seconds: 3),
      ));
      return;
    }
    try {
      await TeacherService.instance.saveMarks(
        classId: widget.cls.id,
        subjectId: _subjectId!,
        exam: _exam,
        marks: Map.of(_draft),
        maxMarks: _maxMarks[_exam] ?? 100,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Saved ${_draft.length} marks for $_exam'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save marks: $e')),
        );
      }
    }
  }

  /// Per-student performance breakdown across all mark components,
  /// with overall percentage and an accessible (color + label) indicator.
  Future<void> _showPerformance(StudentEntity s, bool isDark) async {
    final svc = TeacherService.instance;
    // Load every component's real marks for this class first.
    for (final exam in _maxMarks.keys) {
      if (!svc.hasSavedMarks(
          classId: widget.cls.id, exam: exam)) {
        await svc.loadMarks(classId: widget.cls.id, exam: exam);
      }
    }
    if (!mounted) return;

    final rows = <({String label, num? got, num max})>[
      for (final e in _maxMarks.entries)
        (
          label: e.key,
          got: svc.getMarks(
              classId: widget.cls.id,
              exam: e.key,
              studentId: s.id),
          max: e.value,
        ),
    ];
    final scored =
        rows.where((r) => r.got != null).toList();
    final totalGot = scored.fold<num>(0, (a, r) => a + r.got!);
    final totalMax =
        scored.fold<num>(0, (a, r) => a + r.max);
    final pct = totalMax > 0 ? (totalGot / totalMax * 100) : null;

    // Accessible indicator: color + text + symbol, never color alone.
    (Color, String, String) band(double p) {
      if (p >= 85) {
        return (const Color(0xFF059669), '● Excellent', '85–100%');
      } else if (p >= 70) {
        return (const Color(0xFF2563EB), '● Good', '70–84%');
      } else if (p >= 50) {
        return (const Color(0xFFD97706), '● Needs Attention', '50–69%');
      }
      return (const Color(0xFFDC2626), '● At Risk', 'Below 50%');
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Student Performance',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? DS.textOnDark : DS.textPrimary)),
            const SizedBox(height: 2),
            Text('${s.name} · ${s.rollNumber} · ${widget.subject}',
                style: TextStyle(
                    fontSize: 12, color: DS.textMuted)),
            const SizedBox(height: 14),
            ...rows.map((r) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Expanded(
                        child: Text(r.label,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700))),
                    Text(
                      r.got == null
                          ? 'Not entered'
                          : '${r.got} / ${r.max.toInt()}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: r.got == null
                              ? DS.textMuted
                              : (isDark
                                  ? DS.textOnDark
                                  : DS.textPrimary)),
                    ),
                  ]),
                )),
            const Divider(height: 20),
            Row(children: [
              const Expanded(
                  child: Text('Overall',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900))),
              Text(
                pct == null
                    ? 'No marks yet'
                    : '${totalGot.toStringAsFixed(0)} / ${totalMax.toStringAsFixed(0)}  ·  ${pct!.toStringAsFixed(0)}%',
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w900),
              ),
            ]),
            if (pct != null) ...[
              const SizedBox(height: 8),
              Builder(builder: (context) {
                final (color, label, range) =
                    band(pct!);
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text('$label  ($range)',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: color)),
                );
              }),
            ],
            const SizedBox(height: 6),
            Text(
              'Overall is calculated only from components that have marks entered.',
              style: TextStyle(
                  fontSize: 10, color: DS.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// PERFORMANCE TAB
// =========================================================================
class PerformanceTab extends StatelessWidget {
  final ClassEntity cls;
  final String subject;
  final List<StudentEntity> students;
  const PerformanceTab(
      {super.key,
      required this.cls,
      this.subject = '',
      required this.students});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (students.isEmpty) {
      return Scaffold(
        backgroundColor: isDark ? DS.bgDark : DS.bgLight,
        body: DS.emptyState(
            dark: isDark,
            icon: Icons.bar_chart_rounded,
            title: 'No data yet',
            subtitle:
                'Performance will appear once students are enrolled.'),
      );
    }
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DS.sectionHeader('Class Roster',
              '${students.length} students', dark: isDark),
          ...students.map((s) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                child: DS.card(
                  dark: isDark,
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800)),
                          Text(s.rollNumber,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: DS.textMuted)),
                        ],
                      ),
                    ),
                    DS.badge('Enrolled', fg: DS.info),
                  ]),
                ),
              )),
        ],
      ),
    );
  }
}

// =========================================================================
// DOCUMENTS TAB
// =========================================================================
class DocumentsTab extends StatelessWidget {
  final ClassEntity cls;
  final String subject;
  const DocumentsTab({super.key, required this.cls, required this.subject});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final notes = svc.myNotes.where((n) => n.classId == cls.id).toList();
    final assignments =
        svc.myAssignments.where((a) => a.classId == cls.id).toList();

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DS.sectionHeader('Notes & Study Material',
              '${notes.length} document${notes.length == 1 ? '' : 's'}',
              dark: isDark),
          if (notes.isEmpty)
            DS.emptyState(
                dark: isDark,
                icon: Icons.menu_book_rounded,
                title: 'No documents',
                subtitle:
                    'Upload PDF/PPT/DOC files from the Notes tab.'),
          ...notes.map((n) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                child: DS.card(
                  dark: isDark,
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                          color: DS.danger.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.picture_as_pdf_rounded,
                          color: DS.danger, size: 16),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.title,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800)),
                          Text(
                              '${n.subject} • ${n.fileType.toUpperCase()}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: DS.textMuted)),
                        ],
                      ),
                    ),
                  ]),
                ),
              )),
          const SizedBox(height: 16),
          DS.sectionHeader('Assignments',
              '${assignments.length} created for this class', dark: isDark),
          ...assignments.map((a) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                child: DS.card(
                  dark: isDark,
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                          color: DS.warning.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.assignment_rounded,
                          color: DS.warning, size: 16),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800)),
                          Text(
                              '${a.submittedCount}/${a.totalStudents} submitted • ${a.status}',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: DS.textMuted)),
                        ],
                      ),
                    ),
                  ]),
                ),
              )),
        ],
      ),
    );
  }
}

// =========================================================================
// ACTIVITY TAB
// =========================================================================
class ActivityTab extends StatelessWidget {
  final ClassEntity cls;
  final String subject;
  const ActivityTab({super.key, required this.cls, required this.subject});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final items = <_ActItem>[];
    for (final a in svc.myAnnouncements
        .where((a) => a.classId == null || a.classId == cls.id)) {
      items.add(_ActItem('Announcement published', a.title, a.publishedAt,
          Icons.campaign_rounded, DS.info));
    }
    for (final n in svc.myNotes.where((n) => n.classId == cls.id)) {
      items.add(_ActItem('Notes uploaded', n.title, n.createdAt,
          Icons.upload_file_rounded, DS.secondary));
    }
    for (final asg
        in svc.myAssignments.where((a) => a.classId == cls.id)) {
      items.add(_ActItem(
          'Assignment ${asg.status}', asg.title, asg.createdAt,
          Icons.assignment_rounded, DS.warning));
    }
    items.sort((a, b) => b.ts.compareTo(a.ts));
    if (items.isEmpty) {
      return Scaffold(
        backgroundColor: isDark ? DS.bgDark : DS.bgLight,
        body: DS.emptyState(
            dark: isDark,
            icon: Icons.history_rounded,
            title: 'No activity yet',
            subtitle:
                'Your actions in this class will appear here.'),
      );
    }
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 6),
        itemBuilder: (_, i) {
          final a = items[i];
          return DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: a.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(a.icon, color: a.color, size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.title,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                    Text(a.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: DS.textMuted)),
                  ],
                ),
              ),
              Text(_relative(a.ts),
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: DS.textMuted)),
            ]),
          );
        },
      ),
    );
  }

  String _relative(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${(diff.inDays / 7).floor()}w';
  }
}

class _ActItem {
  final String title;
  final String detail;
  final DateTime ts;
  final IconData icon;
  final Color color;
  _ActItem(this.title, this.detail, this.ts, this.icon, this.color);
}

// =========================================================================
// ELIGIBILITY TAB — exam-wise cutoff eligibility for THIS class
// =========================================================================
class EligibilityTab extends StatefulWidget {
  final ClassEntity cls;
  final String subject;
  const EligibilityTab({super.key, required this.cls, required this.subject});
  @override
  State<EligibilityTab> createState() => _EligibilityTabState();
}

class _EligibilityTabState extends State<EligibilityTab> {
  final _svc = EligibilityService.instance;
  bool _loading = true;
  List<Map<String, dynamic>> _rules = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final all = await _svc.myRules();
    final mine = all
        .where((r) => (r['class_id']?.toString() ?? '') == widget.cls.id)
        .toList();
    if (mounted) setState(() { _rules = mine; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) {
      return Scaffold(
        backgroundColor: isDark ? DS.bgDark : DS.bgLight,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: RefreshIndicator(
        onRefresh: _reload,
        child: _rules.isEmpty
            ? ListView(children: [
                const SizedBox(height: 110),
                DS.emptyState(
                  dark: isDark,
                  icon: Icons.fact_check_rounded,
                  title: 'No eligibility rules for ${widget.cls.name}',
                  subtitle:
                      'Create a rule per exam — attendance is calculated only up to the cutoff date, then finalized as a permanent snapshot.',
                  action: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: DS.pillButton(
                      label: 'New Eligibility Rule',
                      icon: Icons.add_rounded,
                      primary: true,
                      onTap: () => showEligibilityRuleSheet(context, isDark,
                          presetClassId: widget.cls.id,
                          presetSubject:
                              widget.subject.isNotEmpty ? widget.subject : null,
                          onSaved: _reload),
                    ),
                  ),
                ),
              ])
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(children: [
                    Expanded(
                      child: Text('Eligibility Rules (${_rules.length})',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? DS.textOnDark
                                  : DS.textPrimary)),
                    ),
                    DS.pillButton(
                      label: 'New Rule',
                      icon: Icons.add_rounded,
                      primary: true,
                      onTap: () => showEligibilityRuleSheet(context, isDark,
                          presetClassId: widget.cls.id,
                          presetSubject:
                              widget.subject.isNotEmpty ? widget.subject : null,
                          onSaved: _reload),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  for (final r in _rules)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ruleCard(r, isDark),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _ruleCard(Map<String, dynamic> r, bool isDark) {
    final subj = r['subject'];
    final subjectName = subj is Map ? (subj['name']?.toString() ?? '') : '';
    final subjectCode = subj is Map ? (subj['code']?.toString() ?? '') : '';
    final finalized = r['status'] == 'finalized';
    final statusColor = finalized ? DS.success : DS.warning;

    return DS.card(
      dark: isDark,
      padding: const EdgeInsets.all(14),
      onTap: () async {
        await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: isDark ? DS.cardDark : Colors.white,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (ctx) =>
              EligibilityDetailSheet(rule: r, onChanged: _reload),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text('${r['exam_type']} — $subjectName',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border:
                    Border.all(color: statusColor.withValues(alpha: 0.4)),
              ),
              child: Text(finalized ? 'FINALIZED' : 'DRAFT',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      color: statusColor)),
            ),
          ]),
          const SizedBox(height: 4),
          Text(subjectCode,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: DS.textMuted)),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 4, children: [
            _meta(Icons.percent_rounded, 'Min ${r['min_percentage']}%'),
            _meta(Icons.event_rounded, 'Cutoff ${r['cutoff_date']}'),
          ]),
        ],
      ),
    );
  }

  Widget _meta(IconData i, String t) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 13, color: DS.textMuted),
        const SizedBox(width: 4),
        Text(t,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: DS.textMuted)),
      ]);
}
