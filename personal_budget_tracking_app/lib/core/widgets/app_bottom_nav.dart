import 'package:flutter/material.dart';

import '../../features/categories/presentation/pages/categories_page.dart';
import '../../features/challenges/presentation/pages/challenges_page.dart';
import '../../features/expense_input/presentation/pages/expense_list_page.dart';
import '../../features/expense_input/presentation/pages/expense_ui.dart';
import '../../features/expense_input/presentation/pages/scan_receipt_page.dart';
import '../../features/insights/presentation/pages/insights_page.dart';

enum AppTab { expenses, categories, insights, challenges }

/// The bottom menu of the main screens. One widget, so every screen shows the same menu.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.current, this.onScan});

  final AppTab current;
  final VoidCallback? onScan;

  static const _activeBackground = Color(0xFFDDF2EA);

  void _open(BuildContext context, AppTab tab) {
    if (tab == current) return;
    final route = MaterialPageRoute<void>(
      builder: (_) => switch (tab) {
        AppTab.expenses => ExpenseListPage(),
        AppTab.categories => const CategoryIndex(),
        AppTab.insights => const InsightsPage(),
        AppTab.challenges => const ChallengesPage(),
      },
    );
    // Expenses is the home screen: other tabs open on top of it and replace each other.
    if (current == AppTab.expenses) {
      Navigator.push(context, route);
    } else {
      Navigator.pushReplacement(context, route);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget item(AppTab tab, IconData icon, String label) {
      final active = tab == current;
      final color = active ? ExpenseColors.green : ExpenseColors.muted;
      return Expanded(
        child: InkWell(
          onTap: () => _open(context, tab),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 30,
                decoration: BoxDecoration(
                  color: active ? _activeBackground : null,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ExpenseColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              item(AppTab.expenses, Icons.receipt_long_outlined, 'Expenses'),
              item(AppTab.categories, Icons.sell_outlined, 'Categories'),
              Expanded(
                child: Center(
                  child: Material(
                    color: ExpenseColors.green,
                    borderRadius: BorderRadius.circular(20),
                    elevation: 4,
                    shadowColor: ExpenseColors.green.withValues(alpha: 0.5),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: onScan ??
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ScanReceiptPage(),
                            ),
                          ),
                      child: const SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(
                          Icons.document_scanner_outlined,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              item(AppTab.insights, Icons.bar_chart_outlined, 'Insights'),
              item(
                AppTab.challenges,
                Icons.emoji_events_outlined,
                'Challenges',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
