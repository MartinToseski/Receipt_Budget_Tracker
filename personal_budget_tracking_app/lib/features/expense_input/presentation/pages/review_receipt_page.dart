import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'expense_ui.dart';

class _ScannedItem {
  const _ScannedItem(
    this.name,
    this.quantity,
    this.amount, {
    this.lowConfidence = false,
  });

  final String name;
  final String quantity;
  final double amount;
  final bool lowConfidence;
}

const _scannedItems = [
  _ScannedItem('Milk 2.5% 1 L', '×2', 2.38),
  _ScannedItem('Chicken fillet', '0.82 kg', 7.37),
  _ScannedItem('Dish soap', '×1', 2.49),
  _ScannedItem('Ground coffee', '×1', 6.99, lowConfidence: true),
  _ScannedItem('Bread', '×1', 1.29),
  _ScannedItem('Apples 1 kg', '×1', 1.89),
  _ScannedItem('Cheese', '×1', 4.59),
  _ScannedItem('Bananas', '×1', 1.68),
  _ScannedItem('Yogurt', '×1', 5.49),
];

/// 09 Review scanned receipt (OCR) — sample data only.
class ReviewReceiptPage extends StatefulWidget {
  const ReviewReceiptPage({super.key});

  @override
  State<ReviewReceiptPage> createState() => _ReviewReceiptPageState();
}

class _ReviewReceiptPageState extends State<ReviewReceiptPage> {
  static const _initiallyVisible = 4;
  bool _showAll = false;

  // Pre-filled with the sample OCR result.
  final _merchantController = TextEditingController(text: 'Maxima');
  final _totalController = TextEditingController(text: '34.17');
  final _dateController = TextEditingController(text: '8 Nov 2026, 12:41');

  @override
  void dispose() {
    _merchantController.dispose();
    _totalController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _save() {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    // Close the review page and the scanner behind it.
    navigator
      ..pop()
      ..pop();
    // 16 Auto-categorised toast (demo: the receipt is not really saved).
    final detail =
        '${_merchantController.text} · €${_totalController.text} sorted automatically';
    showCategorisedToast(
      messenger,
      category: 'Groceries',
      detail: detail,
      onChange: () async {
        // The review page is gone; open the picker from the page now shown.
        final picked = await showCategoryPicker(
          navigator.overlay!.context,
          current: 'Groceries',
        );
        if (picked != null) {
          showCategorisedToast(messenger, category: picked, detail: detail);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = _showAll
        ? _scannedItems
        : _scannedItems.take(_initiallyVisible).toList();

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
                    _buildSummaryBanner(),

                    const SizedBox(height: 22),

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

                    const SizedBox(height: 18),

                    AppTextField(
                      label: 'Date',
                      prefixIcon: Icons.calendar_today_outlined,
                      controller: _dateController,
                    ),

                    const SizedBox(height: 18),

                    const FieldLabel('Items'),
                    for (final item in visibleItems) _ScannedItemTile(item: item),

                    if (!_showAll)
                      Center(
                        child: TextButton(
                          onPressed: () => setState(() => _showAll = true),
                          child: Text(
                            '+ ${_scannedItems.length - _initiallyVisible} more items',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  Widget _buildSummaryBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ExpenseColors.greenSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 18,
              color: ExpenseColors.muted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_scannedItems.length} items found',
                  style: const TextStyle(
                    color: ExpenseColors.green,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Totals match the receipt',
                  style: TextStyle(color: ExpenseColors.green, fontSize: 11),
                ),
              ],
            ),
          ),
          const Icon(Icons.check, color: ExpenseColors.green, size: 22),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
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
                  label: 'Retake',
                  isOutlined: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Save expense',
                  icon: Icons.check,
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannedItemTile extends StatelessWidget {
  const _ScannedItemTile({required this.item});

  final _ScannedItem item;

  @override
  Widget build(BuildContext context) {
    final low = item.lowConfidence;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: low ? ExpenseColors.amberSoft : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: low ? ExpenseColors.amber : ExpenseColors.border,
          width: low ? 1.5 : 1,
        ),
      ),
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
                if (low) ...[
                  const SizedBox(height: 3),
                  const Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 13,
                        color: ExpenseColors.amber,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Low confidence — check it',
                        style: TextStyle(color: ExpenseColors.amber, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Text(
            item.quantity,
            style: const TextStyle(color: ExpenseColors.muted, fontSize: 11),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 52,
            child: Text(
              formatEuro(item.amount),
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: ExpenseColors.dark,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}