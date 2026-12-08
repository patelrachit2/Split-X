import 'package:flutter/material.dart';

class AddNoteScreen extends StatefulWidget {
  final String? initialNote;

  final String linkedExpenseTitle;
  final String linkedExpenseAmount;
  final String linkedTripName;

  const AddNoteScreen({
    super.key,
    this.initialNote,
    this.linkedExpenseTitle = '',
    this.linkedExpenseAmount = '',
    this.linkedTripName = '',
  });

  @override
  State<AddNoteScreen> createState() => _AddNoteScreenState();
}

class _AddNoteScreenState extends State<AddNoteScreen> {
  // ============================================================
  // COLORS
  // ============================================================

  final Color primaryDark = const Color(0xFF00583A);
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color surfaceBg = const Color(0xFFE8F7F0);

  // ============================================================
  // NOTE CONTROLLER
  // ============================================================

  late TextEditingController _noteCtrl;

  int _charCount = 0;
  final int _maxChar = 500;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _noteCtrl = TextEditingController(
      text: widget.initialNote ?? '',
    );

    _charCount = _noteCtrl.text.length;

    _noteCtrl.addListener(() {
      if (mounted) {
        setState(() {
          _charCount = _noteCtrl.text.length;
        });
      }
    });
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  // ============================================================
  // SAVE NOTE
  // ============================================================

  void _saveNote() {
    Navigator.pop(
      context,
      _noteCtrl.text.trim(),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceBg,

      // ==========================================================
      // APP BAR
      // ==========================================================

      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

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

        centerTitle: true,

        title: const Text(
          'Add Note',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 19,
            color: Color(0xFF12231A),
          ),
        ),

        actions: [
          TextButton(
            onPressed: _saveNote,
            child: Text(
              'Save',
              style: TextStyle(
                color: primaryGreen,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),

          const SizedBox(width: 8),
        ],
      ),

      // ==========================================================
      // BODY
      // ==========================================================

      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),

        children: [
          // ======================================================
          // LINKED EXPENSE
          // ======================================================

          Container(
            padding: const EdgeInsets.all(16),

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
                // =================================================
                // ICON
                // =================================================

                Container(
                  width: 44,
                  height: 44,

                  decoration: const BoxDecoration(
                    color: Color(0xFFD6F5E7),
                    shape: BoxShape.circle,
                  ),

                  child: const Center(
                    child: Icon(
                      Icons.receipt_long_outlined,
                      color: Color(0xFF006C4C),
                      size: 22,
                    ),
                  ),
                ),

                const SizedBox(width: 14),

                // =================================================
                // DETAILS
                // =================================================

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      const Text(
                        'LINKED EXPENSE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF88968F),
                          letterSpacing: 0.5,
                        ),
                      ),

                      const SizedBox(height: 3),

                      Text(
                        widget.linkedExpenseTitle.isEmpty
                            ? 'Expense'
                            : widget.linkedExpenseTitle,

                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF191C1A),
                        ),
                      ),

                      const SizedBox(height: 2),

                      Text(
                        '${widget.linkedExpenseAmount} • ${widget.linkedTripName}',

                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF006C4C),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ======================================================
          // NOTE HEADER
          // ======================================================

          Row(
            mainAxisAlignment:
            MainAxisAlignment.spaceBetween,

            children: [
              _buildFieldHeader('NOTE'),

              Text(
                '$_charCount / $_maxChar',

                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF88968F),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // ======================================================
          // NOTE FIELD
          // ======================================================

          Container(
            padding: const EdgeInsets.all(16),

            height: 190,

            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),

              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),

            child: TextField(
              controller: _noteCtrl,

              maxLength: _maxChar,

              maxLines: null,

              expands: true,

              textAlignVertical:
              TextAlignVertical.top,

              style: const TextStyle(
                fontSize: 14,
                height: 1.45,
                color: Color(0xFF2C3932),
                fontWeight: FontWeight.w500,
              ),

              decoration: const InputDecoration(
                border: InputBorder.none,

                counterText: '',

                contentPadding: EdgeInsets.zero,

                hintText:
                'Add note details here...',
              ),
            ),
          ),

          const SizedBox(height: 28),

          // ======================================================
          // SAVE NOTE
          // ======================================================

          SizedBox(
            height: 52,

            child: ElevatedButton(
              onPressed: _saveNote,

              style: ElevatedButton.styleFrom(
                backgroundColor: primaryDark,

                foregroundColor: Colors.white,

                elevation: 0,

                shape: RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(18),
                ),
              ),

              child: Row(
                mainAxisAlignment:
                MainAxisAlignment.center,

                children: const [
                  Icon(
                    Icons.check,
                    size: 20,
                    color: Colors.white,
                  ),

                  SizedBox(width: 8),

                  Text(
                    'Save Note',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // ======================================================
          // CANCEL
          // ======================================================

          Center(
            child: TextButton(
              onPressed: () {
                Navigator.maybePop(context);
              },

              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF4C5E55),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ============================================================
  // SECTION HEADER
  // ============================================================

  Widget _buildFieldHeader(String title) {
    return Text(
      title,

      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        color: Color(0xFF556E62),
        letterSpacing: 0.5,
      ),
    );
  }
}