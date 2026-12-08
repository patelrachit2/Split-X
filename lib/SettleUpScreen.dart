import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_balance.dart';

class SettleUpScreen extends StatefulWidget {
  const SettleUpScreen({
    super.key,
    this.groupId,
    this.groupName,
  });

  final String? groupId;
  final String? groupName;

  @override
  State<SettleUpScreen> createState() => _SettleUpScreenState();
}

class _SettleUpScreenState extends State<SettleUpScreen> {
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color darkGreenText = const Color(0xFF004D36);
  final Color surfaceBg = const Color(0xFFF2F8F5);
  final Color cardBorder = const Color(0xFFE2EFE8);
  final Color lightBadgeBg = const Color(0xFFE6F5EE);

  final TextEditingController amountController = TextEditingController();
  final FocusNode amountFocusNode = FocusNode();

  double initialBalance = 0;
  double remainingBalance = 0;

  String _groupId = '';
  String _groupName = '';
  String _transactionNote = 'SplitX settlement';
  String _receiverId = '';

  bool isCustomAmount = false;
  bool _isProcessingPayment = false;

  String receiverUpiId = '';
  String receiverName = 'Group member';

  double _numberValue(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  @override
  void initState() {
    super.initState();
    amountController.text = remainingBalance.toStringAsFixed(2);
    _loadBalance();
  }

  Future<void> _loadBalance() async {
    try {
      String groupId = widget.groupId ?? '';
      String groupName = widget.groupName ?? '';

      if (groupId.isEmpty) {
        final groups =
        await SplitXRepository.instance.call('groups.list');

        final list =
        (groups['groups'] as List? ?? []).cast<Map>();
        final summaries = list
            .map((group) => Map<String, dynamic>.from(group))
            .toList();
        final balanceSnapshot = await loadUserGroupBalanceSnapshot(
          groups: summaries,
        );

        final due = list.where((g) {
          final groupId = g['id']?.toString() ?? '';
          return (balanceSnapshot.netByGroupId[groupId] ?? 0) < -0.005;
        }).toList();

        if (due.isEmpty) {
          throw Exception(
            'There is no outstanding balance to settle.',
          );
        }

        groupId = due.first['id'].toString();
        groupName = due.first['name'].toString();
      }

      final data = await SplitXRepository.instance.call(
        'groups.get',
        {'groupId': groupId},
      );

      final profile =
      await SplitXRepository.instance.call('profile.get');

      final me = (profile['user'] as Map)['id'].toString();
      final members = (data['members'] as List? ?? []).cast<Map>();
      final memberMaps = members
          .map((member) => Map<String, dynamic>.from(member))
          .toList();
      final expenses = (data['expenses'] as List? ?? const <dynamic>[])
          .whereType<Map>()
          .map((expense) => Map<String, dynamic>.from(expense))
          .toList();
      final settlements = (data['settlements'] as List? ?? const <dynamic>[])
          .whereType<Map>()
          .map((settlement) => Map<String, dynamic>.from(settlement))
          .toList();
      final netBalances = calculateGroupNetBalances(
        expenses: expenses,
        settlements: settlements,
      );
      final myBalance = netBalances[me] ?? 0;
      final owedByMember = _calculateOwedByMember(
        currentUserId: me,
        expenses: expenses,
        settlements: settlements,
      );
      final recipients = memberMaps.where((member) {
        final memberId = (member['id'] ?? member['userId'] ?? '').toString();
        return memberId != me && (owedByMember[memberId] ?? 0) > 0.005;
      }).map((member) {
        final memberId = (member['id'] ?? member['userId'] ?? '').toString();
        return <String, dynamic>{
          ...member,
          'settlementDue': owedByMember[memberId] ?? 0,
        };
      }).toList();

      if (recipients.isEmpty || myBalance >= 0) {
        throw Exception(
          myBalance >= 0
              ? 'You do not owe a member in this group.'
              : 'No member is available to receive this settlement.',
        );
      }

      final recipient = recipients.length == 1
          ? recipients.first
          : await _chooseRecipient(recipients);

      if (recipient == null) {
        if (mounted) Navigator.pop(context);
        return;
      }

      final recipientBalance =
          _numberValue(recipient['settlementDue']);
      final settlementLimit = recipientBalance < myBalance.abs()
          ? recipientBalance
          : myBalance.abs();

      if (settlementLimit <= 0) {
        throw Exception(
          'There is no outstanding balance with this member.',
        );
      }

      if (!mounted) return;

      setState(() {
        _groupId = groupId;
        _groupName = groupName;
        _transactionNote = '$groupName settlement';
        remainingBalance = initialBalance = settlementLimit;
        receiverName = recipient['name'].toString();
        _receiverId = recipient['id'].toString();
        receiverUpiId = recipient['upiId']?.toString() ?? '';
        amountController.text = remainingBalance.toStringAsFixed(2);
      });
    } catch (e) {
      _showMessage(e.toString());
    }
  }

  Map<String, double> _calculateOwedByMember({
    required String currentUserId,
    required List<Map<String, dynamic>> expenses,
    required List<Map<String, dynamic>> settlements,
  }) {
    final owedByMember = <String, double>{};

    for (final expense in expenses) {
      final paidBy =
          (expense['paidBy'] ?? expense['paidByUserId'] ?? '').toString();
      if (paidBy.isEmpty) continue;

      final splits = (expense['splits'] as List? ?? const <dynamic>[]);
      for (final splitRaw in splits) {
        if (splitRaw is! Map) continue;
        final split = Map<String, dynamic>.from(splitRaw);
        final splitUserId =
            (split['userId'] ?? split['id'] ?? '').toString();
        final amount = _numberValue(split['amount']);
        if (splitUserId.isEmpty || amount <= 0) continue;

        if (paidBy != currentUserId && splitUserId == currentUserId) {
          owedByMember[paidBy] = (owedByMember[paidBy] ?? 0) + amount;
        } else if (paidBy == currentUserId &&
            splitUserId != currentUserId) {
          owedByMember[splitUserId] =
              (owedByMember[splitUserId] ?? 0) - amount;
        }
      }
    }

    for (final settlement in settlements) {
      final fromUserId = (settlement['fromUserId'] ?? '').toString();
      final toUserId = (settlement['toUserId'] ?? '').toString();
      final amount = _numberValue(settlement['amount']);

      if (fromUserId == currentUserId && toUserId.isNotEmpty) {
        owedByMember[toUserId] = (owedByMember[toUserId] ?? 0) - amount;
      } else if (toUserId == currentUserId && fromUserId.isNotEmpty) {
        owedByMember[fromUserId] =
            (owedByMember[fromUserId] ?? 0) + amount;
      }
    }

    return owedByMember;
  }

  Future<Map<String, dynamic>?> _chooseRecipient(
    List<Map<String, dynamic>> recipients,
  ) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return null;

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Settle up with',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Choose the member you want to settle with.',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 14),
                ...recipients.map((recipient) {
                  final name = recipient['name']?.toString().trim();
                  final displayName = name == null || name.isEmpty
                      ? 'Group member'
                      : name;
                  final balance = _numberValue(recipient['settlementDue']);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: surfaceBg,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(sheetContext, recipient),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: lightBadgeBg,
                                child: Text(
                                  displayName[0].toUpperCase(),
                                  style: TextStyle(
                                    color: darkGreenText,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'You owe ₹${_formatAmount(balance)}',
                                      style: TextStyle(
                                        color: darkGreenText,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right, color: primaryGreen),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatAmount(double? amount) {
    return (amount ?? 0.0).toStringAsFixed(2);
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _selectFullAmount() {
    if (_isProcessingPayment) return;

    if (remainingBalance <= 0) {
      _showMessage('Settlement is already completed.');
      return;
    }

    setState(() {
      isCustomAmount = false;
      amountController.text = _formatAmount(remainingBalance);
      amountController.selection = TextSelection.collapsed(
        offset: amountController.text.length,
      );
    });

    amountFocusNode.unfocus();
  }

  void _selectCustomAmount() {
    if (_isProcessingPayment || remainingBalance <= 0) return;

    setState(() {
      isCustomAmount = true;
      amountController.clear();
    });

    Future.delayed(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      FocusScope.of(context).requestFocus(amountFocusNode);
    });
  }

  void _openGroupDetailsAfterSettlement() {
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil<void>(
      '/group-details',
      (route) => route.isFirst,
      arguments: {'groupId': _groupId, 'groupName': _groupName},
    );
  }

  Future<void> _handleSettlementSuccess(double paidAmount) async {
    if (paidAmount <= 0 || !mounted) return;

    setState(() {
      remainingBalance =
          (remainingBalance - paidAmount).clamp(0.0, initialBalance);

      isCustomAmount = false;

      amountController.text = _formatAmount(remainingBalance);
      amountController.selection = TextSelection.collapsed(
        offset: amountController.text.length,
      );

      if (remainingBalance <= 0) {
        remainingBalance = 0;
        amountController.text = '0.00';
        amountFocusNode.unfocus();
      }
    });

    await Future.delayed(const Duration(milliseconds: 300));

    if (!mounted) return;
    _openGroupDetailsAfterSettlement();
  }

  // Settlement API: used by both UPI confirmation and cash payment.
  Future<void> _processSettlement(
      double paidAmount, {
        String paymentMethod = 'UPI',
        String? note,
      }) async {
    if (_isProcessingPayment) return;

    if (paidAmount <= 0) {
      _showMessage('Please enter a valid amount.');
      return;
    }

    if (remainingBalance <= 0) {
      _showMessage('Settlement is already completed.');
      return;
    }

    if (paidAmount > remainingBalance) {
      _showMessage(
        'Amount cannot be more than ₹${_formatAmount(remainingBalance)}.',
      );
      return;
    }

    setState(() {
      _isProcessingPayment = true;
    });

    try {
      final profile =
      await SplitXRepository.instance.call('profile.get');

      final fromId = (profile['user'] as Map)['id'].toString();

      await SplitXRepository.instance.call(
        'settlements.create',
        {
          'groupId': _groupId,
          'fromUserId': fromId,
          'toUserId': _receiverId,
          'amount': paidAmount,
          'note': note ?? _transactionNote,
          'paymentMethod': paymentMethod,
        },
      );

      if (!mounted) return;
      await _handleSettlementSuccess(paidAmount);
    } catch (e) {
      _showMessage(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingPayment = false;
        });
      }
    }
  }

  Future<void> _payByCash() async {
    if (_isProcessingPayment) return;

    final amount =
        double.tryParse(amountController.text.trim()) ?? 0;

    if (amount <= 0 || amount > remainingBalance) {
      _showMessage(
        'Enter a valid amount within the remaining balance.',
      );
      return;
    }

    await _processSettlement(
      amount,
      paymentMethod: 'Cash',
      note: 'Paid by Cash • $_transactionNote',
    );
  }

  Future<void> _launchUPIPayment(double amount) async {
    if (_isProcessingPayment) return;

    if (remainingBalance <= 0) {
      _showMessage('Settlement is already completed.');
      return;
    }

    if (amount <= 0 || amount > remainingBalance) {
      _showMessage('Please enter a valid amount.');
      return;
    }

    if (receiverUpiId.trim().isEmpty) {
      _showMessage(
        '$receiverName has not added a UPI ID yet. '
            'Ask them to add it in their profile.',
      );
      return;
    }

    if (kIsWeb) {
      _showDesktopUPIMessage(amount);
      return;
    }

    setState(() {
      _isProcessingPayment = true;
    });

    final upiUrl = 'upi://pay'
        '?pa=${Uri.encodeComponent(receiverUpiId)}'
        '&pn=${Uri.encodeComponent(receiverName)}'
        '&am=${amount.toStringAsFixed(2)}'
        '&cu=INR'
        '&tn=${Uri.encodeComponent(_transactionNote)}';

    try {
      final launched = await launchUrl(
        Uri.parse(upiUrl),
        mode: LaunchMode.externalApplication,
      );

      if (!mounted) return;

      if (launched) {
        await _askPaymentConfirmation(amount);
      } else {
        setState(() {
          _isProcessingPayment = false;
        });
        _showMessage('Unable to open UPI app. Please try again.');
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isProcessingPayment = false;
      });

      _showMessage('Unable to open UPI app. Please check your UPI app.');
    }
  }

  Future<void> _askPaymentConfirmation(double amount) async {
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Record settlement?'),
        content: Text(
          'Confirm that ₹${_formatAmount(amount)} was paid to $receiverName.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Collected'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (confirmed != true) {
      setState(() {
        _isProcessingPayment = false;
      });
      return;
    }

    // Release the UPI launch lock first.
    // _processSettlement will set the lock for the API request.
    setState(() {
      _isProcessingPayment = false;
    });

    await _processSettlement(amount);
  }

  void _showDesktopUPIMessage(double amount) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: lightBadgeBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.phone_android,
                color: primaryGreen,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Open UPI App',
                style: TextStyle(
                  color: darkGreenText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You are running SplitX in Chrome on a computer.',
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'UPI apps such as Google Pay, PhonePe and Paytm '
                  'cannot be opened directly from Windows Chrome.',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surfaceBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Payment Details',
                    style: TextStyle(
                      color: darkGreenText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '₹${_formatAmount(amount)}',
                    style: TextStyle(
                      color: darkGreenText,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text('To: $receiverName'),
                  const SizedBox(height: 2),
                  Text(receiverUpiId),
                  const SizedBox(height: 10),
                  Text(
                    'Remaining Balance: ₹${_formatAmount(remainingBalance)}',
                    style: TextStyle(
                      color: primaryGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'For UPI testing, open SplitX on an Android phone '
                  'with a UPI app installed.',
              style: TextStyle(
                color: primaryGreen,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'OK',
              style: TextStyle(
                color: primaryGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    amountController.dispose();
    amountFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: darkGreenText),
          onPressed: _isProcessingPayment
              ? null
              : () => Navigator.pop(context),
        ),
        title: Text(
          'Settle Up',
          style: TextStyle(
            color: darkGreenText,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _badge(
                    Icons.swap_horiz,
                    'Direct Settlement',
                  ),
                  const SizedBox(width: 8),
                  _badge(
                    Icons.verified_user_outlined,
                    'NPCI Secured',
                  ),
                ],
              ),
              const SizedBox(height: 28),

              Row(
                children: [
                  Expanded(
                    child: _person(
                      'A',
                      'You',
                      'You',
                      lightBadgeBg,
                      darkGreenText,
                    ),
                  ),
                  Column(
                    children: [
                      Icon(
                        Icons.arrow_forward,
                        color: primaryGreen,
                        size: 28,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'PAY',
                        style: TextStyle(
                          color: primaryGreen,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: _person(
                      receiverName.isEmpty
                          ? '?'
                          : receiverName[0].toUpperCase(),
                      receiverName.split(' ').first,
                      receiverName,
                      const Color(0xFFFFE8D8),
                      Colors.deepOrange.shade700,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: _cardDecoration(),
                child: Column(
                  children: [
                    Text(
                      'Outstanding Balance',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '₹${_formatAmount(remainingBalance)}',
                      style: TextStyle(
                        color: darkGreenText,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      remainingBalance <= 0
                          ? 'Settlement completed'
                          : 'You owe $receiverName',
                      style: TextStyle(
                        color: remainingBalance <= 0
                            ? primaryGreen
                            : Colors.grey.shade600,
                        fontSize: 13,
                        fontWeight: remainingBalance <= 0
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Settlement Amount',
                style: TextStyle(
                  color: darkGreenText,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),

              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: isCustomAmount ? primaryGreen : cardBorder,
                    width: isCustomAmount ? 1.5 : 1,
                  ),
                ),
                child: TextField(
                  controller: amountController,
                  focusNode: amountFocusNode,
                  enabled: remainingBalance > 0 &&
                      !_isProcessingPayment,
                  keyboardType:
                  const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) {
                    if (_isProcessingPayment) return;
                    setState(() {
                      isCustomAmount = true;
                    });
                  },
                  style: TextStyle(
                    color: darkGreenText,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      color: darkGreenText,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 17,
                    ),
                    hintText: 'Enter amount',
                    hintStyle: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 20,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: remainingBalance > 0 &&
                          !_isProcessingPayment
                          ? _selectFullAmount
                          : null,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: !isCustomAmount &&
                            remainingBalance > 0
                            ? lightBadgeBg
                            : Colors.transparent,
                        side: BorderSide(
                          color: !isCustomAmount &&
                              remainingBalance > 0
                              ? primaryGreen
                              : cardBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                      ),
                      child: Text(
                        'Full Amount',
                        style: TextStyle(
                          color: remainingBalance > 0
                              ? primaryGreen
                              : Colors.grey,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: remainingBalance > 0 &&
                          !_isProcessingPayment
                          ? _selectCustomAmount
                          : null,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: isCustomAmount &&
                            remainingBalance > 0
                            ? lightBadgeBg
                            : Colors.transparent,
                        side: BorderSide(
                          color: isCustomAmount &&
                              remainingBalance > 0
                              ? primaryGreen
                              : cardBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                      ),
                      child: Text(
                        'Custom Amount',
                        style: TextStyle(
                          color: remainingBalance > 0
                              ? darkGreenText
                              : Colors.grey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: lightBadgeBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_outlined,
                            color: primaryGreen,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                'UPI Instant Transfer',
                                style: TextStyle(
                                  color: darkGreenText,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pay directly using your UPI app',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Paying to',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            receiverName,
                            style: TextStyle(
                              color: darkGreenText,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            receiverUpiId,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: remainingBalance > 0 &&
                      !_isProcessingPayment
                      ? _payByCash
                      : null,
                  icon: _isProcessingPayment
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : const Icon(Icons.payments_outlined),
                  label: Text(
                    _isProcessingPayment
                        ? 'Processing...'
                        : 'Paid by Cash',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryGreen,
                    disabledForegroundColor: Colors.grey,
                    side: BorderSide(
                      color: _isProcessingPayment
                          ? Colors.grey
                          : primaryGreen,
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: primaryGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You will be redirected to your UPI app '
                          'to complete the payment.',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),

            ],
          ),
        ),
      ),

      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: SizedBox(
            width: screenWidth,
            height: 54,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: amountController,
              builder: (context, value, child) {
                final enteredAmount =
                    double.tryParse(value.text.trim()) ?? 0.0;

                final canPay = remainingBalance > 0 &&
                    enteredAmount > 0 &&
                    enteredAmount <= remainingBalance &&
                    !_isProcessingPayment;

                return ElevatedButton(
                  onPressed: canPay
                      ? () => _launchUPIPayment(enteredAmount)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                    canPay ? primaryGreen : Colors.grey.shade400,
                    disabledBackgroundColor: Colors.grey.shade400,
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: Text(
                    _isProcessingPayment
                        ? 'Processing Payment...'
                        : remainingBalance <= 0
                        ? 'Settlement Completed'
                        : 'Pay via UPI • ₹${_formatAmount(enteredAmount)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: lightBadgeBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: primaryGreen),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: darkGreenText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _person(
      String initial,
      String title,
      String subtitle,
      Color background,
      Color textColor,
      ) {
    return Column(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: background,
          child: Text(
            initial,
            style: TextStyle(
              color: textColor,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: darkGreenText,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.grey.shade600,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: cardBorder),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.04),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}
