import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:splitx/HomeScreen.dart' hide Navigator;
import 'package:splitx/AddExpenseScreen.dart';
import 'package:splitx/ActivityScreen.dart';
import 'package:splitx/ProfileScreen.dart';
import 'package:splitx/GroupDetailScreen.dart';
import 'package:splitx/AddMemberVerificationScreen.dart';
import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_balance.dart';

// ============================================================
// GLOBAL GROUP STORE
// ============================================================

class GroupStore {
  static final Map<String, GroupModel> registeredGroups = {};

  static void registerGroup(String code, GroupModel group) {
    registeredGroups[code] = group;
  }
}

class GroupModel {
  final String id;
  final String name;
  final String iconEmoji;
  final double totalSpend;
  final double netAmount;
  final String recentActivity;
  final IconData recentIcon;
  final List<String> memberInitials;
  final int extraMembersCount;
  final bool isVerified;
  final String? inviteCode;
  final String createdBy;
  final bool hasSettlement;

  List<String> members;

  GroupModel({
    required this.id,
    required this.name,
    required this.iconEmoji,
    required this.totalSpend,
    required this.netAmount,
    required this.recentActivity,
    required this.recentIcon,
    required this.memberInitials,
    required this.extraMembersCount,
    this.isVerified = false,
    this.inviteCode,
    this.createdBy = '',
    this.hasSettlement = false,
    List<String>? members,
  }) : members = members ?? [];
}

class GroupsHubScreen extends StatefulWidget {
  const GroupsHubScreen({super.key});

  @override
  State<GroupsHubScreen> createState() => _GroupsHubScreenState();
}

class _GroupsHubScreenState extends State<GroupsHubScreen> {
  final Color primaryDark = const Color(0xFF004D36);
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color surfaceBg = const Color(0xFFF4FAF6);
  final Color cardBorderColor = const Color(0xFFE8F3ED);

  final int _currentBottomNavIndex = 1;

  String searchQuery = '';
  String selectedFilter = 'All';

  late List<GroupModel> groups;
  String _currentUserId = '';

  // Prevent duplicate create-group sheets and requests.
  bool _isCreateGroupSheetOpen = false;
  bool _isJoinGroupSheetOpen = false;

  @override
  void initState() {
    super.initState();
    groups = [];
    _loadGroups();
  }

  // ============================================================
  // LOAD GROUPS
  // ============================================================

  Future<void> _loadGroups() async {
    try {
      final result = await SplitXRepository.instance.call('groups.list');

      final items = (result['groups'] as List? ?? []).cast<Map>();

      final profile = await SplitXRepository.instance.call('profile.get');

      _currentUserId = (profile['user'] as Map)['id']?.toString() ?? '';

      final summaries = items
          .map((raw) => Map<String, dynamic>.from(raw))
          .toList();
      final balances = await loadUserGroupBalanceSnapshot(
        groups: summaries,
        userId: _currentUserId,
      );

      final loaded = items.map((raw) {
        final g = Map<String, dynamic>.from(raw);

        final code = g['inviteCode']?.toString() ?? '';
        final groupId = g['id'].toString();

        return GroupModel(
          id: groupId,
          name: g['name'].toString(),
          iconEmoji: g['icon']?.toString() ?? '👥',
          totalSpend: (g['totalSpend'] as num?)?.toDouble() ?? 0,
          netAmount: balances.netByGroupId[groupId] ?? 0,
          recentActivity: g['recentActivity']?.toString() ?? 'No activity yet',
          recentIcon: Icons.group,
          memberInitials: (g['memberInitials'] as List? ?? [])
              .map((e) => e.toString())
              .toList(),
          extraMembersCount: 0,
          inviteCode: code,
          createdBy: g['createdBy']?.toString() ?? '',
          hasSettlement: balances.settledGroupIds.contains(groupId),
          members: [],
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        groups = loaded;

        GroupStore.registeredGroups
          ..clear()
          ..addEntries(
            loaded
                .where((g) => g.inviteCode != null)
                .map((g) => MapEntry(g.inviteCode!, g)),
          );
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
  // HOME
  // ============================================================

  void _goToHome() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  // ============================================================
  // ADD EXPENSE
  // ============================================================

  void _goToAddExpense() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
    );
  }

  // ============================================================
  // ACTIVITY
  // ============================================================

  void _goToActivity() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const ActivityScreen()),
    );
  }

