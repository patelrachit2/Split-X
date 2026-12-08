import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:splitx/AddExpenseScreen.dart';
import 'package:splitx/AddMemberVerificationScreen.dart';
import 'package:splitx/ExpenseDetailsScreen.dart';
import 'package:splitx/MemberSharesScreen.dart';
import 'package:splitx/SettleUpScreen.dart';

import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_pdf.dart';
import 'package:splitx/utils/group_balance.dart';

import 'package:splitx/models/expense_models.dart' as expense_models;

// ================================================================
// EXPENSE ITEM DATA MODEL
// ================================================================

class DetailExpenseItem {
  final String id;
  final String title;
  final String subtitle;
  final double totalAmount;
  final double yourShare;
  final bool isYouLent;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  DetailExpenseItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.totalAmount,
    required this.yourShare,
    required this.isYouLent,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });
}

// ================================================================
// GROUP MEMBER MODEL
// ================================================================

class GroupMemberItem {
  final String id;
  final String name;
  final String balanceText;
  final bool isPositive;
  final String avatarUrl;
  final bool isYou;
  final List<String> personalExpenses;

  GroupMemberItem({
    this.id = '',
    required this.name,
    required this.balanceText,
    required this.isPositive,
    required this.avatarUrl,
    this.isYou = false,
    List<String>? personalExpenses,
  }) : personalExpenses = personalExpenses ?? const [];
}

// ================================================================
// GROUP DETAIL SCREEN
// ================================================================

class GroupDetailScreen extends StatefulWidget {
  final String groupId;
  final String groupName;
  final double groupSpend;
  final String tripYear;
  final List<String> groupMembers;

