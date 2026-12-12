import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/aktu_result.dart';
import '../../data/services/aktu_result_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// AKTU Result Import screen — file picker + sample data fallback.
class AktuImportScreen extends StatefulWidget {
  const AktuImportScreen({super.key});

  @override
  State<AktuImportScreen> createState() => _AktuImportScreenState();
}

class _AktuImportScreenState extends State<AktuImportScreen> {
  String? _fileName;
  int? _selectedSemester;
  bool _isImporting = false;
  bool _isVerifying = false;
  AktuResult? _extracted;
  late AuthController _auth;

  @override
  void initState() {
    super.initState();
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
  }

  Future<void> _pickFile() async {
    HapticUtil.light();
    // For now simulate picking a file
    setState(() {
      _fileName = 'aktu_result_sem5.pdf';
    });
    Get.snackbar('Selected', 'File selected: $_fileName', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.success, colorText: Colors.white);
  }

  Future<void> _extractAndParse() async {
    if (_selectedSemester == null) {
      Get.snackbar('Select semester', 'Please select the semester', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.danger, colorText: Colors.white);
      return;
    }
    if (_fileName == null) {
      // Simulate by using a default name
      _fileName = 'aktu_result_sem$_selectedSemester.pdf';
    }

    setState(() => _isImporting = true);
    HapticUtil.medium();

    // Simulate extraction delay
    await Future.delayed(const Duration(seconds: 2));

    final sampleResult = _generateSampleResult(_selectedSemester!);
    setState(() {
      _isImporting = false;
      _isVerifying = true;
      _extracted = sampleResult;
    });
  }

  Future<void> _save() async {
    if (_extracted == null) return;
    setState(() => _isImporting = true);
    await AktuResultService.instance.addResult(_extracted!);
    await Future.delayed(const Duration(milliseconds: 500));
    setState(() => _isImporting = false);
    Get.back(result: _extracted!);
  }

