import 'dart:convert';
import 'package:flutter/material.dart';

import 'package:splitx/EditProfileScreen.dart';
import 'package:splitx/NotificationsScreen.dart';
import 'package:splitx/HelpCenterScreen.dart';
import 'package:splitx/RateAppScreen.dart';
import 'package:splitx/TermsPrivacyScreen.dart';
import 'package:splitx/GroupsHubScreen.dart';
import 'package:splitx/login.dart';
import 'package:splitx/HomeScreen.dart' hide Navigator;
import 'package:splitx/ActivityScreen.dart';
import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_balance.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _analytics = {};

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await SplitXRepository.instance.call('profile.get');
      final analytics = await SplitXRepository.instance.call('analytics.get');
      final groupSummaries = (analytics['groups'] as List? ?? [])
          .whereType<Map>()
          .map((group) => Map<String, dynamic>.from(group))
          .toList();
      final balances = await loadUserGroupBalanceSnapshot(
        groups: groupSummaries,
      );
      final currentAnalytics = Map<String, dynamic>.from(analytics)
        ..['lentAmount'] = balances.lentAmount
        ..['borrowedAmount'] = balances.borrowedAmount;
      if (mounted)
        setState(() {
          _profile = Map<String, dynamic>.from(profile['user'] as Map);
          _analytics = currentAnalytics;
        });
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  final Color primaryGreen = const Color(0xFF006C4C);
  final Color primaryDark = const Color(0xFF005A40);
  final Color surfaceBg = const Color(0xFFF6FAF8);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceBg,

      // ========================================================
      // APP BAR (Updated to match Home Screen style)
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
                'Profile',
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
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ==================================================
            // PROFILE CARD
            // ==================================================
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // AVATAR
                  Stack(
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFD7F5E7),
                            width: 3,
                          ),
                        ),
                        child: ClipOval(
                          child:
                              _profile['avatar'] is String &&
                                  (_profile['avatar'] as String).startsWith(
                                    'data:image/jpeg;base64,',
                                  )
                              ? Image.memory(
                                  base64Decode(
                                    (_profile['avatar'] as String)
                                        .split(',')
                                        .last,
                                  ),
                                  fit: BoxFit.cover,
                                )
                              : Image.asset(
                                  'assets/images/avatar.jpg',
                                  fit: BoxFit.cover,
                                ),
                        ),
                      ),

                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: primaryGreen,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Text(
                    _profile['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF173C2E),
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    _profile['handle']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7B8983),
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    _profile['phone']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7B8983),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // EDIT PROFILE BUTTON
                  SizedBox(
                    height: 42,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EditProfileScreen(),
                          ),
                        );
                        _loadProfile();
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFB8DCCB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 17,
                        color: Color(0xFF006C4C),
                      ),
                      label: const Text(
                        'Edit Profile',
                        style: TextStyle(
                          color: Color(0xFF006C4C),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ==================================================
            // STATS
            // ==================================================
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F8F0),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildStat(
                      value:
                          '₹${((_analytics['lentAmount'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)}',
                      label: 'You are owed',
                    ),
                  ),

                  Container(
                    width: 1,
                    height: 38,
                    color: const Color(0xFFCDE9DC),
                  ),

                  Expanded(
                    child: _buildStat(
                      value:
                          '${((_analytics['groups'] as List?)?.length ?? 0)}',
                      label: 'Groups',
                    ),
                  ),

                  Container(
                    width: 1,
                    height: 38,
                    color: const Color(0xFFCDE9DC),
                  ),

                  Expanded(
                    child: _buildStat(
                      value:
                          '${(((_analytics['groups'] as List?) ?? []).fold<int>(0, (sum, g) => sum + (((g as Map)['memberCount'] as num?)?.toInt() ?? 1)))}',
                      label: 'Friends',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ==================================================
            // ACCOUNT & SETTINGS
            // ==================================================
            const Text(
              'Account & Settings',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF173C2E),
              ),
            ),

            const SizedBox(height: 10),

            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildSettingItem(
                    icon: Icons.person_outline_rounded,
                    iconBg: const Color(0xFFE8F7F0),
                    iconColor: const Color(0xFF006C4C),
                    title: 'Personal Information',
                    subtitle: 'Name, email and phone',
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      );
                      _loadProfile();
                    },
                  ),

                  _buildDivider(),

                  _buildSettingItem(
                    icon: Icons.notifications_none_rounded,
                    iconBg: const Color(0xFFFFF3DC),
                    iconColor: const Color(0xFFB77900),
                    title: 'Notifications',
                    subtitle: 'Manage your notifications',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ==================================================
            // SUPPORT & PREFERENCES
            // ==================================================
            const Text(
              'Support & Preferences',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF173C2E),
              ),
            ),

            const SizedBox(height: 10),

            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildSettingItem(
                    icon: Icons.help_outline_rounded,
                    iconBg: const Color(0xFFEAF2FF),
                    iconColor: const Color(0xFF4776C7),
                    title: 'Help Center',
                    subtitle: 'Get help with SplitX',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const HelpCenterScreen(),
                        ),
                      );
                    },
                  ),

                  _buildDivider(),

                  _buildSettingItem(
                    icon: Icons.description_outlined,
                    iconBg: const Color(0xFFF0EAFE),
                    iconColor: const Color(0xFF7954C6),
                    title: 'Terms & Privacy',
                    subtitle: 'Legal information',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TermsPrivacyScreen(),
                        ),
                      );
                    },
                  ),

                  _buildDivider(),

                  _buildSettingItem(
                    icon: Icons.star_outline_rounded,
                    iconBg: const Color(0xFFFFF2D9),
                    iconColor: const Color(0xFFE29A00),
                    title: 'Rate SplitX App',
                    subtitle: 'Share your feedback',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RateAppScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ==================================================
            // LOGOUT
            // ==================================================
            GestureDetector(
              onTap: () {
                _showLogoutDialog(context);
              },
              child: Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(
                      Icons.logout_rounded,
                      color: Color(0xFFD94A4A),
                      size: 21,
                    ),

                    SizedBox(width: 9),

                    Text(
                      'Log Out',
                      style: TextStyle(
                        color: Color(0xFFD94A4A),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            const Center(
              child: Text(
                'SplitX v2.4.1 • NPCI Compliant',
                style: TextStyle(fontSize: 11, color: Color(0xFF9AA7A1)),
              ),
            ),
          ],
        ),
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
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GroupsHubScreen()),
            );
          },
          child: const Icon(Icons.add, size: 32, color: Colors.white),
        ),
      ),

      // ========================================================
      // BOTTOM FOOTER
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
                _buildProfileNavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  isSelected: false,
                  onTap: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                    );
                  },
                ),

                // GROUP
                _buildProfileNavItem(
                  icon: Icons.group_outlined,
                  activeIcon: Icons.group_rounded,
                  label: 'Group',
                  isSelected: false,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const GroupsHubScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(width: 52),

                // ACTIVITY
                _buildProfileNavItem(
                  icon: Icons.insert_chart_outlined_rounded,
                  activeIcon: Icons.bar_chart_rounded,
                  label: 'Activity',
                  isSelected: false,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ActivityScreen()),
                    );
                  },
                ),

                // PROFILE
                _buildProfileNavItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Profile',
                  isSelected: true,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // STAT WIDGET
  // ============================================================

  Widget _buildStat({required String value, required String label}) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF006C4C),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF6D7D75),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SETTING ITEM
  // ============================================================

  Widget _buildSettingItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: iconColor, size: 21),
            ),

            const SizedBox(width: 13),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF263D34),
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF89958F),
                    ),
                  ),
                ],
              ),
            ),

            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF9AA7A1),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // DIVIDER
  // ============================================================

  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.only(left: 71),
      child: Divider(height: 1, thickness: 0.7, color: Color(0xFFEDF1EF)),
    );
  }

  // ============================================================
  // PROFILE FOOTER ITEM
  // ============================================================

  Widget _buildProfileNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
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
  // LOGOUT DIALOG
  // ============================================================

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEEEE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: Color(0xFFD94A4A),
                  size: 27,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Log Out?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF243B32),
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Are you sure you want to log out of SplitX?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Color(0xFF7D8984),
                ),
              ),

              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 46),
                        side: const BorderSide(color: Color(0xFFD8E2DD)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          color: Color(0xFF53645C),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);

                        // Logout karne par SharedPreferences status false karein
                        await SplitXRepository.instance.signOut();

                        if (!context.mounted) return;

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Logged out successfully!'),
                          ),
                        );

                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD94A4A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(double.infinity, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: const Text(
                        'Log Out',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
