
import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../data/expense_service.dart';
import '../../models/expense_model.dart';
import 'edit_expense_page.dart';
import 'expense_ui.dart';

// Lets other presentation files import ReceiptLineItem through this file.
export 'expense_ui.dart' show ReceiptLineItem;

// ---------------------------------------------------------------------------
// Expense details
// ---------------------------------------------------------------------------

class ExpenseDetailsPage extends StatefulWidget {
  const ExpenseDetailsPage({
    super.key,
    required this.expense,
  });

  final ExpenseRecord expense;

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

  late ExpenseRecord _expense;

  bool _isDeleting = false;
  bool _isUpdatingCategory = false;
  bool _hasChanges = false;
  bool _isHandlingPop = false;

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
  }

  String get _category {
    return _expense.category.trim().isEmpty
        ? 'Uncategorised'
        : _expense.category;
  }

  List<ReceiptLineItem> get _displayItems {
    return _expense.items.map((item) {
      return ReceiptLineItem(
        name: item.name,
        detail: item.detail,
        amount: item.amount,
        category: item.category.isEmpty ? null : item.category,
        isSummary: item.isSummary,
      );
    }).toList();
  }

  IconData get _categoryIcon {
    switch (_expense.category.toLowerCase()) {
      case 'groceries':
      case 'food':
        return Icons.shopping_cart_outlined;
      case 'transport':
        return Icons.directions_car_outlined;
      case 'subscriptions':
        return Icons.music_note_outlined;
      case 'health':
        return Icons.medical_services_outlined;
      case 'shopping':
        return Icons.shopping_bag_outlined;
      case 'entertainment':
        return Icons.movie_outlined;
      case 'education':
        return Icons.school_outlined;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  Future<void> _refreshExpense() async {
    final id = _expense.id;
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
        SnackBar(
          content: Text('Unable to refresh expense: $error'),
        ),
      );
    }
  }

  // -------------------------------------------------------------------------
  // Category update
  // -------------------------------------------------------------------------

  Future<void> _changeCategory() async {
    if (_isUpdatingCategory) return;

    final picked = await showCategoryPicker(
      context,
      current: _expense.category.isEmpty ? null : _expense.category,
      subtitle:
          '${_expense.merchant} · ${formatEuro(_expense.amount)}',
    );

    if (picked == null || !mounted) return;

    final id = _expense.id;

    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This expense does not have a valid ID.'),
        ),
      );
      return;
    }

    setState(() {
      _isUpdatingCategory = true;
    });

    try {
      final updatedExpense = ExpenseRecord(
        id: id,
        merchant: _expense.merchant,
        amount: _expense.amount,
        date: _expense.date,
        category: picked,
        recurring: _expense.recurring,
        items: _expense.items,
        createdAt: _expense.createdAt,
        updatedAt: _expense.updatedAt,
      );

      final saved = await _expenseService.updateExpense(updatedExpense);

      if (!mounted) return;

      setState(() {
        _expense = saved;
        _hasChanges = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Category updated to $picked.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to update category: $error'),
        ),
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
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditExpensePage(expense: _expense),
      ),
    );

    if (result == true && mounted) {
      setState(() {
        _hasChanges = true;
      });

      await _refreshExpense();
    }
  }

  // -------------------------------------------------------------------------
  // Delete expense
  // -------------------------------------------------------------------------

  Future<void> _confirmDelete() async {
    if (_isDeleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => DeleteExpenseDialog(expense: _expense),
    );

    if (confirmed != true || !mounted) return;

    final id = _expense.id;

    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This expense does not have a valid ID.'),
        ),
      );
      return;
    }

    setState(() {
      _isDeleting = true;
    });

    try {
      await _expenseService.deleteExpense(id);

      if (!mounted) return;

      // Tell the expense list that an expense was deleted.
      _returnToList(changed: true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isDeleting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to delete expense: $error'),
        ),
      );
    }
  }

  // -------------------------------------------------------------------------
  // UI
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final items = _displayItems;

    return PopScope<bool>(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !_hasChanges || _isHandlingPop) return;

        _isHandlingPop = true;
        _returnToList();
      },
      child: 
        Scaffold(
          appBar: expenseAppBar(
            title: const Text('Expense'),
            actions: [
              IconButton(
                tooltip: 'Edit',
                onPressed: _openEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: _isDeleting ? null : _confirmDelete,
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
                  if (_expense.recurring) ...[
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
          child: Icon(
            _categoryIcon,
            color: ExpenseColors.green,
            size: 28,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _expense.merchant,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: ExpenseColors.dark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '−${formatEuro(_expense.amount)}',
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
    return _Card(
      child: Column(
        children: [
          _InfoRow(
            icon: Icons.calendar_today_outlined,
            label: 'Date',
            value: Text(
              formatDate(_expense.date),
              style: _valueStyle,
            ),
          ),
          _InfoRow(
            icon: Icons.storefront_outlined,
            label: 'Merchant',
            value: Text(
              _expense.merchant,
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
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : InkWell(
                    onTap: _changeCategory,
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
            value: const Text(
              'Added manually',
              style: _valueStyle,
            ),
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
              showDivider: i < items.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _buildRecurringCard() {
    return _Card(
      padding: const EdgeInsets.all(16),
      child: const Row(
        children: [
          Icon(
            Icons.repeat,
            color: ExpenseColors.green,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Recurring expense',
              style: TextStyle(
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
  const DeleteExpenseDialog({
    super.key,
    required this.expense,
  });

  final ExpenseRecord expense;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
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
            const Text(
              'Delete this expense?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: ExpenseColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${expense.merchant} · ${formatEuro(expense.amount)} will be '
              'removed from your records and statistics.',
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
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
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
              Icon(
                icon,
                size: 18,
                color: ExpenseColors.muted,
              ),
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
                child: Align(
                  alignment: Alignment.centerRight,
                  child: value,
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          const Divider(
            height: 1,
            color: ExpenseColors.divider,
          ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.showDivider,
  });

  final ReceiptLineItem item;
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
                      item.detail,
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
              SizedBox(
                width: 56,
                child: Text(
                  formatEuro(item.amount),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: ExpenseColors.dark,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          const Divider(
            height: 1,
            color: ExpenseColors.divider,
          ),
      ],
    );
  }
}
