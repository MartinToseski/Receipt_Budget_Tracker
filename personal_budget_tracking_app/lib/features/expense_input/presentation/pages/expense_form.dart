import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'expense_ui.dart';

class ExpenseFormData {
  const ExpenseFormData({
    required this.merchant,
    required this.amount,
    required this.currency,
    required this.date,
    required this.category,
    required this.recurring,
    required this.frequency,
    required this.items,
  });

  final String merchant;
  final double amount;
  final String currency;
  final DateTime date;
  final String category;
  final bool recurring;
  final String frequency;
  final List<ReceiptLineItem> items;
}

/// Form body shared by "New expense" and "Edit expense".
class ExpenseForm extends StatefulWidget {
  const ExpenseForm({
    super.key,
    this.initialAmount,
    this.initialCurrency = 'EUR',
    this.initialMerchant,
    this.initialDate,
    this.initialCategory,
    this.initialItems,
    this.showTodayLabel = false,
    this.initialRecurring = false,
    this.initialFrequency = 'monthly',
    this.canChangeRecurring = false,
    this.calculateAmountFromItems = false,
    this.requiresPricedItems = false,
    this.showRecurringFrequency = false,
    this.createScheduleOnly = false,
    required this.onSubmit,
    this.isSubmitting = false,
  });

  final double? initialAmount;
  final String initialCurrency;
  final String? initialMerchant;
  final DateTime? initialDate;
  final String? initialCategory;
  final List<ReceiptLineItem>? initialItems;
  final bool showTodayLabel;
  final bool initialRecurring;
  final String initialFrequency;
  final bool canChangeRecurring;
  final bool calculateAmountFromItems;
  final bool requiresPricedItems;
  final bool showRecurringFrequency;
  final bool createScheduleOnly;

  final ValueChanged<ExpenseFormData> onSubmit;
  final bool isSubmitting;

  @override
  ExpenseFormState createState() => ExpenseFormState();
}

