import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/receipt_service.dart';
import '../../models/expense_model.dart';
import 'expense_ui.dart';

class _ReceiptDraftItem {
  _ReceiptDraftItem({
    required String productName,
    required String quantity,
    required String unitPrice,
  }) : productName = TextEditingController(text: productName),
       quantity = TextEditingController(text: quantity),
       unitPrice = TextEditingController(text: unitPrice),
       totalPrice = TextEditingController() {
    updateLineTotal();
  }

  final TextEditingController productName;
  final TextEditingController quantity;
  final TextEditingController unitPrice;
  final TextEditingController totalPrice;

  factory _ReceiptDraftItem.fromJson(Map<String, dynamic> json) {
    final quantity = json['quantity']?.toString() ?? '1';
    var unitPrice = json['unit_price']?.toString() ?? '';
    final count = _parseNumber(quantity);
    final printed = _parseNumber(json['total_price']?.toString() ?? '');
    if (unitPrice.isEmpty && count != null && count > 0 && printed != null) {
      final impliedPrice = (printed / count).toStringAsFixed(4);
      if (calculateLineTotal(count, _parseNumber(impliedPrice)) == printed) {
        unitPrice = impliedPrice;
      }
    }
    return _ReceiptDraftItem(
      productName: json['product_name']?.toString() ?? '',
      quantity: quantity,
      unitPrice: unitPrice,
    );
  }

  void dispose() {
    productName.dispose();
    quantity.dispose();
    unitPrice.dispose();
    totalPrice.dispose();
  }

  double? get lineTotal => calculateLineTotal(
    _parseNumber(quantity.text),
    _parseNumber(unitPrice.text),
  );

  void updateLineTotal() {
    totalPrice.text = lineTotal?.toStringAsFixed(2) ?? '';
  }

  Map<String, dynamic> toJson() {
    return {
      'product_name': productName.text.trim(),
      'quantity': _parseNumber(quantity.text)?.toString(),
      'unit_price': _parseNumber(unitPrice.text)?.toString(),
      'total_price': lineTotal?.toStringAsFixed(2),
      'category': '',
    };
  }
}

double? _parseNumber(String value) {
  final cleaned = value.trim().replaceAll(',', '.');

  if (cleaned.isEmpty) return null;

  final parsed = double.tryParse(cleaned);

  if (parsed == null || !parsed.isFinite) return null;

  return parsed;
}

class ReviewReceiptPage extends StatefulWidget {
  const ReviewReceiptPage({super.key, required this.receiptData, this.image});

  final Map<String, dynamic> receiptData;
  final XFile? image;

  @override
  State<ReviewReceiptPage> createState() => _ReviewReceiptPageState();
}

class _ReviewReceiptPageState extends State<ReviewReceiptPage> {
  final ReceiptService _receiptService = ReceiptService();

  late final TextEditingController _merchantController;
  late final double? _printedTotal;
  late final TextEditingController _dateController;
  late final TextEditingController _currencyController;
  Future<Uint8List>? _imageBytes;

  late final int? _receiptId;
  late final List<_ReceiptDraftItem> _items;
  late final List<String> _warnings;

  bool _isSaving = false;
  bool _recurring = false;
  String _frequency = 'monthly';
  String? _category;

  String get _currency => _currencyController.text.trim().toUpperCase();

  @override
  void initState() {
    super.initState();

    final data = widget.receiptData;
    _imageBytes = widget.image?.readAsBytes();
    final extractedCurrency = data['currency']?.toString() ?? '';
    _currencyController = TextEditingController(
      text: isCurrencyCode(extractedCurrency) ? extractedCurrency : 'EUR',
    )..addListener(_refreshSummary);

    _receiptId = int.tryParse(data['receipt_id']?.toString() ?? '');

    _merchantController = TextEditingController(
      text: data['merchant']?.toString() ?? '',
    );

    _printedTotal = _parseNumber(data['total']?.toString() ?? '');

    _dateController = TextEditingController(
      text: data['date']?.toString() ?? '',
    );

    final rawItems = data['items'] as List? ?? [];

    _items = rawItems
        .whereType<Map>()
        .map(
          (item) => _ReceiptDraftItem.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();

    _warnings = (data['warnings'] as List? ?? [])
        .map((warning) => warning.toString())
        .toList();

    if (data['error'] != null) {
      _warnings.add(data['error'].toString());
    }

    for (final item in _items) {
      _attachItemListeners(item);
    }
  }

  void _attachItemListeners(_ReceiptDraftItem item) {
    item.totalPrice.addListener(_refreshSummary);
  }

  void _refreshSummary() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _dateController.dispose();
    _currencyController.dispose();

    for (final item in _items) {
      item.dispose();
    }

    super.dispose();
  }

