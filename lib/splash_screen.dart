import 'dart:async';
import 'package:flutter/material.dart';

import 'package:splitx/services/splitx_repository.dart';
import 'package:splitx/HomeScreen.dart' hide Navigator;
import 'login.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeAndNavigate();
  }

  Future<void> _initializeAndNavigate() async {
    // ==========================================================
    // SPLASH DELAY
    // ==========================================================

    await Future.delayed(const Duration(seconds: 3));

    // ==========================================================
    // CHECK SHARED PREFERENCES
    // ==========================================================

    final bool isLoggedIn = await SplitXRepository.instance.restoreSession();

    if (!mounted) return;

    // ==========================================================
    // LOGGED IN → HOME
    // LOGGED OUT → LOGIN
    // ==========================================================

    if (isLoggedIn) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SizedBox.expand(
        child: Image.asset(
          'assets/images/splash.jpeg',

          // IMPORTANT:
          // Web/Desktop par image ko high quality me render karega.
          filterQuality: FilterQuality.high,

          // Full screen cover
          fit: BoxFit.cover,

          // Image ko repeat nahi karna
          repeat: ImageRepeat.noRepeat,

          // Alignment center
          alignment: Alignment.center,
        ),
      ),
    );
  }
}
