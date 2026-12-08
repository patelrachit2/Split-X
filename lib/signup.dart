import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'login.dart';
import 'package:splitx/services/splitx_repository.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  bool _agreeTerms = false;
  bool _submitting = false;
  bool _sendingCode = false;

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl =
  TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();

  static const Color _green = Color(0xFF31B79A);
  static const Color _darkGreen = Color(0xFF155D50);

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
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
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFE6F9F0),
              Color(0xFFF0FBF5),
              Color(0xFFFAFFFD),
            ],
          ),
        ),

        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),

            child: Column(
              children: [
                const SizedBox(height: 15),

                // ==================================================
                // LOGO
                // ==================================================
                _illustration(),

                const SizedBox(height: 4),

                // ==================================================
                // SPLITX
                // ==================================================
                const Text(
                  'SplitX',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: _darkGreen,
                  ),
                ),

                const SizedBox(height: 3),

                // ==================================================
                // TAGLINE
                // ==================================================
                const Text(
                  'Split Smarter. Settle Faster.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF526662),
                    fontWeight: FontWeight.w400,
                  ),
                ),

                const SizedBox(height: 18),

                // ==================================================
                // FORM CARD
                // ==================================================
                _formCard(),

                const SizedBox(height: 25),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // LOGO / ILLUSTRATION
  // ============================================================

  Widget _illustration() {
    return SizedBox(
      width: double.infinity,
      height: 125,

      child: Image.asset(
        'assets/images/logoo.png',
        width: 150,
        height: 125,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
  }

  // ============================================================
  // WHITE FORM CARD
  // ============================================================

  Widget _formCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18),

      padding: const EdgeInsets.fromLTRB(
        22,
        25,
        22,
        24,
      ),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(30),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),

      child: Column(
        children: [
          // ======================================================
          // CREATE YOUR ACCOUNT
          // ======================================================

          const Text(
            'Create Your Account',
            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: _darkGreen,
            ),
          ),

          const SizedBox(height: 22),

          // ======================================================
          // FULL NAME
          // ======================================================

          _inputField(
            controller: _nameCtrl,
            hint: 'Full Name',
            icon: Icons.person_outline,
          ),

          const SizedBox(height: 12),

          // ======================================================
          // EMAIL
          // ======================================================

          _inputField(
            controller: _emailCtrl,
            hint: 'Email Address',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
          ),

          const SizedBox(height: 8),

          // ======================================================
          // EMAIL VERIFICATION CODE
          // ======================================================

          Row(
            children: [
              Expanded(
                child: _inputField(
                  controller: _codeCtrl,
                  hint: 'Email verification code',
                  icon: Icons.verified_user_outlined,
                ),
              ),

              TextButton(
                onPressed: _sendingCode
                    ? null
                    : _requestVerificationCode,

                child: Text(
                  _sendingCode
                      ? 'Sending…'
                      : 'Send code',
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ======================================================
          // PHONE
          // ======================================================

          _inputField(
            controller: _phoneCtrl,
            hint: 'Phone Number',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
          ),

          const SizedBox(height: 12),

          // ======================================================
          // PASSWORD
          // ======================================================

          _passwordField(
            controller: _passwordCtrl,
            hint: 'Password',
            obscure: _obscurePassword,

            onPressed: () {
              setState(() {
                _obscurePassword =
                !_obscurePassword;
              });
            },
          ),

          const SizedBox(height: 12),

          // ======================================================
          // CONFIRM PASSWORD
          // ======================================================

          _passwordField(
            controller: _confirmPasswordCtrl,
            hint: 'Confirm Password',
            obscure: _obscureConfirmPassword,

            onPressed: () {
              setState(() {
                _obscureConfirmPassword =
                !_obscureConfirmPassword;
              });
            },
          ),

          const SizedBox(height: 18),

          // ======================================================
          // TERMS & CONDITIONS
          // ======================================================

          Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              GestureDetector(
                onTap: () {
                  setState(() {
                    _agreeTerms =
                    !_agreeTerms;
                  });
                },

                child: Container(
                  width: 21,
                  height: 21,

                  decoration: BoxDecoration(
                    color: _agreeTerms
                        ? const Color(0xFF42BFA1)
                        : Colors.white,

                    borderRadius:
                    BorderRadius.circular(5),

                    border: Border.all(
                      color: _agreeTerms
                          ? const Color(0xFF42BFA1)
                          : Colors.grey.shade400,
                    ),
                  ),

                  child: _agreeTerms
                      ? const Icon(
                    Icons.check,
                    size: 16,
                    color: Colors.white,
                  )
                      : null,
                ),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'I agree to the Terms & Conditions and Privacy Policy',

                  style: TextStyle(
                    color: Color(0xFF777777),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ======================================================
          // CREATE ACCOUNT BUTTON
          // ======================================================

          _createAccountButton(),

          const SizedBox(height: 18),

          // ======================================================
          // ALREADY HAVE AN ACCOUNT
          // ======================================================

          GestureDetector(
            onTap: () {
              Navigator.pushReplacement(
                context,

                MaterialPageRoute(
                  builder: (_) =>
                  const LoginScreen(),
                ),
              );
            },

            child: RichText(
              text: const TextSpan(
                text:
                'Already have an account? ',

                style: TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 13,
                ),

                children: [
                  TextSpan(
                    text: 'Log in',

                    style: TextStyle(
                      color: _darkGreen,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // NORMAL INPUT FIELD
  // ============================================================

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,

    TextInputType keyboardType =
        TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return SizedBox(
      height: 52,

      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,

        style: const TextStyle(
          fontSize: 14,
          color: Color(0xFF222222),
        ),

        decoration: InputDecoration(
          hintText: hint,

          hintStyle: TextStyle(
            color: Colors.grey.shade400,
            fontSize: 14,
          ),

          prefixIcon: Icon(
            icon,
            color: Colors.grey.shade400,
            size: 20,
          ),

          filled: true,

          fillColor:
          const Color(0xFFF7F8FA),

          contentPadding:
          const EdgeInsets.symmetric(
            vertical: 14,
          ),

          border: OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(14),

            borderSide: BorderSide(
              color: Colors.grey.shade200,
            ),
          ),

          enabledBorder:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(14),

            borderSide: BorderSide(
              color: Colors.grey.shade200,
            ),
          ),

          focusedBorder:
          const OutlineInputBorder(
            borderRadius:
            BorderRadius.all(
              Radius.circular(14),
            ),

            borderSide: BorderSide(
              color: _green,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // PASSWORD FIELD
  // ============================================================

  Widget _passwordField({
    required TextEditingController controller,
    required String hint,
    required bool obscure,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 52,

      child: TextField(
        controller: controller,
        obscureText: obscure,

        style: const TextStyle(
          fontSize: 14,
          color: Color(0xFF222222),
        ),

        decoration: InputDecoration(
          hintText: hint,

          hintStyle: TextStyle(
            color: Colors.grey.shade400,
            fontSize: 14,
          ),

          prefixIcon: Icon(
            Icons.lock_outline,
            color: Colors.grey.shade400,
            size: 20,
          ),

          suffixIcon: IconButton(
            onPressed: onPressed,

            icon: Icon(
              obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,

              color: Colors.grey.shade400,
              size: 20,
            ),
          ),

          filled: true,

          fillColor:
          const Color(0xFFF7F8FA),

          contentPadding:
          const EdgeInsets.symmetric(
            vertical: 14,
          ),

          border: OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(14),

            borderSide: BorderSide(
              color: Colors.grey.shade200,
            ),
          ),

          enabledBorder:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(14),

            borderSide: BorderSide(
              color: Colors.grey.shade200,
            ),
          ),

          focusedBorder:
          const OutlineInputBorder(
            borderRadius:
            BorderRadius.all(
              Radius.circular(14),
            ),

            borderSide: BorderSide(
              color: _green,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CREATE ACCOUNT BUTTON
  // ============================================================

  Widget _createAccountButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,

      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFF39B99D),
              Color(0xFF238F7D),
            ],

            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),

          borderRadius:
          BorderRadius.circular(30),

          boxShadow: [
            BoxShadow(
              color:
              _green.withValues(alpha: 0.30),
              blurRadius: 14,
              offset:
              const Offset(0, 5),
            ),
          ],
        ),

        child: Material(
          color: Colors.transparent,

          child: InkWell(
            borderRadius:
            BorderRadius.circular(30),

            onTap:
            _submitting
                ? null
                : _createAccount,

            child: Center(
              child: Text(
                _submitting
                    ? 'Creating account…'
                    : 'Create Account',

                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CREATE ACCOUNT
  // ============================================================

  Future<void> _createAccount() async {
    if (_submitting) return;

    final name =
    _nameCtrl.text.trim();

    final email =
    _emailCtrl.text.trim();

    final phone =
    _phoneCtrl.text.trim();

    final password =
        _passwordCtrl.text;

    final confirmPassword =
        _confirmPasswordCtrl.text;

    final verificationCode =
    _codeCtrl.text.trim();

    // ==========================================================
    // CHECK ALL FIELDS
    // ==========================================================

    if (name.isEmpty ||
        email.isEmpty ||
        phone.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        verificationCode.isEmpty) {
      _showMessage(
        'Please fill all fields',
      );
      return;
    }

    if (phone.length != 10) {
      _showMessage(
        'Phone number must be exactly 10 digits',
      );
      return;
    }

    // ==========================================================
    // CHECK TERMS
    // ==========================================================

    if (!_agreeTerms) {
      _showMessage(
        'Please agree to the Terms & Conditions',
      );
      return;
    }

    // ==========================================================
    // CHECK PASSWORD
    // ==========================================================

    if (password != confirmPassword) {
      _showMessage(
        'Passwords do not match',
      );
      return;
    }

    // ==========================================================
    // START
    // ==========================================================

    setState(() {
      _submitting = true;
    });

    try {
      // ========================================================
      // IMPORTANT:
      // Signup should NEVER inherit an old local login session.
      // ========================================================

      await SplitXRepository.instance
          .clearLocalSession();

      // ========================================================
      // CREATE ACCOUNT
      // ========================================================

      await SplitXRepository.instance.signUp(
        name: name,
        email: email,
        phone: phone,
        password: password,
        code: verificationCode,
      );

      if (!mounted) return;

      // ========================================================
      // MAKE SURE SIGNUP DID NOT CREATE A LOCAL SESSION
      // ========================================================

      await SplitXRepository.instance
          .clearLocalSession();

      if (!mounted) return;

      _showMessage(
        'Account created successfully. Please login.',
      );

      await Future.delayed(
        const Duration(milliseconds: 700),
      );

      if (!mounted) return;

      // ========================================================
      // IMPORTANT:
      // REMOVE ALL OLD ROUTES.
      //
      // Signup → Login ONLY
      // Signup → Home NEVER
      // ========================================================

      Navigator.pushAndRemoveUntil(
        context,

        MaterialPageRoute(
          builder: (_) =>
          const LoginScreen(),
        ),

            (route) => false,
      );
    } catch (e) {
      if (mounted) {
        _showMessage(
          e.toString().replaceFirst(
            'Exception: ',
            '',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  // ============================================================
  // REQUEST VERIFICATION CODE
  // ============================================================

  Future<void> _requestVerificationCode() async {
    final email =
    _emailCtrl.text.trim();

    if (email.isEmpty) {
      _showMessage(
        'Enter your email address first',
      );
      return;
    }

    setState(() {
      _sendingCode = true;
    });

    try {
      final response =
      await SplitXRepository.instance
          .call(
        'signup.request',
        {
          'email': email,
        },
      );

      if (mounted) {
        _showMessage(
          response['message']?.toString() ??
              'Verification code sent',
        );
      }
    } catch (e) {
      if (mounted) {
        _showMessage(
          e.toString().replaceFirst(
            'Exception: ',
            '',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sendingCode = false;
        });
      }
    }
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void _showMessage(
      String message,
      ) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }
}