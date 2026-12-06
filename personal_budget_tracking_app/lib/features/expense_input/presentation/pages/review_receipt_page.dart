import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/receipt_service.dart';
import '../../../categories/presentation/categorisation_feedback.dart';
import 'expense_ui.dart';

class _ReceiptDraftItem {
  _ReceiptDraftItem({
    required this.name,
    required this.detail,
    required this.amount,
    required this.isSummary,
  });

  final TextEditingController name;
  final TextEditingController detail;
  final TextEditingController amount;
  bool isSummary;

  factory _ReceiptDraftItem.fromJson(Map<String, dynamic> json) {
    return _ReceiptDraftItem(
      name: TextEditingController(text: json['name']?.toString() ?? ''),
      detail: TextEditingController(text: json['detail']?.toString() ?? ''),
      amount: TextEditingController(text: json['amount']?.toString() ?? ''),
      isSummary: json['is_summary'] == true,
    );
  }

  void dispose() {
    name.dispose();
    detail.dispose();
    amount.dispose();
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name.text.trim(),
      'detail': detail.text.trim(),
      'amount': _parseAmount(amount.text).toStringAsFixed(2),
      'category': '',
      'is_summary': isSummary,
    };
  }
}

double _parseAmount(String value) {
  return double.tryParse(value.trim().replaceAll(',', '.')) ?? double.nan;
}

class ReviewReceiptPage extends StatefulWidget {
  const ReviewReceiptPage({super.key, required this.receiptData});

  final Map<String, dynamic> receiptData;

  @override
  State<ReviewReceiptPage> createState() => _ReviewReceiptPageState();
}

class _ReviewReceiptPageState extends State<ReviewReceiptPage> {
  final ReceiptService _receiptService = ReceiptService();

  late final TextEditingController _merchantController;
  late final TextEditingController _totalController;
  late final TextEditingController _dateController;

  late final int? _receiptId;
  late final List<_ReceiptDraftItem> _items;
  late final List<String> _warnings;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    final data = widget.receiptData;

    _receiptId = int.tryParse(data['receipt_id']?.toString() ?? '');

    _merchantController = TextEditingController(
      text: data['merchant']?.toString() ?? '',
    );
    _totalController = TextEditingController(
      text: data['total']?.toString() ?? '',
    );
    _dateController = TextEditingController(
      text:
          data['date']?.toString() ??
          DateTime.now().toIso8601String().substring(0, 10),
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
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _totalController.dispose();
    _dateController.dispose();

    for (final item in _items) {
      item.dispose();
    }

    super.dispose();
  }

  double get _itemsTotal {
    return _items.where((item) => !item.isSummary).fold<double>(0, (
      total,
      item,
    ) {
      final amount = _parseAmount(item.amount.text);
      return total + (amount.isFinite ? amount : 0);
    });
  }

  double? get _receiptTotal {
    final value = _parseAmount(_totalController.text);
    return value.isFinite ? value : null;
  }

  Future<void> _pickDate() async {
    final current = DateTime.tryParse(_dateController.text) ?? DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      _dateController.text =
          '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
      setState(() {});
    }
  }

  void _addItem() {
    setState(() {
      _items.add(
        _ReceiptDraftItem(
          name: TextEditingController(),
          detail: TextEditingController(),
          amount: TextEditingController(),
          isSummary: false,
        ),
      );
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
    final amount = _receiptTotal;

    if (merchant.isEmpty) {
      _showError('Enter the merchant name.');
      return;
    }

    if (date == null) {
      _showError('Enter a valid date in YYYY-MM-DD format.');
      return;
    }

    if (amount == null || amount <= 0) {
      _showError('Enter a valid total greater than zero.');
      return;
    }

    final itemData = <Map<String, dynamic>>[];

    for (final item in _items) {
      final name = item.name.text.trim();
      final itemAmount = _parseAmount(item.amount.text);

      if (name.isEmpty || !itemAmount.isFinite || itemAmount < 0) {
        _showError('Check each item name and amount.');
        return;
      }

      itemData.add(item.toJson());
    }

    setState(() => _isSaving = true);

    try {
      final saved = await _receiptService.saveReceipt(
        receiptId: _receiptId,
        merchant: merchant,
        date: _dateController.text.trim(),
        amount: amount,
        items: itemData,
      );

      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      final savedId = int.tryParse(saved['id'].toString());

      // Close review and scanner, returning to the expense list.
      navigator
        ..pop()
        ..pop(true);

      if (savedId != null) {
        CategorisationFeedback.watch(
          messenger,
          savedId,
          chosenCategory: '',
          navigator: navigator,
        );
      }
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
    final total = _receiptTotal;
    final difference = total == null ? null : total - _itemsTotal;

    return BubbleInputTheme(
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
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSummary(difference),
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: AppTextField(
                            label: 'Merchant',
                            prefixIcon: Icons.storefront_outlined,
                            controller: _merchantController,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: AppTextField(
                            label: 'Total',
                            prefixIcon: Icons.euro,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            controller: _totalController,
                          ),
                        ),
                      ],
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
                        child: Text(_dateController.text),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(child: FieldLabel('Items')),
                        TextButton.icon(
                          onPressed: _addItem,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add item'),
                        ),
                      ],
                    ),
                    if (_items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          'No items were extracted. You can add them manually.',
                          style: TextStyle(color: ExpenseColors.muted),
                        ),
                      ),
                    for (var i = 0; i < _items.length; i++) _buildItemEditor(i),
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
    );
  }

  Widget _buildSummary(double? difference) {
    final matches = difference != null && difference.abs() < 0.01;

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
            '${_items.length} items extracted',
            style: const TextStyle(
              color: ExpenseColors.green,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            difference == null
                ? 'Enter the receipt total to compare it with the items.'
                : matches
                ? 'Item total matches the receipt total.'
                : 'Item total differs from the receipt total by '
                      '${formatEuro(difference.abs())}. Check the values.',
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
                child: AppTextField(label: 'Item name', controller: item.name),
              ),
              IconButton(
                tooltip: 'Remove item',
                onPressed: () => _removeItem(index),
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
                  label: 'Quantity / detail',
                  controller: item.detail,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTextField(
                  label: 'Line amount',
                  prefixIcon: Icons.euro,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  controller: item.amount,
                ),
              ),
            ],
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: item.isSummary,
            title: const Text(
              'Summary row (tax, discount, subtotal, etc.)',
              style: TextStyle(fontSize: 12),
            ),
            onChanged: (value) {
              setState(() => item.isSummary = value ?? false);
            },
          ),
        ],
      ),
    );
  }
}
