import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/fee_models.dart';
import '../../data/services/fee_service.dart';
import '../../data/services/file_open_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// STUDENT FEES — real NEFT verification workflow.
///
/// Summary (from fee_records + verified fee_payments) → [Submit NEFT Payment]
/// → status timeline per submission → payment history with proof/receipt
/// viewers. All amounts come from the database; empty state when the college
/// hasn't published fee details.
class FeeDashboardScreen extends StatefulWidget {
  const FeeDashboardScreen({super.key});

  @override
  State<FeeDashboardScreen> createState() => _FeeDashboardScreenState();
}

class _FeeDashboardScreenState extends State<FeeDashboardScreen> {
  late AuthController _auth;
  late FeeService _service;
  String? _studentId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : Get.put(AuthController());
    _service = FeeService.instance;
    _studentId = _auth.currentUser.value?.id;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _service.loadFees(force: true);
    } catch (_) {
      _error = 'Could not load your fee details.';
    }
    if (mounted) setState(() => _loading = false);
  }

  // ─── Derived summary ───────────────────────────────────────────────────────
  // Precedence: correction_required > under_verification > submitted > paid.
  String _summaryStatus(List<FeePayment> payments, bool fullyPaid,
      double verified, bool hasRecords) {
    if (!hasRecords) return 'none';
    if (payments.any((p) => p.status == 'correction_required')) {
      return 'correction_required';
    }
    if (payments.any((p) =>
        p.status == 'submitted' || p.status == 'under_verification')) {
      return verified > 0 ? 'partially_paid' : 'under_verification';
    }
    if (fullyPaid) return 'paid';
    return 'payment_pending';
  }

  (Color, String) _statusStyle(String s, bool isDark) {
    switch (s) {
      case 'paid':
        return (AppColors.success, 'PAID');
      case 'partially_paid':
        return (AppColors.success, 'PARTIALLY PAID');
      case 'under_verification':
        return (AppColors.info, 'UNDER VERIFICATION');
      case 'correction_required':
        return (AppColors.warning, 'CORRECTION REQUIRED');
      case 'payment_pending':
        return (AppColors.warning, 'PAYMENT PENDING');
      default:
        return (isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
            'NOT PUBLISHED');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: const Text('Fees',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorState(textSecondary)
              : StreamBuilder<List<FeeRecord>>(
                  stream: _service.feesStream,
                  builder: (context, _) {
                    final fees = _service.getMyFees();
                    final payments = _service.getPaymentsForStudent(
                        _studentId ?? _auth.currentUser.value?.id ?? '');
                    return RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (fees.isEmpty) ...[
                            _buildEmptyPublished(textSecondary, cardColor, isDark),
                          ] else ...[
                            _buildSummaryCard(fees, payments, isDark, cardColor,
                                textPrimary, textSecondary),
                            const SizedBox(height: 24),
                            _buildActionRow(isDark),
                            const SizedBox(height: 24),
                          ],
                          _buildSectionHeader('Payment History', textPrimary),
                          const SizedBox(height: 12),
                          _buildPaymentHistory(
                              payments, cardColor, isDark, textSecondary),
                          const SizedBox(height: 24),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildSectionHeader(String title, Color textPrimary) {
    return Text(title,
        style: TextStyle(
            fontSize: 16, fontWeight: FontWeight.w800, color: textPrimary));
  }

  Widget _buildErrorState(Color textSecondary) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 40, color: AppColors.textDisabledDark),
          const SizedBox(height: 12),
          Text(_error ?? 'Something went wrong.', style: TextStyle(color: textSecondary)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPublished(Color textSecondary, Color cardColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: isDark ? AppColors.dividerDark : AppColors.divider),
      ),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined, size: 44,
              color: isDark ? AppColors.textTertiaryDark : AppColors.textDisabled),
          const SizedBox(height: 12),
          const Text('Fee details have not been published yet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          Text(
            'Once the fee office publishes your semester fee, it will appear here and you can submit your NEFT payment.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(List<FeeRecord> fees, List<FeePayment> payments,
      bool isDark, Color cardColor, Color textPrimary, Color textSecondary) {
    final current = fees.firstWhere((f) => f.status != 'paid',
        orElse: () => fees.first);
    final verified = _service.getPaidAmountForFee(current.id);
    final pending = (current.amount - verified).clamp(0.0, current.amount);
    final fullyPaid = pending <= 0.01;
    final status = _summaryStatus(payments, fullyPaid, verified, fees.isNotEmpty);
    final (statusColor, statusLabel) = _statusStyle(status, isDark);
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark ? AppColors.dividerDark : AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${current.feeType} • Semester ${current.semester}',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: textSecondary),
                ),
              ),
              // status pill
              _statusPill(statusLabel, statusColor),
            ],
          ),
          const SizedBox(height: 14),
          Text(currency.format(pending),
              style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: textPrimary,
                  height: 1.1)),
          const SizedBox(height: 2),
          Text('Pending Balance',
              style: TextStyle(fontSize: 12, color: textSecondary)),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: current.amount <= 0
                  ? 0
                  : (verified / current.amount).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.divider,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.success),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Verified Paid  ${currency.format(verified)}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.success)),
              Text('Total  ${currency.format(current.amount)}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textSecondary)),
            ],
          ),
          if (!fullyPaid) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.event_rounded, size: 15, color: textSecondary),
                const SizedBox(width: 6),
                Text('Due ${DateFormat('d MMM yyyy').format(current.dueDate)}',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: current.dueDate.isBefore(DateTime.now())
                            ? AppColors.danger
                            : textSecondary)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionRow(bool isDark) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton.icon(
        onPressed: () async {
          HapticUtil.medium();
          await Get.toNamed('/fee/neft-submit');
          _load(); // refresh when returning
        },
        icon: const Icon(Icons.upload_file_rounded, size: 19),
        label: const Text('Submit NEFT Payment',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? AppColors.accentPrimary : AppColors.primary,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  Widget _buildPaymentHistory(List<FeePayment> payments, Color cardColor,
      bool isDark, Color textSecondary) {
    if (payments.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isDark ? AppColors.dividerDark : AppColors.divider),
        ),
        child: Center(
          child: Text('No NEFT payments submitted yet.',
              style: TextStyle(color: textSecondary, fontSize: 13)),
        ),
      );
    }
    return Column(
      children: payments.map((p) => _paymentCard(p, cardColor, isDark)).toList(),
    );
  }

  Widget _paymentCard(FeePayment p, Color cardColor, bool isDark) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final (color, label) = _paymentChip(p.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark ? AppColors.dividerDark : AppColors.divider),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDetail(p),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '₹${NumberFormat.decimalPattern('en_IN').format(p.verifiedAmount ?? p.amount)}',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: textPrimary),
                  ),
                  const Spacer(),
                  _statusPill(label, color),
                ],
              ),
              const SizedBox(height: 8),
              Text('UTR  ${p.transactionId}',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                      fontFamily: 'monospace')),
              const SizedBox(height: 4),
              Text(
                'Paid ${DateFormat('d MMM yyyy').format(p.paymentDate)}'
                '  •  Submitted ${DateFormat('d MMM • h:mm a').format(p.paymentDate)}',
                style: TextStyle(fontSize: 11.5, color: textSecondary),
              ),
              if (p.status == 'correction_required' &&
                  (p.correctionReason ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.edit_note_rounded,
                          size: 16, color: AppColors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          p.correctionReason!,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  (Color, String) _paymentChip(String status) {
    switch (status) {
      case 'verified':
        return (AppColors.success, 'VERIFIED');
      case 'under_verification':
        return (AppColors.info, 'UNDER VERIFICATION');
      case 'correction_required':
        return (AppColors.warning, 'CORRECTION REQUIRED');
      case 'rejected':
        return (AppColors.danger, 'REJECTED');
      default:
        return (AppColors.accentPrimary, 'SUBMITTED');
    }
  }

  void _openDetail(FeePayment p) {
    HapticUtil.selection();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.isDark
          ? const Color(0xFF141A2A)
          : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetCtx) => _PaymentDetailSheet(payment: p, onRefresh: _load),
    );
  }

  Widget _statusPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 9.5, fontWeight: FontWeight.w800,
              letterSpacing: 0.4)),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Payment detail sheet: full submission info + status timeline + file actions
