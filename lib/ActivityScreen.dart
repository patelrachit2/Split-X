import 'package:flutter/material.dart';
import 'package:splitx/HomeScreen.dart' hide Navigator;
import 'package:splitx/GroupsHubScreen.dart';
import 'package:splitx/ProfileScreen.dart';
import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_balance.dart';

void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ActivityScreen(),
    ),
  );
}

// ============================================================
// ACTIVITY ITEM MODEL
// ============================================================

class ActivityItem {
  final String title;
  final String subtitle;
  final String timeDetail;
  final double? amount;

  final String statusLabel;
  final Color statusBadgeBg;
  final Color statusBadgeTextColor;

  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  final String? autoTag;

  ActivityItem({
    required this.title,
    required this.subtitle,
    required this.timeDetail,
    this.amount,
    required this.statusLabel,
    required this.statusBadgeBg,
    required this.statusBadgeTextColor,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    this.autoTag,
  });
}

// ============================================================
// ACTIVITY SCREEN
// ============================================================

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

// ============================================================
// STATE
// ============================================================

class _ActivityScreenState extends State<ActivityScreen> {
  // ==========================================================
  // COLORS
  // ==========================================================

  final Color primaryDark = const Color(0xFF004D36);
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color background = const Color(0xFFEAF7F0);

  String selectedFilter = 'All Activity';

  int _currentBottomNavIndex = 2;

  // ==========================================================
  // TODAY ITEMS
  // ==========================================================

  List<ActivityItem> todayItems = [];

  // ==========================================================
  // YESTERDAY ITEMS
  // ==========================================================

  List<ActivityItem> yesterdayItems = [];

  // ==========================================================
  // EARLIER THIS WEEK ITEMS
  // ==========================================================

  List<ActivityItem> earlierItems = [];

  double _weekNet = 0;

  // ==========================================================
  // INIT
  // ==========================================================

  @override
  void initState() {
    super.initState();
    _loadActivity();
  }

  // ==========================================================
  // LOAD ACTIVITY
  // ==========================================================

