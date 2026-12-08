import 'package:flutter/material.dart';

import 'package:splitx/SettleUpScreen.dart';
import 'package:splitx/AddExpenseScreen.dart';
import 'package:splitx/AnalyticsScreen.dart';
import 'package:splitx/GroupsHubScreen.dart';
import 'package:splitx/GroupDetailScreen.dart';
import 'package:splitx/ProfileScreen.dart';
import 'package:splitx/ActivityScreen.dart';
import 'package:splitx/TransactionScreen.dart';
import 'package:splitx/AddMemberVerificationScreen.dart';
import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_balance.dart';

// ============================================================
// HOME GROUP SUMMARY MODEL
// ============================================================

class HomeGroupSummary {
  final String id;
  final String name;
  final String iconEmoji;
  final double totalSpend;
  final double netUserShare;
  final bool hasSettlement;

  HomeGroupSummary({
    required this.id,
    required this.name,
    required this.iconEmoji,
    required this.totalSpend,
    required this.netUserShare,
    this.hasSettlement = false,
  });
}

// ============================================================
// HOME SCREEN
// ============================================================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

// ============================================================
// HOME SCREEN STATE
// ============================================================

class _HomeScreenState extends State<HomeScreen> {
  // ============================================================
  // COLORS
  // ============================================================

  final Color primaryGreen = const Color(0xFF006C4C);
  final Color primaryDark = const Color(0xFF004D36);
  final Color mintContainer = const Color(0xFF8CF8C7);
  final Color surfaceBg = const Color(0xFFF4FAF6);

  // ============================================================
  // BOTTOM NAVIGATION
  // ============================================================

  int _currentBottomNavIndex = 0;

  // ============================================================
  // BALANCE DATA
  // ============================================================

  double totalOwedToYou = 0;
  double totalYouOwe = 0;

  double get totalNetBalance {
    return totalOwedToYou - totalYouOwe;
  }

  // ============================================================
  // ACTIVE GROUPS
  // ============================================================

  List<HomeGroupSummary> activeGroups = [];

  // Prevent duplicate group-creation sheets and submissions.
  bool _isCreateSheetOpen = false;
  bool _isCreatingGroup = false;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  // ============================================================
  // LOAD DASHBOARD
  // ============================================================

