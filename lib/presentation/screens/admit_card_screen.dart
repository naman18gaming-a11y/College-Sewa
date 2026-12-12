import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';

/// Subject row on the admit card, hydrated from `admit_cards` + `exam_schedule`.
class _Subject {
  const _Subject({
    required this.code,
    required this.name,
    required this.date,
    required this.time,
  });
  final String code;
  final String name;
  final String date;
  final String time;
}

class AdmitCardScreen extends StatefulWidget {
  const AdmitCardScreen({super.key});

  @override
  State<AdmitCardScreen> createState() => _AdmitCardScreenState();
}

class _AdmitCardScreenState extends State<AdmitCardScreen> {
  final _isLoading = true.obs;
  Map<String, String> _student = {};
  List<_Subject> _subjects = [];

  @override
  void initState() {
    super.initState();
    _loadAdmitCard();
  }

  Future<void> _loadAdmitCard() async {
    _isLoading.value = true;
    try {
      final db = Supabase.instance.client;
      final uid = db.auth.currentUser?.id;
      if (uid == null) {
        _student = {};
        _subjects = [];
        return;
      }

      // 1) Real student identity.
      final prof = await db
          .from('profiles')
          .select('full_name')
          .eq('id', uid)
          .maybeSingle();
      final stu = await db
          .from('students')
          .select('roll_number, course, class_id, classes(name, department, semester)')
          .eq('id', uid)
          .maybeSingle();
      final cls = stu?['classes'];
      _student = {
        'name': (prof?['full_name'] as String?) ?? '',
        'rollNumber': (stu?['roll_number'] as String?) ?? '',
        'course': (stu?['course'] as String?) ?? 'B.Tech',
        'branch':
            cls is Map ? (cls['department']?.toString() ?? '') : '',
        'semester': cls is Map && cls['semester'] != null
            ? '${cls['semester']}th Semester'
            : '',
        'examType': 'End Term Examination',
      };

      // 2) Real exam entries for this student (issued admit cards first,
      //    falling back to the published exam schedule for their class).
      final cards = await db
          .from('admit_cards')
          .select('exam_name, exam_date, start_time, room_no, seat_no')
          .eq('student_id', uid)
          .order('exam_date');
      if ((cards as List).isNotEmpty) {
        _subjects = cards.map((r) {
          final map = r as Map<String, dynamic>;
          final d = DateTime.tryParse(map['exam_date']?.toString() ?? '');
          return _Subject(
            code: (map['seat_no'] as String?) ?? '',
            name: (map['exam_name'] as String?) ?? '',
            date: d != null
                ? '${d.day} ${_month(d.month)} ${d.year}'
                : '',
            time: _ampm(map['start_time']?.toString() ?? ''),
          );
        }).toList();
      } else {
        final classId = stu?['class_id']?.toString() ?? '';
        if (classId.isNotEmpty) {
          final rows = await db
              .from('exam_schedule')
              .select('room, exam_date, start_time, subject:subjects(name, code)')
              .eq('class_id', classId)
              .order('exam_date');
          _subjects = (rows as List).map((r) {
            final map = r as Map<String, dynamic>;
            final subj = map['subject'];
            final d = DateTime.tryParse(map['exam_date']?.toString() ?? '');
            return _Subject(
              code: subj is Map ? (subj['code']?.toString() ?? '') : '',
              name: subj is Map ? (subj['name']?.toString() ?? '') : '',
              date: d != null
                  ? '${d.day} ${_month(d.month)} ${d.year}'
                  : '',
              time: _ampm(map['start_time']?.toString() ?? ''),
            );
          }).toList();
        }
      }
    } catch (_) {
      _student = {};
      _subjects = [];
    } finally {
      _isLoading.value = false;
    }
  }

