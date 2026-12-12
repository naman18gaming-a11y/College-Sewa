import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/aktu_result.dart';
import '../../data/services/aktu_result_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Main AKTU Results section.
class AktuResultScreen extends StatefulWidget {
  const AktuResultScreen({super.key});

  @override
  State<AktuResultScreen> createState() => _AktuResultScreenState();
}

class _AktuResultScreenState extends State<AktuResultScreen> {
  late AuthController _auth;
  late AktuResultService _service;

  @override
  void initState() {
    super.initState();
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    _service = AktuResultService.instance;
  }

  Future<void> _openOfficialAktu() async {
    HapticUtil.medium();
    final url = Uri.parse('https://erp.aktu.ac.in/webpages/oneview/oneview.aspx');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        Get.snackbar('Error', 'Could not open browser', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.danger, colorText: Colors.white);
      }
    } catch (e) {
      Get.snackbar('Error', 'No browser available', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.danger, colorText: Colors.white);
    }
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
        title: const Text('AKTU Results', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: StreamBuilder<List<AktuResult>>(
        stream: _service.resultsStream,
        builder: (context, snapshot) {
          final results = _service.getResultsForStudent(_auth.currentUser.value?.id ?? 'demo-student');
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1A2130), Color(0xFF151A21)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                        color: AppColors.accentPrimary.withValues(alpha: 0.18)),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.assessment_rounded, color: Colors.white, size: 28),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('AKTU Results', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                                Text('View & Track your academic performance', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _heroFeature(Icons.check_circle, 'Check latest AKTU result'),
                      _heroFeature(Icons.history, 'View semester-wise results'),
                      _heroFeature(Icons.calculate, 'Calculate SGPA / CGPA'),
                      _heroFeature(Icons.warning_amber, 'Track back papers'),
                      _heroFeature(Icons.bar_chart, 'Subject-wise performance'),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Security notice
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.info.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_rounded, color: AppColors.info, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '🔒 For your security, College Sewa does NOT collect or store your AKTU password. Login directly through the official AKTU portal.',
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Actions
                const Text('Quick Actions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                _actionCard(
                  icon: Icons.open_in_browser_rounded,
                  title: 'Check Official AKTU Result',
                  subtitle: 'Open official AKTU portal — login there',
                  color: AppColors.primary,
                  onTap: _openOfficialAktu,
                ),
                const SizedBox(height: 10),
                _actionCard(
                  icon: Icons.file_upload_rounded,
                  title: 'Import Result',
                  subtitle: 'Upload your AKTU result PDF or screenshot',
                  color: AppColors.accentPrimary,
                  onTap: () async {
                    final result = await Get.toNamed('/aktu/import');
                    if (result != null && mounted) {
                      Get.snackbar('Imported', 'Result saved successfully', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.success, colorText: Colors.white);
                    }
                  },
                ),
                const SizedBox(height: 24),
                // Saved results
                Row(
                  children: [
                    const Text('Saved Results', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    if (results.isNotEmpty) Text('${results.length}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.accentPrimary)),
                  ],
                ),
                const SizedBox(height: 12),
                if (results.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      children: [
                        Icon(Icons.folder_open_rounded, size: 56, color: isDark ? Colors.white24 : Colors.grey[300]),
                        const SizedBox(height: 12),
                        const Text('No saved results', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('Import a result to see your academic performance here',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54)),
                      ],
                    ),
                  )
                else
                  ...results.map((r) => _resultCard(r, isDark)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _heroFeature(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _actionCard({required IconData icon, required String title, required String subtitle, required Color color, required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, color: color, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultCard(AktuResult r, bool isDark) {
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          onTap: () => Get.toNamed('/aktu/dashboard', arguments: r.id),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.accentPrimary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Sem', style: TextStyle(fontSize: 8, color: AppColors.accentPrimary, fontWeight: FontWeight.w600)),
                      Text('${r.semester}', style: TextStyle(fontSize: 18, color: AppColors.accentPrimary, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Semester ${r.semester}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      Text('${r.subjects.length} subjects • ${DateFormat('d MMM yyyy').format(r.importedAt)}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _badge('SGPA ${r.sgpa.toStringAsFixed(2)}', AppColors.success),
                          if (r.backPapers > 0) ...[const SizedBox(width: 6), _badge('${r.backPapers} back', AppColors.danger)],
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.black45),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }
}