// ═══════════════════════════════════════════════════════════════════════════
class _PaymentDetailSheet extends StatelessWidget {
  final FeePayment payment;
  final VoidCallback onRefresh;
  const _PaymentDetailSheet({required this.payment, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final cardColor = isDark ? AppColors.elevatedDark : AppColors.surfaceAlt;
    final p = payment;
    final currency =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text('NEFT Payment Details',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w900, color: textPrimary)),
            const SizedBox(height: 16),
            _row('Amount', currency.format(p.verifiedAmount ?? p.amount),
                textPrimary, textSecondary),
            _row('UTR / Reference', p.transactionId, textPrimary, textSecondary,
                mono: true),
            if ((p.bankName ?? '').isNotEmpty)
              _row('Bank', p.bankName!, textPrimary, textSecondary),
            _row('Payment Date',
                DateFormat('d MMM yyyy').format(p.paymentDate), textPrimary,
                textSecondary),
            _row('Verification Status', p.statusLabel, textPrimary,
                textSecondary),
            if (p.isVerified)
              _row('Verified On', DateFormat('d MMM yyyy • h:mm a')
                  .format(p.verifiedAt ?? p.updatedAt ?? DateTime.now()),
                  textPrimary, textSecondary),
            if ((p.remarks ?? '').isNotEmpty)
              _row('Remarks', p.remarks!, textPrimary, textSecondary),
            const SizedBox(height: 18),

            // ── Status timeline ──
            Text('Status Timeline',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: textPrimary)),
            const SizedBox(height: 12),
            _timeline(cardColor, textPrimary, textSecondary, isDark),

