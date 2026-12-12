import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/haptic.dart';
import '../../../data/models/fee_models.dart';
import '../../../data/services/fee_service.dart';
import '../../../data/services/file_open_service.dart';

/// FEE VERIFICATION (authorized staff only — can_manage_fees).
///
/// Queue tabs: Pending / Under Verification / Verified / Correction Required
/// (rejected shown inside Correction Required tab footer). Detail sheet shows
/// student info + proof, with server-RPC-backed actions and official-receipt
/// upload. Normal teachers hit a clean "not authorized" state.
class FeeVerificationScreen extends StatefulWidget {
  const FeeVerificationScreen({super.key});

  @override
  State<FeeVerificationScreen> createState() => _FeeVerificationScreenState();
}

class _FeeVerificationScreenState extends State<FeeVerificationScreen> {
  final _service = FeeService.instance;

  bool _loading = true;
  bool _canManage = false;
  bool _migrationPending = false;
  String? _error;
  List<FeePayment> _queue = const [];
  int _tab = 0; // 0 pending, 1 under verification, 2 verified, 3 correction

  static const _tabs = ['Pending', 'Under Verification', 'Verified', 'Correction'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = true}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final can = await _service.canManageFees();
    _migrationPending = FeeService.migrationPending;
    List<FeePayment> queue = const [];
    String? error;
    if (can) {
      try {
        queue = await _service.loadManagerQueue(force: force);
      } catch (_) {
        error = 'Could not load the verification queue.';
      }
    }
    if (mounted) {
      setState(() {
        _canManage = can;
        _queue = queue;
        _error = error;
        _loading = false;
      });
    }
  }

  List<FeePayment> get _filtered {
    switch (_tab) {
      case 0:
        return _queue
            .where((p) => p.status == 'submitted')
            .toList();
      case 1:
        return _queue
            .where((p) => p.status == 'under_verification')
            .toList();
      case 2:
        return _queue.where((p) => p.isVerified).toList();
      default:
        return _queue
            .where((p) =>
                p.status == 'correction_required' || p.status == 'rejected')
            .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: const Text('Fee Verification',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (_canManage && !_migrationPending)
            IconButton(
              tooltip: 'Publish fee details',
              icon: const Icon(Icons.publish_rounded, size: 22),
              onPressed: _publishFeeDialog,
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            onPressed: () => _load(),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_canManage
              ? _notAuthorized(isDark, textPrimary, textSecondary)
              : _queueBody(isDark, textPrimary, textSecondary),
    );
  }

  Widget _notAuthorized(bool isDark, Color textPrimary, Color textSecondary) {
    if (_migrationPending) {
      return _centerState(
        icon: Icons.build_circle_outlined,
        color: AppColors.warning,
        title: 'Setup required before uploading',
        message:
            'The fees migration has not been applied on the database yet. Run supabase/migrations/RUN_ALL_PENDING.sql in the Supabase SQL Editor, then reload this page.',
        isDark: isDark,
        textSecondary: textSecondary,
      );
    }
    return _centerState(
      icon: Icons.lock_outline_rounded,
      color: AppColors.danger,
      title: 'Not authorized',
      message:
          'Fee records are financial data. Ask the college admin to grant your account the can_manage_fees permission.',
      isDark: isDark,
      textSecondary: textSecondary,
    );
  }

  Widget _centerState({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
    required bool isDark,
    required Color textSecondary,
  }) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 44, color: color),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: textPrimary)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textSecondary, height: 1.5)),
          ],
        ),
      ),
    );
  }

  Widget _queueBody(bool isDark, Color textPrimary, Color textSecondary) {
    final pendingCount = _queue.where((p) => p.status == 'submitted').length;
    final filtered = _filtered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Text('Pending Verification',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: textSecondary)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text('$pendingCount',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: AppColors.accentPrimary)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _tabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final selected = _tab == i;
              return GestureDetector(
                onTap: () {
                  HapticUtil.selection();
                  setState(() => _tab = i);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? (isDark
                            ? AppColors.accentPrimary
                            : AppColors.primary)
                        : (isDark ? AppColors.cardDark : Colors.white),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                        color: selected
                            ? Colors.transparent
                            : isDark
                                ? AppColors.dividerDark
                                : AppColors.divider),
                  ),
                  child: Text(
                    _tabs[i],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? Colors.white
                          : (isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    _error ?? 'Nothing here right now.',
                    style: TextStyle(fontSize: 13, color: textSecondary),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _load(),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, i) =>
                        _queueCard(filtered[i], isDark),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _queueCard(FeePayment p, bool isDark) {
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final (color, label) = _chipFor(p.status);
    final meta = _studentMeta(p.studentId);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
            color: isDark ? AppColors.dividerDark : AppColors.divider),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _openDetail(p),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.person_rounded,
                    size: 21,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meta['name'] ?? 'Student',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${meta['roll'] ?? '—'}  •  ${meta['cls'] ?? '—'}',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${NumberFormat.decimalPattern('en_IN').format(p.amount)}  •  UTR ${p.transactionId}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _chipPill(label, color),
                  const SizedBox(height: 6),
                  Text(
                    DateFormat('d MMM').format(p.paymentDate),
                    style: TextStyle(fontSize: 10.5, color: textSecondary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Student name/roll/class resolved at queue load (FeeService.studentMeta).
  Map<String, String?> _studentMeta(String studentId) {
    return FeeService.instance.studentMeta[studentId] ??
        const {'name': null, 'roll': null, 'cls': null};
  }

  (Color, String) _chipFor(String status) {
    switch (status) {
      case 'verified':
        return (AppColors.success, 'VERIFIED');
      case 'under_verification':
        return (AppColors.info, 'VERIFYING');
      case 'correction_required':
        return (AppColors.warning, 'CORRECTION');
      case 'rejected':
        return (AppColors.danger, 'REJECTED');
      default:
        return (AppColors.accentPrimary, 'PENDING');
    }
  }

  Widget _chipPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 9, fontWeight: FontWeight.w800,
              letterSpacing: 0.4)),
    );
  }

  // ─── Detail sheet ──────────────────────────────────────────────────────────

  void _openDetail(FeePayment p) {
    HapticUtil.selection();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          context.isDark ? const Color(0xFF141A2A) : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetCtx) =>
          _DetailSheet(payment: p, onChanged: () => _load(force: true)),
    );
  }

  // ─── Publish fee details (workflow step 1: college publishes fees) ────────

  Future<void> _publishFeeDialog() async {
    HapticUtil.selection();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _PublishFeeDialog(service: _service),
    );
    if (ok == true) _load();
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Publish-fee dialog (authorized staff publishes semester fee for a class)
// ═══════════════════════════════════════════════════════════════════════════
class _PublishFeeDialog extends StatefulWidget {
  final FeeService service;
  const _PublishFeeDialog({required this.service});

