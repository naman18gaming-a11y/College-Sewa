import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';

class ResumeVaultScreen extends StatefulWidget {
  const ResumeVaultScreen({super.key});

  @override
  State<ResumeVaultScreen> createState() => _ResumeVaultScreenState();
}

class _ResumeVaultScreenState extends State<ResumeVaultScreen> {
  final List<Map<String, dynamic>> _resumes = [
    {
      'id': '1',
      'name': 'Resume_v3_Latest.pdf',
      'size': '245 KB',
      'uploadedAt': DateTime.now().subtract(const Duration(days: 2)),
      'isPrimary': true,
      'version': 3,
    },
    {
      'id': '2',
      'name': 'Resume_v2_Updated.pdf',
      'size': '238 KB',
      'uploadedAt': DateTime.now().subtract(const Duration(days: 15)),
      'isPrimary': false,
      'version': 2,
    },
    {
      'id': '3',
      'name': 'Resume_v1_Original.pdf',
      'size': '220 KB',
      'uploadedAt': DateTime.now().subtract(const Duration(days: 30)),
      'isPrimary': false,
      'version': 1,
    },
  ];

  double? _uploadProgress;
  bool _isUploading = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Resume Vault'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.description_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your Resume Vault', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                        SizedBox(height: 2),
                        Text('Upload and manage multiple versions of your resume', style: TextStyle(fontSize: 12, color: Colors.white70)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Upload button
            _buildUploadArea(isDark),
            const SizedBox(height: 24),

            // Resume list
            Text('My Resumes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary)),
            const SizedBox(height: 12),
            for (final resume in _resumes) _buildResumeCard(resume, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadArea(bool isDark) {
    return InkWell(
      onTap: _isUploading ? null : _simulateUpload,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isUploading ? AppColors.primary : (isDark ? Colors.white24 : Colors.black12),
            style: BorderStyle.solid,
            width: _isUploading ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            if (_isUploading) ...[
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Uploading... ${(_uploadProgress! * 100).toInt()}%', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary)),
              const SizedBox(height: 12),
              LinearProgressIndicator(value: _uploadProgress, backgroundColor: Colors.black12, minHeight: 6),
            ] else ...[
              const Icon(Icons.cloud_upload_rounded, size: 48, color: AppColors.primary),
              const SizedBox(height: 12),
              Text('Tap to Upload New Resume', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary)),
              const SizedBox(height: 4),
              Text('PDF, DOC, or DOCX up to 5 MB', style: TextStyle(fontSize: 12, color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResumeCard(Map<String, dynamic> resume, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: resume['isPrimary'] ? AppColors.primary.withValues(alpha: 0.5) : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05)),
          width: resume['isPrimary'] ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(resume['name'], style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (resume['isPrimary'])
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
                        child: const Text('PRIMARY', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5)),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('v${resume['version']} · ${resume['size']} · ${_formatDate(resume['uploadedAt'])}', style: TextStyle(fontSize: 11, color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildActionBtn('Open', Icons.visibility_rounded, () => _showSnack('Opening resume...'), isDark),
                    const SizedBox(width: 8),
                    _buildActionBtn('Rename', Icons.edit_rounded, () => _showSnack('Rename dialog'), isDark),
                    const SizedBox(width: 8),
                    if (!resume['isPrimary'])
                      _buildActionBtn('Primary', Icons.star_rounded, () => _markAsPrimary(resume['id']), isDark, color: AppColors.warning)
                    else
                      _buildActionBtn('Delete', Icons.delete_rounded, () => _deleteResume(resume['id']), isDark, color: AppColors.danger),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBtn(String label, IconData icon, VoidCallback onTap, bool isDark, {Color? color}) {
    final c = color ?? AppColors.primary;
    return InkWell(
      onTap: () {
        HapticUtil.light();
        onTap();
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: c),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c)),
          ],
        ),
      ),
    );
  }

  void _simulateUpload() async {
    HapticUtil.medium();
    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
    });

    for (int i = 0; i <= 100; i += 5) {
      await Future.delayed(const Duration(milliseconds: 80));
      if (mounted) {
        setState(() => _uploadProgress = i / 100);
      }
    }

    if (mounted) {
      setState(() {
        _resumes.insert(0, {
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'name': 'Resume_v${_resumes.length + 1}_New.pdf',
          'size': '250 KB',
          'uploadedAt': DateTime.now(),
          'isPrimary': false,
          'version': _resumes.length + 1,
        });
        _isUploading = false;
        _uploadProgress = null;
      });
      _showSnack('Resume uploaded successfully!');
    }
  }

  void _markAsPrimary(String id) {
    setState(() {
      for (var r in _resumes) {
        r['isPrimary'] = r['id'] == id;
      }
    });
    _showSnack('Primary resume updated');
  }

  void _deleteResume(String id) {
    Get.dialog(
      AlertDialog(
        title: const Text('Delete Resume?'),
        content: const Text('Are you sure you want to delete this resume? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              setState(() => _resumes.removeWhere((r) => r['id'] == id));
              Get.back();
              _showSnack('Resume deleted');
            },
            child: const Text('Delete', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
  }

  void _showSnack(String message) {
    Get.snackbar(message, '', backgroundColor: AppColors.success, colorText: Colors.white, snackPosition: SnackPosition.BOTTOM, margin: const EdgeInsets.all(16), duration: const Duration(seconds: 2));
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays == 0) return 'Today';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 30) return '${diff.inDays} days ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}