  double get _itemsTotal {
    return _items.fold<double>(0, (total, item) {
      return total + (item.lineTotal ?? 0);
    });
  }

  bool get _hasIncompleteLineTotals {
    return _items.any((item) => item.lineTotal == null);
  }

  Future<void> _pickDate() async {
    final current = DateTime.tryParse(_dateController.text) ?? DateTime.now();
    final picked = await pickExpenseDate(context, current);

    if (picked == null || !mounted) return;

    setState(() {
      _dateController.text = picked.toIso8601String().substring(0, 10);
    });
  }

  Future<void> _pickCategory() async {
    final picked = await showCategoryPicker(context, current: _category);
    if (mounted && picked != null) setState(() => _category = picked);
  }

  void _addItem() {
    final item = _ReceiptDraftItem(
      productName: '',
      quantity: '1',
      unitPrice: '',
    );

    _attachItemListeners(item);

    setState(() {
      _items.add(item);
    });
  }

  void _removeItem(int index) {
    setState(() {
      _items[index].dispose();
      _items.removeAt(index);
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;

    if (_receiptId == null) {
      _showError('Receipt identifier is missing. Upload the image again.');
      return;
    }

    final merchant = _merchantController.text.trim();
    final date = DateTime.tryParse(_dateController.text.trim());
    final amount = _itemsTotal;

    if (merchant.isEmpty) {
      _showError('Enter the merchant name.');
      return;
    }

    if (date == null) {
      _showError('Enter a valid receipt date.');
      return;
    }

    if (!isCurrencyCode(_currency)) {
      _showError('Enter a three-letter currency code.');
      return;
    }

    if (_items.length > 200) {
      _showError('A receipt cannot contain more than 200 items.');
      return;
    }

    final itemData = <Map<String, dynamic>>[];

    for (final item in _items) {
      final name = item.productName.text.trim();
      final quantity = _parseNumber(item.quantity.text);
      final unitPrice = _parseNumber(item.unitPrice.text);
      final totalPrice = item.lineTotal;

      if (name.isEmpty) {
        _showError('Every item needs a product name.');
        return;
      }

      if (quantity == null || quantity <= 0) {
        _showError('Enter a valid quantity for "$name".');
        return;
      }

      if (item.unitPrice.text.trim().isNotEmpty &&
          (unitPrice == null || unitPrice < 0)) {
        _showError('Enter a valid unit price for "$name".');
        return;
      }

      if (totalPrice == null) {
        _showError('Enter a unit price for "$name".');
        return;
      }

      itemData.add(item.toJson());
    }

    if (!amount.isFinite || amount <= 0) {
      _showError('Add receipt items with a total greater than zero.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final saved = await _receiptService.saveReceipt(
        receiptId: _receiptId,
        merchant: merchant,
        date: _dateController.text.trim(),
        amount: amount,
        currency: _currency,
        category: _category ?? '',
        recurring: _recurring,
        frequency: _recurring ? _frequency : null,
        items: itemData,
      );

      if (!mounted) return;

      Navigator.pop(context, ExpenseRecord.fromJson(saved));
    } catch (error) {
      if (mounted) {
        _showError('Could not save receipt: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final printedTotal = _printedTotal;
    final difference = printedTotal == null ? null : printedTotal - _itemsTotal;

    return PopScope(
      canPop: !_isSaving,
      child: BubbleInputTheme(
        child: Scaffold(
          appBar: expenseAppBar(
            toolbarHeight: 64,
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Check receipt'),
                SizedBox(height: 2),
                Text(
                  'Correct anything we misread',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: ExpenseColors.muted,
                  ),
                ),
              ],
            ),
          ),
          body: AbsorbPointer(
            absorbing: _isSaving,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_imageBytes != null)
                          FutureBuilder<Uint8List>(
                            future: _imageBytes,
                            builder: (context, snapshot) => snapshot.hasData
                                ? Padding(
                                    padding: const EdgeInsets.only(bottom: 16),
                                    child: Image.memory(
                                      snapshot.data!,
                                      height: 180,
                                      semanticLabel: 'Uploaded receipt',
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        _buildSummary(difference),
                        const SizedBox(height: 20),
                        AppTextField(
                          label: 'Merchant',
                          prefixIcon: Icons.storefront_outlined,
                          controller: _merchantController,
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          label: 'Currency',
                          hint: 'EUR',
                          controller: _currencyController,
                        ),
                        const SizedBox(height: 16),
                        InkWell(
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date',
                              prefixIcon: Icon(Icons.calendar_today_outlined),
                              border: OutlineInputBorder(),
                            ),
                            child: Text(
                              _dateController.text.isEmpty
                                  ? 'Select date'
                                  : _dateController.text,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        AppPickerField(
                          label: 'Category',
                          prefixIcon: Icons.sell_outlined,
                          hint: 'Assigned automatically',
                          value: _category,
                          onTap: _pickCategory,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            const Expanded(child: FieldLabel('Items')),
                            TextButton.icon(
                              onPressed: _isSaving ? null : _addItem,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Add item'),
                            ),
                          ],
                        ),
                        if (_items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: Text(
                              'Add an item to calculate the total.',
                              style: TextStyle(color: ExpenseColors.muted),
                            ),
                          ),
                        for (var i = 0; i < _items.length; i++)
                          _buildItemEditor(i),
                        const SizedBox(height: 16),
                        RecurringToggleCard(
                          value: _recurring,
                          description: 'Set how often this expense repeats',
                          onChanged: (value) =>
                              setState(() => _recurring = value),
                        ),
                        if (_recurring) ...[
                          const SizedBox(height: 12),
                          RecurringFrequencyField(
                            frequency: _frequency,
                            onChanged: (value) =>
                                setState(() => _frequency = value),
                          ),
                        ],
                        if (_warnings.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          _buildWarnings(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: ExpenseColors.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Discard',
                        isOutlined: true,
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppButton(
                        label: _isSaving ? 'Saving...' : 'Save expense',
                        icon: Icons.check,
                        onPressed: _isSaving ? null : _save,
                      ),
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

  Widget _buildSummary(double? difference) {
    final matches = difference != null && difference.abs() < 0.01;

    String message;

    if (_items.isEmpty) {
      message = 'Add receipt items to calculate the total.';
    } else if (_hasIncompleteLineTotals) {
      message = 'Enter any missing unit prices before saving.';
    } else if (difference == null) {
      message = 'Check that every purchased item is listed.';
    } else if (matches) {
      message = 'The totals match.';
    } else {
      message =
          'Difference ${formatExpenseAmount(difference.abs(), _currency)}. '
          'Check the item amounts and any discounts.';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ExpenseColors.greenSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total from items ${formatExpenseAmount(_itemsTotal, _currency)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (_printedTotal case final total?)
            Text('Printed total ${formatExpenseAmount(total, _currency)}'),
          Text(
            '${_items.length} items',
            style: const TextStyle(
              color: ExpenseColors.green,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            style: const TextStyle(color: ExpenseColors.dark, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildWarnings() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ExpenseColors.amberSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: ExpenseColors.amber,
                size: 18,
              ),
              SizedBox(width: 6),
              Text(
                'Review required',
                style: TextStyle(
                  color: ExpenseColors.amber,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final warning in _warnings)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '• $warning',
                style: const TextStyle(color: ExpenseColors.dark, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItemEditor(int index) {
    final item = _items[index];

    return Container(
      key: ObjectKey(item),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ExpenseColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Product name',
                  hint: 'e.g. Milk 2.5% 1 L',
                  controller: item.productName,
                ),
              ),
              IconButton(
                tooltip: 'Remove item',
                onPressed: _isSaving ? null : () => _removeItem(index),
                icon: const Icon(
                  Icons.delete_outline,
                  color: ExpenseColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Quantity',
                  hint: '1',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  controller: item.quantity,
                  onChanged: (_) => item.updateLineTotal(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTextField(
                  label: 'Unit price',
                  hint: 'Unknown',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  controller: item.unitPrice,
                  onChanged: (_) => item.updateLineTotal(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AppTextField(
            label: 'Line total',
            hint: 'Unknown',
            readOnly: true,
            controller: item.totalPrice,
          ),
        ],
      ),
    );
  }
}
