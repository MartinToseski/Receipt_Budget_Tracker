import 'package:flutter/material.dart';

import '../../models/recurring_expense_model.dart';
import 'expense_form.dart';
import 'expense_ui.dart';

class EditRecurringExpensePage extends StatefulWidget {
  const EditRecurringExpensePage({super.key, required this.record});

  final RecurringExpenseRecord record;

  @override
  State<EditRecurringExpensePage> createState() =>
      _EditRecurringExpensePageState();
}

class _EditRecurringExpensePageState extends State<EditRecurringExpensePage> {
  final _formKey = GlobalKey<ExpenseFormState>();

  void _submit(ExpenseFormData data) {
    final record = widget.record;
    Navigator.pop(
      context,
      RecurringExpenseRecord(
        id: record.id,
        name: data.merchant,
        amount: data.amount,
        currency: data.currency,
        category: data.category,
        startDate: data.date,
        frequency: data.frequency,
        nextDueDate: record.nextDueDate,
        isActive: record.isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;

    return Scaffold(
      appBar: expenseAppBar(
        title: const Text('Edit recurring expense'),
        actions: [
          SaveTextButton(onPressed: () => _formKey.currentState?.submit()),
        ],
      ),
      body: SafeArea(
        child: ExpenseForm(
          key: _formKey,
          initialAmount: record.amount,
          initialCurrency: record.currency,
          initialMerchant: record.name,
          initialDate: record.startDate,
          initialCategory: record.category.isEmpty ? null : record.category,
          initialRecurring: true,
          initialFrequency: record.frequency,
          canChangeRecurring: false,
          showRecurringFrequency: true,
          createScheduleOnly: true,
          onSubmit: _submit,
        ),
      ),
    );
  }
}
