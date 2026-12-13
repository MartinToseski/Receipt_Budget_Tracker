import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../categories/category_store.dart';
import '../../../categories/presentation/categorisation_feedback.dart';
import '../../data/expense_service.dart';
import '../../data/recurring_expense_service.dart';
import '../../models/expense_model.dart';
import '../../models/recurring_expense_model.dart';
import 'edit_expense_page.dart';
import 'expense_ui.dart';
import 'edit_recurring_expense_page.dart';

// Lets other presentation files import ReceiptLineItem through this file.
export 'expense_ui.dart' show ReceiptLineItem;

// ---------------------------------------------------------------------------
// Expense details
// ---------------------------------------------------------------------------

class ExpenseDetailsPage extends StatefulWidget {
  const ExpenseDetailsPage({
    super.key,
    required ExpenseRecord this.expense,
    this.watchCategorisation = false,
    this.onCategorised,
  }) : schedule = null;

  const ExpenseDetailsPage.recurring({
    super.key,
    required RecurringExpenseRecord this.schedule,
  }) : expense = null,
       watchCategorisation = false,
       onCategorised = null;

  final ExpenseRecord? expense;
  final RecurringExpenseRecord? schedule;
  final bool watchCategorisation;
  final VoidCallback? onCategorised;

  @override
  State<ExpenseDetailsPage> createState() => _ExpenseDetailsPageState();
}

