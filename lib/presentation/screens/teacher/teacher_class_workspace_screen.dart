import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/data/entities.dart';
import '../../../core/design/design_system.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/teacher/teacher_service.dart';
import 'class_workspace_tabs.dart';

/// One Teacher + One Assigned Class + One Subject.
/// Always rendered inside TeacherShell, but reachable via
/// /teacher/class as well.
class TeacherClassWorkspaceScreen extends StatefulWidget {
  final ClassEntity classEntity;
  final String subject;
  final int initialTabIndex;

  const TeacherClassWorkspaceScreen({
    super.key,
    required this.classEntity,
    required this.subject,
    this.initialTabIndex = 0,
  });

  @override
  State<TeacherClassWorkspaceScreen> createState() =>
      _TeacherClassWorkspaceScreenState();
}

class _TeacherClassWorkspaceScreenState
    extends State<TeacherClassWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  late ClassEntity _cls;
  late String _subject;
  late TabController _tab;
  List<StudentEntity> _students = const [];

  @override
  void initState() {
    super.initState();
    _cls = widget.classEntity;
    _subject = widget.subject;
    _loadStudents();
    _tab = TabController(
      length: 11,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await TeacherService.instance.init();
      // Keep class/subject context in sync.
      TeacherService.instance.setSelectedClass(_cls);
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = Get.find<AuthController>();
    final teacherName = TeacherService.instance.teacherName.isNotEmpty
        ? TeacherService.instance.teacherName
        : (auth.currentUser.value?.name ?? 'Teacher');
    final students = _students;
    if (students.isEmpty) {
      // Hydrate rosters asynchronously (real database data).
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadStudents());
    }

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      appBar: AppBar(
        backgroundColor: isDark ? DS.cardDark : Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded,
              color: isDark ? DS.textOnDark : DS.textPrimary),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              Get.offAllNamed(AppRoutes.teacherShell);
            }
          },
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: DS.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(_cls.name,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: DS.secondary)),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(_subject.isNotEmpty ? _subject : 'Class Workspace',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
            ),
          ],
        ),
        actions: [
          _classSwitcher(isDark),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: () => _showClassSwitcher(isDark),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: isDark ? DS.cardDark : Colors.white,
            child: TabBar(
              controller: _tab,
              isScrollable: true,
              labelColor: DS.secondary,
              unselectedLabelColor: DS.textMuted,
              indicatorColor: DS.secondary,
              labelStyle: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800),
              tabs: const [
                Tab(text: 'Overview'),
                Tab(text: 'Students'),
                Tab(text: 'Attendance'),
                Tab(text: 'Assignments'),
                Tab(text: 'Notes'),
                Tab(text: 'Announcements'),
                Tab(text: 'Marks'),
                Tab(text: 'Performance'),
                Tab(text: 'Eligibility'),
                Tab(text: 'Documents'),
                Tab(text: 'Activity'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          OverviewTab(
            cls: _cls,
            subject: _subject,
            teacherName: teacherName,
            students: students,
            onQuickAction: (i) => _tab.animateTo(i),
          ),
          StudentsTab(cls: _cls, students: students),
          AttendanceTab(cls: _cls, subject: _subject, students: students),
          AssignmentsTab(cls: _cls, subject: _subject),
          NotesTab(cls: _cls, subject: _subject),
          AnnouncementsTab(cls: _cls, subject: _subject),
          MarksTab(cls: _cls, subject: _subject, students: students),
          PerformanceTab(cls: _cls, subject: _subject, students: students),
          EligibilityTab(cls: _cls, subject: _subject),
          DocumentsTab(cls: _cls, subject: _subject),
          ActivityTab(cls: _cls, subject: _subject),
        ],
      ),
    );
  }

  Widget _classSwitcher(bool isDark) {
    final classes = TeacherService.instance.myClasses;
    if (classes.length <= 1) return const SizedBox.shrink();
    return PopupMenuButton<ClassEntity>(
      tooltip: 'Switch class',
      position: PopupMenuPosition.under,
      itemBuilder: (_) => classes
          .map((c) => PopupMenuItem<ClassEntity>(
                value: c,
                child: Text('${c.name} • ${c.department}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ))
          .toList(),
      onSelected: (c) {
        TeacherService.instance.setSelectedClass(c);
        setState(() {
          _cls = c;
          _subject = TeacherService.instance.selectedSubject;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: DS.secondary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: DS.secondary.withValues(alpha: 0.3)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.swap_horiz_rounded, size: 14, color: DS.secondary),
          const SizedBox(width: 4),
          Text('Switch class',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isDark ? DS.textOnDark : DS.textPrimary)),
        ]),
      ),
    );
  }

  Future<void> _loadStudents() async {
    if (!mounted) return;
    final list = await TeacherService.instance.studentsForClass(_cls);
    if (mounted && list.isNotEmpty) {
      setState(() => _students = list);
    }
  }

  void _showClassSwitcher(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Switch to another class',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? DS.textOnDark : DS.textPrimary)),
            const SizedBox(height: 12),
            ...TeacherService.instance.myClasses.map((c) {
              final isMe = c.id == _cls.id;
              return ListTile(
                leading: Icon(
                    isMe ? Icons.check_circle_rounded : Icons.class_rounded,
                    color: isMe ? DS.success : DS.secondary),
                title: Text('${c.name} • ${c.department}',
                    style: TextStyle(
                        fontWeight:
                            isMe ? FontWeight.w800 : FontWeight.w600)),
                subtitle: Text('Sec ${c.section} • Sem ${c.semester}'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  TeacherService.instance.setSelectedClass(c);
                  setState(() {
                    _cls = c;
                    _subject = TeacherService.instance.selectedSubject;
                  });
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}

