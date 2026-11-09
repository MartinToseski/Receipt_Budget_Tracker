import 'package:flutter/material.dart';
import '../features/auth/presentation/pages/login_page.dart';

class BudgetTrackerApp extends StatelessWidget {
  const BudgetTrackerApp({super.key});

  static const Color primaryGreen = Color(0xFF08785C);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Budget Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryGreen,
          primary: primaryGreen,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F7F5),
      ),
      home: const LoginPage(),
    );
  }
}