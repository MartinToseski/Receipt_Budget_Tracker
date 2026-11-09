import 'package:flutter/material.dart';

import 'expense_form.dart';
import 'expense_ui.dart';

/// 06 Create expense manually
class CreateExpensePage extends StatelessWidget {
  const CreateExpensePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: expenseAppBar(
        title: const Text('New expense'),
        actions: [
          SaveTextButton(
            onPressed: () => closeWithDemoMessage(
              context,
              'Visual demo only — expense is not saved.',
            ),
          ),
        ],
      ),
      body: const SafeArea(
        child: ExpenseForm(showTodayLabel: true),
      ),
    );
  }
}