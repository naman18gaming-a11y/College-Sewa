import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/fee_models.dart';
import '../../data/services/fee_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// STUDENT NEFT SUBMISSION — device file → Supabase Storage → fee_payments.
///
/// Opens with optional [FeePayment] argument = correction flow (the existing
/// row is revised, never duplicated). No URL paste anywhere: proof must come
/// from the device. Status after submit is ALWAYS 'submitted' — verification
/// happens server-side only.
class FeeSubmitNeftScreen extends StatefulWidget {
  const FeeSubmitNeftScreen({super.key});

  @override
  State<FeeSubmitNeftScreen> createState() => _FeeSubmitNeftScreenState();
}

class _FeeSubmitNeftScreenState extends State<FeeSubmitNeftScreen> {
  final _amountController = TextEditingController();
  final _utrController = TextEditingController();
  final _bankController = TextEditingController();
  final _remarksController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  DateTime _paymentDate = DateTime.now();
  List<FeeRecord> _fees = const [];
  FeeRecord? _selectedFee;
  PlatformFile? _picked;
  bool _submitting = false;
  bool _loadingFees = true;
  FeePayment? _editing; // non-null = correction flow

  String? _extOf(String name) =>
      name.contains('.') ? name.split('.').last.toLowerCase() : null;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    if (arg is FeePayment) {
      _editing = arg;
      _amountController.text =
          arg.amount.toStringAsFixed(0);
      _utrController.text = arg.transactionId;
      _bankController.text = arg.bankName ?? '';
      _remarksController.text = arg.remarks ?? '';
      _paymentDate = arg.paymentDate;
      _picked = PlatformFile(
        name: arg.proofName ?? 'existing-proof',
        size: arg.proofSize ?? 0,
      );
      _loadFees(preselectFeeRecord: arg.feeRecordId);
    } else {
      _loadFees();
    }
  }

  Future<void> _loadFees({String? preselectFeeRecord}) async {
    await FeeService.instance.loadFees();
    if (!mounted) return;
    final fees = FeeService.instance.getMyFees();
    setState(() {
      _fees = fees;
      _loadingFees = false;
      if (fees.isNotEmpty) {
        _selectedFee = preselectFeeRecord != null
            ? fees.firstWhereOrNull((f) => f.id == preselectFeeRecord) ??
                fees.firstWhere((f) => f.status != 'paid',
                    orElse: () => fees.first)
            : fees.firstWhere((f) => f.status != 'paid',
                orElse: () => fees.first);
      }
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _utrController.dispose();
    _bankController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    HapticUtil.selection();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: FeeService.allowedExtensions,
        withData: true, // web + desktop need bytes
      );
      if (result != null && result.files.isNotEmpty) {
        final f = result.files.first;
        final ext = _extOf(f.name);
        // Only surface file-related validation errors here (amount/UTR are
        // validated at submit time).
        if (ext == null) {
          _showError('The selected file has no type. Choose a PDF, PNG or JPG.');
          return;
        }
        if (FeeService.allowedExtensions.contains(ext) == false) {
          _showError('Unsupported file type. Use PDF, PNG, JPG or JPEG.');
          return;
        }
        if (f.size > FeeService.maxProofBytes) {
          _showError('File exceeds the 10 MB limit.');
          return;
        }
        setState(() {
          _picked = f;
          _error = null;
        });
      }
    } catch (_) {
      _showError('Could not open the file picker. Try again.');
    }
  }

  String? _error;

  void _showError(String msg) {
    setState(() => _error = msg);
    HapticUtil.heavy();
  }

  Future<void> _submit() async {
    HapticUtil.medium();
    if (!_formKey.currentState!.validate()) return;

    final amount = double.tryParse(_amountController.text.trim());
    final studentId = Get.find<AuthController>().currentUser.value?.id;
    if (studentId == null) {
      _showError('Your session expired. Please sign in again.');
      return;
    }
    if (_selectedFee == null) {
      _showError('Fee details have not been published yet — nothing to pay.');
      return;
    }
    // In correction flow the existing proof may be kept; a NEW submission
    // requires a file.
    if (_editing == null && (_picked == null || _picked!.bytes == null)) {
      _showError('Choose your NEFT form / payment proof file.');
      return;
    }
    if (_editing == null) {
      final err = FeeService.instance.validateSubmission(
        amount: amount ?? 0,
        paymentDate: _paymentDate,
        utr: _utrController.text,
        fileExtension: _extOf(_picked!.name),
        fileSizeBytes: _picked!.size,
      );
      if (err != null) {
        _showError(err);
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      final bytes = _picked?.bytes;
      await FeeService.instance.submitNeftPayment(
        studentId: studentId,
        feeRecordId: _editing?.feeRecordId ?? _selectedFee!.id,
        amount: amount ?? 0,
        paymentDate: _paymentDate,
        utr: _utrController.text,
        bankName: _bankController.text.trim().isEmpty
            ? null
            : _bankController.text.trim(),
        remarks: _remarksController.text.trim().isEmpty
            ? null
            : _remarksController.text.trim(),
        fileName: bytes != null ? _picked!.name : (_editing!.proofName ?? 'proof'),
        bytes: bytes ?? const <int>[],
        existingPaymentId: _editing?.id,
      );
      if (!mounted) return;
      HapticUtil.heavy();
      Get.back();
      Get.snackbar(
        _editing != null ? 'Submission updated' : 'Submitted for verification',
        _editing != null
            ? 'Your revised details were sent to the fee office.'
            : 'Your NEFT payment was submitted. The fee office will verify it shortly.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.success,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
    } on FeeServiceException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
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
    final fieldFill =
        isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: Text(
          _editing != null ? 'Update NEFT Submission' : 'Submit NEFT Payment',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loadingFees
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_editing?.status == 'correction_required' &&
                      (_editing!.correctionReason ?? '').isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.edit_note_rounded,
                              color: AppColors.warning, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Correction requested by fee office',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: AppColors.warning)),
                                const SizedBox(height: 2),
                                Text(_editing!.correctionReason!,
                                    style: TextStyle(
                                        fontSize: 12.5, color: textPrimary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  // ── Semester / fee cycle ──
                  if (_fees.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color:
                                isDark ? AppColors.dividerDark : AppColors.divider),
                      ),
                      child: Text(
                        'Fee details have not been published yet. You cannot submit a payment until the fee office publishes your semester fee.',
                        style: TextStyle(fontSize: 13, color: textSecondary, height: 1.5),
                      ),
                    )
                  else ...[
                    Text('SEMESTER / FEE CYCLE',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: textSecondary)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: fieldFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<FeeRecord>(
                          isExpanded: true,
                          value: _selectedFee,
                          items: _fees
                              .map((f) => DropdownMenuItem(
                                    value: f,
                                    child: Text(
                                      '${f.feeType} — Semester ${f.semester}',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary),
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(() => _selectedFee = v),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Text('PAYMENT DETAILS',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: textSecondary)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(color: textPrimary),
                    decoration: _inputDecor(
                        'Amount Paid (₹)', Icons.currency_rupee_rounded, fieldFill,
                        isDark: isDark),
                    validator: (v) =>
                        (double.tryParse(v?.trim() ?? '') ?? 0) <= 0
                            ? 'Enter the amount you transferred'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _utrController,
                    textCapitalization: TextCapitalization.characters,
                    style: TextStyle(color: textPrimary),
                    decoration: _inputDecor(
                        'UTR / Transaction Reference No.',
                        Icons.tag_rounded,
                        fieldFill,
                        isDark: isDark),
                    validator: (v) => (v?.trim().length ?? 0) < 6
                        ? 'Enter the UTR from your bank (at least 6 characters)'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _paymentDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (picked != null) {
                        setState(() => _paymentDate = picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 14),
                      decoration: BoxDecoration(
                        color: fieldFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_month_rounded,
                              size: 20,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondary),
                          const SizedBox(width: 12),
                          Text('Payment Date',
                              style: TextStyle(
                                  fontSize: 14, color: textSecondary)),
                          const Spacer(),
                          Text(
                            DateFormat('d MMM yyyy').format(_paymentDate),
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _bankController,
                    style: TextStyle(color: textPrimary),
                    decoration: _inputDecor(
                        'Bank Name (optional)', Icons.account_balance_rounded,
                        fieldFill,
                        isDark: isDark),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _remarksController,
                    maxLines: 2,
                    style: TextStyle(color: textPrimary),
                    decoration: _inputDecor(
                        'Remarks (optional)', Icons.notes_rounded, fieldFill,
                        isDark: isDark),
                  ),

                  const SizedBox(height: 20),
                  Text('NEFT FORM / PAYMENT PROOF',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: textSecondary)),
                  const SizedBox(height: 8),
                  _proofPicker(cardColor, isDark, textPrimary, textSecondary),

                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded,
                              color: AppColors.danger, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_error!,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.danger)),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isDark ? AppColors.accentPrimary : AppColors.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.4, color: Colors.white))
                          : Text(
                              _editing != null
                                  ? 'Update Submission'
                                  : 'Review & Submit for Verification',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Verification is done by the college fee office. Uploading proof does NOT mark the fee as paid.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: textSecondary,
                        fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  InputDecoration _inputDecor(String label, IconData icon, Color fill,
      {required bool isDark}) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
          fontSize: 13,
          color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary),
      prefixIcon: Icon(icon, size: 19),
      filled: true,
      fillColor: fill,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    );
  }

  Widget _proofPicker(Color cardColor, bool isDark, Color textPrimary,
      Color textSecondary) {
    final hasNewBytes = _picked?.bytes != null;
    final ext = _picked != null ? _extOf(_picked!.name) : null;
    final isImage = ext == 'png' || ext == 'jpg' || ext == 'jpeg';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _pickFile,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasNewBytes
                ? AppColors.success.withValues(alpha: 0.5)
                : isDark
                    ? AppColors.borderElevatedDark
                    : AppColors.divider,
            width: hasNewBytes ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: (hasNewBytes ? AppColors.success : AppColors.accentPrimary)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                hasNewBytes
                    ? Icons.check_circle_rounded
                    : Icons.cloud_upload_rounded,
                color: hasNewBytes ? AppColors.success : AppColors.accentPrimary,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasNewBytes
                        ? (_picked!.name)
                        : (_editing?.proofName ??
                            'Choose PDF / PNG / JPG'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasNewBytes
                        ? '${(isImage ? 'Image' : 'Document')} • ${(_picked!.size / 1024).toStringAsFixed(0)} KB — tap to replace'
                        : 'PDF, PNG or JPG • max 10 MB — uploaded from your device',
                    style: TextStyle(fontSize: 11.5, color: textSecondary),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 22),
          ],
        ),
      ),
    );
  }
}
