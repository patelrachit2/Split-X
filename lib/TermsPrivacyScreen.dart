import 'package:flutter/material.dart';

class TermsPrivacyScreen extends StatelessWidget {
  const TermsPrivacyScreen({super.key});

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
          'Terms & Privacy',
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
            'Legal & Compliance',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildSectionCard(
            '1. Data Protection & Encryption',
            'We use 256-bit bank-grade encryption to protect all financial split records. All data is SOC2 Type II certified.',
          ),
          const SizedBox(height: 10),
          _buildSectionCard(
            '2. Information We Collect',
            'Account details including verified email address, phone number, shared expense entries, and group histories.',
          ),
          const SizedBox(height: 10),
          _buildSectionCard(
            '3. Your Privacy Rights',
            'You own your data completely. You may export your full transaction ledger in JSON or PDF, or revoke permissions anytime.',
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(String title, String content) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE8F3ED)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: primaryGreen,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              content,
              style: const TextStyle(
                color: Color(0xFF6F7973),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
