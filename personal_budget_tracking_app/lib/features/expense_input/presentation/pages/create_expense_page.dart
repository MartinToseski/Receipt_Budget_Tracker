import 'package:flutter/material.dart';

import 'expense_form.dart';
import '../../models/expense_model.dart';
import '../../data/expense_service.dart';
import '../../data/receipt_service.dart';
import '../../data/recurring_expense_service.dart';
import '../../models/recurring_expense_model.dart';
import 'expense_ui.dart';

class CreatedExpense {
  const CreatedExpense(this.expense) : schedule = null;
  const CreatedExpense.schedule(this.schedule) : expense = null;

  final ExpenseRecord? expense;
  final RecurringExpenseRecord? schedule;
}

class CreateExpensePage extends StatefulWidget {
  const CreateExpensePage({super.key})
    : receiptId = null,
      initialMerchant = null,
      allowRecurring = true;

  const CreateExpensePage.fromScanner({
    super.key,
    this.receiptId,
    this.initialMerchant,
  }) : allowRecurring = false;

  final int? receiptId;
  final String? initialMerchant;
  final bool allowRecurring;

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
      final receiptId = widget.receiptId;
      if (widget.allowRecurring && data.recurring) {
        final schedule = await RecurringExpenseService().create(
          RecurringExpenseRecord(
            id: null,
            name: data.merchant,
            amount: data.amount,
            currency: data.currency,
            category: data.category,
            startDate: data.date,
            frequency: data.frequency,
            nextDueDate: data.date,
            isActive: true,
          ),
        );
        if (mounted) Navigator.pop(context, CreatedExpense.schedule(schedule));
        return;
      }

      final expense = ExpenseRecord(
        id: null,
        merchant: data.merchant,
        amount: data.amount,
        currency: data.currency,
        date: data.date,
        category: data.category,
        items: data.items.map((item) => item.toRecord()).toList(),
      );

      final saved = receiptId == null
          ? await ExpenseService().createExpense(expense)
          : ExpenseRecord.fromJson(
              await ReceiptService().saveReceipt(
                receiptId: receiptId,
                merchant: expense.merchant,
                date: expense.toJson()['date'] as String,
                amount: expense.amount,
                currency: expense.currency,
                category: expense.category,
                items: expense.items.map((item) => item.toJson()).toList(),
              ),
            );

      if (!mounted) return;

      Navigator.pop(context, CreatedExpense(saved));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save expense: $e')));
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
    return PopScope(
      canPop: !_isSaving,
      child: Scaffold(
        appBar: expenseAppBar(
          title: Text(
            widget.receiptId == null ? 'New expense' : 'Enter receipt manually',
          ),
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
            initialMerchant: widget.initialMerchant,
            calculateAmountFromItems: widget.receiptId == null,
            requiresPricedItems: widget.receiptId != null,
            canChangeRecurring: widget.allowRecurring,
            showRecurringFrequency: widget.allowRecurring,
            createScheduleOnly: widget.allowRecurring,
            showTodayLabel: true,
            isSubmitting: _isSaving,
            onSubmit: _saveExpense,
          ),
        ),
      ),
    );
  }
}
