import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../data/models/opportunity.dart';
import '../controllers/placement_controller.dart';

class OpportunityDetailScreen extends StatelessWidget {
  const OpportunityDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final opp = Get.arguments as Opportunity;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final textColor = isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final cardBg = isDark ? AppColors.cardDark : Colors.white;
    final ctl = Get.find<PlacementController>();
    final existing = ctl.getApplicationForOpportunity(opp.id);

    return Scaffold(
      backgroundColor: bgColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildSliverAppBar(opp, ctl, textColor, isDark),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxxxl),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildMainInfo(opp, textColor, textSec, cardBg, isDark),
                const SizedBox(height: AppSpacing.lg),
                _buildDescription(opp, textColor, textSec, cardBg, isDark),
                const SizedBox(height: AppSpacing.lg),
                _buildResponsibilities(opp, textColor, cardBg, isDark),
                const SizedBox(height: AppSpacing.lg),
                _buildSkills(opp, cardBg, isDark),
                const SizedBox(height: AppSpacing.lg),
                _buildEligibility(opp, textColor, cardBg, isDark),
                const SizedBox(height: AppSpacing.lg),
                _buildDates(opp, textColor, cardBg, isDark),
                const SizedBox(height: AppSpacing.lg),
                _buildSelectionProcess(opp, textColor, cardBg, isDark),
                const SizedBox(height: AppSpacing.lg),
                _buildDocuments(opp, textColor, cardBg, isDark),
                const SizedBox(height: AppSpacing.xl),
                _buildActionButtons(opp, ctl, existing, isDark),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(Opportunity opp, PlacementController ctl, Color textColor, bool isDark) {
    final isSaved = ctl.isSaved(opp.id);

    return SliverAppBar(
      pinned: true,
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      title: Text(opp.role, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        IconButton(
          icon: Icon(
            isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            color: isSaved ? AppColors.accentPrimary : null,
          ),
          onPressed: () => ctl.toggleSave(opp),
        ),
        IconButton(
          icon: const Icon(Icons.share_rounded),
          onPressed: () => _shareOpportunity(opp),
        ),
      ],
    );
  }

  Widget _buildMainInfo(Opportunity opp, Color textColor, Color textSec, Color cardBg, bool isDark) {
    final typeColor = opp.type == OpportunityType.placement ? AppColors.primary : AppColors.success;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Center(
                  child: Text(
                    opp.companyName.substring(0, 1),
                    style: TextStyle(
                      color: typeColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      opp.role,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: textColor),
                    ),
                    const SizedBox(height: 4),
                    Text(opp.companyName, style: TextStyle(fontSize: 14, color: textSec, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _detailChip(opp.typeLabel, typeColor),
          const SizedBox(height: AppSpacing.md),
          _detailRow(Icons.payments_rounded, opp.compensationLabel, opp.packageOrStipend, AppColors.success),
          _detailRow(Icons.location_on_rounded, 'Location', opp.location, AppColors.info),
          _detailRow(opp.workMode.icon, 'Work Mode', opp.workMode.label, AppColors.primary),
          _detailRow(Icons.schedule_rounded, 'Duration', opp.duration, AppColors.textSecondary),
          if (opp.driveDate != null)
            _detailRow(Icons.event_rounded, 'Drive Date', _formatDate(opp.driveDate!), AppColors.warning),
          if (opp.minCgpa != null)
            _detailRow(Icons.school_rounded, 'Min CGPA', '${opp.minCgpa}', AppColors.accentPrimary),
        ],
      ),
    );
  }

