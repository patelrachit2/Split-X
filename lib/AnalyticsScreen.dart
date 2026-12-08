import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:splitx/HomeScreen.dart' hide Navigator;
import 'package:splitx/GroupsHubScreen.dart';
import 'package:splitx/NotificationsScreen.dart';
import 'package:splitx/ProfileScreen.dart';
import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_balance.dart';
import 'utils/pdf_download_stub.dart'
    if (dart.library.html) 'utils/pdf_download_web.dart'
    as pdfDownload;

// ================================================================
// ANALYTICS CATEGORY DATA
// ================================================================

class AnalyticsCategoryData {
  final String category;
  final dynamic _rawAmount;

  AnalyticsCategoryData({required this.category, required dynamic amount})
    : _rawAmount = amount;

  double get amount {
    if (_rawAmount is num) {
      return (_rawAmount as num).toDouble();
    }

    if (_rawAmount is String) {
      return double.tryParse(
            _rawAmount.replaceAll('₹', '').replaceAll(',', '').trim(),
          ) ??
          0.0;
    }

    return 0.0;
  }
}

// ================================================================
// GROUP DISTRIBUTION DATA
// ================================================================

class GroupDistributionData {
  final String groupName;
  final dynamic _rawAmount;

  GroupDistributionData({required this.groupName, required dynamic amount})
    : _rawAmount = amount;

  double get amount {
    if (_rawAmount is num) {
      return (_rawAmount as num).toDouble();
    }

    if (_rawAmount is String) {
      return double.tryParse(
            _rawAmount.replaceAll('₹', '').replaceAll(',', '').trim(),
          ) ??
          0.0;
    }

    return 0.0;
  }
}

