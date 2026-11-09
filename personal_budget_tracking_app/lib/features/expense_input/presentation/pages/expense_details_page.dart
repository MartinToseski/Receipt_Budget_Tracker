import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import 'edit_expense_page.dart';
import 'expense_ui.dart';

// Lets expense_list_page.dart use ReceiptLineItem without an extra import.
export 'expense_ui.dart' show ReceiptLineItem;

class ExpenseItem {
  final String merchant;
  final String category;
  final String dateLabel;
  final double amount;
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final bool needsCategory;
  final String paymentMethod;
  final String description;

  // New fields for the details screen (all optional).
  final String dateTimeLabel; // e.g. "8 Nov 2026, 12:41"
  final String location; // e.g. "Savanorių pr."
  final String source; // e.g. "Scanned receipt"
  final bool autoCategorized;
  final List<ReceiptLineItem> items;

  const ExpenseItem({
    required this.merchant,
    required this.category,
    required this.dateLabel,
    required this.amount,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    this.needsCategory = false,
    this.paymentMethod = 'Card',
    this.description = '',
    this.dateTimeLabel = '',
    this.location = '',
    this.source = '',
    this.autoCategorized = false,
    this.items = const [],
  });

  DemoExpenseExtras? get _extras => demoExpenseExtras[merchant];

  /// Items to show: explicit [items] first, otherwise the demo items.
  List<ReceiptLineItem> get displayItems =>
      items.isNotEmpty ? items : (_extras?.items ?? const []);

  String get displayDateTime {
    if (dateTimeLabel.isNotEmpty) return dateTimeLabel;
    final date = formatDate(dateForLabel(dateLabel));
    final time = _extras?.time;
    return time == null ? date : '$date, $time';
  }

  String get displayMerchant {
    final place = location.isNotEmpty ? location : (_extras?.location ?? '');
    return place.isEmpty ? merchant : '$merchant, $place';
  }

  String get displaySource {
    if (source.isNotEmpty) return source;
    return _extras?.source ?? 'Added manually';
  }
}

// ---------------------------------------------------------------------------
// 04 Expense details
// ---------------------------------------------------------------------------

class ExpenseDetailsPage extends StatefulWidget {
  const ExpenseDetailsPage({super.key, required this.expense});

  final ExpenseItem expense;

  @override
  State<ExpenseDetailsPage> createState() => _ExpenseDetailsPageState();
}

class _ExpenseDetailsPageState extends State<ExpenseDetailsPage> {
  static const _valueStyle = TextStyle(
    color: ExpenseColors.dark,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  late String? _category =
      widget.expense.needsCategory ? null : widget.expense.category;
  late bool _auto =
      widget.expense.autoCategorized || !widget.expense.needsCategory;

  ExpenseItem get e => widget.expense;

  Future<void> _changeCategory() async {
    final picked = await showCategoryPicker(
      context,
      current: _category,
      subtitle: _category == null
          ? '${e.merchant} · ${formatEuro(e.amount)} · couldn’t be sorted automatically'
          : null,
      suggested: e.needsCategory ? suggestedCategoryFor(e.merchant) : null,
    );
    if (picked == null) return;
    setState(() {
      _category = picked;
      _auto = false;
    });
  }

  // "Auto" button — demo of automatic categorisation.
  void _applyAutoCategory() {
    final category =
        e.needsCategory ? suggestedCategoryFor(e.merchant) : e.category;
    setState(() {
      _category = category;
      _auto = true;
    });
    showCategorisedToast(
      ScaffoldMessenger.of(context),
      category: category,
      detail: '${e.merchant} · ${formatEuro(e.amount)} sorted automatically',
      onChange: _changeCategory,
    );
  }

  void _openEdit() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditExpensePage(expense: e)),
    );
  }

  // 05 Delete expense (confirm) — popup over this page.
  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (_) => DeleteExpenseDialog(expense: e),
    );

    if (confirmed != true || !mounted) return;
    closeWithDemoMessage(context, 'Visual demo only — expense is not deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final dateText = e.displayDateTime;
    final merchantText = e.displayMerchant;
    final items = e.displayItems;

    return Scaffold(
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
            onPressed: _confirmDelete,
            icon: const Icon(Icons.delete_outline, color: ExpenseColors.danger),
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
                  _buildInfoCard(dateText, merchantText),
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildItemsCard(items),
                  ],
                ],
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
            color: e.iconBackground,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(e.icon, color: e.iconColor, size: 28),
        ),
        const SizedBox(height: 10),
        Text(
          e.merchant,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: ExpenseColors.dark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '−${formatEuro(e.amount)}',
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: ExpenseColors.dark,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CategoryPill(_category ?? 'Uncategorised'),
            const SizedBox(width: 6),
            _AutoButton(active: _auto, onTap: _applyAutoCategory),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoCard(String dateText, String merchantText) {
    return _Card(
      child: Column(
        children: [
          _InfoRow(
            icon: Icons.calendar_today_outlined,
            label: 'Date',
            value: Text(dateText, style: _valueStyle),
          ),
          _InfoRow(
            icon: Icons.storefront_outlined,
            label: 'Merchant',
            value: Text(
              merchantText,
              style: _valueStyle,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _InfoRow(
            icon: Icons.sell_outlined,
            label: 'Category',
            value: InkWell(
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
                  Icon(Icons.chevron_right, color: ExpenseColors.green, size: 18),
                ],
              ),
            ),
          ),
          _InfoRow(
            icon: Icons.receipt_long_outlined,
            label: 'Source',
            value: Text(e.displaySource, style: _valueStyle),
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
              TextButton.icon(
                onPressed: () => showDemoSnackBar(
                  context,
                  'Splitting items will be available in a future version.',
                ),
                icon: const Icon(Icons.call_split, size: 16),
                label: const Text('Split'),
                style: TextButton.styleFrom(
                  foregroundColor: ExpenseColors.green,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
}

// ---------------------------------------------------------------------------
// 05 Delete expense (confirm)
// ---------------------------------------------------------------------------

class DeleteExpenseDialog extends StatelessWidget {
  const DeleteExpenseDialog({super.key, required this.expense});

  final ExpenseItem expense;

  @override
  Widget build(BuildContext context) {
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
                // Same size and shape as AppButton, in red for a destructive action.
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

/// "✦ Auto" button next to the category pill (automatic categorisation).
/// Green when the category was assigned automatically, grey after a manual
/// change; tapping it re-applies the automatic category.
class _AutoButton extends StatelessWidget {
  const _AutoButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? ExpenseColors.green : ExpenseColors.muted;

    return Material(
      color: active ? ExpenseColors.greenSoft : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: active ? ExpenseColors.greenSoft : ExpenseColors.border,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome, size: 11, color: color),
              const SizedBox(width: 4),
              Text(
                'Auto',
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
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
                style: const TextStyle(color: ExpenseColors.muted, fontSize: 13),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(alignment: Alignment.centerRight, child: value),
              ),
            ],
          ),
        ),
        if (showDivider)
          const Divider(height: 1, color: ExpenseColors.divider),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.showDivider});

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
          const Divider(height: 1, color: ExpenseColors.divider),
      ],
    );
  }
}