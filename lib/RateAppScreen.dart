import 'package:flutter/material.dart';
import 'package:splitx/services/splitx_repository.dart';

class RateAppScreen extends StatefulWidget {
  const RateAppScreen({super.key});

  @override
  State<RateAppScreen> createState() => _RateAppScreenState();
}

class _RateAppScreenState extends State<RateAppScreen> {
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color surfaceBg = const Color(0xFFF4FAF6);

  int starCount = 5;
  final TextEditingController _feedbackCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    SplitXRepository.instance
        .call('rating.get')
        .then((data) {
          final rating = data['rating'];
          if (!mounted || rating is! Map) return;
          setState(() {
            starCount = (rating['stars'] as num?)?.toInt() ?? 5;
            _feedbackCtrl.text = rating['feedback']?.toString() ?? '';
          });
        })
        .catchError((_) {});
  }

  Future<void> _submitRating() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await SplitXRepository.instance.call('rating.submit', {
        'stars': starCount,
        'feedback': _feedbackCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Your rating was saved.')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
          'Rate SplitX',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 19,
            color: Color(0xFF191C1A),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE8F3ED)),
            ),
            child: Column(
              children: [
                const Text(
                  'Enjoying SplitX?',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tap a star to rate your experience',
                  style: TextStyle(color: Color(0xFF6F7973), fontSize: 13),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    5,
                    (i) => IconButton(
                      icon: Icon(
                        i < starCount ? Icons.star : Icons.star_border,
                        color:
                            Colors.amber, // Gold color for stars looks better
                        size: 38,
                      ),
                      onPressed: () => setState(() => starCount = i + 1),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  starCount == 5
                      ? 'Loved it!'
                      : (starCount >= 4
                            ? 'Great experience!'
                            : 'Could be better'),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: primaryGreen,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE8F3ED)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Leave your feedback (optional)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Color(0xFF191C1A),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _feedbackCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'Tell us what you love or what we can improve...',
                    hintStyle: const TextStyle(
                      color: Color(0xFF6F7973),
                      fontSize: 13,
                    ),
                    filled: true,
                    fillColor: surfaceBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _submitRating,
              child: Text(
                _saving ? 'Saving…' : 'Submit Rating',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
