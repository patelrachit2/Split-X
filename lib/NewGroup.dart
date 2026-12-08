import 'package:flutter/material.dart';

import 'AddMemberVerificationScreen.dart';
import 'HomeScreen.dart' hide Navigator;
import 'GroupsHubScreen.dart';
import 'NotificationsScreen.dart';
import 'ProfileScreen.dart';

void main() {
  runApp(const NewGroupApp());
}

// ============================================================
// NEW GROUP APP
// ============================================================

class NewGroupApp extends StatelessWidget {
  const NewGroupApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SplitX',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF1F7F4),
      ),
      home: const NewGroup(),
    );
  }
}

// ============================================================
// NEW GROUP SCREEN
// ============================================================

class NewGroup extends StatefulWidget {
  const NewGroup({super.key});

  @override
  State<NewGroup> createState() => _NewGroupState();
}

class _NewGroupState extends State<NewGroup> {
  // ============================================================
  // COLORS
  // ============================================================

  static const Color primaryDark = Color(0xFF155D50);
  static const Color primaryGreen = Color(0xFF31B79A);
  static const Color backgroundColor = Color(0xFFF7FAF9);
  static const Color textDark = Color(0xFF1B2724);
  static const Color textGrey = Color(0xFF71807C);

  // ============================================================
  // CONTROLLERS
  // ============================================================

  final TextEditingController _groupNameController = TextEditingController();

  final TextEditingController _descriptionController = TextEditingController();

  // ============================================================
  // MEMBERS
  //
  // IMPORTANT:
  // This list is ONLY for members who are actually joined.
  //
  // Invited users must NOT be added here just because an invite
  // code was generated.
  // ============================================================

  final List<String> _members = [];

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _groupNameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // ============================================================
  // ADD MEMBER
  // ============================================================
  //
  // IMPORTANT:
  //
  // AddMemberVerificationScreen only generates/sends the invite
  // code.
  //
  // It does NOT confirm that the invited person has joined.
  //
  // Therefore we intentionally IGNORE the result returned from
  // AddMemberVerificationScreen.
  //
  // The invited user will actually become a member later after
  // entering the invite/OTP code through the Join Group flow.
  // ============================================================