            const SizedBox(height: 18),

            // ── Files ──
            if (p.receiptUrl != null || p.officialReceiptPath != null) ...[
              Text('Documents',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: textPrimary)),
              const SizedBox(height: 10),
              if (p.receiptUrl != null)
                _fileAction(
                  context,
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.accentPrimary,
                  title: 'View NEFT Form / Proof',
                  subtitle: p.proofName ?? 'Payment proof',
                  isDark: isDark,
                  onTap: () => FileOpenService.instance.openFile(
                    context,
                    bucket: FeeService.bucket,
                    pathOrUrl: p.receiptUrl,
                    title: p.proofName ?? 'NEFT Proof',
                  ),
                ),
              if (p.officialReceiptPath != null) ...[
                const SizedBox(height: 8),
                _fileAction(
                  context,
                  icon: Icons.verified_rounded,
                  color: AppColors.success,
                  title: 'View Official Receipt',
                  subtitle: p.officialReceiptName ?? 'College receipt',
                  isDark: isDark,
                  onTap: () => FileOpenService.instance.openFile(
                    context,
                    bucket: FeeService.bucket,
                    pathOrUrl: p.officialReceiptPath,
                    title: p.officialReceiptName ?? 'Official Receipt',
                  ),
                ),
              ],
              const SizedBox(height: 8),
            ],
            if (p.officialReceiptPath == null && p.isVerified)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Official receipt is not available yet.',
                    style: TextStyle(
                        fontSize: 12, color: textSecondary, fontStyle: FontStyle.italic)),
              ),

            // ── Correction actions ──
            if (p.isEditable) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    await Get.toNamed('/fee/neft-submit', arguments: p);
                    onRefresh();
                  },
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: Text(
                    p.status == 'correction_required'
                        ? 'Update Details / Replace Document'
                        : 'Edit Submission',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _timeline(Color cardColor, Color textPrimary, Color textSecondary,
      bool isDark) {
    final p = payment;
    final steps = <(bool, IconData, String, String)>[];

    final submittedAt = p.updatedAt ?? p.paymentDate;
    steps.add((
      true,
      Icons.check_circle_rounded,
      'NEFT Details Submitted',
      DateFormat('d MMM • h:mm a').format(submittedAt)
    ));
    steps.add((
      true,
      Icons.task_alt_rounded,
      'Document Uploaded',
      p.proofName ?? 'Payment proof'
    ));
    steps.add((
      p.isVerified || p.status == 'under_verification',
      Icons.hourglass_top_rounded,
      'Under Verification',
      p.status == 'under_verification' ? 'In progress…' : ''
    ));
    steps.add((
      p.officialReceiptPath != null,
      Icons.receipt_rounded,
      'Official Receipt',
      p.officialReceiptPath != null
          ? DateFormat('d MMM').format(p.officialReceiptUploadedAt ?? DateTime.now())
          : ''
    ));
    steps.add((
      p.isVerified,
      Icons.verified_rounded,
      'Fee Record Updated',
      p.isVerified
          ? 'Verified ₹${NumberFormat.decimalPattern('en_IN').format(p.verifiedAmount ?? p.amount)}'
          : ''
    ));

    Widget step(int i) {
      final (done, icon, title, sub) = steps[i];
      final color = done
          ? (i == 2 && p.status == 'correction_required'
              ? AppColors.warning
              : AppColors.success)
          : (isDark ? AppColors.textTertiaryDark : AppColors.textDisabled);
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                Icon(icon, size: 19, color: color),
                if (i < steps.length - 1)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: (isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.08),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: done ? FontWeight.w800 : FontWeight.w600,
                            color: done ? textPrimary : textSecondary)),
                    if (sub.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(sub,
                            style: TextStyle(
                                fontSize: 11, color: textSecondary)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: cardColor, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [for (var i = 0; i < steps.length; i++) step(i)],
      ),
    );
  }

  Widget _row(String label, String value, Color textPrimary,
      Color textSecondary,
      {bool mono = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(label,
                style: TextStyle(fontSize: 12, color: textSecondary)),
          ),
          Expanded(
            child: Text(value,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                    fontFamily: mono ? 'monospace' : null)),
          ),
        ],
      ),
    );
  }

  Widget _fileAction(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isDark ? AppColors.elevatedDark : AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimary)),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
