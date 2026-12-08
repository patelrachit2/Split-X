import 'package:flutter/material.dart';
import 'package:splitx/services/splitx_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // ============================================================
  // COLORS
  // ============================================================

  final Color primaryDark = const Color(0xFF004D36);
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color activeSwitchColor = const Color(0xFF006C4C);
  final Color surfaceBg = const Color(0xFFEBF8F2);
  final Color cardBorderColor = const Color(0xFFE8F3ED);

  // ============================================================
  // SWITCH STATES
  // ============================================================

  // Notifications are enabled for new accounts unless the user turns them off.
  bool newExpenseAdded = true;
  bool settlementsPayments = true;
  bool billDueReminders = true;
  bool groupUpdates = true;
  bool weeklyExpenseDigest = true;
  bool monthlyFinancialReport = true;
  List<Map<String, dynamic>> _notifications = [];

  bool _asBool(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.toLowerCase() == 'true';
    return fallback;
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final data = await SplitXRepository.instance.call('preferences.get');
      final prefs = Map<String, dynamic>.from(
        data['preferences'] as Map? ?? {},
      );
      const enabledByDefault = <String, bool>{
        'newExpenseAdded': true,
        'settlementsPayments': true,
        'billDueReminders': true,
        'groupUpdates': true,
        'weeklyExpenseDigest': true,
        'monthlyFinancialReport': true,
      };
      final missingPreferences = enabledByDefault.keys
          .where((key) => !prefs.containsKey(key))
          .toList();
      await Future.wait(
        missingPreferences.map(
          (key) => SplitXRepository.instance.call('preferences.set', {
            'key': key,
            'enabled': true,
          }),
        ),
      );
      final inbox = await SplitXRepository.instance.call('notifications.list');
      if (!mounted) return;
      setState(() {
        newExpenseAdded = _asBool(prefs['newExpenseAdded'], fallback: true);
        settlementsPayments = _asBool(
          prefs['settlementsPayments'],
          fallback: true,
        );
        billDueReminders = _asBool(prefs['billDueReminders'], fallback: true);
        groupUpdates = _asBool(prefs['groupUpdates'], fallback: true);
        weeklyExpenseDigest = _asBool(
          prefs['weeklyExpenseDigest'],
          fallback: true,
        );
        monthlyFinancialReport = _asBool(
          prefs['monthlyFinancialReport'],
          fallback: true,
        );
        _notifications = (inbox['notifications'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _setPreference(String key, bool value) async {
    try {
      await SplitXRepository.instance.call('preferences.set', {
        'key': key,
        'enabled': value,
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          switch (key) {
            case 'newExpenseAdded':
              newExpenseAdded = !value;
              break;
            case 'settlementsPayments':
              settlementsPayments = !value;
              break;
            case 'billDueReminders':
              billDueReminders = !value;
              break;
            case 'groupUpdates':
              groupUpdates = !value;
              break;
            case 'weeklyExpenseDigest':
              weeklyExpenseDigest = !value;
              break;
            case 'monthlyFinancialReport':
              monthlyFinancialReport = !value;
              break;
          }
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceBg,

      // ============================================================
      // APP BAR
      // ============================================================
      appBar: AppBar(
        toolbarHeight: 82,
        backgroundColor: surfaceBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

        // ==========================================================
        // BACK BUTTON
        // ==========================================================
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Color(0xFF191C1A),
            size: 24,
          ),
          onPressed: () {
            Navigator.maybePop(context);
          },
        ),

        // ==========================================================
        // SAME LOGO SIZE AS HOMESCREEN
        // ==========================================================
        leadingWidth: 92,

        titleSpacing: 0,

        title: Row(
          children: [
            // ======================================================
            // LOGO
            // ======================================================
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE8FAF2),
                border: Border.all(color: const Color(0xFFD2EDE1), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Image.asset(
                  'assets/images/logo.jpeg',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Icon(
                      Icons.compare_arrows_rounded,
                      color: primaryDark,
                      size: 38,
                    );
                  },
                ),
              ),
            ),

            const SizedBox(width: 8),

            // ======================================================
            // SPLITX
            // ======================================================
            const Text(
              'SplitX',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 19,
                color: Color(0xFF191C1A),
              ),
            ),

            const SizedBox(width: 8),

            // ======================================================
            // SCREEN TITLE
            // ======================================================
            const Expanded(
              child: Text(
                'Notifications & Alerts',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: Color(0xFF191C1A),
                ),
              ),
            ),
          ],
        ),

        // ==========================================================
        // ACTIONS (Profile icon removed)
        // ==========================================================
        actions: const [],
      ),

      // ============================================================
      // BODY
      // ============================================================
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // ========================================================
          // HERO BANNER
          // ========================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: cardBorderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // ==================================================
                // BELL ICON
                // ==================================================
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: Color(0xFF55E7A8),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_active_outlined,
                    color: Color(0xFF003824),
                    size: 28,
                  ),
                ),

                const SizedBox(width: 14),

                // ==================================================
                // HERO TEXT
                // ==================================================
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stay in the Loop',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF191C1A),
                        ),
                      ),

                      SizedBox(height: 3),

                      Text(
                        'Instant nudges when tabs split or payments change',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF6F7973),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // ==================================================
                // ACTIVE BADGE
                // ==================================================
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD2F5E4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Active',
                    style: TextStyle(
                      color: primaryDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_notifications.isNotEmpty) ...[
            const SizedBox(height: 18),
            _buildSectionHeader(
              title: 'RECENT NOTIFICATIONS',
              trailing: '${_notifications.length}',
            ),
            ..._notifications.map(
                  (item) => Card(
                color: _asBool(item['read'])
                    ? Colors.white
                    : const Color(0xFFE3F6EC),
                child: ListTile(
                  leading: const Icon(
                    Icons.notifications_outlined,
                    color: Color(0xFF006C4C),
                  ),
                  title: Text(item['title']?.toString() ?? 'SplitX update'),
                  subtitle: Text(item['body']?.toString() ?? ''),
                  onTap: () async {
                    try {
                      await SplitXRepository.instance.call('notifications.read', {
                        'id': item['id'],
                      });
                      await _loadSettings();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString())),
                        );
                      }
                    }
                  },
                ),
              ),
            ),
          ],

          const SizedBox(height: 22),

          // ========================================================
          // EXPENSE & ACTIVITY ALERTS
          // ========================================================
          _buildSectionHeader(
            title: 'EXPENSE & ACTIVITY ALERTS',
            trailing: '4\nCategories',
          ),

          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: cardBorderColor),
            ),
            child: Column(
              children: [
                // ==================================================
                // NEW EXPENSE
                // ==================================================
                _buildSwitchRow(
                  icon: Icons.receipt_long_outlined,
                  title: 'New Expense Added',
                  subtitle: "When someone adds a bill you're part of",
                  value: newExpenseAdded,
                  onChanged: (value) {
                    setState(() {
                      newExpenseAdded = value;
                    });
                    _setPreference('newExpenseAdded', value);
                  },
                ),

                _buildDivider(),

                // ==================================================
                // SETTLEMENT
                // ==================================================
                _buildSwitchRow(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Settlement & Payments',
                  subtitle: 'When a friend settles their ₹ balance with you',
                  value: settlementsPayments,
                  onChanged: (value) {
                    setState(() {
                      settlementsPayments = value;
                    });
                    _setPreference('settlementsPayments', value);
                  },
                ),

                _buildDivider(),

                // ==================================================
                // BILL DUE
                // ==================================================
                _buildSwitchRow(
                  icon: Icons.calendar_today_outlined,
                  title: 'Bill Due Reminders',
                  subtitle: 'Weekly reminders when you have an outstanding group balance',
                  value: billDueReminders,
                  onChanged: (value) {
                    setState(() {
                      billDueReminders = value;
                    });
                    _setPreference('billDueReminders', value);
                  },
                ),

                _buildDivider(),

                // ==================================================
                // GROUP UPDATES
                // ==================================================
                _buildSwitchRow(
                  icon: Icons.group_outlined,
                  title: 'Group Updates',
                  subtitle: 'Members invited, joined, or left, and group changes',
                  value: groupUpdates,
                  onChanged: (value) {
                    setState(() {
                      groupUpdates = value;
                    });
                    _setPreference('groupUpdates', value);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ========================================================
          // SUMMARY & DIGEST
          // ========================================================
          _buildSectionHeader(title: 'SUMMARY & DIGEST', trailing: '📊'),

          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: cardBorderColor),
            ),
            child: Column(
              children: [
                // ==================================================
                // WEEKLY EXPENSE DIGEST
                // ==================================================
                _buildSwitchRow(
                  icon: Icons.calendar_month_outlined,
                  title: 'Weekly Expense Digest',
                  subtitle: 'This week’s expense summary, created when you open notifications',
                  value: weeklyExpenseDigest,
                  onChanged: (value) {
                    setState(() {
                      weeklyExpenseDigest = value;
                    });
                    _setPreference('weeklyExpenseDigest', value);
                  },
                ),

                _buildDivider(),

                // ==================================================
                // MONTHLY REPORT
                // ==================================================
                _buildSwitchRow(
                  icon: Icons.pie_chart_outline_rounded,
                  title: 'Monthly Financial Report',
                  subtitle: 'This month’s expense summary, created when you open notifications',
                  value: monthlyFinancialReport,
                  onChanged: (value) {
                    setState(() {
                      monthlyFinancialReport = value;
                    });
                    _setPreference('monthlyFinancialReport', value);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ================================================================
  // SECTION HEADER
  // ================================================================

  Widget _buildSectionHeader({
    required String title,
    required String trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xFF384A41),
              letterSpacing: 0.5,
            ),
          ),

          Text(
            trailing,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF007A55),
            ),
          ),
        ],
      ),
    );
  }

  // ================================================================
  // DIVIDER
  // ================================================================

  Widget _buildDivider() {
    return Divider(
      height: 1,
      color: cardBorderColor,
      indent: 64,
      endIndent: 16,
    );
  }

  // ================================================================
  // SWITCH ROW
  // ================================================================

  Widget _buildSwitchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ======================================================
          // ICON
          // ======================================================
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: Color(0xFFE2F7ED),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: primaryGreen, size: 20),
          ),

          const SizedBox(width: 14),

          // ======================================================
          // TEXT
          // ======================================================
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF191C1A),
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6F7973),
                  ),
                ),
              ],
            ),
          ),

          // ======================================================
          // SWITCH
          // ======================================================
          Transform.scale(
            scale: 0.88,
            child: Switch(
              value: value,
              activeColor: Colors.white,
              activeTrackColor: activeSwitchColor,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFD3E4DB),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
