import 'package:flutter/material.dart';
import '../core/services/auth_service.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/expense_input/presentation/pages/expense_list_page.dart';

class BudgetTrackerApp extends StatefulWidget {
  const BudgetTrackerApp({super.key});

  static const Color primaryGreen = Color(0xFF08785C);

  @override
  State<BudgetTrackerApp> createState() => _BudgetTrackerAppState();
}

class _BudgetTrackerAppState extends State<BudgetTrackerApp> {
  final AuthService _authService = AuthService();

  late Future<Map<String, dynamic>?> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _authService.validateSession();
  }

  void _retrySessionCheck() {
    setState(() {
      _sessionFuture = _authService.validateSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Budget Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: BudgetTrackerApp.primaryGreen,
          primary: BudgetTrackerApp.primaryGreen,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F7F5),
      ),
      home: FutureBuilder<Map<String, dynamic>?>(
        future: _sessionFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(),
              ),
            );
          }

          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Unable to verify your session.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _retrySessionCheck,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final user = snapshot.data;

          if (user == null) {
            return const LoginPage();
          }

          return const ExpenseListPage();
        },
      ),
    );
  }
}