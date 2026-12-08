import 'package:flutter/material.dart';
import 'package:splitx/HomeScreen.dart' hide Navigator;
import 'package:splitx/signup.dart';
import 'package:splitx/forget_password.dart';
import 'package:splitx/services/splitx_repository.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _obscurePassword = true;
  bool _submitting = false;

  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  static const Color _green = Color(0xFF31B79A);
  static const Color _darkGreen = Color(0xFF155D50);

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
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
                const SizedBox(height: 5),

                // TOP ILLUSTRATION
                _illustration(),

                // SPLITX
                const Text(
                  'SplitX',
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -2,
                    color: _darkGreen,
                  ),
                ),

                const SizedBox(height: 2),

                // TAGLINE
                const Text(
                  'Split Smarter. Settle Faster.',
                  style: TextStyle(
                    fontSize: 17,
                    color: Color(0xFF526662),
                    fontWeight: FontWeight.w400,
                  ),
                ),

                const SizedBox(height: 28),

                // LOGIN CARD
                _loginCard(),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // TOP ILLUSTRATION
  // ============================================================

  Widget _illustration() {
    return SizedBox(
      width: double.infinity,
      height: 245,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Image.asset(
            'assets/images/logoo.png',
            width: 230,
            height: 230,
            fit: BoxFit.contain,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LOGIN CARD
  // ============================================================

  Widget _loginCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 22),
      padding: const EdgeInsets.fromLTRB(18, 25, 18, 25),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF62AA98).withValues(alpha: 0.16),
            blurRadius: 25,
            spreadRadius: 3,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'Welcome Back',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: _darkGreen,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Manage your shared expenses effortlessly',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),

          const SizedBox(height: 25),

          // EMAIL
          _emailField(),

          const SizedBox(height: 14),

          // PASSWORD
          _passwordField(),

          const SizedBox(height: 10),

          // FORGOT PASSWORD LINK
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(50, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ForgotPasswordScreen(),
                  ),
                );
              },
              child: const Text(
                'Forgot Password?',
                style: TextStyle(
                  color: Color(0xFF526662),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // LOGIN BUTTON
          _loginButton(),

          const SizedBox(height: 20),

          // SIGN UP
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => SignupScreen()),
              );
            },
            child: RichText(
              text: TextSpan(
                text: "Don't have an account? ",
                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                children: const [
                  TextSpan(
                    text: 'Sign Up',
                    style: TextStyle(
                      color: _darkGreen,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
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
  // PASSWORD FIELD
  // ============================================================

  Widget _passwordField() {
    return TextField(
      controller: _passwordCtrl,
      obscureText: _obscurePassword,
      decoration: _inputDecoration(hint: 'Password', icon: Icons.lock_outline)
          .copyWith(
            suffixIcon: IconButton(
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
              icon: Icon(
                _obscurePassword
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
  // LOGIN BUTTON
  // ============================================================

  Widget _loginButton() {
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
            color: _green.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(35),
          onTap: _login,
          child: Center(
            child: Text(
              _submitting ? 'Signing in…' : 'Log In',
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
  // LOGIN FUNCTION
  // ============================================================

  Future<void> _login() async {
    if (_submitting) return;
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Email and Password')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await SplitXRepository.instance.signIn(email, password);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
