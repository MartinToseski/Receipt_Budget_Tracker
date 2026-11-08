import 'package:flutter/material.dart';

import 'expense_details_page.dart';
import 'expense_form.dart';
import 'expense_ui.dart';

/// 07 Update expense
class EditExpensePage extends StatelessWidget {
  const EditExpensePage({super.key, required this.expense});

  final ExpenseItem expense;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: expenseAppBar(
        title: const Text('Edit expense'),
        actions: [
          SaveTextButton(
            onPressed: () => closeWithDemoMessage(
              context,
              'Visual demo only — changes are not saved.',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ExpenseForm(
          initialAmount: expense.amount,
          initialMerchant: expense.merchant,
          initialDate: dateForLabel(expense.dateLabel),
          initialCategory: expense.needsCategory ? null : expense.category,
          initialItems: expense.displayItems
              .where((item) => !item.isSummary)
              .toList(),
        ),
      ),
    );
  }
}