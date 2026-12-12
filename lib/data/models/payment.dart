class FeeRecord {
  final String id;
  final String title; // Tuition Fee, Library Fee, Exam Fee
  final double amount;
  final double paid;
  final DateTime dueDate;
  final String status; // pending, paid, overdue
  const FeeRecord({required this.id, required this.title, required this.amount, required this.paid, required this.dueDate, required this.status});
}

class Transaction {
  final String id;
  final String transactionId;
  final String description;
  final double amount;
  final DateTime date;
  final String paymentMethod;
  final String status; // success, failed, pending
  const Transaction({required this.id, required this.transactionId, required this.description, required this.amount, required this.date, required this.paymentMethod, required this.status});
}