  static String _month(int m) => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ][m - 1];

  static String _ampm(String t) {
    final parts = t.split(':');
    if (parts.length < 2) return t;
    var h = int.tryParse(parts[0]) ?? 0;
    final min = parts[1];
    final am = h < 12;
    if (h == 0) h = 12;
    if (h > 12) h -= 12;
    return '$h:$min ${am ? 'AM' : 'PM'}';
  }

  String get _qrPayload => jsonEncode({
        'rollNumber': _student['rollNumber'],
        'name': _student['name'],
        'examType': _student['examType'],
        'date': DateTime.now().toIso8601String().split('T').first,
      });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final scaffoldBg =
        isDark ? AppColors.surfaceDark : AppColors.surface;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: const Text('Admit Card'),
        backgroundColor: scaffoldBg,
        elevation: 0,
        actions: [
          Obx(
            () => IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _isLoading.value
                  ? null
                  : () {
                      HapticUtil.light();
                      _loadAdmitCard();
                    },
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (_isLoading.value) {
          return const _LoadingView();
        }
        if (_subjects.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.badge_outlined,
                    size: 72,
                    color: isDark ? Colors.white24 : Colors.grey[400]),
                const SizedBox(height: 12),
                Text(
                  'No admit card issued yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your admit card will appear here once the exam cell publishes it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white38 : Colors.grey[500],
                  ),
                ),
              ],
            ),
          );
        }
        return _LoadedView(
          student: _student,
          subjects: _subjects,
          qrPayload: _qrPayload,
          isDark: isDark,
        );
      }),
      bottomNavigationBar: Obx(() {
        if (_isLoading.value || _subjects.isEmpty) {
          return const SizedBox.shrink();
        }
        return _BottomBar(isDark: isDark);
      }),
    );
  }
}

/// Loading skeleton shown while data is being fetched.
class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppGradients.royal,
            ),
            child: const Center(
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Generating your admit card…',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Main content: gradient header, info card, subjects table, QR.
class _LoadedView extends StatelessWidget {
  const _LoadedView({
    required this.student,
    required this.subjects,
    required this.qrPayload,
    required this.isDark,
  });

  final Map<String, String> student;
  final List<_Subject> subjects;
  final String qrPayload;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxxl,
      ),
      child: Column(
        children: [
          _AdmitCard(
            student: student,
            subjects: subjects,
            qrPayload: qrPayload,
            isDark: isDark,
          ),
          const SizedBox(height: AppSpacing.lg),
          _Notice(isDark: isDark),
        ],
      ),
    );
  }
}

/// The full digital admit card surface.
class _AdmitCard extends StatelessWidget {
  const _AdmitCard({
    required this.student,
    required this.subjects,
    required this.qrPayload,
    required this.isDark,
  });

  final Map<String, String> student;
  final List<_Subject> subjects;
  final String qrPayload;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.lg,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        child: Stack(
          children: [
            // Gradient header background (purple/indigo).
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF7E57C2),
                      Color(0xFF5E35B1),
                      Color(0xFF311B92),
                    ],
                  ),
                ),
              ),
            ),
            // Soft accent circles for depth.
            Positioned(
              top: -40,
              right: -30,
              child: _blob(120, Colors.white.withValues(alpha: 0.10)),
            ),
            Positioned(
              bottom: -60,
              left: -40,
              child: _blob(180, Colors.white.withValues(alpha: 0.06)),
            ),
            // Foreground card content.
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CardHeader(student: student),
                  const SizedBox(height: AppSpacing.lg),
                  _InfoGrid(student: student),
                  const SizedBox(height: AppSpacing.lg),
                  _SubjectsTable(subjects: subjects),
                  const SizedBox(height: AppSpacing.lg),
                  _QrFooter(payload: qrPayload),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blob(double size, Color color) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
      );
}

