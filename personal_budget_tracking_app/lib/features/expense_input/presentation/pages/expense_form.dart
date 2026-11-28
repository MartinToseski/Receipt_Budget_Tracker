
import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'expense_ui.dart';

class ExpenseFormData {
  const ExpenseFormData({
    required this.merchant,
    required this.amount,
    required this.date,
    required this.category,
    required this.recurring,
    required this.items,
  });

  final String merchant;
  final double amount;
  final DateTime date;
  final String category;
  final bool recurring;
  final List<ReceiptLineItem> items;
}

/// Form body shared by "New expense" and "Edit expense".
class ExpenseForm extends StatefulWidget {
  const ExpenseForm({
    super.key,
    this.initialAmount,
    this.initialMerchant,
    this.initialDate,
    this.initialCategory,
    this.initialItems,
    this.showTodayLabel = false,
    this.initialRecurring = false,
    required this.onSubmit,
    this.isSubmitting = false,
  });

  final double? initialAmount;
  final String? initialMerchant;
  final DateTime? initialDate;
  final String? initialCategory;
  final List<ReceiptLineItem>? initialItems;
  final bool showTodayLabel;
  final bool initialRecurring;

  final ValueChanged<ExpenseFormData> onSubmit;
  final bool isSubmitting;

  @override
  ExpenseFormState createState() => ExpenseFormState();
}

