import 'package:image_picker/image_picker.dart';

class ExpenseMember {
  final String name;
  final double amount;
  final String userId;
  final String email;

  ExpenseMember({
    required this.name,
    required this.amount,
    this.userId = '',
    this.email = '',
  });
}

class ExpenseData {
  final String title;
  final double amount;
  final String category;
  final String payer;
  final String splitMode;
  final String tripName;
  final String? note;

  /// Local files selected during this app session (not persisted URLs).
  final List<XFile> receipts;

  /// Optional legacy remote receipt links.
  final List<String> receiptUrls;

  /// Base64 image data persisted locally for this expense.
  final List<String> localReceiptBase64;

  /// IDs required to update the same expense row on the backend.
  final String expenseId;
  final String groupId;
  final String paidByUserId;

  final List<ExpenseMember> members;
  final DateTime dateTime;

  ExpenseData({
    required this.title,
    required this.amount,
    required this.category,
    required this.payer,
    required this.splitMode,
    required this.tripName,
    required this.note,
    required this.receipts,
    this.receiptUrls = const [],
    this.localReceiptBase64 = const [],
    this.expenseId = '',
    this.groupId = '',
    this.paidByUserId = '',
    required this.members,
    required this.dateTime,
  });
}