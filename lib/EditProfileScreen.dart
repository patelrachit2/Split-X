import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:splitx/services/splitx_repository.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final Color surfaceBg = const Color(0xFFE8F7F0);
  final Color primaryGreen = const Color(0xFF006C4C);
  final Color darkText = const Color(0xFF17201C);
  final Color secondaryText = const Color(0xFF66736D);

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _handleController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _upiController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  Uint8List? _webImageBytes;
  int _groupCount = 0;
  int _memberCount = 0;

  final String defaultProfileImage =
      'https://images.unsplash.com/photo-1494790108377-be9c29b29330';

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final result = await SplitXRepository.instance.call('profile.get');
      final stats = await SplitXRepository.instance.call('analytics.get');
      final user = Map<String, dynamic>.from(result['user'] as Map);
      final avatar = user['avatar']?.toString() ?? '';
      final groups = (stats['groups'] as List? ?? []).cast<Map>();
      if (!mounted) return;
      setState(() {
        _nameController.text = user['name']?.toString() ?? '';
        _emailController.text = user['email']?.toString() ?? '';
        _phoneController.text = user['phone']?.toString() ?? '';
        _upiController.text = user['upiId']?.toString() ?? '';
        _handleController.text = user['handle']?.toString().isNotEmpty == true
            ? user['handle'].toString()
            : _createHandle(_nameController.text);
        _webImageBytes = avatar.startsWith('data:image/jpeg;base64,')
            ? base64Decode(avatar.split(',').last)
            : null;
        _groupCount = groups.length;
        _memberCount = groups.fold<int>(
          0,
          (n, g) => n + (((g['memberCount'] as num?)?.toInt() ?? 1) - 1),
        );
      });
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  String _createHandle(String name) {
    final handle = name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
        .replaceAll(' ', '');

    if (handle.isEmpty) {
      return '@username';
    }

    return '@$handle';
  }

  // ============================================================
  // IMAGE PICKER
  // ============================================================

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 40,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      setState(() {
        _webImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to select image: $e')));
    }
  }

  // ============================================================
  // PHOTO OPTIONS
  // ============================================================

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 45,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  'Change Profile Photo',
                  style: TextStyle(
                    color: darkText,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: _photoOption(
                        icon: Icons.camera_alt_rounded,
                        title: 'Camera',
                        onTap: () {
                          Navigator.pop(context);
                          _pickImage(ImageSource.camera);
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _photoOption(
                        icon: Icons.photo_library_rounded,
                        title: 'Gallery',
                        onTap: () {
                          Navigator.pop(context);
                          _pickImage(ImageSource.gallery);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _photoOption({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: surfaceBg,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: primaryGreen,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(color: darkText, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // PROFILE IMAGE
  // ============================================================

  Widget _buildProfileImage() {
    if (_webImageBytes != null) {
      return Image.memory(
        _webImageBytes!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }

    return Image.network(
      defaultProfileImage,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) {
        return Container(
          color: primaryGreen.withOpacity(.10),
          child: Icon(Icons.person, size: 60, color: primaryGreen),
        );
      },
    );
  }

  // ============================================================
  // SAVE
  // ============================================================

  Future<void> _saveProfile() async {
    String name = _nameController.text.trim();
    String phone = _phoneController.text.trim();
    String avatar = '';
    if (_webImageBytes != null) {
      avatar = 'data:image/jpeg;base64,${base64Encode(_webImageBytes!)}';
    }

    try {
      await SplitXRepository.instance.call('profile.update', {
        'name': name,
        'handle': _handleController.text.trim().startsWith('@')
            ? _handleController.text.trim()
            : '@${_handleController.text.trim()}',
        'phone': phone,
        'upiId': _upiController.text.trim(),
        if (avatar.isNotEmpty) 'avatar': avatar,
      });
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated successfully!')),
    );

    Navigator.pop(context);
  }

  Widget _buildFieldLabel(String label, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: darkText,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          children: required
              ? const [
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: Colors.red),
                  ),
                ]
              : [],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: TextStyle(color: darkText, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: secondaryText),
        prefixIcon: Icon(icon, color: primaryGreen),
        filled: true,
        fillColor: const Color(0xFFF4FBF7),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primaryGreen.withOpacity(.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primaryGreen, width: 1.5),
        ),
      ),
    );
  }

  Widget _badge(String text, Color bg, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _metricCard(String value, String title, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: surfaceBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: primaryGreen),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      color: darkText,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    title,
                    style: TextStyle(color: secondaryText, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: darkText,
            size: 20,
          ),
        ),
        centerTitle: true,
        title: Text(
          'Edit Profile',
          style: TextStyle(
            color: darkText,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saveProfile,
            child: Text(
              'Save',
              style: TextStyle(
                color: primaryGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          child: Column(
            children: [
              // PROFILE PHOTO
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 116,
                    height: 116,
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(child: _buildProfileImage()),
                  ),

                  Positioned(
                    right: -2,
                    bottom: 3,
                    child: GestureDetector(
                      onTap: _showPhotoOptions,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: primaryGreen,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              GestureDetector(
                onTap: _showPhotoOptions,
                child: Text(
                  'Change Photo',
                  style: TextStyle(
                    color: primaryGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              const SizedBox(height: 5),

              Text(
                'PNG or JPG up to 5MB',
                style: TextStyle(color: secondaryText, fontSize: 11),
              ),

              const SizedBox(height: 25),

              // PERSONAL DETAILS
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.35),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Personal Details',
                      style: TextStyle(
                        color: darkText,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      'Update your personal information',
                      style: TextStyle(color: secondaryText, fontSize: 12),
                    ),

                    const SizedBox(height: 22),

                    _buildFieldLabel('Full Name', required: true),

                    _buildTextField(
                      controller: _nameController,
                      hint: 'Enter your full name',
                      icon: Icons.person_outline_rounded,
                      keyboardType: TextInputType.name,
                    ),

                    const SizedBox(height: 18),

                    _buildFieldLabel('Username / Handle'),

                    _buildTextField(
                      controller: _handleController,
                      hint: '@username',
                      icon: Icons.alternate_email_rounded,
                    ),

                    const SizedBox(height: 18),

                    _buildFieldLabel('Email Address', required: true),

                    _buildTextField(
                      controller: _emailController,
                      hint: 'yourname@gmail.com',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                    ),

                    const SizedBox(height: 8),

                    _badge('✓ Verified', const Color(0xFFE3F6ED), primaryGreen),

                    const SizedBox(height: 18),

                    _buildFieldLabel('Phone Number'),

                    _buildTextField(
                      controller: _phoneController,
                      hint: '+91 XXXXX XXXXX',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                    ),

                    const SizedBox(height: 18),
                    _buildFieldLabel('UPI ID'),
                    _buildTextField(
                      controller: _upiController,
                      hint: 'name@bank',
                      icon: Icons.account_balance_wallet_outlined,
                      keyboardType: TextInputType.emailAddress,
                    ),

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        _badge(
                          'Primary',
                          const Color(0xFFE3F6ED),
                          primaryGreen,
                        ),
                        const SizedBox(width: 7),
                        _badge(
                          'Available',
                          const Color(0xFFEAF5FF),
                          const Color(0xFF2774A8),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              Row(
                children: [
                  _metricCard(
                    '$_groupCount',
                    'Active Groups',
                    Icons.groups_rounded,
                  ),
                  const SizedBox(width: 12),
                  _metricCard(
                    '$_memberCount',
                    'Group Members',
                    Icons.people_outline_rounded,
                  ),
                ],
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _saveProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Save Changes',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Discard Changes',
                  style: TextStyle(color: secondaryText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _handleController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    super.dispose();
  }
}
