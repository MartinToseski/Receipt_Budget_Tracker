import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'expense_ui.dart';

/// Form body shared by "New expense" (06) and "Edit expense" (07).
/// Demo only: values live in local state and are never saved.
class ExpenseForm extends StatefulWidget {
  const ExpenseForm({
    super.key,
    this.initialAmount,
    this.initialMerchant,
    this.initialDate,
    this.initialCategory,
    this.initialItems = const [],
    this.showTodayLabel = false,
  });

  final double? initialAmount;
  final String? initialMerchant;
  final DateTime? initialDate;

  /// null = "Assigned automatically"
  final String? initialCategory;
  final List<ReceiptLineItem> initialItems;

  /// Shows "Today, 8 Nov 2026" instead of "8 Nov 2026".
  final bool showTodayLabel;

  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  late final _merchantController =
      TextEditingController(text: widget.initialMerchant);
  late DateTime _date = widget.initialDate ?? DateTime.now();
  late String? _category = widget.initialCategory;
  late final List<ReceiptLineItem> _items = [...widget.initialItems];
  bool _recurring = false;
  bool _addingItem = false;

  @override
  void dispose() {
    _merchantController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickExpenseDate(context, _date);
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickCategory() async {
    final picked = await showCategoryPicker(context, current: _category);
    if (picked != null) setState(() => _category = picked);
  }

  void _addItem(ReceiptLineItem item) {
    setState(() {
      _items.insert(0, item); // newest item on top
      _addingItem = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return BubbleInputTheme(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AmountInput(initialAmount: widget.initialAmount),

                const SizedBox(height: 26),

                AppTextField(
                  label: 'Merchant',
                  hint: 'e.g. Rimi, Bolt, Netflix',
                  prefixIcon: Icons.storefront_outlined,
                  controller: _merchantController,
                ),

                const SizedBox(height: 18),

                AppPickerField(
                  label: 'Date',
                  prefixIcon: Icons.calendar_today_outlined,
                  value: widget.showTodayLabel
                      ? formatDateWithToday(_date)
                      : formatDate(_date),
                  onTap: _pickDate,
                ),

                const SizedBox(height: 18),

                AppPickerField(
                  label: 'Category',
                  prefixIcon: Icons.sell_outlined,
                  hint: 'Assigned automatically',
                  onTap: _pickCategory,
                  child: _category == null
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: CategoryPill(_category!),
                        ),
                ),

                const SizedBox(height: 18),

                FieldLabel(
                  'Items (optional)',
                  trailing: _addingItem
                      ? null
                      : AddItemButton(
                          onPressed: () => setState(() => _addingItem = true),
                        ),
                ),

                // New item input sits above the existing items.
                if (_addingItem)
                  _ItemInputCard(
                    onAdd: _addItem,
                    onCancel: () => setState(() => _addingItem = false),
                  ),

                for (final item in _items)
                  EditableItemTile(
                    item: item,
                    onRemove: () => setState(() => _items.remove(item)),
                  ),

                const SizedBox(height: 8),

                RecurringToggleCard(
                  value: _recurring,
                  onChanged: (value) => setState(() => _recurring = value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline card where the user types a new item's name, quantity and price.
class _ItemInputCard extends StatefulWidget {
  const _ItemInputCard({required this.onAdd, required this.onCancel});

  final ValueChanged<ReceiptLineItem> onAdd;
  final VoidCallback onCancel;

  @override
  State<_ItemInputCard> createState() => _ItemInputCardState();
}

class _ItemInputCardState extends State<_ItemInputCard> {
  final _nameController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _priceController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  double _parse(TextEditingController controller) {
    return double.tryParse(controller.text.trim().replaceAll(',', '.')) ?? 0;
  }

  void _submit() {
    final name = _nameController.text.trim();
    final quantity = _parse(_quantityController);
    final price = _parse(_priceController);

    if (name.isEmpty || quantity <= 0 || price <= 0) {
      showDemoSnackBar(context, 'Enter an item name, quantity and price.');
      return;
    }

    final quantityText = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toString();

    widget.onAdd(
      ReceiptLineItem(
        name: name,
        detail: '$quantityText × ${formatEuro(price)}',
        amount: double.parse((quantity * price).toStringAsFixed(2)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ExpenseColors.greenSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Item name',
            hint: 'e.g. Milk 2.5% 1 L',
            controller: _nameController,
          ),

          const SizedBox(height: 12),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Quantity',
                  hint: '1',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  controller: _quantityController,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Unit price',
                  hint: '0.00',
                  prefixIcon: Icons.euro,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  controller: _priceController,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cancel',
                  isOutlined: true,
                  onPressed: widget.onCancel,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Add item',
                  icon: Icons.add,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}