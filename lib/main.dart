import 'package:flutter/material.dart';

import 'GroupDetailScreen.dart';
import 'splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const SplitXApp());
}

class SplitXApp extends StatelessWidget {
  const SplitXApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'SplitX',

      routes: {
        '/group-details': (context) {
          final arguments = ModalRoute.of(context)?.settings.arguments;
          final data = arguments is Map
              ? Map<String, dynamic>.from(arguments)
              : <String, dynamic>{};
          return GroupDetailScreen(
            groupId: data['groupId']?.toString() ?? '',
            groupName: data['groupName']?.toString() ?? '',
          );
        },
      },

      theme: ThemeData(
        fontFamily: 'Arial',
        useMaterial3: true,
      ),

      // ==========================================================
      // START WITH SPLASH SCREEN
      // ==========================================================

      home: const SplashScreen(),
    );
  }
}