class ExpenseFormState extends State<ExpenseForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _merchantController;
  late final TextEditingController _amountController;
  final _scheduleAmountController = TextEditingController();
  late final TextEditingController _currencyController;

  late DateTime _date;
  DateTime _firstDueDate = DateUtils.dateOnly(DateTime.now());
  late String _frequency;
  String? _category;
  late List<ReceiptLineItem> _items;
  late bool _recurring;

  bool _addingItem = false;
  int? _editingItemIndex;

  double? _lineTotal(ReceiptLineItem item) =>
      item.totalPrice ?? calculateLineTotal(item.quantity, item.unitPrice);

  double get _itemsTotal => _items.fold<double>(
    0,
    (total, item) =>
        total +
        (widget.requiresPricedItems ? _lineTotal(item) ?? 0 : item.amount),
  );

  bool get _createsSchedule => widget.createScheduleOnly && _recurring;

  TextEditingController get _activeAmountController =>
      _createsSchedule ? _scheduleAmountController : _amountController;

  bool get _usesItemTotal =>
      !_createsSchedule &&
      (widget.requiresPricedItems ||
          (widget.calculateAmountFromItems && _items.isNotEmpty));
  String get _currency => _currencyController.text.trim().toUpperCase();

  void _syncAmountWithItems() {
    if (widget.calculateAmountFromItems || widget.requiresPricedItems) {
      _amountController.text = _itemsTotal.toStringAsFixed(2);
    }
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
    _currencyController = TextEditingController(text: widget.initialCurrency)
      ..addListener(_refreshCurrency);

    _date = widget.initialDate ?? DateTime.now();
    _category = widget.initialCategory;
    _items = List<ReceiptLineItem>.from(widget.initialItems ?? []);
    _recurring = widget.initialRecurring;
    _frequency = widget.initialFrequency;
    if (_createsSchedule) {
      _firstDueDate = DateUtils.dateOnly(_date);
      _scheduleAmountController.text = _amountController.text;
    }
    if (widget.requiresPricedItems) _syncAmountWithItems();
  }

  void _refreshCurrency() => setState(() {});

  void _toggleRecurring(bool value) {
    if (value &&
        widget.createScheduleOnly &&
        _scheduleAmountController.text.isEmpty) {
      _scheduleAmountController.text = _amountController.text;
    }
    setState(() => _recurring = value);
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _amountController.dispose();
    _scheduleAmountController.dispose();
    _currencyController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final createsSchedule = _createsSchedule;
    final picked = createsSchedule
        ? await pickRecurringDueDate(context, _firstDueDate)
        : await pickExpenseDate(context, _date);

    if (picked != null && mounted) {
      setState(() {
        if (createsSchedule) {
          _firstDueDate = picked;
        } else {
          _date = picked;
        }
      });
    }
  }

  Future<void> _pickCategory() async {
    final picked = await showCategoryPicker(context, current: _category);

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

    if (!_createsSchedule && (_addingItem || _editingItemIndex != null)) {
      showDemoSnackBar(context, 'Save or cancel the open item first.');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final merchant = _merchantController.text.trim();

    if (widget.requiresPricedItems &&
        _items.any((item) => _lineTotal(item) == null)) {
      showDemoSnackBar(context, 'Enter a total for every receipt item.');
      return;
    }

    final amount = _usesItemTotal
        ? _itemsTotal
        : double.tryParse(
            _activeAmountController.text.trim().replaceAll(',', '.'),
          );

    if (amount == null || !amount.isFinite || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.requiresPricedItems
                ? 'Add receipt items with a total greater than zero.'
                : 'Enter a valid expense amount greater than zero.',
          ),
        ),
      );
      return;
    }

    widget.onSubmit(
      ExpenseFormData(
        merchant: merchant,
        amount: amount,
        currency: _currency,
        date: _createsSchedule ? _firstDueDate : _date,
        category: _category ?? '',
        recurring: _recurring,
        frequency: _frequency,
        items: _createsSchedule ? const [] : List<ReceiptLineItem>.from(_items),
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
                      controller: _activeAmountController,
                      enabled: !_usesItemTotal,
                    ),

                    AppTextField(
                      label: 'Currency',
                      hint: 'EUR',
                      controller: _currencyController,
                      validator: (_) => isCurrencyCode(_currency)
                          ? null
                          : 'Enter a three-letter currency code',
                    ),

                    const SizedBox(height: 26),

                    AppTextField(
                      label: _createsSchedule ? 'Name' : 'Merchant',
                      hint: 'e.g. Rimi, Bolt, Netflix',
                      prefixIcon: Icons.storefront_outlined,
                      controller: _merchantController,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return _createsSchedule
                              ? 'Enter a name'
                              : 'Enter a merchant name';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    AppPickerField(
                      label: _createsSchedule ? 'First due date' : 'Date',
                      prefixIcon: Icons.calendar_today_outlined,
                      value: _createsSchedule
                          ? formatDateWithToday(_firstDueDate)
                          : widget.showTodayLabel
                          ? formatDateWithToday(_date)
                          : formatDate(_date),
                      onTap: _pickDate,
                    ),

                    const SizedBox(height: 18),

                    AppPickerField(
                      label: 'Category',
                      prefixIcon: Icons.sell_outlined,
                      hint: _createsSchedule && !widget.canChangeRecurring
                          ? 'Select category'
                          : 'Assigned automatically',
                      onTap: _pickCategory,
                      child: _category == null
                          ? null
                          : Align(
                              alignment: Alignment.centerLeft,
                              child: CategoryPill(_category!),
                            ),
                    ),

                    const SizedBox(height: 18),

                    if (widget.canChangeRecurring)
                      RecurringToggleCard(
                        value: _recurring,
                        description: widget.showRecurringFrequency
                            ? 'Set how often this expense repeats'
                            : 'Repeat monthly from this date',
                        onChanged: _toggleRecurring,
                      ),
                    if (_recurring && widget.showRecurringFrequency) ...[
                      const SizedBox(height: 12),
                      RecurringFrequencyField(
                        frequency: _frequency,
                        onChanged: (value) =>
                            setState(() => _frequency = value),
                      ),
                    ],
                    if (!_createsSchedule) ...[
                      const SizedBox(height: 18),
                      FieldLabel(
                        widget.requiresPricedItems ? 'Receipt items' : 'Items',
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
                          showLineTotal: widget.requiresPricedItems,
                          currency: _currency,
                          onSave: _addItem,
                          onCancel: () {
                            setState(() {
                              _addingItem = false;
                            });
                          },
                        ),

                      if (_editingItemIndex != null)
                        _ItemInputCard(
                          showLineTotal: widget.requiresPricedItems,
                          key: ValueKey('edit-$_editingItemIndex'),
                          currency: _currency,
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
                          showTotal: widget.requiresPricedItems,
                          item: item,
                          currency: _currency,
                          onEdit: () {
                            setState(() {
                              _addingItem = false;
                              _editingItemIndex = index;
                            });
                          },
                          onRemove: () => _removeItem(index),
                        );
                      }),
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
}