  AktuResult _generateSampleResult(int sem) {
    final now = DateTime.now();
    final studentId = _auth.currentUser.value?.id ?? 'demo-student';
    final studentName = _auth.currentUser.value?.name ?? 'Naman Yadav';

    // Sample subjects for B.Tech CSE per semester
    final subjectsBySem = {
      1: [
        SubjectResult(code: 'BAS103', name: 'Engineering Mathematics-I', internalMarks: 28, externalMarks: 52, totalMarks: 80, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BAS104', name: 'Engineering Physics', internalMarks: 25, externalMarks: 48, totalMarks: 73, maxMarks: 100, grade: 'A', gradePoint: 8.5, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BEE101', name: 'Basic Electrical Engineering', internalMarks: 22, externalMarks: 45, totalMarks: 67, maxMarks: 100, grade: 'B+', gradePoint: 7.0, credits: 3, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS101', name: 'Programming for Problem Solving', internalMarks: 29, externalMarks: 58, totalMarks: 87, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 3, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BAS105', name: 'Environmental Studies', internalMarks: 26, externalMarks: 42, totalMarks: 68, maxMarks: 100, grade: 'B+', gradePoint: 7.0, credits: 0, isBack: false, status: 'Pass'),
      ],
      2: [
        SubjectResult(code: 'BAS203', name: 'Engineering Mathematics-II', internalMarks: 24, externalMarks: 50, totalMarks: 74, maxMarks: 100, grade: 'A', gradePoint: 8.5, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BAS204', name: 'Engineering Chemistry', internalMarks: 27, externalMarks: 49, totalMarks: 76, maxMarks: 100, grade: 'A', gradePoint: 8.5, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BME201', name: 'Basic Mechanical Engineering', internalMarks: 23, externalMarks: 47, totalMarks: 70, maxMarks: 100, grade: 'B+', gradePoint: 7.0, credits: 3, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS201', name: 'Data Structures', internalMarks: 28, externalMarks: 55, totalMarks: 83, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 4, isBack: false, status: 'Pass'),
      ],
      3: [
        SubjectResult(code: 'BCS301', name: 'Discrete Mathematical Structures', internalMarks: 26, externalMarks: 51, totalMarks: 77, maxMarks: 100, grade: 'A', gradePoint: 8.5, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS302', name: 'Digital Electronics', internalMarks: 28, externalMarks: 60, totalMarks: 88, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS303', name: 'Data Structures & Algorithms', internalMarks: 29, externalMarks: 56, totalMarks: 85, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS304', name: 'Object Oriented Programming', internalMarks: 28, externalMarks: 53, totalMarks: 81, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 3, isBack: false, status: 'Pass'),
      ],
      4: [
        SubjectResult(code: 'BCS401', name: 'Operating Systems', internalMarks: 27, externalMarks: 58, totalMarks: 85, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS402', name: 'Database Management Systems', internalMarks: 28, externalMarks: 56, totalMarks: 84, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS403', name: 'Computer Networks', internalMarks: 26, externalMarks: 50, totalMarks: 76, maxMarks: 100, grade: 'A', gradePoint: 8.5, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS404', name: 'Software Engineering', internalMarks: 28, externalMarks: 52, totalMarks: 80, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 3, isBack: false, status: 'Pass'),
      ],
      5: [
        SubjectResult(code: 'BCS501', name: 'Design & Analysis of Algorithms', internalMarks: 28, externalMarks: 55, totalMarks: 83, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS502', name: 'Theory of Computation', internalMarks: 26, externalMarks: 48, totalMarks: 74, maxMarks: 100, grade: 'A', gradePoint: 8.5, credits: 4, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS503', name: 'Web Technology', internalMarks: 28, externalMarks: 58, totalMarks: 86, maxMarks: 100, grade: 'A+', gradePoint: 9.0, credits: 3, isBack: false, status: 'Pass'),
        SubjectResult(code: 'BCS504', name: 'Compiler Design', internalMarks: 27, externalMarks: 50, totalMarks: 77, maxMarks: 100, grade: 'A', gradePoint: 8.5, credits: 3, isBack: false, status: 'Pass'),
      ],
    };

    final subjects = subjectsBySem[sem] ?? subjectsBySem[5]!;
    final sgpa = AktuResultService.calculateSGPA(subjects);
    final totalCredits = subjects.fold<int>(0, (s, sub) => s + sub.credits);
    final backPapers = subjects.where((s) => s.isBack).length;

    return AktuResult(
      id: 'aktu_${now.millisecondsSinceEpoch}',
      studentId: studentId,
      semester: sem,
      academicYear: '2024-2025',
      importedAt: now,
      studentInfo: StudentInfo(
        name: studentName,
        rollNumber: '24GCEBE044',
        course: 'B.Tech',
        branch: 'Computer Science Engineering',
        semester: sem,
        examType: 'Regular',
      ),
      subjects: subjects,
      sgpa: sgpa,
      totalCredits: totalCredits.toDouble(),
      backPapers: backPapers,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Import Result', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Security banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.success.withValues(alpha: 0.3))),
              child: Row(
                children: [
                  Icon(Icons.shield_rounded, color: AppColors.success, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text('College Sewa never asks for or stores your AKTU password. Import only your result file.', style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87))),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // File picker
            const Text('Select File', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Material(
              color: cardColor,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: _pickFile,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.accentPrimary.withValues(alpha: 0.4), style: BorderStyle.solid, width: 1.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48, height: 48,
                        decoration: BoxDecoration(color: AppColors.accentPrimary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                        child: Icon(_fileName == null ? Icons.upload_file_rounded : Icons.picture_as_pdf_rounded, color: AppColors.accentPrimary, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_fileName ?? 'Tap to select PDF or image', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _fileName == null ? Colors.black54 : Colors.black)),
                            if (_fileName == null) const Text('Supports PDF, PNG, JPG', style: TextStyle(fontSize: 11, color: Colors.black54)),
                          ],
                        ),
                      ),
                      Icon(Icons.add_circle_outline, color: AppColors.accentPrimary, size: 20),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Semester selector
            const Text('Semester', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: List.generate(8, (i) {
                final sem = i + 1;
                final sel = _selectedSemester == sem;
                return ChoiceChip(
                  label: Text('Sem $sem'),
                  selected: sel,
                  onSelected: (_) => setState(() => _selectedSemester = sem),
                  selectedColor: AppColors.accentPrimary,
                  backgroundColor: cardColor,
                  labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: sel ? Colors.white : Colors.black87),
                );
              }),
            ),
            const SizedBox(height: 24),
            // Extract button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _isImporting ? null : _extractAndParse,
                icon: _isImporting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.auto_awesome_rounded, color: Colors.white),
                label: Text(_isImporting ? 'Extracting...' : 'Extract & Verify', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPrimary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
            ),
            // Verification
            if (_isVerifying && _extracted != null) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.check_circle, color: AppColors.success, size: 20),
                        const SizedBox(width: 8),
                        const Text('Extracted Data — Please Verify', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _infoRow('Name', _extracted!.studentInfo.name),
                    _infoRow('Roll No', _extracted!.studentInfo.rollNumber),
                    _infoRow('Course', _extracted!.studentInfo.course),
                    _infoRow('Branch', _extracted!.studentInfo.branch),
                    _infoRow('Semester', _extracted!.studentInfo.semester.toString()),
                    _infoRow('Subjects', _extracted!.subjects.length.toString()),
                    _infoRow('SGPA', _extracted!.sgpa.toStringAsFixed(2)),
                    const SizedBox(height: 16),
                    Text('Subjects:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.black54)),
                    const SizedBox(height: 4),
                    ..._extracted!.subjects.take(3).map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text('• ${s.name} (${s.code}) — ${s.grade}', style: const TextStyle(fontSize: 12)),
                    )),
                    if (_extracted!.subjects.length > 3) Text('... +${_extracted!.subjects.length - 3} more', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _isImporting ? null : _save,
                        icon: const Icon(Icons.check_rounded, color: Colors.white),
                        label: Text(_isImporting ? 'Saving...' : 'Confirm & Save', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