  const GroupDetailScreen({
    super.key,
    this.groupId = '',
    this.groupName = '',
    this.groupSpend = 0,
    this.tripYear = '',
    this.groupMembers = const [],
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

// ================================================================
// STATE
// ================================================================

class _GroupDetailScreenState extends State<GroupDetailScreen>
    with WidgetsBindingObserver {
  final Color primaryDark = const Color(0xFF074832);
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color surfaceBg = const Color(0xFFE8F7F0);
  final Color cardBorderColor = const Color(0xFFE8F3ED);

  late List<GroupMemberItem> members;

  double _totalSpend = 0;
  double _myBalance = 0;

  bool _isOwner = false;

  List<DetailExpenseItem> timelineExpenses = [];
  List<Map<String, dynamic>> _rawExpenses = [];

  String _timelineFilter = 'All';

  Timer? _memberRefreshTimer;
  bool _isLoadingGroupDetails = false;
  bool _isDownloadingPdf = false;

  AppLifecycleState _appLifecycleState = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    members = [];
    _totalSpend = widget.groupSpend;
    _loadGroupDetails();
    _startMemberRefreshTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appLifecycleState = state;
    if (state == AppLifecycleState.resumed) {
      _loadGroupDetails(silent: true);
    }
  }

  void _startMemberRefreshTimer() {
    _memberRefreshTimer?.cancel();
    _memberRefreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || _appLifecycleState != AppLifecycleState.resumed) return;
      _loadGroupDetails(silent: true);
    });
  }

  void _stopMemberRefreshTimer() {
    _memberRefreshTimer?.cancel();
    _memberRefreshTimer = null;
  }

  @override
  void dispose() {
    _stopMemberRefreshTimer();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // ==============================================================
  // LOAD GROUP DETAILS
  // ==============================================================

  Future<void> _loadGroupDetails({bool silent = false}) async {
    if (_isLoadingGroupDetails) return;
    _isLoadingGroupDetails = true;

    try {
      final data = await SplitXRepository.instance.call('groups.get', {
        'groupId': widget.groupId,
      });

      final groupRaw = data['group'];
      final Map<String, dynamic> group = groupRaw is Map
          ? Map<String, dynamic>.from(groupRaw)
          : <String, dynamic>{};

      // Extract raw members array checking all common backend response keys
      final dynamic membersRaw =
          data['members'] ?? group['members'] ?? data['groupMembers'];
      final List<Map<String, dynamic>> rawMembers = [];

      if (membersRaw is List) {
        for (final item in membersRaw) {
          if (item is Map) {
            rawMembers.add(Map<String, dynamic>.from(item));
          } else if (item != null) {
            final String val = item.toString().trim();
            if (val.isNotEmpty) {
              rawMembers.add({
                'id': val,
                'name': val,
                'email': '',
                'netBalance': 0,
              });
            }
          }
        }
      }

      // Fetch Profile for matching current user
      final profile = await SplitXRepository.instance.call('profile.get');
      final profileRaw = profile['user'];
      final Map<String, dynamic> profileUser = profileRaw is Map
          ? Map<String, dynamic>.from(profileRaw)
          : <String, dynamic>{};

      final String userId = profileUser['id']?.toString().trim() ?? '';
      final String userName =
          profileUser['name']?.toString().trim().isNotEmpty == true
          ? profileUser['name'].toString().trim()
          : 'You';
      final String userEmail = profileUser['email']?.toString().trim() ?? '';

      final rawExpenses = (data['expenses'] as List? ?? [])
          .whereType<Map>()
          .map((expense) => Map<String, dynamic>.from(expense))
          .toList();
      final rawSettlements = (data['settlements'] as List? ?? [])
          .whereType<Map>()
          .map((settlement) => Map<String, dynamic>.from(settlement))
          .toList();
      final hasLedgerData =
          data['expenses'] is List && data['settlements'] is List;
      final calculatedBalances = calculateGroupNetBalances(
        expenses: rawExpenses,
        settlements: rawSettlements,
      );

      // Clean & parse group members
      final List<GroupMemberItem> finalMembers = [];
      final Set<String> processedKeys = {};

      for (final raw in rawMembers) {
        final String mId = (raw['id'] ?? raw['userId'] ?? raw['_id'] ?? '')
            .toString()
            .trim();
        final String mEmail =
            raw['email']?.toString().trim().toLowerCase() ?? '';
        final String mName = raw['name']?.toString().trim() ?? '';

        final String uniqueKey = mId.isNotEmpty
            ? mId
            : (mEmail.isNotEmpty ? mEmail : mName);
        if (uniqueKey.isEmpty || processedKeys.contains(uniqueKey)) continue;
        processedKeys.add(uniqueKey);

        final double balance = hasLedgerData
            ? calculatedBalances[mId] ?? 0.0
            : (raw['netBalance'] as num?)?.toDouble() ??
                  (raw['balance'] as num?)?.toDouble() ??
                  0.0;

        String displayName = mName;
        if (displayName.isEmpty)
          displayName = mEmail.isNotEmpty ? mEmail : 'Member';

        final bool isCurrentUser =
            (mId.isNotEmpty && mId == userId) ||
            (mEmail.isNotEmpty && mEmail == userEmail.toLowerCase()) ||
            (displayName.toLowerCase() == userName.toLowerCase());

        final String avatarUrl =
            raw['avatarUrl']?.toString() ?? raw['avatar']?.toString() ?? '';

        finalMembers.add(
          GroupMemberItem(
            id: mId,
            name: isCurrentUser ? '$displayName (You)' : displayName,
            balanceText:
                '${balance >= 0 ? '+' : '-'}₹${balance.abs().toStringAsFixed(2)}',
            isPositive: balance >= 0,
            avatarUrl: avatarUrl,
            isYou: isCurrentUser,
          ),
        );
      }

      // If Current user wasn't in backend response, ensure user appears
      if (userId.isNotEmpty && !finalMembers.any((m) => m.isYou)) {
        finalMembers.insert(
          0,
          GroupMemberItem(
            id: userId,
            name: '$userName (You)',
            balanceText: '+₹0.00',
            isPositive: true,
            avatarUrl: profileUser['avatar']?.toString() ?? '',
            isYou: true,
          ),
        );
      }

      // Parse Expenses
      final Map<String, String> memberNames = {};
      for (final raw in rawMembers) {
        final String id = (raw['id'] ?? raw['userId'] ?? '').toString().trim();
        if (id.isNotEmpty) {
          memberNames[id] = raw['name']?.toString() ?? 'Member';
        }
      }

      _rawExpenses = rawExpenses;

      final loadedExpenses = rawExpenses.map((raw) {
        final String expenseId =
            (raw['id'] ?? raw['expenseId'] ?? raw['expenseID'] ?? '')
                .toString()
                .trim();
        final String title = raw['title']?.toString() ?? 'Expense';
        final String paidBy = raw['paidBy']?.toString() ?? '';
        final String category = raw['category']?.toString() ?? 'Other';
        final double amount = (raw['amount'] as num?)?.toDouble() ?? 0;
        final double yourShare = (raw['yourShare'] as num?)?.toDouble() ?? 0;
        final String createdAt = raw['createdAt']?.toString() ?? '';

        IconData icon;
        if (category == 'Dining') {
          icon = Icons.restaurant;
        } else if (category == 'Travel') {
          icon = Icons.directions_car;
        } else if (category == 'Stay') {
          icon = Icons.hotel;
        } else if (category == 'Groceries') {
          icon = Icons.shopping_cart_outlined;
        } else {
          icon = Icons.receipt_long;
        }

        final String payerName =
            memberNames[paidBy] ?? raw['payerName']?.toString() ?? 'Member';

        return DetailExpenseItem(
          id: expenseId,
          title: title,
          subtitle: 'Paid by $payerName • $createdAt',
          totalAmount: amount,
          yourShare: yourShare,
          isYouLent: paidBy == userId,
          icon: icon,
          iconBg: const Color(0xFFC7EBD9),
          iconColor: const Color(0xFF00583A),
        );
      }).toList();

      if (!mounted) return;

      final myMemberItem = finalMembers.firstWhere(
        (m) => m.isYou,
        orElse: () => GroupMemberItem(
          name: userName,
          balanceText: '+₹0.00',
          isPositive: true,
          avatarUrl: '',
        ),
      );

      double myBalance = 0.0;
      if (myMemberItem.balanceText.startsWith('+')) {
        myBalance =
            double.tryParse(myMemberItem.balanceText.replaceAll('+₹', '')) ??
            0.0;
      } else {
        myBalance =
            -(double.tryParse(myMemberItem.balanceText.replaceAll('-₹', '')) ??
                0.0);
      }

      setState(() {
        members = finalMembers;
        timelineExpenses = loadedExpenses;
        _totalSpend =
            (group['totalSpend'] as num?)?.toDouble() ?? widget.groupSpend;
        _myBalance = myBalance;
        _isOwner = group['createdBy']?.toString() == userId;
      });
    } catch (e) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      _isLoadingGroupDetails = false;
    }
  }

  void _showMemberDetailsDialog(GroupMemberItem member) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: const Color(0xFFC7EBD9),
                    child: Text(
                      member.name.isNotEmpty
                          ? member.name[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: Color(0xFF006C4C),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191C1A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        member.isYou ? 'Group Admin / You' : 'Group Member',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4FAF6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Net Balance:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      member.balanceText,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: member.isPositive
                            ? const Color(0xFF006C4C)
                            : const Color(0xFFB3261E),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Close',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openAddMemberScreen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddMemberVerificationScreen(
          groupId: widget.groupId,
          groupName: widget.groupName,
        ),
      ),
    );
    if (mounted) {
      await _loadGroupDetails();
    }
  }

  void _showTimelineFilter() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'Filter Expenses',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              for (final filterOption in [
                'All',
                'You paid',
                'You owe',
                'Others paid',
              ])
                ListTile(
                  leading: Icon(
                    _timelineFilter == filterOption
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: primaryGreen,
                  ),
                  title: Text(filterOption),
                  onTap: () {
                    setState(() => _timelineFilter = filterOption);
                    Navigator.pop(context);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  List<DetailExpenseItem> get filteredTimelineExpenses {
    return timelineExpenses.where((expense) {
      if (_timelineFilter == 'All') return true;
      if (_timelineFilter == 'You paid') return expense.isYouLent;
      if (_timelineFilter == 'You owe')
        return !expense.isYouLent && expense.yourShare > 0;
      if (_timelineFilter == 'Others paid') return !expense.isYouLent;
      return true;
    }).toList();
  }

  Future<void> _openExpense(String id) async {
    final raw = _rawExpenses.firstWhere(
      (expense) =>
          (expense['id'] ?? expense['expenseId'] ?? expense['expenseID'])
              ?.toString()
              .trim() ==
          id.trim(),
      orElse: () => <String, dynamic>{},
    );

    if (raw.isEmpty) return;

    final List<Map<String, dynamic>> splits = (raw['splits'] as List? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

    final List<expense_models.ExpenseMember> expenseMembers = splits.map((
      member,
    ) {
      return expense_models.ExpenseMember(
        name:
            member['name']?.toString() ??
            member['email']?.toString() ??
            'Member',
        amount: (member['amount'] as num?)?.toDouble() ?? 0,
        userId: (member['userId'] ?? member['id'] ?? '').toString(),
        email: member['email']?.toString() ?? '',
      );
    }).toList();

    final double amount = (raw['amount'] as num?)?.toDouble() ?? 0;
    final String title = raw['title']?.toString() ?? 'Expense';
    final String category = raw['category']?.toString() ?? 'Other';
    final String payer =
        raw['payerName']?.toString() ?? raw['paidBy']?.toString() ?? 'Member';
    final String splitMode = raw['splitMode']?.toString() ?? 'Equal';
    final String note = raw['note']?.toString() ?? '';
    final String createdAt = raw['createdAt']?.toString() ?? '';
    final DateTime expenseDate = DateTime.tryParse(createdAt) ?? DateTime.now();

    if (!mounted) return;

    final expenseId = (raw['id'] ?? raw['expenseId'] ?? raw['expenseID'] ?? id)
        .toString()
        .trim();
    final receiptValue = raw['receiptUrl'] ?? raw['receiptUrls'];
    final receiptUrls = <String>[];
    if (receiptValue is List) {
      receiptUrls.addAll(
        receiptValue
            .map((value) => value.toString().trim())
            .where((value) => value.isNotEmpty),
      );
    } else if (receiptValue != null &&
        receiptValue.toString().trim().isNotEmpty) {
      final text = receiptValue.toString().trim();
      try {
        final decoded = jsonDecode(text);
        if (decoded is List) {
          receiptUrls.addAll(
            decoded
                .map((value) => value.toString().trim())
                .where((value) => value.isNotEmpty),
          );
        } else {
          receiptUrls.add(text);
        }
      } catch (_) {
        receiptUrls.add(text);
      }
    }

    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseDetailsScreen(
          expense: expense_models.ExpenseData(
            title: title,
            amount: amount,
            category: category,
            payer: payer,
            splitMode: splitMode,
            tripName: widget.groupName,
            note: note.isEmpty ? null : note,
            receipts: const [],
            receiptUrls: receiptUrls,
            expenseId: expenseId,
            groupId: widget.groupId,
            paidByUserId: (raw['paidBy'] ?? raw['paidByUserId'] ?? '')
                .toString(),
            members: expenseMembers,
            dateTime: expenseDate,
          ),
        ),
      ),
    );
    if (mounted) await _loadGroupDetails();
  }

  Future<void> _downloadGroupPdf() async {
    if (_isDownloadingPdf) return;
    setState(() => _isDownloadingPdf = true);

    try {
      final data = await SplitXRepository.instance
          .call('groups.get', {'groupId': widget.groupId})
          .timeout(
            const Duration(seconds: 35),
            onTimeout: () => throw TimeoutException(
              'The transaction data request timed out. Please try again.',
            ),
          );
      final savedToDownloads = await downloadGroupTransactionPdf(
        groupName: widget.groupName,
        data: data,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedToDownloads
                ? 'Transaction PDF saved to the Downloads folder.'
                : 'PDF is ready. Save it from the share options.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('PDF download failed: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) setState(() => _isDownloadingPdf = false);
    }
  }

  Future<void> _openSettleUp() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettleUpScreen(
          groupId: widget.groupId,
          groupName: widget.groupName,
        ),
      ),
    );
    if (mounted) await _loadGroupDetails();
  }

  Future<void> _openAddExpense() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddExpenseScreen(
          groupId: widget.groupId,
          groupName: widget.groupName,
        ),
      ),
    );
    if (mounted) await _loadGroupDetails();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Color(0xFF12231A),
            size: 24,
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        centerTitle: true,
        title: Text(
          widget.groupName,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: Color(0xFF12231A),
          ),
        ),
        actions: [
          SizedBox(
            width: 48,
            child: IconButton(
              tooltip: 'Refresh members',
              icon: const Icon(Icons.refresh_rounded, color: Color(0xFF12231A)),
              onPressed: () async => await _loadGroupDetails(),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: primaryGreen,
        onRefresh: () async => await _loadGroupDetails(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF86EFBF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF006843),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${widget.groupName} • ${members.length} Members',
                      style: const TextStyle(
                        color: Color(0xFF00482E),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF064731),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF064731).withOpacity(0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TOTAL GROUP SPEND',
                        style: TextStyle(
                          color: Color(0xFF8BEFB7),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.beach_access,
                              size: 13,
                              color: Color(0xFF8BEFB7),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              widget.tripYear,
                              style: const TextStyle(
                                color: Color(0xFFE2F7ED),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '₹${_formatAmount(_totalSpend)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: Color(0xFF8BEFB7),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _myBalance >= 0
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            color: const Color(0xFF064731),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your Net Position',
                              style: TextStyle(
                                color: Color(0xFFB3E8D0),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_myBalance >= 0 ? '+' : '-'}₹${_myBalance.abs().toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _myBalance >= 0 ? 'You are\nowed' : 'You owe',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF8BEFB7),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _openAddExpense,
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: const Text(
                            'Add\nExpense',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8BEFB7),
                            foregroundColor: const Color(0xFF064731),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                      if (_myBalance < 0) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _openSettleUp,
                            icon: const Icon(
                              Icons.receipt_long_outlined,
                              size: 18,
                            ),
                            label: const Text(
                              'Settle Up',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E5D47),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Text(
                    'Group\nMembers',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF12231A),
                      height: 1.1,
                    ),
                  ),
                ),
                InkWell(
                  onTap: _openAddMemberScreen,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF006C4C),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_add_alt_1_rounded,
                          color: Colors.white,
                          size: 15,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Add Member',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            MemberSharesScreen(groupId: widget.groupId),
                      ),
                    );
                  },
                  child: const Text(
                    'Tap members\nfor details',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4C5E55),
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (members.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'No members found',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF60736A),
                    ),
                  ),
                ),
              )
            else
              SizedBox(
                height: 120,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: members.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final member = members[index];
                    return InkWell(
                      onTap: () => _showMemberDetailsDialog(member),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 110,
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              children: [
                                _buildMemberAvatar(member),
                                if (member.isYou)
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF006C4C),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.star,
                                        size: 10,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              member.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF191C1A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              member.balanceText,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: member.isPositive
                                    ? const Color(0xFF006C4C)
                                    : const Color(0xFFB3261E),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Text(
                  'Expense Timeline',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF12231A),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC7EBD9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${filteredTimelineExpenses.length} recent',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF00583A),
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: _showTimelineFilter,
                  borderRadius: BorderRadius.circular(10),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Row(
                      children: [
                        Text(
                          'Filter',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF006C4C),
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.filter_list,
                          color: Color(0xFF006C4C),
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (filteredTimelineExpenses.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Center(
                  child: Text(
                    'No expenses found',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF60736A),
                    ),
                  ),
                ),
              )
            else
              ...filteredTimelineExpenses.map(_buildTimelineTile),
            const SizedBox(height: 16),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        decoration: BoxDecoration(
          color: surfaceBg,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isDownloadingPdf ? null : _downloadGroupPdf,
                  icon: _isDownloadingPdf
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_outlined),
                  label: Text(
                    _isDownloadingPdf
                        ? 'Preparing PDF...'
                        : 'Download Transaction PDF',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (_myBalance < 0) ...[
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _openSettleUp,
                        icon: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 19,
                        ),
                        label: const Text(
                          'Settle\nBalance',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD9F4E7),
                          foregroundColor: const Color(0xFF00583A),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _openAddExpense,
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text(
                        'Add\nExpense',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00583A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMemberAvatar(GroupMemberItem member) {
    if (member.avatarUrl.isNotEmpty) {
      return CircleAvatar(
        radius: 24,
        backgroundImage: NetworkImage(member.avatarUrl),
      );
    }
    String firstLetter = '?';
    if (member.name.trim().isNotEmpty) {
      firstLetter = member.name.trim()[0].toUpperCase();
    }
    return CircleAvatar(
      radius: 24,
      backgroundColor: const Color(0xFFC7EBD9),
      child: Text(
        firstLetter,
        style: const TextStyle(
          color: Color(0xFF006C4C),
          fontSize: 17,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildTimelineTile(DetailExpenseItem expense) {
    return InkWell(
      onTap: () => _openExpense(expense.id),
      borderRadius: BorderRadius.circular(18),
      child: Card(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: cardBorderColor, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: expense.iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(expense.icon, color: expense.iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF191C1A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      expense.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF556E62),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Total ₹${_formatAmount(expense.totalAmount)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF88968F),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    expense.isYouLent ? 'You' : 'Your share',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: expense.isYouLent
                          ? const Color(0xFF006C4C)
                          : const Color(0xFFB3261E),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    expense.isYouLent
                        ? '+₹${expense.yourShare.toStringAsFixed(2)}'
                        : '-₹${expense.yourShare.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: expense.isYouLent
                          ? const Color(0xFF006C4C)
                          : const Color(0xFFB3261E),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatAmount(double amount) {
    return amount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match match) => '${match[1]},',
        );
  }
}