/// Header: college name + student avatar.
class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.student});
  final Map<String, String> student;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.18),
          ),
          child: const Icon(
            Icons.school_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GALGOTIAS COLLEGE OF',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                      letterSpacing: 1.0,
                    ),
              ),
              Text(
                'ENGINEERING & TECHNOLOGY',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                'Digital Admit Card • 2025',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontStyle: FontStyle.italic,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadii.full),
          ),
          child: const Text(
            'ADMIT',
            style: TextStyle(
              color: Color(0xFF311B92),
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

/// Student avatar + read-only info chips (Name, Roll, Course, Branch,
/// Semester, Exam Type).
class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.student});
  final Map<String, String> student;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.20),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 36,
            backgroundColor: Colors.white,
            child: CircleAvatar(
              radius: 34,
              backgroundColor: Color(0xFFEDE7F6),
              child: Icon(
                Icons.person_rounded,
                size: 38,
                color: Color(0xFF5E35B1),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student['name'] ?? '',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  student['rollNumber'] ?? '',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                        letterSpacing: 0.4,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _InfoPill(
                      icon: Icons.menu_book_rounded,
                      label: student['course'] ?? '',
                    ),
                    _InfoPill(
                      icon: Icons.account_tree_rounded,
                      label: student['branch'] ?? '',
                    ),
                    _InfoPill(
                      icon: Icons.layers_rounded,
                      label: student['semester'] ?? '',
                    ),
                    _InfoPill(
                      icon: Icons.event_note_rounded,
                      label: student['examType'] ?? '',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Subjects table: Code | Name | Date | Time.
class _SubjectsTable extends StatelessWidget {
  const _SubjectsTable({required this.subjects});
  final List<_Subject> subjects;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(
        children: [
          _tableHeader(context),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE0E0E0)),
          ...subjects.asMap().entries.map((e) {
            final i = e.key;
            final s = e.value;
            return _SubjectRow(subject: s, zebra: i.isOdd);
          }),
        ],
      ),
    );
  }

  Widget _tableHeader(BuildContext context) {
    const style = TextStyle(
      color: Color(0xFF311B92),
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.6,
    );
    return const Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text('CODE', style: style),
          ),
          Expanded(child: Text('SUBJECT', style: style)),
          SizedBox(
            width: 70,
            child: Text('DATE', style: style, textAlign: TextAlign.right),
          ),
          SizedBox(width: 6),
          SizedBox(
            width: 56,
            child: Text('TIME', style: style, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.subject, required this.zebra});
  final _Subject subject;
  final bool zebra;

  @override
  Widget build(BuildContext context) {
    final bg = zebra ? const Color(0xFFF8F7FF) : Colors.white;
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFEDE7F6),
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Text(
                subject.code,
                style: const TextStyle(
                  color: Color(0xFF311B92),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              subject.name,
              style: const TextStyle(
                color: Color(0xFF1A1A1A),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 70,
            child: Text(
              subject.date,
              style: const TextStyle(
                color: Color(0xFF5F6368),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 56,
            child: Text(
              subject.time,
              style: const TextStyle(
                color: Color(0xFF5F6368),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

/// QR code + small footer text.
class _QrFooter extends StatelessWidget {
  const _QrFooter({required this.payload});
  final String payload;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: const Color(0xFFE0E0E0)),
            ),
            child: QrImageView(
              data: payload,
              version: QrVersions.auto,
              size: 96,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Color(0xFF311B92),
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Color(0xFF311B92),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scan to verify',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: const Color(0xFF311B92),
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  'This QR encodes your roll number, name, exam type and '
                  'date. Show it to the invigilator for entry.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF5F6368),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : const Color(0xFFFFF7E6),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: isDark
              ? AppColors.dividerDark
              : const Color(0xFFFFE0B2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: isDark ? AppColors.warning : const Color(0xFFEF6C00),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'This is a digital admit card. Carry a valid photo ID to the '
              'examination hall. Please retain this card until results are '
              'declared.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticUtil.light();
                  Get.snackbar(
                    'Download started',
                    'Your admit card is being prepared as PDF.',
                    snackPosition: SnackPosition.BOTTOM,
                    backgroundColor:
                        isDark ? AppColors.cardDark : Colors.white,
                    colorText: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                    icon: const Icon(
                      Icons.download_rounded,
                      color: AppColors.primary,
                    ),
                    margin: const EdgeInsets.all(AppSpacing.md),
                    borderRadius: AppRadii.md,
                    duration: const Duration(seconds: 2),
                  );
                },
                icon: const Icon(Icons.download_rounded),
                label: const Text('Download'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticUtil.light();
                  Get.snackbar(
                    'Sent to printer',
                    'Admit card queued for printing.',
                    snackPosition: SnackPosition.BOTTOM,
                    backgroundColor:
                        isDark ? AppColors.cardDark : Colors.white,
                    colorText: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                    icon: const Icon(
                      Icons.print_rounded,
                      color: AppColors.primary,
                    ),
                    margin: const EdgeInsets.all(AppSpacing.md),
                    borderRadius: AppRadii.md,
                    duration: const Duration(seconds: 2),
                  );
                },
                icon: const Icon(Icons.print_rounded),
                label: const Text('Print / Download'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF311B92),
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}