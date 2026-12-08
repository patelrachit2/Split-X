import 'package:flutter/material.dart';
import 'package:splitx/services/splitx_repository.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _emailCtrl = TextEditingController();

  final TextEditingController _newPasswordCtrl = TextEditingController();

  final TextEditingController _confirmPasswordCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();

  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  static const Color _green = Color(0xFF31B79A);
  static const Color _darkGreen = Color(0xFF155D50);

  @override
  void dispose() {
    _emailCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF9FFFD), Color(0xFFEAFBF5), Color(0xFFDDF7EF)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                const SizedBox(height: 15),

                // BACK BUTTON
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 15),
                    child: IconButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      icon: const Icon(
                        Icons.arrow_back_ios_new,
                        color: _darkGreen,
                        size: 22,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 15),

                // TITLE
                const Text(
                  'Forgot Password?',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: _darkGreen,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  'Create a new password for your account',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                ),

                const SizedBox(height: 30),

                // CARD
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 22),
                  padding: const EdgeInsets.fromLTRB(18, 28, 18, 28),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.75),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Colors.white, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF62AA98).withOpacity(0.16),
                        blurRadius: 25,
                        spreadRadius: 3,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // EMAIL
                      _emailField(),

                      const SizedBox(height: 14),

                      TextField(
                        controller: _codeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(
                          hint: 'Email verification code',
                          icon: Icons.verified_user_outlined,
                        ),
                      ),

                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _requestResetCode,
                          child: const Text('Send reset code'),
                        ),
                      ),

                      // NEW PASSWORD
                      _newPasswordField(),

                      const SizedBox(height: 14),

                      // CONFIRM PASSWORD
                      _confirmPasswordField(),

                      const SizedBox(height: 22),

                      // CHANGE PASSWORD BUTTON
                      _changePasswordButton(),

                      const SizedBox(height: 20),

                      // BACK TO LOGIN
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                        },
                        child: const Text(
                          'Back to Login',
                          style: TextStyle(
                            color: _darkGreen,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // EMAIL FIELD
  // ============================================================

  Widget _emailField() {
    return TextField(
      controller: _emailCtrl,
      keyboardType: TextInputType.emailAddress,
      decoration: _inputDecoration(hint: 'Email', icon: Icons.person_outline),
    );
  }

  // ============================================================
  // NEW PASSWORD
  // ============================================================

  Widget _newPasswordField() {
    return TextField(
      controller: _newPasswordCtrl,
      obscureText: _obscureNewPassword,
      decoration:
          _inputDecoration(
            hint: 'New Password',
            icon: Icons.lock_outline,
          ).copyWith(
            suffixIcon: IconButton(
              onPressed: () {
                setState(() {
                  _obscureNewPassword = !_obscureNewPassword;
                });
              },
              icon: Icon(
                _obscureNewPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: Colors.grey.shade400,
                size: 21,
              ),
            ),
          ),
    );
  }

  // ============================================================
  // CONFIRM PASSWORD
  // ============================================================

  Widget _confirmPasswordField() {
    return TextField(
      controller: _confirmPasswordCtrl,
      obscureText: _obscureConfirmPassword,
      decoration:
          _inputDecoration(
            hint: 'Confirm Password',
            icon: Icons.lock_outline,
          ).copyWith(
            suffixIcon: IconButton(
              onPressed: () {
                setState(() {
                  _obscureConfirmPassword = !_obscureConfirmPassword;
                });
              },
              icon: Icon(
                _obscureConfirmPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: Colors.grey.shade400,
                size: 21,
              ),
            ),
          ),
    );
  }

  // ============================================================
  // INPUT DECORATION
  // ============================================================

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,

      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 16),

      prefixIcon: Icon(icon, color: Colors.grey.shade400, size: 21),

      filled: true,

      fillColor: const Color(0xFFF1F0F4),

      contentPadding: const EdgeInsets.symmetric(vertical: 17, horizontal: 12),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(35),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(35),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(35),
        borderSide: const BorderSide(color: _green, width: 1.5),
      ),
    );
  }

  // ============================================================
  // CHANGE PASSWORD BUTTON
  // ============================================================

  Widget _changePasswordButton() {
    return Container(
      width: double.infinity,
      height: 57,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3CC0A4), Color(0xFF2EAE92)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(35),
        boxShadow: [
          BoxShadow(
            color: _green.withOpacity(0.35),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(35),
          onTap: _changePassword,
          child: const Center(
            child: Text(
              'Change Password',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CHANGE PASSWORD FUNCTION
  // ============================================================

  Future<void> _changePassword() async {
    final email = _emailCtrl.text.trim();
    final newPassword = _newPasswordCtrl.text.trim();
    final confirmPassword = _confirmPasswordCtrl.text.trim();

    // EMPTY FIELD CHECK
    if (email.isEmpty || newPassword.isEmpty || confirmPassword.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please fill all fields')));
      return;
    }

    // PASSWORD MATCH CHECK
    if (newPassword != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New Password and Confirm Password do not match'),
        ),
      );
      return;
    }

    try {
      await SplitXRepository.instance.call('resetPassword', {
        'email': email,
        'code': _codeCtrl.text.trim(),
        'password': newPassword,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed successfully!')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _requestResetCode() async {
    if (_emailCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your account email first')),
      );
      return;
    }
    try {
      final result = await SplitXRepository.instance.call('forgotPassword', {
        'email': _emailCtrl.text.trim(),
      });
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message']?.toString() ??
                  'If the account exists, a code was sent.',
            ),
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }
}