  // ============================================================
  // PROFILE
  // ============================================================

  void _goToProfile() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  // ============================================================
  // GROUP DETAILS
  // ============================================================

  Future<void> _openGroupDetails(GroupModel g) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GroupDetailScreen(
          groupId: g.id,
          groupName: g.name,
          groupSpend: g.totalSpend,
          groupMembers: g.members,
        ),
      ),
    );

    _loadGroups();
  }

  // ============================================================
  // CREATE GROUP
  // CREATE GROUP -> ADD MEMBER PAGE
  // ============================================================

  Future<void> _goToCreateGroupVerification() async {
    if (_isCreateGroupSheetOpen) return;
    _isCreateGroupSheetOpen = true;
    final nameCtrl = TextEditingController();
    bool isCreatingGroup = false;

    final navigator = Navigator.of(context);
    final sheetRoute = ModalBottomSheetRoute<Map<String, dynamic>>(
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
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
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 14),

                  TextField(
                    controller: nameCtrl,
                    enabled: !isCreatingGroup,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: 'Group Name (e.g. Manali Trek)',
                      filled: true,
                      fillColor: surfaceBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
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
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),

                      // ==================================================
                      // DONE
                      // ==================================================
                      onPressed: isCreatingGroup
                          ? null
                          : () async {
                        if (isCreatingGroup) return;
                        final groupName = nameCtrl.text.trim();

                        if (groupName.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please enter group name'),
                            ),
                          );
                          return;
                        }

                        setSheetState(() => isCreatingGroup = true);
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
                          // ==============================================
                          // CREATE GROUP
                          // ==============================================

                          final result = await SplitXRepository.instance
                              .call('groups.create', {
                            'name': groupName,
                            'icon': '👥',
                          });

                          if (!mounted || !ctx.mounted) return;

                          // ==============================================
                          // GET CREATED GROUP
                          // ==============================================

                          final groupData = result['group'];

                          if (groupData is! Map) {
                            throw Exception(
                              'Group was not created correctly.',
                            );
                          }

                          final createdGroup = Map<String, dynamic>.from(
                            groupData,
                          );

                          // ==============================================
                          // GET GROUP ID
                          // ==============================================

                          final groupId =
                              createdGroup['id']?.toString() ?? '';

                          if (groupId.isEmpty) {
                            throw Exception(
                              'Group ID was not returned by server.',
                            );
                          }

                          // ==============================================
                          // CLOSE CREATE GROUP POPUP
                          // ==============================================

                          await keepSpinnerVisible();
                          if (!mounted || !ctx.mounted) return;
                          Navigator.of(ctx).pop(createdGroup);
                        } catch (e) {
                          await keepSpinnerVisible();
                          if (ctx.mounted) {
                            setSheetState(() => isCreatingGroup = false);
                          }
                          if (mounted) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not create group. Please try again.',
                                  ),
                                ),
                              );
                          }
                        }
                      },

                      child: isCreatingGroup
                          ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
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
                ],
              ),
            );
          },
        );
      },
    );

    Map<String, dynamic>? createdGroup;
    try {
      createdGroup = await navigator.push(sheetRoute);
      await sheetRoute.completed;
    } finally {
      _isCreateGroupSheetOpen = false;
      nameCtrl.dispose();
    }

    final group = createdGroup;
    if (!mounted || group == null) return;
    await _loadGroups();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Group created successfully.')),
    );
  }

  // ============================================================
  // ADD MEMBER TO EXISTING GROUP
  // ============================================================

  void _goToAddMember(GroupModel group) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddMemberVerificationScreen(
          groupId: group.id,
          groupName: group.name,
        ),
      ),
    );

    if (result != null && result is Map) {
      final List<String> addedMembers = result['emails'] ?? [];

      final String code = result['code'] ?? '';

      setState(() {
        for (final email in addedMembers) {
          if (!group.members.contains(email)) {
            group.members.add(email);
          }
        }
      });

      if (code.isNotEmpty) {
        GroupStore.registerGroup(code, group);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Invitations sent to ${group.name}. Group code: $code',
            ),
          ),
        );
      }

      _loadGroups();
    }
  }

  // ============================================================
  // JOIN GROUP
  // ============================================================

  Future<Set<String>> _loadJoinedGroupIds() async {
    try {
      final result = await SplitXRepository.instance.call('groups.list');
      final groups = result['groups'] as List? ?? const <dynamic>[];
      return groups
          .whereType<Map>()
          .map((group) => group['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<bool> _hasJoinedInviteGroup(
    String inviteCode,
    Set<String> groupIdsBeforeJoin,
  ) async {
    try {
      final result = await SplitXRepository.instance.call('groups.list');
      final groups = result['groups'] as List? ?? const <dynamic>[];
      final normalizedCode = inviteCode.replaceAll(RegExp(r'\s+'), '').toUpperCase();

      final candidates = groups.whereType<Map>().where((group) {
        final groupCode = (group['inviteCode'] ?? '')
            .toString()
            .replaceAll(RegExp(r'\s+'), '')
            .toUpperCase();
        final groupId = group['id']?.toString() ?? '';
        return (groupCode.isNotEmpty && groupCode == normalizedCode) ||
            (groupId.isNotEmpty && !groupIdsBeforeJoin.contains(groupId));
      });

      // A group appearing in groups.list (or matching its invite code) is not
      // enough to prove the join completed. Verify active access through the
      // protected group-details endpoint before closing the invite sheet.
      for (final candidate in candidates) {
        final groupId = candidate['id']?.toString() ?? '';
        if (groupId.isEmpty) continue;
        try {
          await SplitXRepository.instance.call('groups.get', {
            'groupId': groupId,
          });
          return true;
        } catch (_) {
          // Invited or stale list entries cannot be opened as active members.
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _showJoinGroupDialog() async {
    if (!mounted || _isJoinGroupSheetOpen) return;
    setState(() => _isJoinGroupSheetOpen = true);

    final codeCtrl = TextEditingController();
    bool isJoining = false;
    ModalRoute<dynamic>? joinSheetRoute;

    try {
      final bool? joined = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) {
          return StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              joinSheetRoute ??= ModalRoute.of(sheetContext);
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
                      'Join Group via Code',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Enter the 6-digit invite code received via email.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: codeCtrl,
                      textInputAction: TextInputAction.done,
                      keyboardType: TextInputType.text,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[a-zA-Z0-9]'),
                        ),
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: InputDecoration(
                        hintText: 'Enter 6-character code (e.g. A1B2C3)',
                        filled: true,
                        fillColor: surfaceBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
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
                          disabledBackgroundColor: primaryGreen.withOpacity(
                            0.65,
                          ),
                          disabledForegroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: isJoining
                            ? null
                            : () async {
                          final code = codeCtrl.text.trim();

                          if (code.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter invite code'),
                              ),
                            );
                            return;
                          }

                          if (code.length != 6) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Invite code must be 6 characters',
                                ),
                              ),
                            );
                            return;
                          }

                          setSheetState(() {
                            isJoining = true;
                          });

                          final groupIdsBeforeJoin = await _loadJoinedGroupIds();

                          try {
                            await SplitXRepository.instance.joinGroup(
                              code,
                            );

                            // Do not refresh the parent or show a snackbar
                            // until the modal route has fully closed.
                            final route = joinSheetRoute;
                            final routeNavigator = route?.navigator;
                            if (route != null && routeNavigator != null) {
                              // Remove this exact sheet even if another route
                              // became current while the join request ran.
                              routeNavigator.removeRoute(route, true);
                            }
                          } catch (e) {
                            // Some deployments can finish adding the member
                            // but return an error response afterward. Check the
                            // existing group list before leaving the sheet open.
                            if (await _hasJoinedInviteGroup(
                              code,
                              groupIdsBeforeJoin,
                            )) {
                              final route = joinSheetRoute;
                              final routeNavigator = route?.navigator;
                              if (route != null && routeNavigator != null) {
                                routeNavigator.removeRoute(route, true);
                              }
                              return;
                            }

                            if (!mounted || !sheetContext.mounted) return;

                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(content: Text(e.toString())),
                              );

                            setSheetState(() {
                              isJoining = false;
                            });
                          }
                        },
                        child: isJoining
                            ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Joining...',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        )
                            : const Text(
                          'Join Group',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );

      // The modal future completes on pop, before its reverse transition
      // has necessarily removed the route's overlay entries.
      await joinSheetRoute?.completed;

      if (joined == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Member Joined Successfully!')),
        );

        await _loadGroups();
      }
    } finally {
      codeCtrl.dispose();
      if (mounted) {
        setState(() => _isJoinGroupSheetOpen = false);
      }
    }
  }

  // ============================================================
  // EXIT GROUP
  // ============================================================

  void _showExitGroupDialog(GroupModel group) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Exit Group?'),
          content: Text('Are you sure you want to exit ${group.name}?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);

                try {
                  await SplitXRepository.instance.call('groups.leave', {
                    'groupId': group.id,
                  });

                  if (!mounted) return;

                  await _loadGroups();
                } catch (e) {
                  if (!mounted) return;

                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFDE8E8),
                foregroundColor: const Color(0xFFBA1A1A),
              ),
              child: const Text('Exit'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final filteredGroups = groups.where((group) {
      final matchesSearch = group.name.toLowerCase().contains(
        searchQuery.toLowerCase(),
      );

      bool matchesFilter = true;
      const balanceTolerance = 0.005;

      if (selectedFilter == 'Owed to you') {
        matchesFilter = group.netAmount > balanceTolerance;
      } else if (selectedFilter == 'You owe') {
        matchesFilter = group.netAmount < -balanceTolerance;
      } else if (selectedFilter == 'Settled') {
        matchesFilter =
            group.hasSettlement ||
            group.netAmount.abs() <= balanceTolerance;
      }

      return matchesSearch && matchesFilter;
    }).toList();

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
            const SizedBox(width: 12),

            const Text(
              'SplitX',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),

            const SizedBox(width: 8),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFDFF6EA),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Groups',
                style: TextStyle(
                  color: Color(0xFF006C4C),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),

        // ======================================================
        // NOTIFICATION ICON REMOVED
        // ======================================================
        actions: const [],
      ),

      body: Column(
        children: [
          // ======================================================
          // CREATE / JOIN BUTTONS
          // ======================================================
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: ElevatedButton.icon(
                      onPressed: _goToCreateGroupVerification,
                      icon: const Icon(Icons.add_circle_outline, size: 19),
                      label: const Text(
                        'Create Group',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryDark,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: OutlinedButton(
                      onPressed: _isJoinGroupSheetOpen
                          ? null
                          : _showJoinGroupDialog,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primaryDark,
                        side: BorderSide(color: primaryDark),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      child: const Text(
                        'Join Group',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ======================================================
          // SEARCH
          // ======================================================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search groups or members...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // ======================================================
          // FILTERS
          // ======================================================
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _buildFilterChip(
                  title: 'All (${groups.length})',
                  isSelected: selectedFilter == 'All',
                  onTap: () {
                    setState(() {
                      selectedFilter = 'All';
                    });
                  },
                ),

                const SizedBox(width: 8),

                _buildFilterChip(
                  title: 'Owed to you',
                  isSelected: selectedFilter == 'Owed to you',
                  onTap: () {
                    setState(() {
                      selectedFilter = 'Owed to you';
                    });
                  },
                ),

                const SizedBox(width: 8),

                _buildFilterChip(
                  title: 'You owe',
                  isSelected: selectedFilter == 'You owe',
                  onTap: () {
                    setState(() {
                      selectedFilter = 'You owe';
                    });
                  },
                ),

                const SizedBox(width: 8),

                _buildFilterChip(
                  title: 'Settled',
                  isSelected: selectedFilter == 'Settled',
                  onTap: () {
                    setState(() {
                      selectedFilter = 'Settled';
                    });
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ======================================================
          // GROUP LIST
          // ======================================================
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadGroups,
              child: filteredGroups.isEmpty
                  ? ListView(
                children: const [
                  SizedBox(height: 180),
                  Center(child: Text('No groups found')),
                ],
              )
                  : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                itemCount: filteredGroups.length,
                itemBuilder: (context, index) {
                  return _buildGroupCard(context, filteredGroups[index]);
                },
              ),
            ),
          ),
        ],
      ),

      // ============================================================
      // BOTTOM NAVIGATION
      // ============================================================
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE8F3ED))),
        ),
        child: SafeArea(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                0,
                Icons.home_outlined,
                Icons.home,
                'Home',
                _goToHome,
              ),

              _buildNavItem(
                1,
                Icons.group_outlined,
                Icons.group,
                'Group',
                    () {},
              ),

              // ==================================================
              // ACTIVITY -> ANALYTICS ICON
              // ==================================================
              _buildNavItem(
                2,
                Icons.analytics_outlined,
                Icons.analytics,
                'Activity',
                _goToActivity,
              ),

              _buildNavItem(
                3,
                Icons.person_outline_rounded,
                Icons.person_rounded,
                'Profile',
                _goToProfile,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // GROUP CARD
  // ============================================================

  Widget _buildGroupCard(BuildContext context, GroupModel g) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardBorderColor),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _openGroupDetails(g),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE2F7ED),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          g.iconEmoji,
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Group spend: ₹${g.totalSpend.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: Color(0xFF6F7973),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    _buildNetStatusBadge(g.netAmount),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    const Spacer(),

                    if (g.createdBy == _currentUserId)
                      InkWell(
                        onTap: () => _goToAddMember(g),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEBF8F2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Add Member',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF004D36),
                            ),
                          ),
                        ),
                      ),

                    const SizedBox(width: 8),

                    ElevatedButton(
                      onPressed: () => _showExitGroupDialog(g),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFDE8E8),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Exit',
                        style: TextStyle(
                          color: Color(0xFFBA1A1A),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // NET STATUS
  // ============================================================

  Widget _buildNetStatusBadge(double netAmount) {
    if (netAmount > 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF71F5BC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.arrow_downward,
                  size: 12,
                  color: Color(0xFF00432C),
                ),
                Text(
                  ' +₹${netAmount.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Color(0xFF00432C),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'you are owed',
            style: TextStyle(
              fontSize: 10,
              color: Color(0xFF006C4C),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    if (netAmount < 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFDE1E1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.arrow_upward,
                  size: 12,
                  color: Color(0xFFBA1A1A),
                ),
                Text(
                  ' -₹${netAmount.abs().toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Color(0xFFBA1A1A),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'you owe',
            style: TextStyle(
              fontSize: 10,
              color: Color(0xFFBA1A1A),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFE2EBE5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text(
            '✓ Settled',
            style: TextStyle(
              color: Color(0xFF384A41),
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'all balanced',
          style: TextStyle(
            fontSize: 10,
            color: Color(0xFF6F7973),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // FILTER CHIP
  // ============================================================

  Widget _buildFilterChip({
    required String title,
    Color? dotColor,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF004D36) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF004D36)
                : const Color(0xFFE8F3ED),
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : const Color(0xFF384A41),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BOTTOM NAV ITEM
  // ============================================================

  Widget _buildNavItem(
      int index,
      IconData icon,
      IconData activeIcon,
      String label,
      VoidCallback onTap,
      ) {
    final bool isSelected = _currentBottomNavIndex == index;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              size: 24,
              color: isSelected ? primaryDark : const Color(0xFF88968F),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected   ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
