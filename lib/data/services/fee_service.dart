import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/fee_models.dart';

/// Fee service backed by Supabase (clean-reset schema + the NEFT
/// verification migration).
///
/// Tables:
///   * fee_records  — id, student_id, semester, fee_type, amount, due_date,
///                    status ('pending'|'paid'|'partial'|'overdue'), breakdown (jsonb)
///   * fee_payments — NEFT submissions. `receipt_url` holds the student's
///                    NEFT-PROOF storage path (legacy column name); the OFFICIAL
///                    college receipt lives in `official_receipt_path`.
///
/// All reads are RLS-scoped (student: own rows only; fee manager: all).
/// Verification runs server-side through verify_fee_payment() — the client
/// can never flip a payment to verified by editing a column.
class FeeService {
  FeeService._();
  static final FeeService instance = FeeService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  static const bucket = 'fees';
  static const maxProofBytes = 10 * 1024 * 1024; // 10 MB
  static const allowedExtensions = ['pdf', 'png', 'jpg', 'jpeg'];

  /// Set when canManageFees() fails because the fees migration hasn't been
  /// applied (RPC missing). The teacher screen shows a setup banner.
  static bool migrationPending = false;

  final List<FeeRecord> _feeRecords = [];
  final List<FeePayment> _payments = [];
  bool _loaded = false;
  String? _loadedForUser;

  final _feesController = StreamController<List<FeeRecord>>.broadcast();
  final _paymentsController = StreamController<List<FeePayment>>.broadcast();

  /// Official college payment URL (NEFT is executed OUTSIDE the app — this
  /// is only an informational link).
  String officialPaymentUrl = 'https://galgotiasuniversity.edu.in/fee-payment';

  Stream<List<FeeRecord>> get feesStream => _feesController.stream;
  Stream<List<FeePayment>> get paymentsStream => _paymentsController.stream;

  List<FeeRecord> get _recordsView => List.unmodifiable(_feeRecords);
  List<FeePayment> get _paymentsView => List.unmodifiable(_payments);

  void _notify() {
    _feesController.add(_recordsView);
    _paymentsController.add(_paymentsView);
  }

  // ─── Authorization ─────────────────────────────────────────────────────────

  /// Is the signed-in account an authorized fee manager?
  Future<bool> canManageFees() async {
    try {
      final res = await _supabase.rpc('can_manage_fees');
      migrationPending = false;
      return res == true;
    } catch (_) {
      migrationPending = true; // RPC missing → migration not applied yet
      return false;
    }
  }

  // ─── Student loading ───────────────────────────────────────────────────────

