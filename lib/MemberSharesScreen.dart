import 'package:flutter/material.dart';
import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/utils/group_balance.dart';

class SharePositionMember {
  final String name;
  final double paidAmount;
  final double owedAmount;
  final double sharePercentage;
  final double currentNetBalance;

  SharePositionMember({
    required this.name,
    required this.paidAmount,
    required this.owedAmount,
    required this.sharePercentage,
    required this.currentNetBalance,
  });

  double get netBalance => currentNetBalance;
}

class MemberSharesScreen extends StatefulWidget {
  const MemberSharesScreen({super.key, this.groupId});
  final String? groupId;

  @override
  State<MemberSharesScreen> createState() => _MemberSharesScreenState();
}

class _MemberSharesScreenState extends State<MemberSharesScreen> {
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color surfaceBg = const Color(0xFFF4FAF6);

  String query = '';
  String filter = 'All'; // All, Gets, Owes

  List<SharePositionMember> members = [];

  @override
  void initState() {
    super.initState();
    _loadShares();
  }

  Future<void> _loadShares() async {
    if (widget.groupId == null || widget.groupId!.isEmpty) return;
    try {
      final data = await SplitXRepository.instance.call('groups.get', {
        'groupId': widget.groupId,
      });
      final expenses = (data['expenses'] as List? ?? []).cast<Map>();
      final settlements = (data['settlements'] as List? ?? [])
          .whereType<Map>()
          .map((settlement) => Map<String, dynamic>.from(settlement))
          .toList();
      final netBalances = calculateGroupNetBalances(
        expenses: expenses
            .map((expense) => Map<String, dynamic>.from(expense))
            .toList(),
        settlements: settlements,
      );
      final rawMembers = (data['members'] as List? ?? []).cast<Map>();
      final total = expenses.fold<double>(
        0,
        (sum, e) => sum + ((e['amount'] as num?)?.toDouble() ?? 0),
      );
      final loaded = rawMembers.map((m) {
        final id = m['id'].toString();
        final paid = expenses
            .where((e) => e['paidBy'].toString() == id)
            .fold<double>(
              0,
              (sum, e) => sum + ((e['amount'] as num?)?.toDouble() ?? 0),
            );
        final owed = expenses
            .expand((e) => (e['splits'] as List? ?? []).cast<Map>())
            .where((s) => s['userId'].toString() == id)
            .fold<double>(
              0,
              (sum, s) => sum + ((s['amount'] as num?)?.toDouble() ?? 0),
            );
        return SharePositionMember(
          name: m['name'].toString(),
          paidAmount: paid,
          owedAmount: owed,
          sharePercentage: total == 0 ? 0 : owed / total * 100,
          currentNetBalance: netBalances[id] ?? 0,
        );
      }).toList();
      if (mounted) setState(() => members = loaded);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = members.where((m) {
      final matchesSearch = m.name.toLowerCase().contains(query.toLowerCase());
      if (!matchesSearch) return false;
      if (filter == 'Gets') return m.netBalance >= 0;
      if (filter == 'Owes') return m.netBalance < 0;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF191C1A)),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Member Shares',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 19,
            color: Color(0xFF191C1A),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: InputDecoration(
              hintText: 'Search member name or share...',
              prefixIcon: const Icon(Icons.search, color: Color(0xFF6F7973)),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE8F3ED)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE8F3ED)),
              ),
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: ['All', 'Gets', 'Owes'].map((f) {
              final isSel = filter == f;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f),
                  selected: isSel,
                  selectedColor: const Color(0xFF8CF8C7),
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    color: isSel
                        ? const Color(0xFF002114)
                        : const Color(0xFF191C1A),
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (val) {
                    if (val) setState(() => filter = f);
                  },
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Member Positions',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              Text(
                '${filtered.length} accounted',
                style: const TextStyle(color: Color(0xFF6F7973), fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),

          ...filtered.map((m) {
            final getsBack = m.netBalance >= 0;
            return Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE8F3ED)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: surfaceBg,
                          child: Text(
                            m.name[0],
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: primaryGreen,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${m.sharePercentage.toStringAsFixed(0)}% Share • Equal Split',
                                style: const TextStyle(
                                  color: Color(0xFF6F7973),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: getsBack
                                ? const Color(0xFFD1FADF)
                                : const Color(0xFFFFDAD6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            getsBack
                                ? 'Gets ₹${m.netBalance.abs().toStringAsFixed(0)}'
                                : 'Owes ₹${m.netBalance.abs().toStringAsFixed(0)}',
                            style: TextStyle(
                              color: getsBack
                                  ? const Color(0xFF007A55)
                                  : const Color(0xFFBA1A1A),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Actual Paid: ₹${m.paidAmount.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6F7973),
                          ),
                        ),
                        Text(
                          'Owed Share: ₹${m.owedAmount.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6F7973),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Member split shares updated and locked!'),
                ),
              );
              Navigator.pop(context);
            },
            child: const Text(
              'Adjust Member Shares',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}
