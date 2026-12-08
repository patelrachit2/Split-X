import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:splitx/services/splitx_repository.dart';

class AddMemberVerificationScreen extends StatefulWidget {
  final String groupName;
  final String? groupId;

  const AddMemberVerificationScreen({
    super.key,
    this.groupName = '',
    this.groupId,
  });

  @override
  State<AddMemberVerificationScreen> createState() =>
      _AddMemberVerificationScreenState();
}

class _AddMemberVerificationScreenState
    extends State<AddMemberVerificationScreen> {
  // ============================================================
  // CONTROLLERS & LISTS
  // ============================================================

  final TextEditingController emailInputController =
  TextEditingController();

  List<String> pendingEmails = <String>[];

  String? generatedCode;

  bool codeSent = false;
  bool codeVisible = false;
  bool isSending = false;

  // ============================================================
  // COLORS
  // ============================================================

  static const Color primaryGreen = Color(0xFF006C4C);
  static const Color darkGreen = Color(0xFF004D36);
  static const Color lightGreen = Color(0xFFE8FAF2);
  static const Color surfaceBg = Color(0xFFF4FAF6);
  static const Color greyText = Color(0xFF6B7280);
  static const Color borderColor = Color(0xFFD2EDE1);

  @override
  void dispose() {
    emailInputController.dispose();
    super.dispose();
  }

  // ============================================================
  // ADD EMAIL TO CHIP LIST
  // ============================================================

  void _addEmailToList(String value) {
    final cleaned = value.trim().replaceAll(',', '');

    final emailRegex = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (cleaned.isNotEmpty && emailRegex.hasMatch(cleaned)) {
      if (!pendingEmails.contains(cleaned)) {
        setState(() {
          pendingEmails.add(cleaned);
          emailInputController.clear();
        });
      } else {
        _showMessage(
          'Email already added.',
          isError: true,
        );
      }
    }
  }

  // ============================================================
  // SEND CODE TO ALL PENDING EMAILS
  // ============================================================
  //
  // IMPORTANT:
  //
  // members.invite is called ONLY here.
  //
  // This sends the invitation/code.
  //
  // It does NOT mean the invited user has joined the group.
  // ============================================================

  Future<void> _sendCodeToAll() async {
    FocusScope.of(context).unfocus();

    if (pendingEmails.isEmpty) {
      _showMessage(
        'Please add at least one email address.',
        isError: true,
      );
      return;
    }

    if (widget.groupId == null || widget.groupId!.isEmpty) {
      _showMessage(
        'Open invitations from a saved group.',
        isError: true,
      );
      return;
    }

    setState(() {
      isSending = true;
    });

    try {
      for (final email in pendingEmails) {
        final result =
        await SplitXRepository.instance.call(
          'members.invite',
          {
            'groupId': widget.groupId,
            'email': email,
          },
        );

        generatedCode ??=
            result['inviteCode']?.toString();
      }

      if (!mounted) return;

      setState(() {
        codeSent = true;
        codeVisible = true;
        isSending = false;
      });

      _showMessage(
        'Invite code sent to all ${pendingEmails.length} emails!',
        isError: false,
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isSending = false;
      });

      _showMessage(
        error.toString(),
        isError: true,
      );
    }
  }

  // ============================================================
  // TOGGLE CODE VISIBILITY
  // ============================================================

  void _toggleCodeVisibility() {
    setState(() {
      codeVisible = !codeVisible;
    });
  }

  // ============================================================
  // COPY CODE
  // ============================================================

  Future<void> _copyCode() async {
    if (generatedCode == null) return;

    await Clipboard.setData(
      ClipboardData(text: generatedCode!),
    );

    _showMessage(
      'Code copied.',
      isError: false,
    );
  }

  // ============================================================
  // DONE
  // ============================================================
  //
  // VERY IMPORTANT:
  //
  // Done does NOT:
  // - call members.invite
  // - call groups.join
  // - add a member
  // - confirm a member
  // - create a Members row
  //
  // It ONLY closes this screen.
  //
  // The invited user must later join the group using the
  // invite/OTP code.
  // ============================================================

  void _finishAddingMembers() {
    Navigator.pop(context);
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void _showMessage(
      String message, {
        required bool isError,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor:
          isError ? Colors.red.shade600 : darkGreen,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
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

      appBar: AppBar(
        elevation: 0,
        backgroundColor: surfaceBg,
        surfaceTintColor: Colors.transparent,

        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: darkGreen,
            size: 21,
          ),
          onPressed: () => Navigator.pop(context),
        ),

        title: const Text(
          'Add Group Member',
          style: TextStyle(
            color: darkGreen,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),

        centerTitle: true,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            18,
            18,
            18,
            30,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _buildGroupHeader(),

              const SizedBox(height: 18),

              _buildMultiEmailCard(),

              const SizedBox(height: 18),

              if (codeSent) ...[
                _buildCodeCard(),

                const SizedBox(height: 18),

                // ==================================================
                // DONE BUTTON
                // ==================================================
                //
                // Directly shown after code is sent.
                // No Confirm Members step.
                // ==================================================

                _buildFinishButton(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // GROUP HEADER
  // ============================================================

  Widget _buildGroupHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 54,
            width: 54,
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius:
              BorderRadius.circular(16),
            ),
            child: const Center(
              child: Text(
                '👥',
                style: TextStyle(fontSize: 27),
              ),
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Text(
                  'Group',
                  style: TextStyle(
                    color: greyText,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  widget.groupName,
                  style: const TextStyle(
                    color: darkGreen,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  '${pendingEmails.length} invitation${pendingEmails.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    color: greyText,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MULTI EMAIL CHIP INPUT CARD
  // ============================================================

  Widget _buildMultiEmailCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius:
                  BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.group_add_outlined,
                  color: primaryGreen,
                  size: 23,
                ),
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add people and groups',
                      style: TextStyle(
                        color: darkGreen,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    SizedBox(height: 3),

                    Text(
                      'Type multiple emails and press enter or comma',
                      style: TextStyle(
                        color: greyText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FBFA),
              borderRadius:
              BorderRadius.circular(13),
              border: Border.all(
                color: borderColor,
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (pendingEmails.isNotEmpty)
                  ...pendingEmails.map(
                        (email) => Chip(
                      backgroundColor:
                      lightGreen,
                      deleteIconColor:
                      darkGreen,
                      label: Text(
                        email,
                        style:
                        const TextStyle(
                          color: darkGreen,
                          fontSize: 13,
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),
                      onDeleted: () {
                        setState(() {
                          pendingEmails
                              .remove(email);
                        });
                      },
                    ),
                  ),

                ConstrainedBox(
                  constraints:
                  const BoxConstraints(
                    minWidth: 150,
                    maxWidth:
                    double.infinity,
                  ),
                  child: SizedBox(
                    height: 40,
                    child: TextField(
                      controller:
                      emailInputController,
                      keyboardType:
                      TextInputType
                          .emailAddress,

                      onSubmitted:
                          (value) =>
                          _addEmailToList(
                            value,
                          ),

                      onChanged: (value) {
                        if (value.endsWith(',') ||
                            value.endsWith(' ')) {
                          _addEmailToList(
                            value,
                          );
                        } else {
                          setState(() {});
                        }
                      },

                      decoration:
                      InputDecoration(
                        hintText:
                        pendingEmails
                            .isEmpty &&
                            emailInputController
                                .text
                                .isEmpty
                            ? 'Add people, emails...'
                            : '',

                        hintStyle:
                        const TextStyle(
                          color:
                          Color(0xFF9CA3AF),
                          fontSize: 13,
                        ),

                        border:
                        InputBorder.none,

                        contentPadding:
                        const EdgeInsets
                            .symmetric(
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed:
              isSending ||
                  pendingEmails.isEmpty
                  ? null
                  : _sendCodeToAll,

              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                primaryGreen,

                disabledBackgroundColor:
                primaryGreen
                    .withOpacity(0.45),

                foregroundColor:
                Colors.white,

                elevation: 0,

                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                ),
              ),

              child: isSending
                  ? const SizedBox(
                height: 22,
                width: 22,
                child:
                CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
                  : Text(
                'Send Code to ${pendingEmails.isEmpty ? "" : pendingEmails.length} Member(s)',
                style:
                const TextStyle(
                  fontSize: 15,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CODE CARD
  // ============================================================

  Widget _buildCodeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(0.035),
            blurRadius: 12,
            offset:
            const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color:
                  const Color(0xFFFFF7E6),
                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  color:
                  Color(0xFFE7A72C),
                  size: 23,
                ),
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Invite Code Generated',
                      style: TextStyle(
                        color: darkGreen,
                        fontSize: 17,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),

                    SizedBox(height: 3),

                    Text(
                      'Code successfully sent to all entered emails',
                      style: TextStyle(
                        color: greyText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius:
              BorderRadius.circular(13),
              border: Border.all(
                color: primaryGreen
                    .withOpacity(0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.password_rounded,
                  color: primaryGreen,
                  size: 21,
                ),

                const SizedBox(width: 10),

                const Text(
                  'Code:',
                  style: TextStyle(
                    color: darkGreen,
                    fontSize: 13,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    codeVisible
                        ? (generatedCode ??
                        '------')
                        : '******',
                    style:
                    const TextStyle(
                      color: darkGreen,
                      fontSize: 21,
                      letterSpacing: 3,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),

                TextButton.icon(
                  onPressed:
                  _toggleCodeVisibility,

                  icon: Icon(
                    codeVisible
                        ? Icons
                        .visibility_off_outlined
                        : Icons
                        .visibility_outlined,
                    size: 17,
                  ),

                  label: Text(
                    codeVisible
                        ? 'Hide'
                        : 'Show',
                  ),

                  style:
                  TextButton.styleFrom(
                    foregroundColor:
                    darkGreen,
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 4,
                    ),
                  ),
                ),

                TextButton.icon(
                  onPressed:
                  generatedCode == null
                      ? null
                      : _copyCode,

                  icon: const Icon(
                    Icons.copy_outlined,
                    size: 17,
                  ),

                  label:
                  const Text('Copy'),

                  style:
                  TextButton.styleFrom(
                    foregroundColor:
                    darkGreen,
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'This group invite code stays active while the group is active.',
            style: TextStyle(
              color: greyText,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DONE BUTTON
  // ============================================================
  //
  // ONLY Navigator.pop().
  // NO API.
  // ============================================================

  Widget _buildFinishButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: _finishAddingMembers,

        style: ElevatedButton.styleFrom(
          backgroundColor: darkGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(15),
          ),
        ),

        child: const Text(
          'Done',
          style: TextStyle(
            fontSize: 16,
            fontWeight:
            FontWeight.w700,
          ),
        ),
      ),
    );
  }
}