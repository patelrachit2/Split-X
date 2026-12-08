import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:splitx/AddNoteScreen.dart';
import 'package:splitx/ExpenseDetailsScreen.dart';
import 'package:splitx/models/expense_models.dart';
import 'package:splitx/services/splitx_repository.dart';
// ============================================================
// MEMBER SPLIT ITEM
// ============================================================

class MemberSplitItem {
  final String name;
  final String avatarUrl;
  final String subtitle;
  final String userId;
  final String email;

  double amount;
  double splitValue;

  MemberSplitItem({
    required this.name,
    required this.avatarUrl,
    required this.subtitle,
    this.userId = '',
    this.email = '',
    this.amount = 0,
    this.splitValue = 1,
  });
}

// ============================================================
// ADD EXPENSE SCREEN
// ============================================================

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    this.groupId,
    this.groupName,
  });

  final String? groupId;
  final String? groupName;

  @override
  State<AddExpenseScreen> createState() =>
      _AddExpenseScreenState();
}

class _AddExpenseScreenState
    extends State<AddExpenseScreen> {
  // ============================================================
  // CONTROLLERS
  // ============================================================

  final TextEditingController _amountCtrl =
  TextEditingController();

  final TextEditingController _titleCtrl =
  TextEditingController();

  // ============================================================
  // COLORS
  // ============================================================

  final Color surfaceBg =
  const Color(0xFFF4FAF6);

  final Color primaryGreen =
  const Color(0xFF006C4C);

  final Color darkGreen =
  const Color(0xFF004D36);

  // ============================================================
  // CATEGORY
  // ============================================================

  String selectedCategory = 'Dining';

  final List<String> categories = [
    'Dining',
    'Groceries',
    'Stay',
    'Travel',
    'Other',
  ];

  // ============================================================
  // NOTE
  // ============================================================

  String? attachedNote;

  // ============================================================
  // RECEIPTS
  // ============================================================

  final ImagePicker _picker = ImagePicker();

  final List<XFile> receiptFiles = [];

  final List<Uint8List> receiptBytes = [];

  // ============================================================
  // MEMBERS
  // ============================================================

  late List<MemberSplitItem> members;

  // ============================================================
  // GROUP
  // ============================================================

  String? _selectedGroupId;
  String? _selectedGroupName;

  bool _saving = false;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    members = [];

    _selectedGroupId = widget.groupId;
    _selectedGroupName = widget.groupName;

    _loadGroupData();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _calculateSplit();
    });
  }

  // ============================================================
  // LOAD GROUP + MEMBERS
  // ============================================================

  Future<void> _loadGroupData() async {
    try {
      final result =
      await SplitXRepository.instance.call(
        'groups.list',
      );

      final groups =
      (result['groups'] as List? ?? [])
          .map(
            (e) => Map<String, dynamic>.from(
          e as Map,
        ),
      )
          .toList();

      if (groups.isEmpty) {
        throw Exception(
          'Create a group before adding an expense.',
        );
      }

      final selected = groups.firstWhere(
            (g) =>
        g['id'].toString() ==
            _selectedGroupId,
        orElse: () => groups.first,
      );

      final memberResult =
      await SplitXRepository.instance.call(
        'members.list',
        {
          'groupId': selected['id'],
        },
      );

      final seenMemberIds = <String>{};
      final seenMemberEmails = <String>{};
      final loadedMembers =
      (memberResult['members'] as List? ?? [])
          .map((raw) {
        final m =
        Map<String, dynamic>.from(
          raw as Map,
        );

        return MemberSplitItem(
          name:
          m['name']?.toString() ??
              m['email']?.toString() ??
              'Unknown',
          avatarUrl: '',
          subtitle:
          m['email']?.toString() ?? '',
          userId:
          m['userId']?.toString() ??
              m['id']?.toString() ??
              '',
          email:
          m['email']?.toString() ?? '',
        );
      }).where((member) {
        final memberId = member.userId.trim();
        final memberEmail = member.email.trim().toLowerCase();

        // Older member records can contain duplicate rows for the same
        // account. Count each person once so extra rows do not skew splits.
        if (memberId.isEmpty && memberEmail.isEmpty) return false;
        if ((memberId.isNotEmpty && seenMemberIds.contains(memberId)) ||
            (memberEmail.isNotEmpty &&
                seenMemberEmails.contains(memberEmail))) {
          return false;
        }

        if (memberId.isNotEmpty) seenMemberIds.add(memberId);
        if (memberEmail.isNotEmpty) seenMemberEmails.add(memberEmail);
        return true;
      }).toList();

      if (!mounted) return;

      setState(() {
        _selectedGroupId =
            selected['id'].toString();

        _selectedGroupName =
            selected['name'].toString();

        members = loadedMembers;
      });

      _calculateSplit();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          SnackBar(
            content: Text(
              e.toString(),
            ),
          ),
        );
      }
    }
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();

    super.dispose();
  }

  // ============================================================
  // TOTAL AMOUNT
  // ============================================================

  double get totalAmount {
    return double.tryParse(
      _amountCtrl.text.trim(),
    ) ??
        0;
  }

  // ============================================================
  // AUTOMATIC EQUAL SPLIT
  // ============================================================

  void _calculateSplit() {
    final total = totalAmount;

    if (members.isEmpty) {
      return;
    }

    if (total <= 0) {
      for (final member in members) {
        member.amount = 0;
        member.splitValue = 1;
      }

      if (mounted) {
        setState(() {});
      }

      return;
    }

    final memberCount = members.length;

    final totalPaise =
    (total * 100).round();

    final basePaise =
        totalPaise ~/ memberCount;

    final remainderPaise =
        totalPaise % memberCount;

    for (
    int i = 0;
    i < memberCount;
    i++
    ) {
      int memberPaise = basePaise;

      if (i < remainderPaise) {
        memberPaise += 1;
      }

      members[i].amount =
          memberPaise / 100.0;

      members[i].splitValue = 1;
    }

    if (mounted) {
      setState(() {});
    }
  }

  // ============================================================
  // PICK RECEIPT
  // ============================================================

  Future<void> _pickReceipt() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding:
            const EdgeInsets.all(20),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                const Text(
                  'Add Bill / Receipt',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                // ==================================================
                // CAMERA
                // ==================================================

                ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                    primaryGreen
                        .withOpacity(
                      0.15,
                    ),
                    child: Icon(
                      Icons
                          .camera_alt_outlined,
                      color: darkGreen,
                    ),
                  ),
                  title: const Text(
                    'Take Photo',
                  ),
                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    try {
                      final image =
                      await _picker
                          .pickImage(
                        source:
                        ImageSource
                            .camera,
                        imageQuality: 85,
                      );

                      if (image == null) {
                        return;
                      }

                      final bytes =
                      await image
                          .readAsBytes();

                      if (!mounted) {
                        return;
                      }

                      setState(() {
                        receiptFiles
                            .add(image);

                        receiptBytes
                            .add(bytes);
                      });
                    } catch (e) {
                      if (!mounted) {
                        return;
                      }

                      ScaffoldMessenger
                          .of(context)
                          .showSnackBar(
                        SnackBar(
                          content: Text(
                            'Unable to select image: $e',
                          ),
                        ),
                      );
                    }
                  },
                ),

                // ==================================================
                // GALLERY
                // ==================================================

                ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                    primaryGreen
                        .withOpacity(
                      0.15,
                    ),
                    child: Icon(
                      Icons
                          .photo_library_outlined,
                      color: darkGreen,
                    ),
                  ),
                  title: const Text(
                    'Choose from Gallery',
                  ),
                  subtitle:
                  const Text(
                    'You can select multiple receipts',
                  ),
                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    try {
                      final images =
                      await _picker
                          .pickMultiImage(
                        imageQuality: 85,
                      );

                      if (images.isEmpty) {
                        return;
                      }

                      final List<Uint8List>
                      newBytes = [];

                      for (
                      final image
                      in images
                      ) {
                        newBytes.add(
                          await image
                              .readAsBytes(),
                        );
                      }

                      if (!mounted) {
                        return;
                      }

                      setState(() {
                        receiptFiles
                            .addAll(images);

                        receiptBytes
                            .addAll(
                          newBytes,
                        );
                      });
                    } catch (e) {
                      if (!mounted) {
                        return;
                      }

                      ScaffoldMessenger
                          .of(context)
                          .showSnackBar(
                        SnackBar(
                          content: Text(
                            'Unable to select images: $e',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // REMOVE RECEIPT
  // ============================================================

  void _removeReceipt(int index) {
    if (index < 0 ||
        index >= receiptFiles.length) {
      return;
    }

    setState(() {
      receiptFiles.removeAt(index);

      if (index < receiptBytes.length) {
        receiptBytes.removeAt(index);
      }
    });
  }

  // ============================================================
  // ADD NOTE
  // ============================================================

  Future<void> _addNote() async {
    final result =
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AddNoteScreen(
              initialNote:
              attachedNote,
            ),
      ),
    );

    if (result != null &&
        result is String) {
      setState(() {
        attachedNote = result;
      });
    }
  }

  // ============================================================
  // SAVE EXPENSE
  // ============================================================

  Future<void> _saveExpense() async {
    if (_saving) return;

    final total = totalAmount;

    // ============================================================
    // VALIDATION
    // ============================================================

    if (total <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter a valid amount',
          ),
        ),
      );

      return;
    }

    if (members.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'No active members found in this group',
          ),
        ),
      );

      return;
    }

    if (_selectedGroupId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Group information is missing',
          ),
        ),
      );

      return;
    }

    // ============================================================
    // LATEST SPLIT
    // ============================================================

    _calculateSplit();

    // ============================================================
    // EXPENSE MEMBERS
    // ============================================================

    final expenseMembers =
    members.map((member) {
      return ExpenseMember(
        name: member.name,
        amount: member.amount,
        userId: member.userId,
        email: member.email,
      );
    }).toList();

    setState(() {
      _saving = true;
    });

    try {
      // ============================================================
      // PROFILE
      // ============================================================

      final profile =
      await SplitXRepository.instance
          .call(
        'profile.get',
      );

      final userMap =
      profile['user'] as Map;

      final userId =
      userMap['id'].toString();

      // Receipts are kept locally on this device (no Google Drive upload).
      // We save them after the API returns the actual expense ID.
      final List<String> receiptUrls = <String>[];
      const String receiptUrl = '';

      // ============================================================
      // CREATE EXPENSE
      // ============================================================

      final createResponse = await SplitXRepository.instance.call(
        'expenses.create',
        {
          'groupId': _selectedGroupId,
          'title': _titleCtrl.text.trim().isEmpty
              ? 'Untitled Expense'
              : _titleCtrl.text.trim(),
          'amount': total,
          'category': selectedCategory,
          'paidBy': userId,
          'splitMode': 'Equal',
          'note': attachedNote ?? '',
          'receiptUrl': receiptUrl,
          'splits': members.map((member) {
            return {
              'userId': member.userId,
              'email': member.email,
              'amount': member.amount,
              'weight': 1,
            };
          }).toList(),
        },
      );

      final dynamic createdExpense =
          createResponse['expense'] ??
              (createResponse['data'] is Map
                  ? (createResponse['data'] as Map)['expense']
                  : null);
      final Map<String, dynamic> createdMap = createdExpense is Map
          ? Map<String, dynamic>.from(createdExpense)
          : <String, dynamic>{};
      final dynamic rawId =
          createdMap['id'] ??
              createdMap['expenseId'] ??
              createdMap['expenseID'] ??
              createResponse['expenseId'] ??
              createResponse['id'] ??
              (createResponse['data'] is Map
                  ? ((createResponse['data'] as Map)['id'] ??
                  (createResponse['data'] as Map)['expenseId'])
                  : null);
      final String createdExpenseId = rawId?.toString().trim() ?? '';

      if (createdExpenseId.trim().isEmpty) {
        throw Exception(
          'Expense was created, but the API did not return its expense ID.',
        );
      }

      // Persist the picked receipt bytes under this expense's real ID.
      final prefs = await SharedPreferences.getInstance();
      final localReceiptData = receiptBytes
          .map((bytes) => base64Encode(bytes))
          .toList();
      await prefs.setString(
        'splitx_local_receipts_$createdExpenseId',
        jsonEncode(localReceiptData),
      );

      if (!mounted) {
        return;
      }

      // ============================================================
      // EXPENSE DETAILS
      // ============================================================

      final expense =
      ExpenseData(
        title:
        _titleCtrl.text
            .trim()
            .isEmpty
            ? 'Untitled Expense'
            : _titleCtrl.text
            .trim(),

        amount: total,

        category:
        selectedCategory,

        payer: 'You',

        splitMode:
        'Equal',

        tripName:
        _selectedGroupName ??
            '',

        note:
        attachedNote,

        // Local base64 images display immediately and remain available on reopen.
        receipts: const [],
        receiptUrls: const [],
        localReceiptBase64: localReceiptData,
        expenseId: createdExpenseId,
        groupId: _selectedGroupId!,
        paidByUserId: userId,

        members: expenseMembers,
        dateTime: DateTime.now(),
      );

      // ============================================================
      // OPEN EXPENSE DETAILS
      // ============================================================

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ExpenseDetailsScreen(
                expense:
                expense,
              ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
            context)
            .showSnackBar(
          SnackBar(
            content: Text(
              e.toString(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  String _receiptMimeType(String fileName) {
    final name = fileName.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    if (name.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  // ============================================================
  // CATEGORY ICON
  // ============================================================

  IconData _categoryIcon(
      String category) {
    switch (category) {
      case 'Dining':
        return Icons
            .restaurant_outlined;

      case 'Groceries':
        return Icons
            .shopping_cart_outlined;

      case 'Stay':
        return Icons
            .hotel_outlined;

      case 'Travel':
        return Icons
            .directions_car_outlined;

      case 'Other':
        return Icons
            .more_horiz;

      default:
        return Icons
            .receipt_long_outlined;
    }
  }

  // ============================================================
  // RECEIPT SECTION
  // ============================================================

  Widget _buildReceiptSection() {
    return GestureDetector(
      onTap: _pickReceipt,
      child: Container(
        width: double.infinity,
        padding:
        const EdgeInsets.all(16),
        decoration:
        BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(
            16,
          ),
        ),
        child: Column(
          children: [
            // ==================================================
            // HEADER
            // ==================================================

            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration:
                  BoxDecoration(
                    color: primaryGreen
                        .withOpacity(
                      0.12,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      12,
                    ),
                  ),
                  child: Icon(
                    receiptFiles.isEmpty
                        ? Icons
                        .add_a_photo_outlined
                        : Icons
                        .receipt_long_outlined,
                    color:
                    darkGreen,
                  ),
                ),

                const SizedBox(
                  width: 13,
                ),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Text(
                        receiptFiles
                            .isEmpty
                            ? 'Add Bill / Receipt'
                            : '${receiptFiles.length} Receipts Added',
                        style:
                        const TextStyle(
                          fontSize: 15,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),

                      const SizedBox(
                        height: 3,
                      ),

                      Text(
                        receiptFiles
                            .isEmpty
                            ? 'Take a photo or choose from gallery'
                            : 'Tap to add more receipts',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors
                              .grey
                              .shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                const Icon(
                  Icons
                      .chevron_right,
                  color:
                  Colors.grey,
                ),
              ],
            ),

            // ==================================================
            // RECEIPT PREVIEWS
            // ==================================================

            if (receiptBytes
                .isNotEmpty) ...[
              const SizedBox(
                height: 14,
              ),

              SizedBox(
                height: 90,
                child:
                ListView.separated(
                  scrollDirection:
                  Axis.horizontal,
                  itemCount:
                  receiptBytes
                      .length,
                  separatorBuilder:
                      (_, __) =>
                  const SizedBox(
                    width: 10,
                  ),
                  itemBuilder:
                      (
                      context,
                      index,
                      ) {
                    return Stack(
                      clipBehavior:
                      Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius:
                          BorderRadius
                              .circular(
                            12,
                          ),
                          child:
                          Image.memory(
                            receiptBytes[
                            index],
                            width: 90,
                            height: 90,
                            fit: BoxFit
                                .cover,
                          ),
                        ),

                        // DELETE
                        Positioned(
                          top: -5,
                          right: -5,
                          child:
                          GestureDetector(
                            onTap: () {
                              _removeReceipt(
                                index,
                              );
                            },
                            child:
                            Container(
                              width: 25,
                              height: 25,
                              decoration:
                              const BoxDecoration(
                                color: Colors
                                    .black87,
                                shape:
                                BoxShape
                                    .circle,
                              ),
                              child:
                              const Icon(
                                Icons.close,
                                color:
                                Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // NOTE SECTION
  // ============================================================

  Widget _buildNoteSection() {
    return GestureDetector(
      onTap: _addNote,
      child: Container(
        width: double.infinity,
        padding:
        const EdgeInsets.all(16),
        decoration:
        BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(
            16,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration:
              BoxDecoration(
                color: primaryGreen
                    .withOpacity(
                  0.12,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  12,
                ),
              ),
              child: Icon(
                Icons
                    .note_alt_outlined,
                color:
                darkGreen,
              ),
            ),

            const SizedBox(
              width: 13,
            ),

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,
                children: [
                  Text(
                    attachedNote == null
                        ? 'Add Note'
                        : 'Note Added',
                    style:
                    const TextStyle(
                      fontSize: 15,
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),

                  const SizedBox(
                    height: 3,
                  ),

                  Text(
                    attachedNote == null
                        ? 'Add any additional details'
                        : attachedNote!,
                    maxLines: 2,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors
                          .grey
                          .shade600,
                    ),
                  ),
                ],
              ),
            ),

            const Icon(
              Icons.chevron_right,
              color:
              Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
      BuildContext context) {
    return Scaffold(
      backgroundColor:
      surfaceBg,

      // ==========================================================
      // APP BAR
      // ==========================================================

      appBar: AppBar(
        toolbarHeight: 82,
        backgroundColor:
        surfaceBg,
        elevation: 0,
        surfaceTintColor:
        Colors.transparent,
        automaticallyImplyLeading:
        false,
        leadingWidth: 92,

        leading: Padding(
          padding:
          const EdgeInsets.only(
            left: 10,
          ),
          child: Center(
            child: Container(
              width: 72,
              height: 72,
              decoration:
              BoxDecoration(
                shape:
                BoxShape.circle,
                color:
                const Color(
                  0xFFE8FAF2,
                ),
                border:
                Border.all(
                  color:
                  const Color(
                    0xFFD2EDE1,
                  ),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors
                        .black
                        .withOpacity(
                      0.06,
                    ),
                    blurRadius: 5,
                    offset:
                    const Offset(
                      0,
                      2,
                    ),
                  ),
                ],
              ),
              clipBehavior:
              Clip.antiAlias,
              child: Padding(
                padding:
                const EdgeInsets
                    .all(7),
                child:
                Image.asset(
                  'assets/images/logo.jpeg',
                  fit: BoxFit.contain,
                  errorBuilder:
                      (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return Icon(
                      Icons
                          .compare_arrows_rounded,
                      color:
                      darkGreen,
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
              style:
              TextStyle(
                fontWeight:
                FontWeight.w700,
                fontSize: 19,
                color:
                Color(0xFF191C1A),
              ),
            ),

            const SizedBox(
              width: 8,
            ),

            Container(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 7,
                vertical: 2,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0x1F006C4C,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  6,
                ),
              ),
              child: Text(
                'Add Expense',
                style: TextStyle(
                  color:
                  primaryGreen,
                  fontSize: 11,
                  fontWeight:
                  FontWeight
                      .bold,
                ),
              ),
            ),
          ],
        ),

        actions: [
          IconButton(
            icon: const Icon(
              Icons
                  .close_rounded,
              color:
              Color(0xFF191C1A),
              size: 24,
            ),
            onPressed: () {
              Navigator.pop(
                context,
              );
            },
          ),

          const SizedBox(
            width: 8,
          ),
        ],
      ),

      // ==========================================================
      // BODY
      // ==========================================================

      body: SafeArea(
        child:
        SingleChildScrollView(
          padding:
          const EdgeInsets
              .fromLTRB(
            16,
            8,
            16,
            30,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment
                .start,
            children: [
              const SizedBox(
                height: 10,
              ),

              // ==================================================
              // EXPENSE TITLE
              // ==================================================

              const Text(
                'Expense Title',
                style:
                TextStyle(
                  fontSize: 14,
                  fontWeight:
                  FontWeight
                      .w700,
                  color:
                  Color(
                    0xFF303633,
                  ),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              TextField(
                controller:
                _titleCtrl,
                decoration:
                InputDecoration(
                  hintText:
                  'Enter expense title',
                  filled: true,
                  fillColor:
                  Colors.white,
                  prefixIcon:
                  const Icon(
                    Icons
                        .receipt_long_outlined,
                  ),
                  border:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius
                        .circular(
                      14,
                    ),
                    borderSide:
                    BorderSide
                        .none,
                  ),
                ),
              ),

              const SizedBox(
                height: 20,
              ),

              // ==================================================
              // AMOUNT
              // ==================================================

              const Text(
                'Amount',
                style:
                TextStyle(
                  fontSize: 14,
                  fontWeight:
                  FontWeight
                      .w700,
                  color:
                  Color(
                    0xFF303633,
                  ),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              TextField(
                controller:
                _amountCtrl,
                keyboardType:
                const TextInputType
                    .numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) {
                  _calculateSplit();
                },
                decoration:
                InputDecoration(
                  prefixIcon:
                  const Icon(
                    Icons
                        .currency_rupee,
                  ),
                  hintText: '0.00',
                  filled: true,
                  fillColor:
                  Colors.white,
                  border:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius
                        .circular(
                      14,
                    ),
                    borderSide:
                    BorderSide
                        .none,
                  ),
                ),
              ),

              const SizedBox(
                height: 22,
              ),

              // ==================================================
              // CATEGORY
              // ==================================================

              const Text(
                'Category',
                style:
                TextStyle(
                  fontSize: 14,
                  fontWeight:
                  FontWeight
                      .w700,
                  color:
                  Color(
                    0xFF303633,
                  ),
                ),
              ),

              const SizedBox(
                height: 10,
              ),

              SingleChildScrollView(
                scrollDirection:
                Axis.horizontal,
                child: Row(
                  children:
                  categories
                      .map(
                        (category) {
                      final selected =
                          selectedCategory ==
                              category;

                      return Padding(
                        padding:
                        const EdgeInsets
                            .only(
                          right: 8,
                        ),
                        child:
                        ChoiceChip(
                          label:
                          Row(
                            mainAxisSize:
                            MainAxisSize
                                .min,
                            children: [
                              Icon(
                                _categoryIcon(
                                  category,
                                ),
                                size:
                                17,
                                color: selected
                                    ? Colors
                                    .white
                                    : darkGreen,
                              ),
                              const SizedBox(
                                width:
                                5,
                              ),
                              Text(
                                category,
                              ),
                            ],
                          ),
                          selected:
                          selected,
                          selectedColor:
                          primaryGreen,
                          backgroundColor:
                          Colors.white,
                          labelStyle:
                          TextStyle(
                            color: selected
                                ? Colors
                                .white
                                : const Color(
                              0xFF303633,
                            ),
                            fontWeight:
                            FontWeight
                                .w600,
                          ),
                          onSelected:
                              (_) {
                            setState(
                                  () {
                                selectedCategory =
                                    category;
                              },
                            );
                          },
                        ),
                      );
                    },
                  ).toList(),
                ),
              ),

              const SizedBox(
                height: 24,
              ),

              // ==================================================
              // MEMBERS
              // ==================================================

              const Text(
                'Members',
                style:
                TextStyle(
                  fontSize: 14,
                  fontWeight:
                  FontWeight
                      .w700,
                  color:
                  Color(
                    0xFF303633,
                  ),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              Container(
                decoration:
                BoxDecoration(
                  color:
                  Colors.white,
                  borderRadius:
                  BorderRadius
                      .circular(
                    18,
                  ),
                ),
                child: members
                    .isEmpty
                    ? const Padding(
                  padding:
                  EdgeInsets
                      .all(
                    20,
                  ),
                  child:
                  Center(
                    child:
                    Text(
                      'Loading members...',
                      style:
                      TextStyle(
                        color:
                        Colors.grey,
                      ),
                    ),
                  ),
                )
                    : Column(
                  children:
                  List.generate(
                    members
                        .length,
                        (index) {
                      final member =
                      members[
                      index];

                      return Column(
                        children: [
                          Material(
                            color: Colors
                                .transparent,
                            borderRadius:
                            BorderRadius.circular(
                              18,
                            ),
                            child:
                            ListTile(
                              contentPadding:
                              const EdgeInsets.symmetric(
                                horizontal:
                                15,
                                vertical:
                                4,
                              ),
                              leading:
                              CircleAvatar(
                                radius:
                                21,
                                backgroundColor:
                                const Color(
                                  0xFFE2F7ED,
                                ),
                                child:
                                Text(
                                  member.name.isNotEmpty
                                      ? member.name[0].toUpperCase()
                                      : '?',
                                  style:
                                  TextStyle(
                                    color:
                                    darkGreen,
                                    fontWeight:
                                    FontWeight.w800,
                                  ),
                                ),
                              ),
                              title:
                              Text(
                                member.name,
                                style:
                                const TextStyle(
                                  fontWeight:
                                  FontWeight.w700,
                                  fontSize:
                                  14,
                                ),
                              ),
                              subtitle:
                              Text(
                                member.subtitle,
                                style:
                                TextStyle(
                                  color:
                                  Colors.grey.shade600,
                                  fontSize:
                                  12,
                                ),
                              ),
                              trailing:
                              Text(
                                '₹${member.amount.toStringAsFixed(2)}',
                                style:
                                TextStyle(
                                  fontSize:
                                  14,
                                  fontWeight:
                                  FontWeight.w800,
                                  color:
                                  darkGreen,
                                ),
                              ),
                            ),
                          ),

                          if (index !=
                              members.length -
                                  1)
                            Divider(
                              height:
                              1,
                              color: Colors
                                  .grey
                                  .shade200,
                              indent:
                              70,
                              endIndent:
                              15,
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              // ==================================================
              // AUTOMATIC SPLIT INFO
              // ==================================================

              if (members
                  .isNotEmpty)
                Container(
                  width:
                  double.infinity,
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFE8F7EF,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      12,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons
                            .call_split_rounded,
                        size: 18,
                        color:
                        darkGreen,
                      ),

                      const SizedBox(
                        width: 8,
                      ),

                      Expanded(
                        child: Text(
                          'Split equally among all ${members.length} members',
                          style:
                          TextStyle(
                            fontSize: 12,
                            fontWeight:
                            FontWeight
                                .w700,
                            color:
                            darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(
                height: 20,
              ),

              // ==================================================
              // MULTIPLE RECEIPTS
              // ==================================================

              _buildReceiptSection(),

              const SizedBox(
                height: 12,
              ),

              // ==================================================
              // ADD NOTE
              // ==================================================

              _buildNoteSection(),

              const SizedBox(
                height: 28,
              ),

              // ==================================================
              // SAVE EXPENSE
              // ==================================================

              SizedBox(
                width:
                double.infinity,
                height: 55,
                child:
                ElevatedButton(
                  onPressed:
                  _saving
                      ? null
                      : _saveExpense,
                  style:
                  ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    darkGreen,
                    foregroundColor:
                    Colors.white,
                    elevation: 0,
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        16,
                      ),
                    ),
                  ),
                  child: Text(
                    _saving
                        ? 'Saving…'
                        : 'Save Expense',
                    style:
                    const TextStyle(
                      fontSize: 16,
                      fontWeight:
                      FontWeight
                          .w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