  @override
  State<_PublishFeeDialog> createState() => _PublishFeeDialogState();
}

class _PublishFeeDialogState extends State<_PublishFeeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _feeType = TextEditingController(text: 'Semester Fee');
  final _semester = TextEditingController();
  final _amount = TextEditingController();
  final _session = TextEditingController();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  List<Map<String, dynamic>> _classes = const [];
  String? _classId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    try {
      final rows = await widget.service.classesForPicker();
      if (mounted) {
        setState(() {
          _classes = rows;
          _classId = rows.isNotEmpty ? (rows.first['id'] as String?) : null;
        });
      }
    } catch (_) {/* dropdown stays empty; submit still possible for all */}
  }

  @override
  void dispose() {
    _feeType.dispose();
    _semester.dispose();
    _amount.dispose();
    _session.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final semester = int.tryParse(_semester.text.trim()) ?? 0;
    if (amount <= 0 || semester <= 0) {
      setState(() => _error = 'Enter a valid amount and semester.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final n = await widget.service.publishFee(
        semester: semester,
        feeType: _feeType.text.trim().isEmpty
            ? 'Semester Fee'
            : _feeType.text.trim(),
        amount: amount,
        dueDate: _dueDate,
        classId: _classId,
        academicSession:
            _session.text.trim().isEmpty ? null : _session.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Fee published for $n student${n == 1 ? '' : 's'} ✓')));
    } on FeeServiceException catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    } catch (_) {
      setState(() {
        _error = 'Could not publish. Try again.';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF161B22) : Colors.white,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('Publish Fee Details',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _feeType,
                decoration: const InputDecoration(
                    labelText: 'Fee Type', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _semester,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Semester (e.g. 5)',
                    border: OutlineInputBorder()),
                validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0
                    ? 'Required'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Total Amount (₹)',
                    prefixText: '₹ ',
                    border: OutlineInputBorder()),
                validator: (v) =>
                    (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _dueDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2032),
                  );
                  if (d != null) setState(() => _dueDate = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                      labelText: 'Due Date', border: OutlineInputBorder()),
                  child: Text(DateFormat('d MMM yyyy').format(_dueDate)),
                ),
              ),
              const SizedBox(height: 10),
              if (_classes.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: _classId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Target Class',
                      border: OutlineInputBorder()),
                  items: _classes
                      .map((c) => DropdownMenuItem(
                            value: c['id'] as String?,
                            child: Text(c['name']?.toString() ?? 'Class'),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _classId = v),
                )
              else
                TextFormField(
                  enabled: false,
                  decoration: const InputDecoration(
                      labelText: 'Target: all students',
                      border: OutlineInputBorder()),
                ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _session,
                decoration: const InputDecoration(
                    labelText: 'Academic Session (optional, e.g. 2026-27)',
                    border: OutlineInputBorder()),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!,
                    style: const TextStyle(
                        color: AppColors.danger, fontSize: 12.5)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Publish'),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Detail sheet
// ═══════════════════════════════════════════════════════════════════════════
class _DetailSheet extends StatefulWidget {
  final FeePayment payment;
  final VoidCallback onChanged;
  const _DetailSheet({required this.payment, required this.onChanged});

  @override
  State<_DetailSheet> createState() => _DetailSheetState();
}

class _DetailSheetState extends State<_DetailSheet> {
  final _service = FeeService.instance;
  late FeePayment p;
  bool _busy = false;
  String? _busyAction;

  @override
  void initState() {
    super.initState();
    p = widget.payment;
  }

  Future<void> _runAction(String action, {String? reason}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyAction = action;
    });
    try {
      final updated = await _service.managerAction(
        paymentId: p.id,
        action: action,
        correctionReason: reason,
      );
      setState(() => p = updated);
      widget.onChanged();
      if (mounted) {
        HapticUtil.heavy();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
          switch (action) {
            'under_verification' => 'Marked as under verification.',
            'verify' => 'Payment verified ✓',
            'request_correction' => 'Correction requested from the student.',
            _ => 'Payment rejected.',
          },
        )));
      }
    } on FeeServiceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message), backgroundColor: AppColors.danger));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not update the payment. Try again.'),
            backgroundColor: AppColors.danger));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyAction = null;
        });
      }
    }
  }

  Future<void> _requestCorrection() async {
    final controller = TextEditingController();
    final reason = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Request Correction'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Tell the student what needs fixing. They will be able to update the details or replace the document.',
                style: TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 3,
              autofocus: true,
              decoration: const InputDecoration(
                  hintText: 'e.g. UTR number is unclear in the uploaded document.',
                  border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Get.back(result: controller.text.trim()),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (reason != null && reason.isNotEmpty) {
      await _runAction('request_correction', reason: reason);
    }
  }

  Future<void> _uploadReceipt() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final f = result.files.first;
      if (f.bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Could not read the file. Try again.'),
              backgroundColor: AppColors.danger));
        }
        return;
      }
      setState(() => _busy = true);
      final updated = await _service.uploadOfficialReceipt(
        payment: p,
        fileName: f.name,
        bytes: Uint8List.fromList(f.bytes!),
      );
      await _service.notifyReceiptUploaded(updated);
      setState(() => p = updated);
      widget.onChanged();
      if (mounted) {
        HapticUtil.heavy();
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Official receipt attached ✓')));
      }
    } on FeeServiceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message), backgroundColor: AppColors.danger));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not upload the receipt. Try again.'),
            backgroundColor: AppColors.danger));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final tileColor = isDark ? AppColors.elevatedDark : AppColors.surfaceAlt;
    final currency =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final editable = !p.isVerified && p.status != 'rejected';

    return SafeArea(
      child: SingleChildScrollView(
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
            Text('NEFT Submission',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w900, color: textPrimary)),
            const SizedBox(height: 16),

            _row('Amount', currency.format(p.amount), textPrimary, textSecondary),
            if (p.verifiedAmount != null)
              _row('Verified Amount', currency.format(p.verifiedAmount!),
                  AppColors.success, textSecondary),
            _row('UTR / Reference', p.transactionId, textPrimary, textSecondary,
                mono: true),
            if ((p.bankName ?? '').isNotEmpty)
              _row('Bank', p.bankName!, textPrimary, textSecondary),
            _row('Payment Date', DateFormat('d MMM yyyy').format(p.paymentDate),
                textPrimary, textSecondary),
            _row('Submitted',
                DateFormat('d MMM • h:mm a').format(p.updatedAt ?? p.paymentDate),
                textPrimary, textSecondary),
            if (p.revision > 1)
              _row('Revision', 'v${p.revision} (corrected by student)',
                  textPrimary, textSecondary),
            if ((p.remarks ?? '').isNotEmpty)
              _row('Student Remarks', p.remarks!, textPrimary, textSecondary),
            if (p.status == 'correction_required' &&
                (p.correctionReason ?? '').isNotEmpty)
              _row('Correction Asked', p.correctionReason!, AppColors.warning,
                  textSecondary),

            const SizedBox(height: 16),
            if (p.receiptUrl != null)
              Material(
                color: tileColor,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => FileOpenService.instance.openFile(
                    context,
                    bucket: FeeService.bucket,
                    pathOrUrl: p.receiptUrl,
                    title: p.proofName ?? 'NEFT Proof',
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(Icons.receipt_long_rounded,
                            color: AppColors.accentPrimary, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Open NEFT Form / Proof',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary)),
                              Text(p.proofName ?? 'Payment proof',
                                  style: TextStyle(
                                      fontSize: 11, color: textSecondary),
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
              )
            else
              Text('No proof file attached.',
                  style: TextStyle(
                      fontSize: 12, color: textSecondary, fontStyle: FontStyle.italic)),

            if (p.officialReceiptPath != null) ...[
              const SizedBox(height: 10),
              Material(
                color: AppColors.success.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => FileOpenService.instance.openFile(
                    context,
                    bucket: FeeService.bucket,
                    pathOrUrl: p.officialReceiptPath,
                    title: p.officialReceiptName ?? 'Official Receipt',
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(Icons.verified_rounded,
                            color: AppColors.success, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Official Receipt attached',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.success)),
                              Text(
                                  'Uploaded ${DateFormat('d MMM').format(p.officialReceiptUploadedAt ?? DateTime.now())}',
                                  style: TextStyle(
                                      fontSize: 11, color: textSecondary)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 20),
            if (editable) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          _busy ? null : () => _runAction('under_verification'),
                      icon: _busyAction == 'under_verification'
                          ? _miniSpinner()
                          : const Icon(Icons.hourglass_top_rounded, size: 17),
                      label: const Text('Mark Verifying',
                          style: TextStyle(fontWeight: FontWeight.w800,
                              fontSize: 12.5)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _requestCorrection,
                      icon: _busyAction == 'request_correction'
                          ? _miniSpinner()
                          : const Icon(Icons.edit_note_rounded, size: 17),
                      label: const Text('Correction',
                          style: TextStyle(fontWeight: FontWeight.w800,
                              fontSize: 12.5)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _runAction('verify'),
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.success,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      icon: _busyAction == 'verify'
                          ? _miniSpinner(color: Colors.white)
                          : const Icon(Icons.verified_rounded, size: 17),
                      label: const Text('Verify Payment',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    onPressed: _busy ? null : _rejectFlow,
                    tooltip: 'Reject',
                    icon: _busyAction == 'reject'
                        ? _miniSpinner()
                        : const Icon(Icons.block_rounded,
                            size: 19, color: AppColors.danger),
                  ),
                ],
              ),
            ] else if (p.isVerified) ...[
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _uploadReceipt,
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12))),
                  icon: _busy
                      ? _miniSpinner(color: Colors.white)
                      : const Icon(Icons.upload_file_rounded, size: 18),
                  label: Text(
                    p.officialReceiptPath == null
                        ? 'Upload Official Receipt'
                        : 'Replace Official Receipt',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: Colors.white),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _rejectFlow() async {
    final controller = TextEditingController();
    final reason = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Reject Submission'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Why is this payment proof being rejected?',
                style: TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 3,
              autofocus: true,
              decoration: const InputDecoration(
                  hintText: 'e.g. Proof does not match the UTR provided.',
                  border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Get.back(result: controller.text.trim()),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (reason != null && reason.isNotEmpty) {
      await _runAction('reject', reason: reason);
    }
  }

  Widget _miniSpinner({Color? color}) => SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2, color: color));

  Widget _row(String label, String value, Color valueColor,
      Color textSecondary,
      {bool mono = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 122,
            child: Text(label,
                style: TextStyle(fontSize: 12, color: textSecondary)),
          ),
          Expanded(
            child: Text(value,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: valueColor,
                    fontFamily: mono ? 'monospace' : null)),
          ),
        ],
      ),
    );
  }
}
