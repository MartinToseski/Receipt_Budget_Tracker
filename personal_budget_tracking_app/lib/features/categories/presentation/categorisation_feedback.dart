import 'package:flutter/material.dart';

import '../../expense_input/data/expense_service.dart';
import '../../expense_input/models/expense_model.dart';
import '../../expense_input/presentation/pages/expense_ui.dart';
import '../category_store.dart';

bool _hasCategory(String name) =>
    name.trim().isNotEmpty &&
    name.trim().toLowerCase() != uncategorised.toLowerCase();

/// UC2 feedback: after a new expense is saved, the server categorises it in
/// the background. This reads the expense again until it has a category.
class CategorisationFeedback {
  CategorisationFeedback._();

  static Duration interval = const Duration(seconds: 2);

  /// The server needs at most 2 × 5 s (one retry on timeout).
  static Duration limit = const Duration(seconds: 15);

  /// [chosenCategory] is the category picked in the form; [navigator] is
  /// used to open the picker from the "Change" / "Choose" actions.
  /// [onChange] runs when the expense gets a category, automatically or by hand.
  static Future<void> watch(
    ScaffoldMessengerState messenger,
    int expenseId, {
    String chosenCategory = '',
    NavigatorState? navigator,
    VoidCallback? onChange,
    ExpenseService? expenses,
  }) async {
    if (_hasCategory(chosenCategory)) return;
    final service = expenses ?? ExpenseService();

    ExpenseRecord? expense;
    for (var waited = interval; waited <= limit; waited += interval) {
      await Future<void>.delayed(interval);
      if (!messenger.mounted) return;
      try {
        expense = await service.getExpense(expenseId);
      } on Exception {
        return; // never block or bother the user because of polling
      }
      if (!messenger.mounted) return;
      if (_hasCategory(expense.category)) {
        final found = expense;
        onChange
            ?.call(); // the server changed the category: let the caller refresh
        showCategorisedToast(
          messenger,
          category: found.category,
          detail:
              '${found.merchant} · ${formatExpenseAmount(found.amount, found.currency)} sorted automatically',
          onChange: navigator == null
              ? null
              : () => _choose(messenger, navigator, found, onChange),
        );
        return;
      }
    }

    final last = expense;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: const Text('This expense needs a category.'),
          action: navigator == null || last == null
              ? null
              : SnackBarAction(
                  label: 'Choose',
                  onPressed: () =>
                      _choose(messenger, navigator, last, onChange),
                ),
        ),
      );
  }

  static Future<void> _choose(
    ScaffoldMessengerState messenger,
    NavigatorState navigator,
    ExpenseRecord expense,
    VoidCallback? onChange,
  ) async {
    final overlayContext = navigator.overlay?.context;
    if (overlayContext == null) return;
    final picked = await showCategoryPicker(
      overlayContext,
      current: _hasCategory(expense.category) ? expense.category : null,
      subtitle:
          '${expense.merchant} · ${formatExpenseAmount(expense.amount, expense.currency)}',
    );
    final category = picked == null ? null : CategoryStore.byName(picked);
    if (category == null || expense.id == null) return;
    try {
      await CategoryStore.service.assignToExpense(expense.id!, category.id!);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Category updated to ${category.name}.')),
        );
      onChange?.call();
    } on Exception catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
