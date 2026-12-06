import 'package:flutter/material.dart';

import 'expense_form.dart';
import '../../models/expense_model.dart';
import '../../data/expense_service.dart';
import 'expense_ui.dart';
import '../../../categories/presentation/categorisation_feedback.dart';


class CreateExpensePage extends StatefulWidget {
  const CreateExpensePage({super.key, this.onCategorised});

  /// Runs when the new expense gets its category after the save (UC2).
  final VoidCallback? onCategorised;

  @override
  State<CreateExpensePage> createState() => _CreateExpensePageState();
}

class _CreateExpensePageState extends State<CreateExpensePage> {
  final _formKey = GlobalKey<ExpenseFormState>();

  bool _isSaving = false;

  Future<void> _saveExpense(ExpenseFormData data) async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final expense = ExpenseRecord(
        id: null,
        merchant: data.merchant,
        amount: data.amount,
        date: data.date,
        category: data.category,
        recurring: data.recurring,
        items: data.items.map((item) {
          return ExpenseItemRecord(
            name: item.name,
            detail: item.detail,
            amount: item.amount,
            category: item.category ?? '',
            isSummary: item.isSummary,
          );
        }).toList(),
      );

      final saved = await ExpenseService().createExpense(expense);

      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      Navigator.pop(context, true);
      CategorisationFeedback.watch(
        messenger,
        saved.id!,
        chosenCategory: data.category,
        navigator: navigator,
        onChange: widget.onCategorised,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save expense: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: expenseAppBar(
        title: const Text('New expense'),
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
          showTodayLabel: true,
          isSubmitting: _isSaving,
          onSubmit: _saveExpense,
        ),
      ),
    );
  }
}