  Future<void> _loadDashboard() async {
    try {
      final data = await SplitXRepository.instance.call('analytics.get');

      final items = (data['groups'] as List? ?? []).cast<Map>();
      final summaries = items
          .map((raw) => Map<String, dynamic>.from(raw))
          .toList();
      final balances = await loadUserGroupBalanceSnapshot(groups: summaries);

      final groups = items.map((raw) {
        final g = Map<String, dynamic>.from(raw);
        final groupId = g['id'].toString();

        return HomeGroupSummary(
          id: groupId,
          name: g['name'].toString(),
          iconEmoji: g['icon']?.toString() ?? '👥',
          totalSpend: (g['totalSpend'] as num?)?.toDouble() ?? 0,
          netUserShare: balances.netByGroupId[groupId] ?? 0,
          hasSettlement: balances.settledGroupIds.contains(groupId),
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        activeGroups = groups;

        totalOwedToYou = groups
            .where((g) => g.netUserShare > 0)
            .fold(0, (a, g) => a + g.netUserShare);

        totalYouOwe = groups
            .where((g) => g.netUserShare < 0)
            .fold(0, (a, g) => a + g.netUserShare.abs());
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  // ============================================================
  // OPEN GROUP HUB
  // ============================================================

  void _openGroupsHub() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GroupsHubScreen()),
    );
  }

  // ============================================================
  // CREATE GROUP FROM HOME
  // ============================================================

  Future<void> _showCreateGroupBottomSheet() async {
    // The FAB and the quick-action Group button both use this method.
    // Ignore repeated taps while the sheet is already open.
    if (!mounted || _isCreateSheetOpen) return;

    _isCreateSheetOpen = true;
    final nameCtrl = TextEditingController();
    final navigator = Navigator.of(context);
    Map<String, dynamic>? createdGroup;
    bool isSubmitting = false;

    final sheetRoute = ModalBottomSheetRoute<Map<String, dynamic>>(
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.white,
      isDismissible: true,
      enableDrag: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Create New Group',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF171C19),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    enabled: !isSubmitting,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: 'Group Name (e.g. Manali Trek)',
                      filled: true,
                      fillColor: surfaceBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryGreen,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: primaryGreen.withOpacity(0.65),
                        disabledForegroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: (isSubmitting || _isCreatingGroup)
                          ? null
                          : () async {
                        // Lock immediately to prevent duplicate API calls.
                        if (isSubmitting || _isCreatingGroup) return;

                        final groupName = nameCtrl.text.trim();

                        if (groupName.isEmpty) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Please enter group name'),
                              ),
                            );
                          return;
                        }

                        _isCreatingGroup = true;
                        setSheetState(() {
                          isSubmitting = true;
                        });
                        final loadingTimer = Stopwatch()..start();
                        await WidgetsBinding.instance.endOfFrame;

                        Future<void> keepSpinnerVisible() async {
                          const minimumVisible = Duration(milliseconds: 350);
                          final remaining = minimumVisible - loadingTimer.elapsed;
                          if (remaining > Duration.zero) {
                            await Future<void>.delayed(remaining);
                          }
                        }

                        try {
                          final result = await SplitXRepository.instance
                              .call('groups.create', {
                            'name': groupName,
                            'icon': '👥',
                          });

                          if (!mounted || !sheetContext.mounted) return;

                          final groupData = result['group'];
                          if (groupData is! Map) {
                            throw Exception(
                              'The server returned an invalid group response.',
                            );
                          }

                          final createdGroup = Map<String, dynamic>.from(
                            groupData,
                          );
                          final groupId =
                              createdGroup['id']?.toString() ?? '';

                          if (groupId.isEmpty) {
                            throw Exception(
                              'Group ID was not returned by the server.',
                            );
                          }

                          await keepSpinnerVisible();
                          if (!mounted || !sheetContext.mounted) return;
                          Navigator.of(sheetContext).pop(createdGroup);
                        } catch (e) {
                          await keepSpinnerVisible();
                          _isCreatingGroup = false;
                          if (sheetContext.mounted) {
                            setSheetState(() {
                              isSubmitting = false;
                            });
                          }
                          if (mounted) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not create group. Please check your connection and try again.',
                                  ),
                                ),
                              );
                          }
                        }
                      },
                      child: isSubmitting
                          ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Creating...',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      )
                          : const Text(
                        'Done',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            );
          },
        );
      },
    );

    try {
      createdGroup = await navigator.push(sheetRoute);
      await sheetRoute.completed;
    } finally {
      _isCreateSheetOpen = false;
      nameCtrl.dispose();
      _isCreatingGroup = false;
    }

    final group = createdGroup;
    if (!mounted || group == null) return;
    await _loadDashboard();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Group created successfully.')),
    );
  }

  // ============================================================
  // SELECT GROUP FOR ADD BILL
  //
  // NEW:
  // SEARCH + FILTER
  // ============================================================

  Future<HomeGroupSummary?> _showSelectGroupBottomSheet() async {
    final searchController = TextEditingController();

    String selectedFilter = 'All';

    final result = await showModalBottomSheet<HomeGroupSummary>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            // ==================================================
            // FILTER GROUPS
            // ==================================================

            List<HomeGroupSummary> filteredGroups = activeGroups.where((group) {
              // ----------------------------------------------
              // SEARCH
              // ----------------------------------------------

              final searchText = searchController.text.trim().toLowerCase();

              final matchesSearch =
                  searchText.isEmpty ||
                      group.name.toLowerCase().contains(searchText);

              // ----------------------------------------------
              // FILTER
              // ----------------------------------------------

              bool matchesFilter = true;
              const balanceTolerance = 0.005;

              if (selectedFilter == 'You are owed') {
                matchesFilter = group.netUserShare > balanceTolerance;
              } else if (selectedFilter == 'You owe') {
                matchesFilter = group.netUserShare < -balanceTolerance;
              } else if (selectedFilter == 'Settled') {
                matchesFilter =
                    group.hasSettlement ||
                    group.netUserShare.abs() <= balanceTolerance;
              }

              return matchesSearch && matchesFilter;
            }).toList();

            return SafeArea(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.85,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    // ==========================================
                    // TOP HANDLE
                    // ==========================================
                    const SizedBox(height: 10),

                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Color(0xFFD0D8D4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // ==========================================
                    // TITLE
                    // ==========================================
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Select Group',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF171C19),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // ==========================================
                    // SEARCH FIELD
                    // ==========================================
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: TextField(
                        controller: searchController,
                        onChanged: (_) {
                          setSheetState(() {});
                        },
                        decoration: InputDecoration(
                          hintText: 'Search groups...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: Color(0xFF006C4C),
                          ),
                          suffixIcon: searchController.text.isNotEmpty
                              ? IconButton(
                            onPressed: () {
                              searchController.clear();

                              setSheetState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF4FAF6),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFF006C4C),
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // ==========================================
                    // FILTER TITLE
                    // ==========================================
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.filter_list_rounded,
                            size: 19,
                            color: Color(0xFF006C4C),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Filter',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 9),

                    // ==========================================
                    // FILTER CHIPS
                    // ==========================================
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: [
                          _buildFilterChip(
                            label: 'All',
                            selected: selectedFilter == 'All',
                            onTap: () {
                              setSheetState(() {
                                selectedFilter = 'All';
                              });
                            },
                          ),

                          const SizedBox(width: 8),

                          _buildFilterChip(
                            label: 'You are owed',
                            selected: selectedFilter == 'You are owed',
                            onTap: () {
                              setSheetState(() {
                                selectedFilter = 'You are owed';
                              });
                            },
                          ),

                          const SizedBox(width: 8),

                          _buildFilterChip(
                            label: 'You owe',
                            selected: selectedFilter == 'You owe',
                            onTap: () {
                              setSheetState(() {
                                selectedFilter = 'You owe';
                              });
                            },
                          ),

                          const SizedBox(width: 8),

                          _buildFilterChip(
                            label: 'Settled',
                            selected: selectedFilter == 'Settled',
                            onTap: () {
                              setSheetState(() {
                                selectedFilter = 'Settled';
                              });
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ==========================================
                    // GROUP COUNT
                    // ==========================================
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${filteredGroups.length} group${filteredGroups.length == 1 ? '' : 's'} found',
                          style: const TextStyle(
                            color: Color(0xFF6F7973),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 4),

                    // ==========================================
                    // GROUP LIST
                    // ==========================================
                    Expanded(
                      child: filteredGroups.isEmpty
                          ? _buildNoGroupsFound(
                        searchController.text,
                        selectedFilter,
                      )
                          : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        itemCount: filteredGroups.length,
                        separatorBuilder: (_, __) =>
                        const SizedBox(height: 4),
                        itemBuilder: (context, index) {
                          final group = filteredGroups[index];

                          return _buildSelectGroupTile(
                            context: ctx,
                            group: group,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    searchController.dispose();

    return result;
  }

  // ============================================================
  // FILTER CHIP
  // ============================================================

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? primaryGreen : const Color(0xFFF1F5F3),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? primaryGreen : const Color(0xFFDDE8E2),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : const Color(0xFF35413B),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // SELECT GROUP TILE
  // ============================================================

  Widget _buildSelectGroupTile({
    required BuildContext context,
    required HomeGroupSummary group,
  }) {
    Color balanceColor;
    String balanceText;

    if (group.netUserShare > 0) {
      balanceColor = const Color(0xFF007A55);
      balanceText = '+₹${group.netUserShare.toStringAsFixed(0)}';
    } else if (group.netUserShare < 0) {
      balanceColor = const Color(0xFFBA1A1A);
      balanceText = '-₹${group.netUserShare.abs().toStringAsFixed(0)}';
    } else {
      balanceColor = const Color(0xFF6F7973);
      balanceText = 'Settled';
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.pop(context, group);
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              // ================================================
              // GROUP ICON
              // ================================================
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2F7ED),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  group.iconEmoji,
                  style: const TextStyle(fontSize: 23),
                ),
              ),

              const SizedBox(width: 12),

              // ================================================
              // GROUP NAME + SPEND
              // ================================================
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF171C19),
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      'Spend ₹${group.totalSpend.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Color(0xFF6F7973),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // ================================================
              // BALANCE
              // ================================================
              Text(
                balanceText,
                style: TextStyle(
                  color: balanceColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(width: 4),

              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9AA59F),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // NO GROUPS FOUND
  // ============================================================

  Widget _buildNoGroupsFound(String searchText, String selectedFilter) {
    String message;

    if (searchText.trim().isNotEmpty) {
      message = 'No groups found for "${searchText.trim()}"';
    } else if (selectedFilter != 'All') {
      message = 'No groups match "$selectedFilter"';
    } else {
      message = 'No groups available';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F7F0),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: Color(0xFF006C4C),
                size: 30,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF35413B),
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Try another search or filter.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF7A857F)),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceBg,

      // ========================================================
      // APP BAR
      // ========================================================
      appBar: AppBar(
        toolbarHeight: 82,
        backgroundColor: surfaceBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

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
                'Home',
                style: TextStyle(
                  color: primaryGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),

      // ========================================================
      // BODY
      // ========================================================
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // ====================================================
              // TOTAL BALANCE CARD
              // ====================================================
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryDark, primaryGreen],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: primaryGreen.withOpacity(0.30),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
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
                          'TOTAL NET BALANCE',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            '↗ +8.4%',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    Text(
                      '₹${totalNetBalance.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    const Text(
                      '✓ You are owed overall across groups',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),

                    const SizedBox(height: 18),

                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '↓ You are owed',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${totalOwedToYou.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '↑ You owe',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${totalYouOwe.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Row(
                      children: [
                        if (totalYouOwe > 0)
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: primaryDark,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                              onPressed: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SettleUpScreen(),
                                  ),
                                );

                                _loadDashboard();
                              },
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text(
                                'Settle Up',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),

                        if (totalYouOwe > 0) const SizedBox(width: 12),

                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: mintContainer,
                              foregroundColor: const Color(0xFF002114),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AddExpenseScreen(),
                                ),
                              );

                              _loadDashboard();
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text(
                              'Add Split',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ====================================================
              // QUICK ACTIONS
              // ====================================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // ==================================================
                  // ADD BILL
                  // ==================================================
                  _buildActionItem(Icons.receipt, 'Add Bill', () async {
                    if (activeGroups.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Create or join a group first.'),
                        ),
                      );
                      return;
                    }

                    // ============================================
                    // NEW SEARCH + FILTER POPUP
                    // ============================================

                    final selected = await _showSelectGroupBottomSheet();

                    if (selected != null && mounted) {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddExpenseScreen(
                            groupId: selected.id,
                            groupName: selected.name,
                          ),
                        ),
                      );

                      _loadDashboard();
                    }
                  }),

                  // ==================================================
                  // GROUP
                  // ==================================================
                  _buildActionItem(Icons.group_add, 'Group', () {
                    _showCreateGroupBottomSheet();
                  }),

                  // ==================================================
                  // ANALYTICS
                  // ==================================================
                  _buildActionItem(Icons.insights, 'Analytics', () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AnalyticsScreen(),
                      ),
                    );
                  }),

                  // ==================================================
                  // TRANSACTION
                  // ==================================================
                  _buildActionItem(Icons.receipt_long, 'Transaction', () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TransactionScreen(),
                      ),
                    );
                  }),
                ],
              ),

              const SizedBox(height: 24),

              // ====================================================
              // ACTIVE GROUPS HEADER
              // ====================================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Active Groups',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),

                  TextButton(
                    onPressed: () {
                      _openGroupsHub();
                    },
                    child: Text(
                      'See All',
                      style: TextStyle(
                        color: primaryGreen,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 4),

              // ====================================================
              // ACTIVE GROUP LIST
              // ====================================================
              ...activeGroups.map(
                    (g) => Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: Color(0xFFE8F3ED)),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),

                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        g.iconEmoji,
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),

                    title: Text(
                      g.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    subtitle: Text(
                      'Group spend: ₹${g.totalSpend.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Color(0xFF6F7973),
                        fontSize: 13,
                      ),
                    ),

                    trailing: g.netUserShare > 0
                        ? Text(
                      '+₹${g.netUserShare.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Color(0xFF007A55),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    )
                        : g.netUserShare < 0
                        ? Text(
                      '-₹${g.netUserShare.abs().toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Color(0xFFBA1A1A),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    )
                        : const Text(
                      'Settled',
                      style: TextStyle(
                        color: Color(0xFF6F7973),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),

                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GroupDetailScreen(
                            groupId: g.id,
                            groupName: g.name,
                            groupSpend: g.totalSpend,
                          ),
                        ),
                      );
                      if (mounted) await _loadDashboard();
                    },
                  ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ],
      ),

      // ========================================================
      // CENTER PLUS BUTTON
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
            _showCreateGroupBottomSheet();
          },
          child: const Icon(Icons.add, size: 32, color: Colors.white),
        ),
      ),

      // ========================================================
      // BOTTOM NAVIGATION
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
                // ==============================================
                // HOME
                // ==============================================
                _buildNavItem(
                  index: 0,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 0;
                    });
                  },
                ),

                // ==============================================
                // GROUP
                // ==============================================
                _buildNavItem(
                  index: 1,
                  icon: Icons.group_outlined,
                  activeIcon: Icons.group_rounded,
                  label: 'Group',
                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 1;
                    });

                    _openGroupsHub();
                  },
                ),

                // ==============================================
                // SPACE FOR PLUS
                // ==============================================
                const SizedBox(width: 52),

                // ==============================================
                // ACTIVITY
                // ==============================================
                _buildNavItem(
                  index: 2,
                  icon: Icons.insert_chart_outlined_rounded,
                  activeIcon: Icons.bar_chart_rounded,
                  label: 'Activity',
                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 2;
                    });

                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ActivityScreen()),
                    );
                  },
                ),

                // ==============================================
                // PROFILE
                // ==============================================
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
  // NAV ITEM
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
  // QUICK ACTION ITEM
  // ============================================================

  Widget _buildActionItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 76,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: primaryGreen, size: 24),

            const SizedBox(height: 6),

            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
