import 'package:flutter/material.dart';

import '../../data/expense_service.dart';
import '../../models/expense_model.dart';
import 'expense_form.dart';
import 'expense_ui.dart';

class EditExpensePage extends StatefulWidget {
  const EditExpensePage({
    super.key,
    required this.expense,
    required this.onMissing,
  });

  final ExpenseRecord expense;
  final VoidCallback onMissing;

  @override
  State<EditExpensePage> createState() => _EditExpensePageState();
}

class _EditExpensePageState extends State<EditExpensePage> {
  final ExpenseService _expenseService = ExpenseService();
  final GlobalKey<ExpenseFormState> _formKey = GlobalKey<ExpenseFormState>();

  bool _isSaving = false;

  Future<void> _saveExpense(ExpenseFormData data) async {
    if (_isSaving) return;

    final id = widget.expense.id;

    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This expense has no valid ID.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final updatedExpense = ExpenseRecord(
      id: id,
      merchant: data.merchant.trim(),
      amount: data.amount,
      currency: data.currency,
      date: data.date,
      category: data.category,
      recurring: data.recurring,
      items: [
        ...data.items.map((item) => item.toRecord()),
        ...widget.expense.items.where((item) => item.isSummary),
      ],
      source: widget.expense.source,
      createdAt: widget.expense.createdAt,
      updatedAt: widget.expense.updatedAt,
    );

    try {
      final saved = await _expenseService.updateExpense(updatedExpense);

      if (!mounted) return;

      Navigator.pop(context, saved);
    } on ExpenseNotFoundException {
      if (!mounted) return;
      Navigator.pop(context);
      widget.onMissing();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update expense: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final expense = widget.expense;

    return PopScope(
      canPop: !_isSaving,
      child: Scaffold(
        appBar: expenseAppBar(
          title: const Text('Edit expense'),
          actions: [
            SaveTextButton(
              onPressed: () {
                if (!_isSaving) {
                  _formKey.currentState?.submit();
                }
              },
            ),
          ],
        ),
        body: SafeArea(
          child: ExpenseForm(
            key: _formKey,
            initialAmount: expense.amount,
            requiresPricedItems: expense.source == 'receipt',
            initialCurrency: expense.currency,
            initialMerchant: expense.merchant,
            initialDate: expense.date,
            initialCategory: expense.category.isEmpty ? null : expense.category,
            initialRecurring: expense.recurring,
            canChangeRecurring: expense.source != 'recurring',
            initialItems: expense.items
                .where((item) => !item.isSummary)
                .map(ReceiptLineItem.fromRecord)
                .toList(),
            onSubmit: _saveExpense,
            isSubmitting: _isSaving,
          ),
        ),
      ),
    );
  }
}