class ExpenseFormState extends State<ExpenseForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _merchantController;
  late final TextEditingController _amountController;

  late DateTime _date;
  String? _category;
  late List<ReceiptLineItem> _items;
  late bool _recurring;

  bool _addingItem = false;
  int? _editingItemIndex;

  double get _itemsTotal => _items.fold<double>(
        0,
        (total, item) => total + item.amount,
      );

  void _syncAmountWithItems() {
    // An empty item list means the amount is manually editable again.
    // Reset it to zero rather than retaining the previous item total.
    _amountController.text = _itemsTotal.toStringAsFixed(2);
  }

  @override
  void initState() {
    super.initState();

    _merchantController = TextEditingController(
      text: widget.initialMerchant ?? '',
    );

    _amountController = TextEditingController(
      text: widget.initialAmount?.toStringAsFixed(2) ?? '',
    );

    _date = widget.initialDate ?? DateTime.now();
    _category = widget.initialCategory;
    _items = List<ReceiptLineItem>.from(widget.initialItems ?? []);
    _recurring = widget.initialRecurring;

    // Preserve the supplied manual amount when there are no items.
    if (_items.isNotEmpty) {
      _syncAmountWithItems();
    }
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickExpenseDate(context, _date);

    if (picked != null && mounted) {
      setState(() {
        _date = picked;
      });
    }
  }

  Future<void> _pickCategory() async {
    final picked = await showCategoryPicker(
      context,
      current: _category,
    );

    if (picked != null && mounted) {
      setState(() {
        _category = picked;
      });
    }
  }

  void _addItem(ReceiptLineItem item) {
    setState(() {
      _items.insert(0, item);
      _addingItem = false;
      _syncAmountWithItems();
    });
  }

  void _updateItem(int index, ReceiptLineItem item) {
    setState(() {
      _items[index] = item;
      _editingItemIndex = null;
      _syncAmountWithItems();
    });
  }

  void _removeItem(int index) {
    setState(() {
      _items.removeAt(index);
      _editingItemIndex = null;
      _syncAmountWithItems();
    });
  }

  /// Validates the form and sends its data to the parent page.
  void submit() {
    if (widget.isSubmitting) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final merchant = _merchantController.text.trim();

    final amount = _items.isNotEmpty
      ? _itemsTotal
      : double.tryParse(
          _amountController.text.trim().replaceAll(',', '.'),
        );

    if (amount == null || !amount.isFinite || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid expense amount greater than zero.',
          ),
        ),
      );
      return;
    }

    widget.onSubmit(
      ExpenseFormData(
        merchant: merchant,
        amount: amount,
        date: _date,
        category: _category ?? '',
        recurring: _recurring,
        items: List<ReceiptLineItem>.from(_items),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      absorbing: widget.isSubmitting,
      child: Form(
        key: _formKey,
        child: BubbleInputTheme(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AmountInput(
                      controller: _amountController,
                      enabled: _items.isEmpty,
                    ),

                    const SizedBox(height: 26),

                    AppTextField(
                      label: 'Merchant',
                      hint: 'e.g. Rimi, Bolt, Netflix',
                      prefixIcon: Icons.storefront_outlined,
                      controller: _merchantController,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter a merchant name';
                        }
                        return null;
                      },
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
                      trailing: _addingItem || _editingItemIndex != null
                          ? null
                          : AddItemButton(
                              onPressed: () {
                                setState(() {
                                  _editingItemIndex = null;
                                  _addingItem = true;
                                });
                              },
                            ),
                    ),

                    if (_addingItem)
                      _ItemInputCard(
                        onSave: _addItem,
                        onCancel: () {
                          setState(() {
                            _addingItem = false;
                          });
                        },
                      ),

                    if (_editingItemIndex != null)
                      _ItemInputCard(
                        key: ValueKey('edit-$_editingItemIndex'),
                        initialItem: _items[_editingItemIndex!],
                        onSave: (item) =>
                            _updateItem(_editingItemIndex!, item),
                        onCancel: () {
                          setState(() {
                            _editingItemIndex = null;
                          });
                        },
                      ),

                    ..._items.asMap().entries.map((entry) {
                      final index = entry.key;
                      final item = entry.value;

                      return EditableItemTile(
                        item: item,
                        onEdit: () {
                          setState(() {
                            _addingItem = false;
                            _editingItemIndex = index;
                          });
                        },
                        onRemove: () => _removeItem(index),
                      );
                    }),

                    const SizedBox(height: 8),

                    RecurringToggleCard(
                      value: _recurring,
                      onChanged: (value) {
                        setState(() {
                          _recurring = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline card where the user enters an item's name, quantity and unit price.
class _ItemInputCard extends StatefulWidget {
  const _ItemInputCard({
    super.key,
    required this.onSave,
    required this.onCancel,
    this.initialItem,
  });

  final ValueChanged<ReceiptLineItem> onSave;
  final VoidCallback onCancel;
  final ReceiptLineItem? initialItem;

  @override
  State<_ItemInputCard> createState() => _ItemInputCardState();
}

class _ItemInputCardState extends State<_ItemInputCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late final TextEditingController _priceController;
  late final String _quantityUnit;

  @override
  void initState() {
    super.initState();

    final item = widget.initialItem;
    final match = item == null
        ? null
        : RegExp(r'^([\d.,]+)\s*([a-zA-Z]+)?\s*[×x]\s*€?\s*([\d.,]+)$')
            .firstMatch(item.detail.trim());

    _quantityUnit = match?.group(2) ?? '';
    _nameController = TextEditingController(text: item?.name ?? '');
    _quantityController = TextEditingController(
      text: match?.group(1)?.replaceAll(',', '.') ?? '1',
    );
    _priceController = TextEditingController(
      text: match?.group(3)?.replaceAll(',', '.') ??
          item?.amount.toStringAsFixed(2) ??
          '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  double _parse(TextEditingController controller) {
    return double.tryParse(
          controller.text.trim().replaceAll(',', '.'),
        ) ??
        0;
  }

  void _submit() {
    final name = _nameController.text.trim();
    final quantity = _parse(_quantityController);
    final price = _parse(_priceController);

    if (name.isEmpty ||
        !quantity.isFinite ||
        !price.isFinite ||
        quantity <= 0 ||
        price <= 0) {
      showDemoSnackBar(
        context,
        'Enter an item name, valid quantity and price.',
      );
      return;
    }

    final quantityText = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toString();

    final lineAmount = double.parse(
      (quantity * price).toStringAsFixed(2),
    );

    widget.onSave(
      ReceiptLineItem(
        name: name,
        detail: '$quantityText${_quantityUnit.isEmpty ? '' : ' $_quantityUnit'} × ${formatEuro(price)}',
        amount: lineAmount,
        category: widget.initialItem?.category,
        isSummary: widget.initialItem?.isSummary ?? false,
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
                  label: widget.initialItem == null ? 'Add item' : 'Save changes',
                  icon: widget.initialItem == null ? Icons.add : Icons.check,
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