  /// Loads the signed-in student's real fee records + NEFT submissions.
  /// Safe to call repeatedly; pass [force] to refetch.
  Future<void> loadFees({bool force = false}) async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) {
      _feeRecords.clear();
      _payments.clear();
      _loaded = true;
      _notify();
      return;
    }
    if (_loaded && !force && _loadedForUser == uid) return;
    _loadedForUser = uid;

    try {
      final feeRows = await _supabase
          .from('fee_records')
          .select()
          .eq('student_id', uid)
          .order('due_date', ascending: true);
      final payRows = await _supabase
          .from('fee_payments')
          .select()
          .eq('student_id', uid)
          .order('created_at', ascending: false);

      _feeRecords
        ..clear()
        ..addAll((feeRows as List)
            .map((r) => _feeFromJson(r as Map<String, dynamic>)));
      _payments
        ..clear()
        ..addAll((payRows as List)
            .map((r) => _paymentFromJson(r as Map<String, dynamic>)));
      _loaded = true;
    } catch (_) {
      // Keep whatever we have (likely empty) — never synthesise rows.
    } finally {
      _notify();
    }
  }

  /// Kept for backward compatibility with existing screens.
  Future<void> seedData(String studentId, int semester) => loadFees();

  FeeRecord _feeFromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic v) =>
        DateTime.tryParse(v?.toString() ?? '') ?? DateTime.now();
    final breakdownRaw = json['breakdown'];
    final breakdown = <FeeBreakdownItem>[];
    if (breakdownRaw is List) {
      for (final item in breakdownRaw) {
        if (item is Map) {
          breakdown.add(FeeBreakdownItem(
            category: item['category']?.toString() ?? 'Fee',
            amount: (item['amount'] as num?)?.toDouble() ?? 0,
          ));
        }
      }
    }
    return FeeRecord(
      id: json['id']?.toString() ?? '',
      studentId: json['student_id']?.toString() ?? '',
      semester: (json['semester'] as num?)?.toInt() ?? 0,
      feeType: (json['fee_type'] as String?) ?? 'Semester Fee',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      dueDate: parseDate(json['due_date']),
      status: (json['status'] as String?) ?? 'pending',
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
      breakdown: breakdown,
    );
  }

  FeePayment _paymentFromJson(Map<String, dynamic> json) {
    DateTime? tryDate(dynamic v) => DateTime.tryParse(v?.toString() ?? '');
    return FeePayment(
      id: json['id']?.toString() ?? '',
      studentId: json['student_id']?.toString() ?? '',
      feeRecordId: json['fee_record_id']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      paymentDate:
          tryDate(json['payment_date']) ?? DateTime.now(),
      transactionId: (json['transaction_id'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'submitted',
      receiptUrl: json['receipt_url'] as String?,
      proofName: json['proof_name'] as String?,
      proofSize: (json['proof_size'] as num?)?.toInt(),
      bankName: json['bank_name'] as String?,
      remarks: json['remarks'] as String?,
      verifiedBy: json['verified_by']?.toString(),
      verifiedAt: tryDate(json['verified_at']),
      verifiedAmount: (json['verified_amount'] as num?)?.toDouble(),
      correctionReason: json['correction_reason'] as String?,
      revision: (json['revision'] as num?)?.toInt() ?? 1,
      officialReceiptPath: json['official_receipt_path'] as String?,
      officialReceiptName: json['official_receipt_name'] as String?,
      officialReceiptUploadedAt:
          tryDate(json['official_receipt_uploaded_at']),
      updatedAt: tryDate(json['updated_at']),
    );
  }

  // ─── Student views ─────────────────────────────────────────────────────────

  List<FeeRecord> getFeesForStudent(String studentId) {
    final list = _feeRecords.where((f) => f.studentId == studentId).toList()
      ..sort((a, b) => b.semester.compareTo(a.semester));
    return list;
  }

  /// All fee records visible to the signed-in student.
  List<FeeRecord> getMyFees() => List.unmodifiable(_feeRecords);

  List<FeePayment> getPaymentsForStudent(String studentId) {
    final list = _payments.where((p) => p.studentId == studentId).toList()
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    return list;
  }

  List<FeePayment> getPaymentsForFeeId(String feeRecordId) {
    final list =
        _payments.where((p) => p.feeRecordId == feeRecordId).toList()
          ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    return list;
  }

  /// Sum of VERIFIED payments (client-side display only — the authoritative
  /// fee_records.status is recalculated server-side by the verify RPC).
  double getPaidAmountForFee(String feeRecordId) {
    final verified = _payments
        .where((p) => p.feeRecordId == feeRecordId && p.status == 'verified');
    return verified.fold(
        0.0, (sum, p) => sum + (p.verifiedAmount ?? p.amount));
  }

  // ─── Student NEFT submission ───────────────────────────────────────────────

  /// Validates a NEFT submission. Returns an error message, or null when OK.
  String? validateSubmission({
    required double amount,
    required DateTime paymentDate,
    required String utr,
    required String? fileExtension,
    required int fileSizeBytes,
  }) {
    if (amount <= 0) return 'Enter the amount you transferred (greater than 0).';
    if (paymentDate.isAfter(DateTime.now().add(const Duration(days: 1)))) {
      return 'Payment date cannot be in the future.';
    }
    if (paymentDate.isBefore(DateTime(2020))) return 'Payment date looks invalid.';
    final cleanUtr = utr.trim();
    if (cleanUtr.length < 6) {
      return 'Enter the UTR / transaction reference (at least 6 characters).';
    }
    if (fileExtension == null) return 'Choose your NEFT form / payment proof file.';
    if (!allowedExtensions.contains(fileExtension.toLowerCase())) {
      return 'Unsupported file type. Use PDF, PNG, JPG or JPEG.';
    }
    if (fileSizeBytes > maxProofBytes) return 'File exceeds the 10 MB limit.';
    return null;
  }

  String _contentTypeFor(String ext) {
    switch (ext.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      default:
        return 'application/pdf';
    }
  }

  /// Submit (or re-submit after a correction request) a NEFT payment.
  ///
  /// [existingPaymentId] non-null → correction flow: the same row is revised
  /// (revision counter incremented, history fields preserved), never deleted.
  ///
  /// Throws [FeeServiceException] with a user-safe message on failure.
  Future<FeePayment> submitNeftPayment({
    required String studentId,
    required String feeRecordId,
    required double amount,
    required DateTime paymentDate,
    required String utr,
    String? bankName,
    String? remarks,
    required String fileName,
    required List<int> bytes,
    String? existingPaymentId,
  }) async {
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    final validationError = validateSubmission(
      amount: amount,
      paymentDate: paymentDate,
      utr: utr,
      fileExtension: ext.isEmpty ? null : ext,
      fileSizeBytes: bytes.length,
    );
    if (validationError != null) {
      throw FeeServiceException(validationError);
    }

    // Duplicate-UTR guard (belt & braces with the DB unique index).
    try {
      final dup = await _supabase
          .from('fee_payments')
          .select('id')
          .ilike('transaction_id', utr.trim())
          .limit(1);
      final dupList = (dup as List? ?? const [])
          .where((r) =>
              (r as Map<String, dynamic>)['id'].toString() !=
              (existingPaymentId ?? ''))
          .toList();
      if (dupList.isNotEmpty) {
        throw const FeeServiceException(
            'This UTR has already been submitted. Check your payment history.');
      }
    } on FeeServiceException {
      rethrow;
    } catch (_) {
      // Duplicate check is advisory — the DB unique index is authoritative.
    }

    // Upload proof: fees/{student_uid}/{paymentId or 'new'}_{ts}_{name}
    final safeName = fileName.replaceAll(RegExp(r'[^\w\-. ]'), '_');
    final scope = existingPaymentId ?? 'new';
    final path =
        '$studentId/${scope}_${DateTime.now().millisecondsSinceEpoch}_$safeName';
    try {
      await _supabase.storage.from(bucket).uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: FileOptions(contentType: _contentTypeFor(ext)),
          );
    } catch (_) {
      throw const FeeServiceException(
          'Could not upload your proof file. Check your connection and try again.');
    }

    final payload = <String, dynamic>{
      'fee_record_id': feeRecordId,
      'student_id': studentId,
      'amount': amount,
      'payment_date': paymentDate.toIso8601String(),
      'transaction_id': utr.trim(),
      'bank_name': bankName?.trim().isEmpty == true ? null : bankName?.trim(),
      'remarks': remarks?.trim().isEmpty == true ? null : remarks?.trim(),
      'receipt_url': path,
      'proof_name': fileName,
      'proof_size': bytes.length,
      'status': 'submitted', // NEVER 'verified' from the client
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      Map<String, dynamic> row;
      if (existingPaymentId != null) {
        final current = await _supabase
            .from('fee_payments')
            .select('revision')
            .eq('id', existingPaymentId)
            .maybeSingle();
        payload['revision'] =
            ((current?['revision'] as num?)?.toInt() ?? 1) + 1;
        payload['correction_reason'] = null; // resolved by this resubmission
        row = await _supabase
            .from('fee_payments')
            .update(payload)
            .eq('id', existingPaymentId)
            .select()
            .single();
      } else {
        row = await _supabase
            .from('fee_payments')
            .insert(payload)
            .select()
            .single();
      }
      final p = _paymentFromJson(row);
      _payments.removeWhere((x) => x.id == p.id);
      _payments.insert(0, p);
      _notify();
      return p;
    } on PostgrestException catch (e) {
      // Unique-index violation → duplicate UTR (Postgres 23505).
      if (e.code == '23505') {
        throw const FeeServiceException(
            'This UTR has already been submitted. Check your payment history.');
      }
      if (e.code == '42501') {
        throw const FeeServiceException(
            'You are not allowed to modify this submission anymore.');
      }
      throw const FeeServiceException('Could not save your submission. Try again.');
    }
  }

  /// Student opens the official receipt of a verified payment.
  /// Returns the storage path for FileOpenService (fees bucket, self-describing).
  String? receiptPathOf(FeePayment p) => p.officialReceiptPath;

  /// Publish (or update) the fee due for a class+semester. Creates one
  /// fee_records row per student of the class — the workflow's step 1:
  /// "college publishes fee information". Re-calling with the same
  /// (semester, type) updates the existing rows instead of duplicating.
  Future<int> publishFee({
    required int semester,
    required String feeType,
    required double amount,
    required DateTime dueDate,
    String? classId,
    String? academicSession,
  }) async {
    // Target students: whole class, or every student when no class given.
    var q = _supabase.from('students').select('id, class_id');
    if (classId != null && classId.isNotEmpty) {
      q = q.eq('class_id', classId);
    }
    final studs = await q;
    final ids = (studs as List? ?? const [])
        .map((s) => (s as Map<String, dynamic>)['id'].toString())
        .toList();
    if (ids.isEmpty) {
      throw const FeeServiceException('No students found for that class.');
    }

    final due =
        '${dueDate.year.toString().padLeft(4, '0')}-${dueDate.month.toString().padLeft(2, '0')}-${dueDate.day.toString().padLeft(2, '0')}';
    final rows = ids
        .map((sid) => {
              'student_id': sid,
              'semester': semester,
              'fee_type': feeType,
              'amount': amount,
              'due_date': due,
              if (academicSession != null && academicSession.isNotEmpty)
                'academic_session': academicSession,
              'published_by': _supabase.auth.currentUser?.id,
            })
        .toList();

    try {
      await _supabase
          .from('fee_records')
          .upsert(rows,
              onConflict: 'student_id,semester,fee_type')
          .select('id');
      return rows.length;
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const FeeServiceException(
            'Your account is not authorized to publish fees.');
      }
      throw const FeeServiceException('Could not publish the fee. Try again.');
    }
  }

  // ─── Manager (authorized staff) ────────────────────────────────────────────

  /// Classes for the fee-publish picker (id + name), best effort.
  Future<List<Map<String, dynamic>>> classesForPicker() async {
    try {
      final rows = await _supabase
          .from('classes')
          .select('id, name')
          .order('name', ascending: true)
          .limit(50);
      return (rows as List? ?? const [])
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// All submissions for the verification queue (manager only — RLS enforced).
  Future<List<FeePayment>> loadManagerQueue({bool force = false}) async {
    if (_managerLoaded && !force) return _managerQueue;
    try {
      final rows = await _supabase
          .from('fee_payments')
          .select(
              '*, student:students!fee_payments_student_id_fkey(roll_number, profile:profiles(full_name), class:classes(name))')
          .order('created_at', ascending: false)
          .limit(300);
      final list = (rows as List).cast<Map<String, dynamic>>();
      for (final m in list) {
        final sid = m['student_id']?.toString() ?? '';
        final s = m['student'];
        if (s is Map) {
          studentMeta[sid] = {
            'roll': s['roll_number']?.toString(),
            'name': (s['profile'] as Map?)?['full_name']?.toString(),
            'cls': (s['class'] as Map?)?['name']?.toString(),
          };
        }
      }
      _managerQueue
        ..clear()
        ..addAll(list.map(_paymentFromJson));
      _managerLoaded = true;
      return _managerQueue;
    } catch (_) {
      // Embed may fail on older schema — retry flat.
      try {
        final rows = await _supabase
            .from('fee_payments')
            .select()
            .order('created_at', ascending: false)
            .limit(300);
        _managerQueue
          ..clear()
          ..addAll((rows as List)
              .map((r) => _paymentFromJson(r as Map<String, dynamic>)));
        _managerLoaded = true;
        return _managerQueue;
      } catch (_) {
        return const [];
      }
    }
  }

  final List<FeePayment> _managerQueue = [];
  bool _managerLoaded = false;

  /// student_id → {name, roll, cls} resolved alongside the manager queue
  /// (from the fee_payments → students embed; empty when the embed is
  /// unavailable). Read by the verification screen.
  final Map<String, Map<String, String?>> studentMeta = {};

  /// Server-side state change. Returns the updated payment.
  /// Throws [FeeServiceException] with a user-safe message on failure.
  Future<FeePayment> managerAction({
    required String paymentId,
    required String action, // under_verification | verify | request_correction | reject
    String? correctionReason,
    double? verifiedAmount,
  }) async {
    try {
      final row = await _supabase.rpc('verify_fee_payment', params: {
        'p_payment_id': paymentId,
        'p_action': action,
        'p_correction_reason': correctionReason,
        'p_verified_amount': verifiedAmount,
      });
      final p = _paymentFromJson(Map<String, dynamic>.from(row as Map));
      _payments.removeWhere((x) => x.id == p.id);
      _payments.insert(0, p);
      final qi = _managerQueue.indexWhere((x) => x.id == p.id);
      if (qi != -1) _managerQueue[qi] = p;
      _notify();
      return p;
    } on FunctionException {
      throw const FeeServiceException(
          'Fee verification is not set up yet (run the fees migration).');
    } on PostgrestException catch (e) {
      throw FeeServiceException(_friendlyRpcError(e));
    } catch (_) {
      throw const FeeServiceException('Could not update the payment. Try again.');
    }
  }

  String _friendlyRpcError(PostgrestException e) {
    final msg = e.message;
    if (msg.contains('Not authorized')) {
      return 'Your account is not authorized for fee management.';
    }
    if (msg.contains('already verified')) return 'This payment is already verified.';
    if (msg.contains('correction reason is required') ||
        msg.contains('A correction reason')) {
      return 'Write the reason the student needs to correct.';
    }
    if (msg.contains('Payment not found')) return 'This payment no longer exists.';
    return 'Could not update the payment. Try again.';
  }

  /// Attach the OFFICIAL college receipt to a verified payment.
  /// Path: fees/{student_uid}/{paymentId}_official-receipt_{ts}_{name}
  Future<FeePayment> uploadOfficialReceipt({
    required FeePayment payment,
    required String fileName,
    required List<int> bytes,
  }) async {
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    if (!allowedExtensions.contains(ext)) {
      throw const FeeServiceException('Receipt must be a PDF, PNG or JPG.');
    }
    if (bytes.length > maxProofBytes) {
      throw const FeeServiceException('Receipt exceeds the 10 MB limit.');
    }
    final safeName = fileName.replaceAll(RegExp(r'[^\w\-. ]'), '_');
    final path =
        '${payment.studentId}/${payment.id}_official-receipt_${DateTime.now().millisecondsSinceEpoch}_$safeName';
    try {
      await _supabase.storage.from(bucket).uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: FileOptions(contentType: _contentTypeFor(ext)),
          );
    } catch (_) {
      throw const FeeServiceException(
          'Could not upload the receipt file. Try again.');
    }

    try {
      final row = await _supabase
          .from('fee_payments')
          .update({
            'official_receipt_path': path,
            'official_receipt_name': fileName,
            'official_receipt_uploaded_at':
                DateTime.now().toIso8601String(),
            'official_receipt_uploaded_by': _supabase.auth.currentUser?.id,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', payment.id)
          .select()
          .single();
      final p = _paymentFromJson(row);
      _payments.removeWhere((x) => x.id == p.id);
      _payments.insert(0, p);
      _notify();
      return p;
    } catch (_) {
      throw const FeeServiceException(
          'Receipt uploaded but could not be linked. Contact support.');
    }
  }

  /// Notify the student about a receipt upload (best effort, deduped by
  /// related_id so double-taps can't spam).
  Future<void> notifyReceiptUploaded(FeePayment p) async {
    try {
      final existing = await _supabase
          .from('notifications')
          .select('id')
          .eq('user_id', p.studentId)
          .eq('related_id', p.id)
          .eq('title', 'Official receipt available')
          .limit(1);
      if ((existing as List? ?? const []).isNotEmpty) return;
      await _supabase.from('notifications').insert({
        'user_id': p.studentId,
        'title': 'Official receipt available',
        'body':
            'The official receipt for your ₹${p.amount.toStringAsFixed(0)} NEFT payment is ready to view.',
        'type': 'fee',
        'related_id': p.id,
      });
    } catch (_) {
      // Notification failure must never fail the upload.
    }
  }
}

class FeeServiceException implements Exception {
  final String message;
  const FeeServiceException(this.message);
  @override
  String toString() => message;
}

class FeeNotFoundException implements Exception {
  final String message;
  const FeeNotFoundException(this.message);
  @override
  String toString() => message;
}