  Future<void> _loadActivity() async {
    try {
      final data = await SplitXRepository.instance.call('activity.list');

      final analytics = await SplitXRepository.instance.call('analytics.get', {
        'period': 'week',
      });
      final groupSummaries = (analytics['groups'] as List? ?? [])
          .whereType<Map>()
          .map((group) => Map<String, dynamic>.from(group))
          .toList();
      final balances = await loadUserGroupBalanceSnapshot(
        groups: groupSummaries,
      );
      final profile = await SplitXRepository.instance.call('profile.get');
      final profileUser = profile['user'];
      final currentUserId =
          profileUser is Map ? profileUser['id']?.toString() ?? '' : '';

      final rows = (data['activity'] as List? ?? []).cast<Map>();

      final now = DateTime.now();

      final today = DateTime(now.year, now.month, now.day);

      final t = <ActivityItem>[];
      final y = <ActivityItem>[];
      final old = <ActivityItem>[];

      for (final raw in rows) {
        final a = Map<String, dynamic>.from(raw);

        final date =
            DateTime.tryParse(a['createdAt']?.toString() ?? '')?.toLocal() ??
            now;

        final type = a['type']?.toString() ?? 'activity';

        final isSettlement = type == 'settlement';
        final isExpensePaidByCurrentUser =
            type == 'expense_added' &&
            currentUserId.isNotEmpty &&
            (a['userId']?.toString() ?? '') == currentUserId;

        final item = ActivityItem(
          title: a['message']?.toString() ?? 'Activity',
          subtitle: a['groupName']?.toString() ?? '',
          timeDetail: date.toString(),
          amount: (a['amount'] as num?)?.toDouble(),
          statusLabel: isSettlement
              ? '✓ Settled'
              : isExpensePaidByCurrentUser
              ? 'you lent'
              : type == 'expense_added'
              ? 'Expense'
              : 'Activity',
          statusBadgeBg: const Color(0xFFDDF5EB),
          statusBadgeTextColor: const Color(0xFF325345),
          icon: isSettlement
              ? Icons.check_circle_outline
              : type == 'expense_added'
              ? Icons.receipt_long
              : Icons.group_outlined,
          iconBg: const Color(0xFFC7F8E3),
          iconColor: const Color(0xFF005A3B),
        );

        final day = DateTime(date.year, date.month, date.day);

        if (day == today) {
          t.add(item);
        } else if (day == today.subtract(const Duration(days: 1))) {
          y.add(item);
        } else {
          old.add(item);
        }
      }

      if (mounted) {
        setState(() {
          todayItems = t;
          yesterdayItems = y;
          earlierItems = old;

          _weekNet = balances.netAmount;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  // ==========================================================
  // FILTER FUNCTION
  // ==========================================================

  List<ActivityItem> _filterItems(List<ActivityItem> items) {
    if (selectedFilter == 'All Activity') {
      return items;
    }

    if (selectedFilter == 'You Paid') {
      return items.where((item) {
        return item.statusLabel == 'you lent';
      }).toList();
    }

    if (selectedFilter == 'You Owe') {
      return items.where((item) {
        return item.statusLabel == 'you owe';
      }).toList();
    }

    if (selectedFilter == 'Settled') {
      return items.where((item) {
        return item.statusLabel == '✓ Settled';
      }).toList();
    }

    return items;
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final List<ActivityItem> filteredToday = _filterItems(todayItems);
    final List<ActivityItem> filteredYesterday = _filterItems(yesterdayItems);
    final List<ActivityItem> filteredEarlier = _filterItems(earlierItems);

    return Scaffold(
      backgroundColor: background,

      // ========================================================
      // APP BAR
      // ========================================================
      appBar: AppBar(
        toolbarHeight: 82,
        backgroundColor: background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leadingWidth: 92,
        leading: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Center(
            child: Container(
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
          ),
        ),
        title: Row(
          children: [
            const Text(
              'SplitX',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 19,
                color: Color(0xFF191C1A),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0x1F006C4C),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Activity',
                style: TextStyle(
                  color: primaryGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        actions: const [],
      ),

      // ========================================================
      // BODY
      // ========================================================
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Activity Log",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF12231A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF00875A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Expanded(
                          child: Text(
                            "Live stream of splits, dues & settlements",
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF4C5E55),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6F3E6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Color(0xFF004D36),
                  size: 23,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // NET FLOW CARD
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF004D36), Color(0xFF006C4C)],
                begin: Alignment.bottomRight,
                end: Alignment.topLeft,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF004D36).withOpacity(0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CURRENT NET BALANCE',
                        style: TextStyle(
                          color: Color(0xFFA4E5C9),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_weekNet >= 0 ? '+' : '-'}₹${_weekNet.abs().toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        "4 payments lent · 2 dues owed",
                        style: TextStyle(
                          color: Color(0xFFD9F6E9),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(
                        Icons.trending_up_rounded,
                        color: Color(0xFF55F3AA),
                        size: 16,
                      ),
                      SizedBox(width: 4),
                      Text(
                        "+18.2%",
                        style: TextStyle(
                          color: Color(0xFF55F3AA),
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // FILTER PILLS
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterPill("All Activity"),
                const SizedBox(width: 8),
                _buildFilterPill("You Paid"),
                const SizedBox(width: 8),
                _buildFilterPill("You Owe"),
                const SizedBox(width: 8),
                _buildFilterPill("Settled"),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // TODAY
          if (filteredToday.isNotEmpty) ...[
            _buildDateHeader(
              "Today",
              "${filteredToday.length} ${filteredToday.length == 1 ? 'item' : 'items'}",
              "24 Oct",
            ),
            const SizedBox(height: 10),
            ...filteredToday.map((item) => _buildActivityCard(item)),
            const SizedBox(height: 14),
          ],

          // YESTERDAY
          if (filteredYesterday.isNotEmpty) ...[
            _buildDateHeader(
              "Yesterday",
              "${filteredYesterday.length} ${filteredYesterday.length == 1 ? 'item' : 'items'}",
              "23 Oct",
            ),
            const SizedBox(height: 10),
            ...filteredYesterday.map((item) => _buildActivityCard(item)),
            const SizedBox(height: 14),
          ],

          // EARLIER THIS WEEK
          if (filteredEarlier.isNotEmpty) ...[
            _buildDateHeader(
              "Earlier this Week",
              "${filteredEarlier.length} ${filteredEarlier.length == 1 ? 'item' : 'items'}",
              "20–22 Oct",
            ),
            const SizedBox(height: 10),
            ...filteredEarlier.map((item) => _buildActivityCard(item)),
            const SizedBox(height: 14),
          ],

          // NO RESULT
          if (filteredToday.isEmpty &&
              filteredYesterday.isEmpty &&
              filteredEarlier.isEmpty)
            Container(
              margin: const EdgeInsets.only(top: 20),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.filter_alt_off_rounded,
                    size: 40,
                    color: Color(0xFF7A9588),
                  ),
                  SizedBox(height: 10),
                  Text(
                    "No activity found",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF17221C),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "There are no activities for this filter.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Color(0xFF71847B)),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 20),

          // SYNC MESSAGE
          Center(
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB8E4D2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "All past expenses synced",
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B8679),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),

      // ========================================================
      // FLOATING ACTION BUTTON
      // ========================================================
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Container(
        height: 62,
        width: 62,
        margin: const EdgeInsets.only(top: 24),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: primaryDark.withOpacity(0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: FloatingActionButton(
          elevation: 0,
          highlightElevation: 0,
          backgroundColor: primaryDark,
          shape: const CircleBorder(),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GroupsHubScreen()),
            );
          },
          child: const Icon(Icons.add, size: 32, color: Colors.white),
        ),
      ),

      // ========================================================
      // BOTTOM NAVIGATION (SAME AS HOMESCREEN / PROFILESCREEN)
      // ========================================================
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            height: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // HOME
                _buildNavItem(
                  index: 0,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 0;
                    });
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                    );
                  },
                ),

                // GROUP
                _buildNavItem(
                  index: 1,
                  icon: Icons.group_outlined,
                  activeIcon: Icons.group_rounded,
                  label: 'Group',
                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 1;
                    });
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const GroupsHubScreen(),
                      ),
                    );
                  },
                ),