class _ExpenseDetailsPageState extends State<ExpenseDetailsPage> {
  static const _valueStyle = TextStyle(
    color: ExpenseColors.dark,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  final ExpenseService _expenseService = ExpenseService();
  final RecurringExpenseService _recurringService = RecurringExpenseService();
  ExpenseRecord? _expense;
  RecurringExpenseRecord? _schedule;

  bool _isDeleting = false;
  bool _isUpdatingCategory = false;
  bool _isOpeningEditor = false;
  bool _isChangingSchedule = false;
  bool _hasChanges = false;
  bool _isHandlingPop = false;

  bool get _actionInProgress =>
      _isDeleting ||
      _isUpdatingCategory ||
      _isOpeningEditor ||
      _isChangingSchedule;

  String get _merchant => _schedule?.name ?? _expense!.merchant;
  double get _amount => _schedule?.amount ?? _expense!.amount;
  String get _currency => _schedule?.currency ?? _expense!.currency;
  String get _categoryName => _schedule?.category ?? _expense!.category;

  void _returnToList({bool changed = false}) {
    if (!mounted) return;

    final shouldReportChange = _hasChanges || changed;

    if (!shouldReportChange) {
      Navigator.pop(context, false);
      return;
    }

    setState(() {
      _hasChanges = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.pop(context, true);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _expense = widget.expense;
    _schedule = widget.schedule;
    final id = _expense?.id;
    if (widget.watchCategorisation && id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        CategorisationFeedback.watch(
          ScaffoldMessenger.of(context),
          id,
          chosenCategory: _categoryName,
          navigator: Navigator.of(context),
          onChange: () {
            widget.onCategorised?.call();
            if (mounted) _refreshExpense();
          },
        );
      });
    }
  }

  String get _category {
    return _categoryName.trim().isEmpty ? uncategorised : _categoryName;
  }

  List<ReceiptLineItem> get _displayItems {
    return _expense?.items.map(ReceiptLineItem.fromRecord).toList() ?? [];
  }

  IconData get _categoryIcon => expenseCategoryIcon(_categoryName);

  Future<void> _refreshExpense() async {
    final id = _expense?.id;
    if (id == null) return;

    try {
      final updated = await _expenseService.getExpense(id);

      if (!mounted) return;

      setState(() {
        _expense = updated;
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to refresh expense: $error')),
      );
    }
  }

  // -------------------------------------------------------------------------
  // Category update
  // -------------------------------------------------------------------------

  Future<void> _changeCategory() async {
    if (_actionInProgress) return;

    final picked = await showCategoryPicker(
      context,
      current: _categoryName.isEmpty ? null : _categoryName,
      subtitle: '$_merchant · ${formatExpenseAmount(_amount, _currency)}',
    );

    if (picked == null || !mounted) return;

    final category = CategoryStore.byName(picked);
    // Same category as now: nothing to change.
    if (category == null ||
        category.name.toLowerCase() == _category.toLowerCase()) {
      return;
    }

    final schedule = _schedule;
    final id = schedule?.id ?? _expense?.id;

    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This expense does not have a valid ID.')),
      );
      return;
    }

    setState(() {
      _isUpdatingCategory = true;
    });

    try {
      if (schedule != null) {
        final saved = await _recurringService.setCategory(id, category.name);
        if (!mounted) return;
        setState(() => _schedule = saved);
      } else {
        await CategoryStore.service.assignToExpense(id, category.id!);
        final saved = await _expenseService.getExpense(id);
        if (!mounted) return;
        setState(() => _expense = saved);
      }
      _hasChanges = true;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Category updated to $picked.')));
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update category: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingCategory = false;
        });
      }
    }
  }

  // -------------------------------------------------------------------------
  // Edit expense
  // -------------------------------------------------------------------------

  Future<void> _openEdit() async {
    final schedule = _schedule;
    final id = schedule?.id ?? _expense?.id;
    if (id == null || _actionInProgress) return;
    setState(() => _isOpeningEditor = true);
    try {
      if (schedule != null) {
        await _editSchedule(id);
        return;
      }
      final current = await _expenseService.getExpense(id);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final saved = await Navigator.push<ExpenseRecord>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              EditExpensePage(expense: current, onMissing: _expenseMissing),
        ),
      );
      if (!mounted || saved == null) return;
      setState(() {
        _expense = saved;
        _hasChanges = true;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Expense updated.')));
    } on ExpenseNotFoundException {
      _expenseMissing();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to open the editor: $error')),
      );
    } finally {
      if (mounted) setState(() => _isOpeningEditor = false);
    }
  }

  Future<void> _editSchedule(int id) async {
    final current = await _recurringService.getSchedule(id);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final edited = await Navigator.push<RecurringExpenseRecord>(
      context,
      MaterialPageRoute(
        builder: (_) => EditRecurringExpensePage(record: current),
      ),
    );
    if (!mounted || edited == null) return;
    final saved = await _recurringService.update(
      edited,
      keepCurrentCategory: current.category == edited.category,
    );
    if (!mounted) return;
    setState(() {
      _schedule = saved;
      _hasChanges = true;
    });
    showDemoSnackBar(context, 'Expense updated.');
  }

  Future<void> _toggleSchedule() async {
    final schedule = _schedule;
    final id = schedule?.id;
    if (schedule == null || id == null || _actionInProgress) return;
    setState(() => _isChangingSchedule = true);
    try {
      final saved = await _recurringService.setActive(id, !schedule.isActive);
      if (!mounted) return;
      setState(() {
        _schedule = saved;
        _hasChanges = true;
      });
      showDemoSnackBar(
        context,
        saved.isActive
            ? 'Recurring expense resumed.'
            : 'Recurring expense stopped.',
      );
    } catch (error) {
      if (mounted) {
        showDemoSnackBar(context, 'Unable to update schedule: $error');
      }
    } finally {
      if (mounted) setState(() => _isChangingSchedule = false);
    }
  }

  void _expenseMissing() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Expense not found.')));
    _returnToList(changed: true);
  }

  // -------------------------------------------------------------------------
  // Delete expense
  // -------------------------------------------------------------------------

  Future<void> _confirmDelete() async {
    if (_actionInProgress) return;
    final schedule = _schedule;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => schedule == null
          ? DeleteExpenseDialog(expense: _expense!)
          : DeleteExpenseDialog.recurring(schedule: schedule),
    );

    if (confirmed != true || !mounted) return;

    final id = schedule?.id ?? _expense?.id;

    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This expense does not have a valid ID.')),
      );
      return;
    }

    setState(() {
      _isDeleting = true;
    });

    try {
      if (schedule == null) {
        await _expenseService.deleteExpense(id);
      } else {
        await _recurringService.delete(id);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            schedule == null
                ? 'Expense deleted.'
                : 'Recurring expense deleted.',
          ),
        ),
      );
      _returnToList(changed: true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isDeleting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to delete expense: $error')),
      );
    }
  }

  // -------------------------------------------------------------------------
  // UI
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final items = _displayItems;
    final schedule = _schedule;

    return PopScope<bool>(
      canPop: !_hasChanges && !_actionInProgress,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !_hasChanges || _isHandlingPop || _actionInProgress) {
          return;
        }

        _isHandlingPop = true;
        _returnToList();
      },
      child: Scaffold(
        appBar: expenseAppBar(
          title: const Text('Expense'),
          actions: [
            IconButton(
              tooltip: 'Edit',
              onPressed: _actionInProgress ? null : _openEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            if (schedule != null)
              IconButton(
                tooltip: schedule.isActive
                    ? 'Stop recurring expense'
                    : 'Resume recurring expense',
                onPressed: _actionInProgress ? null : _toggleSchedule,
                icon: Icon(schedule.isActive ? Icons.stop : Icons.play_arrow),
              ),
            IconButton(
              tooltip: 'Delete',
              onPressed: _actionInProgress ? null : _confirmDelete,
              icon: const Icon(
                Icons.delete_outline,
                color: ExpenseColors.danger,
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 22),
                    _buildInfoCard(),
                    if (items.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _buildItemsCard(items),
                    ],
                    if (schedule != null || _expense?.recurring == true) ...[
                      const SizedBox(height: 14),
                      _buildRecurringCard(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: ExpenseColors.greenSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(_categoryIcon, color: ExpenseColors.green, size: 28),
        ),
        const SizedBox(height: 10),
        Text(
          _merchant,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: ExpenseColors.dark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '−${formatExpenseAmount(_amount, _currency)}',
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: ExpenseColors.dark,
          ),
        ),
        const SizedBox(height: 10),
        CategoryPill(_category),
      ],
    );
  }

  Widget _buildInfoCard() {
    final schedule = _schedule;
    final date = schedule == null
        ? _expense!.date
        : (schedule.isActive ? schedule.nextDueDate : schedule.startDate);
    return _Card(
      child: Column(
        children: [
          _InfoRow(
            icon: Icons.calendar_today_outlined,
            label: schedule == null
                ? 'Date'
                : (schedule.isActive ? 'Next due' : 'First due date'),
            value: Text(formatDate(date), style: _valueStyle),
          ),
          _InfoRow(
            icon: Icons.storefront_outlined,
            label: 'Merchant',
            value: Text(
              _merchant,
              style: _valueStyle,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _InfoRow(
            icon: Icons.sell_outlined,
            label: 'Category',
            value: _isUpdatingCategory
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : InkWell(
                    onTap: _actionInProgress ? null : _changeCategory,
                    borderRadius: BorderRadius.circular(6),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Change',
                          style: TextStyle(
                            color: ExpenseColors.green,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: ExpenseColors.green,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
          ),
          _InfoRow(
            icon: Icons.receipt_long_outlined,
            label: 'Source',
            value: Text(switch (schedule == null
                ? _expense!.source
                : 'recurring') {
              'receipt' => 'Scanned receipt',
              'recurring' => 'Recurring expense',
              _ => 'Added manually',
            }, style: _valueStyle),
            showDivider: false,
          ),
        ],
      ),
    );
  }

  Widget _buildItemsCard(List<ReceiptLineItem> items) {
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Items (${items.length})',
                  style: const TextStyle(
                    color: ExpenseColors.dark,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < items.length; i++)
            _ItemRow(
              item: items[i],
              currency: _currency,
              showDivider: i < items.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _buildRecurringCard() {
    final schedule = _schedule;
    final subtitle = switch (schedule?.frequency) {
      'weekly' => 'Weekly',
      'monthly' => 'Monthly',
      'yearly' => 'Yearly',
      _ => schedule?.frequency,
    };
    return _Card(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.repeat, color: ExpenseColors.green, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              schedule?.isActive == false
                  ? 'Recurring expense · Stopped'
                  : (subtitle == null
                        ? 'Recurring expense'
                        : 'Recurring expense · $subtitle'),
              style: const TextStyle(
                color: ExpenseColors.dark,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Delete confirmation dialog
// ---------------------------------------------------------------------------

class DeleteExpenseDialog extends StatelessWidget {
  const DeleteExpenseDialog({super.key, required ExpenseRecord this.expense})
    : schedule = null;
  const DeleteExpenseDialog.recurring({
    super.key,
    required RecurringExpenseRecord this.schedule,
  }) : expense = null;

  final ExpenseRecord? expense;
  final RecurringExpenseRecord? schedule;

  @override
  Widget build(BuildContext context) {
    final recurringSchedule = schedule;
    final description = recurringSchedule == null
        ? '${expense!.merchant} · ${formatExpenseAmount(expense!.amount, expense!.currency)} will be removed from your records and statistics.'
        : 'Delete the schedule for "${recurringSchedule.name}"? Previously recorded expenses will remain in your history.';

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 22,
              backgroundColor: ExpenseColors.dangerSoft,
              child: Icon(
                Icons.delete_outline,
                color: ExpenseColors.danger,
                size: 22,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              recurringSchedule == null
                  ? 'Delete this expense?'
                  : 'Delete recurring expense?',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: ExpenseColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: ExpenseColors.muted,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Cancel',
                    isOutlined: true,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: ExpenseColors.danger,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Delete',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Private widgets
// ---------------------------------------------------------------------------

class _Card extends StatelessWidget {
  const _Card({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ExpenseColors.border),
      ),
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final Widget value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              Icon(icon, size: 18, color: ExpenseColors.muted),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  color: ExpenseColors.muted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(alignment: Alignment.centerRight, child: value),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: ExpenseColors.divider),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.currency,
    required this.showDivider,
  });

  final ReceiptLineItem item;
  final String currency;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        color: ExpenseColors.dark,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.displayDetail(currency),
                      style: const TextStyle(
                        color: ExpenseColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.category != null) ...[
                CategoryPill(item.category!),
                const SizedBox(width: 12),
              ],
              Text(
                item.totalPrice == null
                    ? '—'
                    : formatExpenseAmount(item.totalPrice!, currency),
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: ExpenseColors.dark,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: ExpenseColors.divider),
      ],
    );
  }
}