/// Inline card where the user enters an item's name, quantity and unit price.
class _ItemInputCard extends StatefulWidget {
  const _ItemInputCard({
    super.key,
    required this.currency,
    required this.onSave,
    required this.onCancel,
    required this.showLineTotal,
    this.initialItem,
  });

  final ValueChanged<ReceiptLineItem> onSave;
  final VoidCallback onCancel;
  final bool showLineTotal;
  final ReceiptLineItem? initialItem;
  final String currency;

  @override
  State<_ItemInputCard> createState() => _ItemInputCardState();
}

class _ItemInputCardState extends State<_ItemInputCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late final TextEditingController _priceController;
  late final TextEditingController _lineTotalController;

  @override
  void initState() {
    super.initState();

    final item = widget.initialItem;
    final match = item != null && item.unitPrice == null && item.quantity == 1
        ? RegExp(r'^([\d.,]+)\s*([a-zA-Z]+)?\s*[×x]\s*€?\s*([\d.,]+)$')
              .firstMatch(item.detail.trim())
        : null;

    _nameController = TextEditingController(text: item?.name ?? '');
    _quantityController = TextEditingController(
      text:
          match?.group(1)?.replaceAll(',', '.') ??
          item?.quantity.toString() ??
          '1',
    );
    _priceController = TextEditingController(
      text:
          item?.unitPrice?.toString() ??
          match?.group(3)?.replaceAll(',', '.') ??
          '',
    );
    _lineTotalController = TextEditingController(
      text:
          (item?.totalPrice ??
                  calculateLineTotal(
                    _parse(_quantityController),
                    _parse(_priceController),
                  ))
              ?.toStringAsFixed(2) ??
          '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    _lineTotalController.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController controller) {
    return double.tryParse(controller.text.trim().replaceAll(',', '.'));
  }

  void _updateLineTotal(String _) {
    final total = calculateLineTotal(
      _parse(_quantityController),
      _parse(_priceController),
    );
    _lineTotalController.text = total?.toStringAsFixed(2) ?? '';
  }

  void _submit() {
    final name = _nameController.text.trim();
    final quantity = _parse(_quantityController);
    final price = _parse(_priceController);
    final lineTotal = _parse(_lineTotalController);

    if (name.isEmpty ||
        quantity == null ||
        !quantity.isFinite ||
        quantity <= 0 ||
        (_priceController.text.trim().isNotEmpty &&
            (price == null || !price.isFinite || price < 0)) ||
        lineTotal == null ||
        !lineTotal.isFinite ||
        lineTotal < 0) {
      showDemoSnackBar(
        context,
        'Enter an item name, valid quantity and price.',
      );
      return;
    }

    final item = widget.initialItem;
    widget.onSave(
      ReceiptLineItem(
        id: item?.id,
        productName: name,
        quantity: quantity,
        unitPrice: price,
        totalPrice: lineTotal,
        detail: item?.detail ?? '',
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
                  onChanged: _updateLineTotal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Unit price (${widget.currency})',
                  hint: '0.00',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  controller: _priceController,
                  onChanged: _updateLineTotal,
                ),
              ),
            ],
          ),

          if (widget.showLineTotal) ...[
            const SizedBox(height: 12),
            AppTextField(
              label: 'Line total (${widget.currency})',
              hint: 'Calculated from quantity and unit price',
              readOnly: true,
              controller: _lineTotalController,
            ),
          ],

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
                  label: widget.initialItem == null ? 'Add item' : 'Save item',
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