                // FAB SPACE
                const SizedBox(width: 52),

                // ACTIVITY
                _buildNavItem(
                  index: 2,
                  icon: Icons.insert_chart_outlined_rounded,
                  activeIcon: Icons.bar_chart_rounded,
                  label: 'Activity',
                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 2;
                    });
                  },
                ),

                // PROFILE
                _buildNavItem(
                  index: 3,
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Profile',
                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 3;
                    });
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // NAV ITEM BUILDER
  // ============================================================

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required VoidCallback onTap,
  }) {
    final bool isSelected = _currentBottomNavIndex == index;

    final Color itemColor = isSelected ? primaryDark : const Color(0xFF88968F);

    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isSelected ? activeIcon : icon, size: 24, color: itemColor),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: itemColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // DATE HEADER
  // ============================================================

  Widget _buildDateHeader(String title, String count, String date) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: Color(0xFF151C18),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFD2EFE2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            count,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF005A3B),
            ),
          ),
        ),
        const Spacer(),
        Text(
          date,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF71867C),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // ACTIVITY CARD
  // ============================================================

  Widget _buildActivityCard(ActivityItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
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
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: item.iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(item.icon, color: item.iconColor, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF17221C),
                        ),
                      ),
                    ),
                    if (item.autoTag != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD7F5E7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.autoTag!,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF006C4C),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF536A60),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.timeDetail,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF87968F),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (item.amount != null)
                Text(
                  item.amount! > 0
                      ? "+₹${item.amount!.toStringAsFixed(item.amount! % 1 == 0 ? 0 : 2)}"
                      : "-₹${item.amount!.abs().toStringAsFixed(0)}",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: item.amount! > 0
                        ? const Color(0xFF006C4C)
                        : const Color(0xFFB3261E),
                  ),
                ),
              if (item.amount != null) const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: item.statusBadgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  item.statusLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: item.statusBadgeTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Color(0xFF8AA198),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FILTER PILL
  // ============================================================

  Widget _buildFilterPill(String title) {
    final bool isSelected = selectedFilter == title;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedFilter = title;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF004D36) : const Color(0xFFD4ECE1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : const Color(0xFF294B3D),
          ),
        ),
      ),
    );
  }
}