  Widget _detailChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 85,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _descriptionSection(String title, String content, Color textColor, Color cardBg, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textColor)),
          const SizedBox(height: AppSpacing.sm),
          Text(
            content,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescription(Opportunity opp, Color textColor, Color textSec, Color cardBg, bool isDark) {
    return _descriptionSection('About the Role', opp.description, textColor, cardBg, isDark);
  }

  Widget _buildResponsibilities(Opportunity opp, Color textColor, Color cardBg, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Responsibilities', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textColor)),
          const SizedBox(height: AppSpacing.sm),
          ...opp.responsibilities.map((r) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    r,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildSkills(Opportunity opp, Color cardBg, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Required Skills', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: opp.requiredSkills.map((skill) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs + 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
                child: Text(
                  skill,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildEligibility(Opportunity opp, Color textColor, Color cardBg, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Eligibility', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textColor)),
          const SizedBox(height: AppSpacing.sm),
          Text(opp.eligibility, style: TextStyle(fontSize: 13, color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary, height: 1.6)),
          if (opp.allowedBranches.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Allowed Branches:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor)),
            const SizedBox(height: 4),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: opp.allowedBranches.map((b) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(b, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.info)),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDates(Opportunity opp, Color textColor, Color cardBg, bool isDark) {
    final daysLeft = opp.daysUntilDeadline;
    final isUrgent = daysLeft <= 3 && daysLeft >= 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
        border: isUrgent
            ? Border.all(color: AppColors.danger.withValues(alpha: 0.4))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Important Dates', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textColor)),
          const SizedBox(height: AppSpacing.md),
          _dateRow('Posted', _formatDate(opp.postedDate), AppColors.info),
          const SizedBox(height: AppSpacing.sm),
          _dateRow(
            'Deadline',
            opp.isExpired ? 'Expired' : _formatDate(opp.applicationDeadline),
            opp.isExpired ? AppColors.textDisabled : (isUrgent ? AppColors.danger : AppColors.warning),
          ),
          if (opp.driveDate != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _dateRow('Drive Date', _formatDate(opp.driveDate!), AppColors.primary),
          ],
          if (!opp.isExpired && daysLeft >= 0) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                color: (isUrgent ? AppColors.danger : AppColors.success).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isUrgent ? Icons.warning_rounded : Icons.timer_rounded,
                    size: 16,
                    color: isUrgent ? AppColors.danger : AppColors.success,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    daysLeft == 0
                        ? 'Closes today!'
                        : daysLeft == 1
                            ? 'Closes tomorrow!'
                            : '$daysLeft days remaining',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isUrgent ? AppColors.danger : AppColors.success,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dateRow(String label, String date, Color dateColor) {
    return Row(
      children: [
        Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 90,
          child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
        Text(date, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: dateColor)),
      ],
    );
  }

  Widget _buildSelectionProcess(Opportunity opp, Color textColor, Color cardBg, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Selection Process', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textColor)),
          const SizedBox(height: AppSpacing.md),
          ...opp.selectionProcess.asMap().entries.map((entry) {
            final i = entry.key;
            final step = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        step,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDocuments(Opportunity opp, Color textColor, Color cardBg, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Documents Required', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textColor)),
          const SizedBox(height: AppSpacing.sm),
          ...opp.documentsRequired.map((doc) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                const Icon(Icons.description_rounded, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    doc,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildActionButtons(Opportunity opp, PlacementController ctl, UserApplication? existing, bool isDark) {
    final isSaved = ctl.isSaved(opp.id);
    final expired = opp.isExpired;
    final hasApplied = existing != null;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        children: [
          if (hasApplied) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: existing.status.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(existing.status.icon, size: 18, color: existing.status.color),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Status: ${existing.status.label}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: existing.status.color,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => ctl.toggleSave(opp),
                  icon: Icon(
                    isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    size: 18,
                    color: isSaved ? AppColors.accentPrimary : AppColors.primary,
                  ),
                  label: Text(isSaved ? 'Saved' : 'Save'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isSaved ? AppColors.accentPrimary : AppColors.primary,
                    side: BorderSide(
                      color: (isSaved ? AppColors.accentPrimary : AppColors.primary).withValues(alpha: 0.4),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: expired
                      ? null
                      : hasApplied
                          ? null
                          : () => ctl.applyToOpportunity(opp),
                  icon: Icon(
                    expired
                        ? Icons.lock_rounded
                        : hasApplied
                            ? Icons.check_circle_rounded
                            : Icons.send_rounded,
                    size: 18,
                  ),
                  label: Text(
                    expired
                        ? 'Expired'
                        : hasApplied
                            ? 'Applied'
                            : 'Apply Now',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: expired
                        ? AppColors.textDisabled
                        : hasApplied
                            ? AppColors.success
                            : AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                ),
              ),
            ],
          ),
          if (opp.applicationUrl != null && !expired && !hasApplied) ...[
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final url = Uri.parse(opp.applicationUrl!);
                  if (await canLaunchUrl(url)) {
                    await launchUrl(url);
                  }
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Open Application Link'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  void _shareOpportunity(Opportunity opp) {
    final text = '''
${opp.role} at ${opp.companyName}
Type: ${opp.typeLabel}
Package/Stipend: ${opp.packageOrStipend}
Location: ${opp.location} (${opp.workMode.label})
Deadline: ${_formatDate(opp.applicationDeadline)}
Skills: ${opp.requiredSkills.join(', ')}

Shared via College Sewa
    '''.trim();

    Clipboard.setData(ClipboardData(text: text));
    Get.snackbar(
      'Copied!',
      'Opportunity details copied to clipboard',
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(12),
    );
  }
}
