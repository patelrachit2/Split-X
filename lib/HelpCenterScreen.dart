import 'package:flutter/material.dart';

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  final Color primaryGreen = const Color(0xFF006C4C);
  final Color surfaceBg = const Color(0xFFF4FAF6);

  @override
  Widget build(BuildContext context) {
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
          'Help Center',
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
          const Text(
            'Frequently Asked Questions',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE8F3ED)),
            ),
            child: const ExpansionTile(
              title: Text(
                'How do I settle up a balance with a friend?',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    'Tap Settle Up on your Home screen or inside any group, enter or confirm the amount, and pay directly via UPI with zero transaction fees.',
                    style: TextStyle(
                      color: Color(0xFF6F7973),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE8F3ED)),
            ),
            child: const ExpansionTile(
              title: Text(
                'How does SplitX calculate multi-person shares?',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    'SplitX calculates each member\'s exact fraction based on chosen split weights (equally, exact amounts, or custom percentage weights).',
                    style: TextStyle(
                      color: Color(0xFF6F7973),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE8F3ED)),
            ),
            child: const ExpansionTile(
              title: Text(
                'Is my UPI payment processed directly inside SplitX?',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    'Yes, payments are routed through NPCI certified UPI gateways with 256-bit encryption.',
                    style: TextStyle(
                      color: Color(0xFF6F7973),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
