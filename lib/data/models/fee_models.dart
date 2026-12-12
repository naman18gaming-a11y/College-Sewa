// Models for the Fee & Payments Management system.

/// Represents a global or department-level fee structure rule.
class FeeStructure {
  final String id;
  final int semester;
  final String department;
  final String feeCategory;
  final double amount;
  final DateTime dueDate;
  final String academicYear;

  const FeeStructure({
    required this.id,
    required this.semester,
    required this.department,
    required this.feeCategory,
    required this.amount,
    required this.dueDate,
    required this.academicYear,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'semester': semester,
    'department': department,
    'fee_category': feeCategory,
    'amount': amount,
    'due_date': dueDate.toIso8601String(),
    'academic_year': academicYear,
  };
}

/// Represents a specific fee due for a student.
class FeeRecord {
  final String id;
  final String studentId;
  final int semester;
  final String feeType; // e.g., 'Semester Fee', 'Hostel Fee'
  final double amount;
  final DateTime dueDate;
  final String status; // 'pending', 'partial', 'paid'
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<FeeBreakdownItem> breakdown;

  const FeeRecord({
    required this.id,
    required this.studentId,
    required this.semester,
    required this.feeType,
    required this.amount,
    required this.dueDate,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.breakdown = const [],
  });
  
  FeeRecord copyWith({String? status, DateTime? updatedAt}) {
    return FeeRecord(
      id: id,
      studentId: studentId,
      semester: semester,
      feeType: feeType,
      amount: amount,
      dueDate: dueDate,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      breakdown: breakdown,
    );
  }
}

class FeeBreakdownItem {
  final String category;
  final double amount;

  const FeeBreakdownItem({required this.category, required this.amount});
}

/// Represents a NEFT payment submitted by a student.
///
/// The [status] state machine mirrors the DB constraint added by
/// 20260921000000_fees_neft_verification.sql:
///   submitted → under_verification → verified | rejected
///              ↘ correction_required → (resubmit) → submitted
class FeePayment {
  final String id;
  final String studentId;
  final String feeRecordId;
  final double amount;
  final DateTime paymentDate;
  final String transactionId;
  final String status;
  final String? receiptUrl;      // student's NEFT proof storage path
  final String? proofName;
  final int? proofSize;
  final String? bankName;
  final String? remarks;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final double? verifiedAmount;
  final String? correctionReason;
  final int revision;
  final String? officialReceiptPath;
  final String? officialReceiptName;
  final DateTime? officialReceiptUploadedAt;
  final DateTime? updatedAt;

  const FeePayment({
    required this.id,
    required this.studentId,
    required this.feeRecordId,
    required this.amount,
    required this.paymentDate,
    required this.transactionId,
    required this.status,
    this.receiptUrl,
    this.proofName,
    this.proofSize,
    this.bankName,
    this.remarks,
    this.verifiedBy,
    this.verifiedAt,
    this.verifiedAmount,
    this.correctionReason,
    this.revision = 1,
    this.officialReceiptPath,
    this.officialReceiptName,
    this.officialReceiptUploadedAt,
    this.updatedAt,
  });

  FeePayment copyWith({
    String? status,
    String? verifiedBy,
    DateTime? verifiedAt,
    double? verifiedAmount,
    String? correctionReason,
    int? revision,
    String? officialReceiptPath,
    String? officialReceiptName,
    DateTime? officialReceiptUploadedAt,
  }) {
    return FeePayment(
      id: id,
      studentId: studentId,
      feeRecordId: feeRecordId,
      amount: amount,
      paymentDate: paymentDate,
      transactionId: transactionId,
      status: status ?? this.status,
      receiptUrl: receiptUrl,
      proofName: proofName,
      proofSize: proofSize,
      bankName: bankName,
      remarks: remarks,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      verifiedAmount: verifiedAmount ?? this.verifiedAmount,
      correctionReason: correctionReason ?? this.correctionReason,
      revision: revision ?? this.revision,
      officialReceiptPath: officialReceiptPath ?? this.officialReceiptPath,
      officialReceiptName: officialReceiptName ?? this.officialReceiptName,
      officialReceiptUploadedAt:
          officialReceiptUploadedAt ?? this.officialReceiptUploadedAt,
      updatedAt: updatedAt,
    );
  }

  /// Human label for a status chip.
  String get statusLabel {
    switch (status) {
      case 'submitted':
        return 'Submitted';
      case 'under_verification':
        return 'Under Verification';
      case 'correction_required':
        return 'Correction Required';
      case 'verified':
        return 'Verified';
      case 'rejected':
        return 'Rejected';
      default:
        return status;
    }
  }

  /// True once the fee office has accepted this payment.
  bool get isVerified => status == 'verified';
  /// True while the student may still edit/replace the proof.
  bool get isEditable => status == 'submitted' || status == 'correction_required';
}