  Future<void> _addMember() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AddMemberVerificationScreen(),
      ),
    );

    if (!mounted) return;

    // ==========================================================
    // IMPORTANT
    // ==========================================================
    //
    // Do NOT add returned email to _members here.
    //
    // No:
    // _members.add(email)
    //
    // No:
    // members.invite
    //
    // No:
    // groups.join
    //
    // No automatic member creation.
    //
    // The invited user must join separately using the invite code.
    // ==========================================================
  }

  // ============================================================
  // REMOVE MEMBER
  // ============================================================

  void _removeMember(int index) {
    setState(() {
      _members.removeAt(index);
    });
  }

  // ============================================================
  // CREATE GROUP
  // ============================================================

  void _createGroup() {
    final String groupName = _groupNameController.text.trim();

    if (groupName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a group name.")),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("$groupName created successfully!"),
        backgroundColor: primaryDark,
      ),
    );

    Navigator.pop(context);
  }

  // ============================================================
  // HOME
  // ============================================================

  void _goToHome() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HomeScreen()),
    );
  }

  // ============================================================
  // GROUPS
  // ============================================================

  void _goToGroups() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const GroupsHubScreen()),
    );
  }

  // ============================================================
  // ACTIVITY
  // ============================================================

  void _goToActivity() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const NotificationsScreen()),
    );
  }

  // ============================================================
  // PROFILE
  // ============================================================

  void _goToProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProfileScreen()),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      // ========================================================
      // APP BAR
      // ========================================================
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,

        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: CircleAvatar(
            backgroundColor: Colors.white,
            child: IconButton(
              icon: const Icon(
                Icons.arrow_back,
                color: Colors.black87,
                size: 20,
              ),
              onPressed: () {
                Navigator.pop(context);
              },
            ),
          ),
        ),

        title: const Text(
          "New Group",
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      // ========================================================
      // BODY
      // ========================================================
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==================================================
              // HEADER CARD
              // ==================================================
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 58,
                      width: 58,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: const Icon(
                        Icons.groups_rounded,
                        color: primaryGreen,
                        size: 30,
                      ),
                    ),

                    const SizedBox(height: 15),

                    const Text(
                      "Create a New Group",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),

                    const SizedBox(height: 5),

                    const Text(
                      "Create a group and invite your friends to split expenses together.",
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // ==================================================
              // GROUP DETAILS
              // ==================================================
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Group Details",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),

                    const SizedBox(height: 16),

                    const Text(
                      "Group Name",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),

                    const SizedBox(height: 8),

                    TextField(
                      controller: _groupNameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        hintText: "e.g. Goa Roadtrip",
                        prefixIcon: const Icon(
                          Icons.groups_outlined,
                          color: primaryGreen,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAF9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8E5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: primaryGreen,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    const Text(
                      "Description",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),

                    const SizedBox(height: 8),

                    TextField(
                      controller: _descriptionController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: "What is this group for?",
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(bottom: 40),
                          child: Icon(
                            Icons.description_outlined,
                            color: primaryGreen,
                          ),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAF9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8E5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: primaryGreen,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // ==================================================
              // MEMBERS CARD
              // ==================================================
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ==================================================
                    // MEMBERS HEADER
                    // ==================================================
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Group Members",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                "Invite people to your group",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            "${_members.length} Members",
                            style: const TextStyle(
                              color: primaryGreen,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // ==================================================
                    // ADD MEMBER
                    // ==================================================
                    InkWell(
                      onTap: _addMember,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4FAF7),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFBFE0CE)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              height: 40,
                              width: 40,
                              decoration: BoxDecoration(
                                color: primaryGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.add,
                                color: Colors.white,
                                size: 23,
                              ),
                            ),

                            const SizedBox(width: 12),

                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Add Member",
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    "Verify member using email & OTP",
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Color(0xFF64748B),
                              size: 23,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ==================================================
                    // ACTUAL JOINED MEMBERS ONLY
                    // ==================================================
                    if (_members.isNotEmpty) ...[
                      const SizedBox(height: 18),

                      const Text(
                        "Joined Members",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),

                      const SizedBox(height: 10),

                      ...List.generate(_members.length, (index) {
                        final email = _members[index];

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAF9),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Container(
                                height: 38,
                                width: 38,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE0F2EA),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.person_outline,
                                  color: primaryGreen,
                                  size: 21,
                                ),
                              ),

                              const SizedBox(width: 10),

                              Expanded(
                                child: Text(
                                  email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                              ),

                              const Icon(
                                Icons.verified_rounded,
                                color: primaryGreen,
                                size: 19,
                              ),

                              const SizedBox(width: 4),

                              IconButton(
                                onPressed: () {
                                  _removeMember(index);
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 19,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ==================================================
              // CREATE GROUP BUTTON
              // ==================================================
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _createGroup,
                  icon: const Icon(Icons.check, color: Colors.white),
                  label: const Text(
                    "Create Group",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),

      // ========================================================
      // FOOTER
      // ========================================================
      bottomNavigationBar: BottomAppBar(
        color: Colors.white,
        elevation: 10,
        height: 72,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(
              onPressed: _goToHome,
              icon: const Icon(Icons.home_outlined, size: 27, color: textGrey),
            ),

            IconButton(
              onPressed: _goToGroups,
              icon: const Icon(
                Icons.groups_rounded,
                size: 28,
                color: primaryDark,
              ),
            ),

            const SizedBox(width: 48),

            IconButton(
              onPressed: _goToActivity,
              icon: const Icon(
                Icons.receipt_long_outlined,
                size: 27,
                color: textGrey,
              ),
            ),

            IconButton(
              onPressed: _goToProfile,
              icon: const Icon(
                Icons.person_outline_rounded,
                size: 27,
                color: textGrey,
              ),
            ),
          ],
        ),
      ),

      // ========================================================
      // CENTER +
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
          onPressed: () {},
          child: const Icon(Icons.add, size: 32, color: Colors.white),
        ),
      ),
    );
  }
}