// ================================================================
// ANALYTICS SCREEN
// ================================================================

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  // ==============================================================
  // COLORS
  // ==============================================================

  static const Color primaryGreen = Color(0xFF006C4C);

  static const Color primaryDark = Color(0xFF004D36);

  static const Color surfaceBg = Color(0xFFEAF5EE);

  static const Color cardBg = Colors.white;

  // ==============================================================
  // STATE
  // ==============================================================

  String selectedTimeframe = 'Month';
  List<AnalyticsCategoryData> _liveCategories = [];
  List<GroupDistributionData> _liveGroups = [];
  List<double> _liveTrend = [];
  double _liveTotal = 0;
  double _liveLent = 0;
  double _liveBorrowed = 0;
  int _expenseCount = 0;
  bool _isLoadingAnalytics = true;
  bool _isDownloadingPdf = false;

  int _currentBottomNavIndex = -1;

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    if (mounted) setState(() => _isLoadingAnalytics = true);
    try {
      final data = await SplitXRepository.instance.call('analytics.get', {
        'period': selectedTimeframe.toLowerCase(),
      });
      final groupSummaries = (data['groups'] as List? ?? [])
          .whereType<Map>()
          .map((group) => Map<String, dynamic>.from(group))
          .toList();
      final balances = await loadUserGroupBalanceSnapshot(
        groups: groupSummaries,
      );
      if (!mounted) return;
      setState(() {
        _liveTotal = _numberValue(data['totalSpend']);
        _liveLent = balances.lentAmount;
        _liveBorrowed = balances.borrowedAmount;
        _expenseCount = int.tryParse(data['expenseCount']?.toString() ?? '') ?? 0;
        _liveCategories = (data['byCategory'] as Map? ?? {}).entries
            .map(
              (e) => AnalyticsCategoryData(
                category: e.key.toString(),
                amount: e.value,
              ),
            )
            .toList();
        _liveGroups = (data['byGroup'] as List? ?? []).map((e) {
          final g = Map<String, dynamic>.from(e as Map);
          return GroupDistributionData(
            groupName: g['name'].toString(),
            amount: g['amount'],
          );
        }).toList();
        _liveTrend = (data['trendData'] as List? ?? [])
            .map(_numberValue)
            .toList();
      });
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isLoadingAnalytics = false);
    }
  }

  double _numberValue(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().replaceAll(',', '').trim() ?? '') ?? 0;
  }

  // ==============================================================
  // GETTERS
  // ==============================================================

  List<AnalyticsCategoryData> get categoriesData {
    return _liveCategories;
  }

  List<GroupDistributionData> get groupsData {
    return _liveGroups;
  }

  double get totalSpend {
    return _liveTotal;
  }

  double get lentAmount {
    return _liveLent;
  }

  double get borrowedAmount {
    return _liveBorrowed;
  }

  String get comparisonText {
    return _liveTotal == 0
        ? 'No expenses recorded for this period'
        : 'Calculated from your recorded expenses';
  }

  List<double> get trendData {
    return _liveTrend.isEmpty ? [0] : _liveTrend;
  }

  String get insightTitle {
    if (totalSpend > 10000) {
      return 'Your spending is increasing';
    }

    return 'Good spending pattern';
  }

  String get insightText {
    if (totalSpend > 10000) {
      return 'Your spending is higher during this period. '
          'Keep an eye on your larger categories and group expenses.';
    }

    return 'Your expenses are distributed across different categories. '
        'Continue tracking your spending to maintain a balanced pattern.';
  }

  // ==============================================================
  // BUILD
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceBg,

      // ============================================================
      // APP BAR
      // ============================================================
      appBar: AppBar(
        backgroundColor: surfaceBg,

        elevation: 0,

        centerTitle: false,

        title: const Text(
          'Analytics',

          style: TextStyle(
            color: primaryDark,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),

        actions: [
          IconButton(
            tooltip: 'Download PDF',
            onPressed: _isDownloadingPdf ? null : _downloadPdf,
            icon: _isDownloadingPdf
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.picture_as_pdf_outlined,
                    color: primaryDark,
                    size: 25,
                  ),
          ),

          const SizedBox(width: 8),
        ],
      ),

      // ============================================================
      // BODY
      // ============================================================
      body: SafeArea(
        top: false,
        child: _isLoadingAnalytics &&
                _liveCategories.isEmpty &&
                _liveGroups.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadAnalytics,
                child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),

          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              // ====================================================
              // TIMEFRAME
              // ====================================================
              Container(
                padding: const EdgeInsets.all(5),

                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),

                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),

                child: Row(
                  children: [
                    _buildTimeframeButton('Week'),

                    _buildTimeframeButton('Month'),

                    _buildTimeframeButton('Year'),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ====================================================
              // TOTAL SPEND
              // ====================================================
              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(20),

                decoration: BoxDecoration(
                  color: primaryDark,

                  borderRadius: BorderRadius.circular(22),

                  boxShadow: [
                    BoxShadow(
                      color: primaryDark.withOpacity(0.18),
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
                          'Total Spend',

                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        Container(
                          padding: const EdgeInsets.all(9),

                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            shape: BoxShape.circle,
                          ),

                          child: const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Text(
                      '₹${_formatAmount(totalSpend)}',

                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        const Icon(
                          Icons.trending_up_rounded,
                          color: Colors.white,
                          size: 18,
                        ),

                        const SizedBox(width: 5),

                        Expanded(
                          child: Text(
                          _expenseCount == 0
                              ? comparisonText
                              : '$_expenseCount expenses in this period',

                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ====================================================
              // LENT / BORROWED
              // ====================================================
              Row(
                children: [
                  Expanded(
                    child: _moneyInfoCard(
                      title: 'You Lent',

                      amount: lentAmount,

                      icon: Icons.arrow_upward_rounded,

                      iconBg: const Color(0xFFE1F5EB),

                      iconColor: primaryGreen,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: _moneyInfoCard(
                      title: 'You Borrowed',

                      amount: borrowedAmount,

                      icon: Icons.arrow_downward_rounded,

                      iconBg: const Color(0xFFFFE8E8),

                      iconColor: const Color(0xFFC74747),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // ====================================================
              // TREND
              // ====================================================
              _sectionTitle('Spending Trend', 'Your spending pattern'),

              const SizedBox(height: 12),

              Container(
                width: double.infinity,

                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),

                decoration: BoxDecoration(
                  color: cardBg,

                  borderRadius: BorderRadius.circular(20),

                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),

                child: _liveTrend.isEmpty
                    ? _emptyReportCard('No spending trend for this period yet.')
                    : SizedBox(
                  height: 210,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,

                    children: trendData.map((value) {
                      final double maxValue = trendData.reduce(
                        (a, b) => a > b ? a : b,
                      );

                      return _buildBar(value: value, maxValue: maxValue);
                    }).toList(),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // ====================================================
              // CATEGORY
              // ====================================================
              _sectionTitle('Category Breakdown', 'Where your money goes'),

              const SizedBox(height: 12),

              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(18),

                decoration: BoxDecoration(
                  color: cardBg,

                  borderRadius: BorderRadius.circular(20),

                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),

                child: categoriesData.isEmpty
                    ? _emptyReportCard('No category data for this period yet.')
                    : Column(
                  children: categoriesData.map((item) {
                    final double percentage = totalSpend == 0
                        ? 0
                        : item.amount / totalSpend;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),

                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: const Color(0xFFE2F7ED),
                                child: Icon(
                                  _categoryIcon(item.category),
                                  color: primaryGreen,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.category,

                                  style: const TextStyle(
                                    color: Color(0xFF26332D),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),

                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '₹${_formatAmount(item.amount)}',
                                    style: const TextStyle(
                                      color: primaryDark,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${(percentage * 100).toStringAsFixed(0)}%',
                                    style: const TextStyle(
                                      color: Color(0xFF78857F),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),

                            child: LinearProgressIndicator(
                              value: percentage,

                              minHeight: 8,

                              backgroundColor: const Color(0xFFE5EEE9),

                              valueColor: const AlwaysStoppedAnimation<Color>(
                                primaryGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 24),

              // ====================================================
              // GROUP DISTRIBUTION
              // ====================================================
              _sectionTitle('Group Distribution', 'Spending by group'),

              const SizedBox(height: 12),

              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(18),

                decoration: BoxDecoration(
                  color: cardBg,

                  borderRadius: BorderRadius.circular(20),

                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),

                child: groupsData.isEmpty
                    ? _emptyReportCard('No group spending for this period yet.')
                    : Column(
                  children: groupsData.map((item) {
                    final double percentage = totalSpend == 0
                        ? 0
                        : item.amount / totalSpend;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),

                      child: Row(
                        children: [
                          Container(
                            height: 42,
                            width: 42,

                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F4ED),
                              borderRadius: BorderRadius.circular(13),
                            ),

                            child: const Icon(
                              Icons.groups_rounded,
                              color: primaryGreen,
                              size: 21,
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,

                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,

                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.groupName,

                                        style: const TextStyle(
                                          color: Color(0xFF26332D),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),

                                    Text(
                                      '₹${_formatAmount(item.amount)}',

                                      style: const TextStyle(
                                        color: primaryDark,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 7),

                                ClipRRect(
                                  borderRadius: BorderRadius.circular(20),

                                  child: LinearProgressIndicator(
                                    value: percentage,

                                    minHeight: 7,

                                    backgroundColor: const Color(0xFFE5EEE9),

                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                          primaryGreen,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 24),

              // ====================================================
              // INSIGHT
              // ====================================================
              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(18),

                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2EA),

                  borderRadius: BorderRadius.circular(20),
                ),

                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Container(
                      height: 44,
                      width: 44,

                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),

                      child: const Icon(
                        Icons.lightbulb_outline_rounded,
                        color: primaryGreen,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          Text(
                            insightTitle,

                            style: const TextStyle(
                              color: primaryDark,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 6),

                          Text(
                            insightText,

                            style: const TextStyle(
                              color: Color(0xFF53625B),
                              fontSize: 12,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ====================================================
              // PDF BUTTON
              // ====================================================
              SizedBox(
                width: double.infinity,
                height: 54,

                child: ElevatedButton.icon(
                  onPressed: _isDownloadingPdf ? null : _downloadPdf,

                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryDark,
                    foregroundColor: Colors.white,
                    elevation: 0,

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),

                  icon: _isDownloadingPdf
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download_rounded, size: 21),

                  label: Text(
                    _isDownloadingPdf
                        ? 'Preparing report…'
                        : 'Download Analytics PDF',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),

      // ============================================================
      // FOOTER
      // ============================================================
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
                // --------------------------------------------------
                // HOME
                // --------------------------------------------------
                _buildNavItem(
                  index: 0,

                  icon: Icons.home_outlined,

                  activeIcon: Icons.home_rounded,

                  label: 'Home',

                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 0;
                    });

                    Navigator.push(
                      context,

                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                    );
                  },
                ),

                // --------------------------------------------------
                // GROUP
                // --------------------------------------------------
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

                // --------------------------------------------------
                // CENTER SPACE
                // --------------------------------------------------
                const SizedBox(width: 52),

                // --------------------------------------------------
                // ACTIVITY
                // --------------------------------------------------
                _buildNavItem(
                  index: 2,

                  icon: Icons.notifications_none_rounded,

                  activeIcon: Icons.notifications_rounded,

                  label: 'Activity',

                  onTap: () {
                    setState(() {
                      _currentBottomNavIndex = 2;
                    });

                    Navigator.push(
                      context,

                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  },
                ),

                // --------------------------------------------------
                // PROFILE
                // --------------------------------------------------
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

      // ============================================================
      // CENTER PLUS BUTTON
      // ============================================================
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
    );
  }

  // ==============================================================
  // FORMAT AMOUNT
  // ==============================================================

  String _formatAmount(double amount) {
    final String value = amount.round().toString();

    final StringBuffer result = StringBuffer();

    for (int i = 0; i < value.length; i++) {
      final int reverseIndex = value.length - i;

      result.write(value[i]);

      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        result.write(',');
      }
    }

    return result.toString();
  }

  // ==============================================================
  // TIMEFRAME BUTTON
  // ==============================================================

  Widget _buildTimeframeButton(String title) {
    final bool selected = selectedTimeframe == title;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedTimeframe = title;
          });
          _loadAnalytics();
        },

        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),

          padding: const EdgeInsets.symmetric(vertical: 11),

          decoration: BoxDecoration(
            color: selected ? primaryDark : Colors.transparent,

            borderRadius: BorderRadius.circular(10),
          ),

          child: Center(
            child: Text(
              title,

              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF66736D),

                fontSize: 12,

                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // SECTION TITLE
  // ==============================================================

  Widget _sectionTitle(String title, String subtitle) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,

      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              title,

              style: const TextStyle(
                color: primaryDark,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 3),

            Text(
              subtitle,

              style: const TextStyle(
                color: Color(0xFF78857F),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _emptyReportCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xFFF5FAF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4EFE9)),
      ),
      child: Row(
        children: [
          const Icon(Icons.bar_chart_rounded, color: primaryGreen, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFF78857F),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category.trim().toLowerCase()) {
      case 'food':
      case 'food & dining':
        return Icons.restaurant_rounded;
      case 'travel':
      case 'transport':
        return Icons.directions_car_rounded;
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'bills':
      case 'utilities':
        return Icons.receipt_long_rounded;
      case 'entertainment':
        return Icons.movie_rounded;
      default:
        return Icons.category_rounded;
    }
  }

  // ==============================================================
  // MONEY CARD
  // ==============================================================

  Widget _moneyInfoCard({
    required String title,

    required double amount,

    required IconData icon,

    required Color iconBg,

    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(18),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            height: 38,
            width: 38,

            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),

            child: Icon(icon, color: iconColor, size: 20),
          ),

          const SizedBox(height: 10),

          Text(
            title,

            style: const TextStyle(
              color: Color(0xFF7B8882),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            '₹${_formatAmount(amount)}',

            style: const TextStyle(
              color: primaryDark,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // TREND BAR
  // ==============================================================

  Widget _buildBar({required double value, required double maxValue}) {
    final double height = maxValue == 0 ? 0 : (value / maxValue) * 170;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),

        child: Align(
          alignment: Alignment.bottomCenter,

          child: Container(
            height: height.clamp(8, 170),

            decoration: BoxDecoration(
              color: primaryGreen,

              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(7),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // NAVIGATION ITEM
  // ==============================================================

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

  // ==============================================================
  // PDF DOWNLOAD - CHROME WEB
  // ==============================================================

  Future<void> _downloadPdf() async {
    if (_isDownloadingPdf) return;
    setState(() => _isDownloadingPdf = true);
    try {
      final pw.Document pdf = pw.Document();

      // ==========================================================
      // PDF PAGE
      // ==========================================================

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,

          margin: const pw.EdgeInsets.all(32),

          build: (pw.Context context) {
            return [
              // --------------------------------------------------
              // TITLE
              // --------------------------------------------------
              pw.Text(
                'SplitX Analytics Report',

                style: pw.TextStyle(
                  fontSize: 25,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 8),

              pw.Text(
                'Timeframe: $selectedTimeframe',

                style: const pw.TextStyle(
                  fontSize: 13,
                  color: PdfColors.grey700,
                ),
              ),

              pw.SizedBox(height: 25),

              // --------------------------------------------------
              // TOTAL SPEND
              // --------------------------------------------------
              pw.Container(
                padding: const pw.EdgeInsets.all(16),

                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#EAF5EE'),

                  borderRadius: pw.BorderRadius.circular(10),
                ),

                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,

                  children: [
                    pw.Text(
                      'Total Spend',

                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),

                    pw.SizedBox(height: 6),

                    pw.Text(
                      'INR ${_formatAmount(totalSpend)}',

                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 18),

              // --------------------------------------------------
              // LENT / BORROWED
              // --------------------------------------------------
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(12),

                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey300),

                        borderRadius: pw.BorderRadius.circular(8),
                      ),

                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,

                        children: [
                          pw.Text(
                            'You Lent',

                            style: const pw.TextStyle(fontSize: 11),
                          ),

                          pw.SizedBox(height: 5),

                          pw.Text(
                            'INR ${_formatAmount(lentAmount)}',

                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  pw.SizedBox(width: 12),

                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(12),

                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey300),

                        borderRadius: pw.BorderRadius.circular(8),
                      ),

                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,

                        children: [
                          pw.Text(
                            'You Borrowed',

                            style: const pw.TextStyle(fontSize: 11),
                          ),

                          pw.SizedBox(height: 5),

                          pw.Text(
                            'INR ${_formatAmount(borrowedAmount)}',

                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 28),

              // --------------------------------------------------
              // CATEGORY
              // --------------------------------------------------
              pw.Text(
                'Category Breakdown',

                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 10),

              pw.Table.fromTextArray(
                headers: ['Category', 'Amount'],

                data: categoriesData
                    .map(
                      (item) => [
                        item.category,

                        'INR ${_formatAmount(item.amount)}',
                      ],
                    )
                    .toList(),

                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),

                cellStyle: const pw.TextStyle(fontSize: 10),

                cellPadding: const pw.EdgeInsets.all(7),
              ),

              pw.SizedBox(height: 28),

              // --------------------------------------------------
              // GROUP
              // --------------------------------------------------
              pw.Text(
                'Group Distribution',

                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 10),

              pw.Table.fromTextArray(
                headers: ['Group', 'Amount'],

                data: groupsData
                    .map(
                      (item) => [
                        item.groupName,

                        'INR ${_formatAmount(item.amount)}',
                      ],
                    )
                    .toList(),

                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),

                cellStyle: const pw.TextStyle(fontSize: 10),

                cellPadding: const pw.EdgeInsets.all(7),
              ),

              pw.SizedBox(height: 28),

              // --------------------------------------------------
              // INSIGHT
              // --------------------------------------------------
              pw.Container(
                padding: const pw.EdgeInsets.all(14),

                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#EAF5EE'),

                  borderRadius: pw.BorderRadius.circular(8),
                ),

                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,

                  children: [
                    pw.Text(
                      insightTitle,

                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),

                    pw.SizedBox(height: 6),

                    pw.Text(
                      insightText,

                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ),
            ];
          },
        ),
      );

      // ==========================================================
      // PDF BYTES
      // ==========================================================

      final Uint8List bytes = Uint8List.fromList(
        await pdf.save().timeout(
          const Duration(seconds: 45),
          onTimeout: () => throw TimeoutException(
            'PDF generation took too long. Please try again.',
          ),
        ),
      );

      final savedToDownloads = await pdfDownload.savePdf(
        bytes,
        'SplitX_Analytics_$selectedTimeframe.pdf',
      ).timeout(
        const Duration(seconds: 35),
        onTimeout: () => throw TimeoutException(
          'Saving the PDF took too long. Please try again.',
        ),
      );

      // ==========================================================
      // SUCCESS
      // ==========================================================

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              savedToDownloads
                  ? 'Analytics PDF saved to Downloads.'
                  : 'PDF is ready. Save it from the share options.',
            ),

            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      // ==========================================================
      // ERROR
      // ==========================================================

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF download failed: $e'),

            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloadingPdf = false);
    }
  }
}

// ================================================================
// MAIN
// ================================================================

void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,

      home: AnalyticsScreen(),
    ),
  );
}
