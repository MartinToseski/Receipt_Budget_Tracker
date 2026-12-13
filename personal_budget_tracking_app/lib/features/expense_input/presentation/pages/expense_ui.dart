import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../categories/category_store.dart';
import '../../../categories/presentation/pages/categories_page.dart';
import '../../models/expense_model.dart';

/// Shared colours, helpers and small widgets used by the expense pages.
/// Text inputs and buttons come from core/widgets (AppTextField, AppButton);
/// this file only holds the pieces those two widgets don't cover.

class ExpenseColors {
  ExpenseColors._();

  static const green = Color(0xFF08785C);
  static const greenSoft = Color(0xFFE3F2EB);
  static const dark = Color(0xFF17231F);
  static const label = Color(0xFF34443D); // same as AppTextField label
  static const muted = Color(0xFF718078);
  static const hint = Color(0xFF9AA59F);
  static const border = Color(0xFFE2E9E5);
  static const divider = Color(0xFFEDF0EE);
  static const danger = Color(0xFFD14343);
  static const dangerSoft = Color(0xFFFDECEC);
  static const amber = Color(0xFFB07100);
  static const amberSoft = Color(0xFFFFF6E3);
}

/// Same label style AppTextField uses, so custom fields line up with it.
const appFieldLabelStyle = TextStyle(
  color: ExpenseColors.label,
  fontWeight: FontWeight.w600,
  fontSize: 14,
);

/// One line on a receipt / one item inside an expense.
class ReceiptLineItem {
  final int? id;
  final String productName;
  final double quantity;
  final double? unitPrice;
  final double? totalPrice;
  final String? category;

  // Retained for older demo and manually entered items.
  final String detail;
  final bool isSummary;

  const ReceiptLineItem({
    this.id,
    String? productName,
    String? name,
    this.quantity = 1,
    this.unitPrice,
    double? totalPrice,
    double? amount,
    this.category,
    this.detail = '',
    this.isSummary = false,
  }) : productName = productName ?? name ?? '',
       totalPrice = totalPrice ?? amount;

  factory ReceiptLineItem.fromRecord(ExpenseItemRecord item) => ReceiptLineItem(
    id: item.id,
    productName: item.productName,
    quantity: item.quantity,
    unitPrice: item.unitPrice,
    totalPrice: item.totalPrice,
    category: item.category.isEmpty ? null : item.category,
    detail: item.detail,
    isSummary: item.isSummary,
  );

  ExpenseItemRecord toRecord() => ExpenseItemRecord(
    id: id,
    productName: productName,
    quantity: quantity,
    unitPrice: unitPrice,
    totalPrice: totalPrice,
    category: category ?? '',
  );

  // Compatibility getters for pages that have not yet been migrated.
  String get name => productName;
  double get amount => totalPrice ?? 0;

  String displayDetail(String currency) {
    if (unitPrice == null) {
      return detail.isNotEmpty ? detail : 'Quantity: $quantity';
    }

    return '$quantity × ${formatExpenseAmount(unitPrice!, currency)}';
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

String formatEuro(double amount) => '€${amount.toStringAsFixed(2)}';

String formatExpenseAmount(double amount, String currency) => currency == 'EUR'
    ? formatEuro(amount)
    : '$currency ${amount.toStringAsFixed(2)}';

double? calculateLineTotal(double? quantity, double? unitPrice) {
  if (quantity == null || unitPrice == null || quantity <= 0 || unitPrice < 0) {
    return null;
  }
  final quantityThousandths = quantity * 1000;
  final priceTenThousandths = unitPrice * 10000;
  if (!quantityThousandths.isFinite || !priceTenThousandths.isFinite) {
    return null;
  }

  // Match the API's decimal precision and round each line to cents, half up.
  final product =
      BigInt.from(quantityThousandths.round()) *
      BigInt.from(priceTenThousandths.round());
  final cents = (product + BigInt.from(50000)) ~/ BigInt.from(100000);
  return cents.toDouble() / 100;
}

bool isCurrencyCode(String value) => RegExp(r'^[A-Za-z]{3}$').hasMatch(value);

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String formatDateWithToday(DateTime d) {
  final now = DateTime.now();
  final isToday =
      d.year == now.year && d.month == now.month && d.day == now.day;
  return isToday ? 'Today, ${formatDate(d)}' : formatDate(d);
}

/// Turns the list page's "Today" / "Yesterday" labels into a date.
DateTime dateForLabel(String label) {
  final now = DateTime.now();
  return label == 'Yesterday' ? now.subtract(const Duration(days: 1)) : now;
}

/// Category the demo "Auto" button assigns to an uncategorised expense.
String suggestedCategoryFor(String merchant) {
  switch (merchant) {
    case 'Caffeine':
      return 'Coffee';
    case 'Bolt':
      return 'Transport';
    default:
      return 'Groceries';
  }
}

void showDemoSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Closes the current page and shows a demo message on the previous one.
void closeWithDemoMessage(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  Navigator.pop(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<DateTime?> pickExpenseDate(BuildContext context, DateTime initial) {
  final now = DateUtils.dateOnly(DateTime.now());
  final oldest = DateTime(now.year - 2);
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: initial.isBefore(oldest) ? initial : oldest,
    lastDate: initial.isAfter(now) ? initial : now,
  );
}

Future<DateTime?> pickRecurringDueDate(BuildContext context, DateTime initial) {
  final today = DateUtils.dateOnly(DateTime.now());
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: initial.isBefore(today) ? initial : today,
    lastDate: initial.year >= 2100 ? initial : DateTime(2100),
  );
}

class RecurringFrequencyField extends StatelessWidget {
  const RecurringFrequencyField({
    super.key,
    required this.frequency,
    required this.onChanged,
  });

  final String frequency;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: frequency,
    decoration: const InputDecoration(labelText: 'Frequency'),
    items: const [
      DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
      DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
      DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
    ],
    onChanged: (value) {
      if (value != null) onChanged(value);
    },
  );
}

/// 15 Choose / assign a category. Returns the chosen category name.
Future<String?> showCategoryPicker(
  BuildContext context, {
  String? current,
  String? subtitle,
  String? suggested,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _CategoryPickerSheet(
      initial: current ?? suggested,
      subtitle: subtitle,
      suggested: suggested,
    ),
  );
}

IconData expenseCategoryIcon(String category) {
  // The icon the user chose for the category; the name guess below is only a fallback.
  final stored = CategoryStore.byName(category);
  if (stored != null) return stored.icon;

  final value = category.trim().toLowerCase();

  if (value.isEmpty) {
    return Icons.receipt_long_outlined;
  }

  if (value.contains('grocer') ||
      value.contains('food') ||
      value.contains('restaurant') ||
      value.contains('coffee')) {
    return Icons.shopping_cart_outlined;
  }

  if (value.contains('transport') ||
      value.contains('travel') ||
      value.contains('fuel') ||
      value.contains('car')) {
    return Icons.directions_car_outlined;
  }

  if (value.contains('subscription') ||
      value.contains('music') ||
      value.contains('streaming')) {
    return Icons.music_note_outlined;
  }

  if (value.contains('health') ||
      value.contains('medical') ||
      value.contains('pharmacy')) {
    return Icons.medical_services_outlined;
  }

  if (value.contains('shopping') || value.contains('clothing')) {
    return Icons.shopping_bag_outlined;
  }

  if (value.contains('entertainment') ||
      value.contains('movie') ||
      value.contains('game')) {
    return Icons.movie_outlined;
  }

  if (value.contains('education') ||
      value.contains('school') ||
      value.contains('course')) {
    return Icons.school_outlined;
  }

  if (value.contains('housing') ||
      value.contains('home') ||
      value.contains('rent')) {
    return Icons.home_outlined;
  }

  return Icons.receipt_long_outlined;
}

/// The category list shown from ExpenseDetails (UC1). Part of the «boundary» CategoryIndex.
class _CategoryPickerSheet extends StatefulWidget {
  const _CategoryPickerSheet({this.initial, this.subtitle, this.suggested});

  final String? initial;
  final String? subtitle;
  final String? suggested;

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  late String? _selected = widget.initial;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (CategoryStore.categories.isEmpty) _load();
  }

  Future<void> _load() async {
    try {
      await CategoryStore.load();
      _error = null;
    } on Exception catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() {});
  }

  /// Suggested first, the default category last, the rest A–Z.
  List<Category> get _ordered {
    int rank(Category c) =>
        c.name == widget.suggested ? 0 : (c.isDefault ? 2 : 1);
    return [...CategoryStore.categories]..sort(
      (a, b) =>
          rank(a) != rank(b) ? rank(a) - rank(b) : a.name.compareTo(b.name),
    );
  }

  Future<void> _createNew() async {
    final created = await showCreateCategorySheet(context);
    if (created != null && mounted) {
      setState(() {
        CategoryStore.categories.add(created);
        _selected = created.name;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = _ordered;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose category',
                style: TextStyle(
                  color: ExpenseColors.dark,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  widget.subtitle!,
                  style: const TextStyle(
                    color: ExpenseColors.muted,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: ExpenseColors.danger),
                  ),
                )
              else if (categories.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: ExpenseColors.border),
                  itemBuilder: (_, i) {
                    final category = categories[i];
                    return InkWell(
                      onTap: () => setState(() => _selected = category.name),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            CategoryIconTile(category, size: 38),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                category.name,
                                style: const TextStyle(
                                  color: ExpenseColors.dark,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (category.name == widget.suggested) ...[
                              const _SuggestedBadge(),
                              const SizedBox(width: 12),
                            ],
                            _RadioDot(selected: category.name == _selected),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _createNew,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Create new category'),
                  style: TextButton.styleFrom(
                    foregroundColor: ExpenseColors.green,
                    padding: EdgeInsets.zero,
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              AppButton(
                label: 'Assign',
                onPressed: () => Navigator.pop(context, _selected),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestedBadge extends StatelessWidget {
  const _SuggestedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFDDF2EA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome, size: 12, color: ExpenseColors.green),
          SizedBox(width: 6),
          Text(
            'Suggested',
            style: TextStyle(
              color: ExpenseColors.green,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? ExpenseColors.green : null,
        border: selected
            ? null
            : Border.all(color: ExpenseColors.border, width: 2),
      ),
      child: selected
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : null,
    );
  }
}

/// 16 Auto-categorised toast: "Saved to Groceries · … · Change".
void showCategorisedToast(
  ScaffoldMessengerState messenger, {
  required String category,
  required String detail,
  VoidCallback? onChange,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // A SnackBar with an action stays until tapped unless persist is false.
        persist: false,
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1E2A26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Row(
          children: [
            const Icon(Icons.auto_awesome, size: 20, color: Color(0xFF7FE0B5)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saved to $category',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: const TextStyle(
                      color: Color(0xFFB9C6C1),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        action: onChange == null
            ? null
            : SnackBarAction(
                label: 'Change',
                textColor: const Color(0xFF7FE0B5),
                onPressed: onChange,
              ),
      ),
    );
}

/// App bar matching the existing pages (transparent, theme back button).
PreferredSizeWidget expenseAppBar({
  required Widget title,
  List<Widget>? actions,
  double? toolbarHeight,
}) {
  return AppBar(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    toolbarHeight: toolbarHeight,
    centerTitle: false,
    title: title,
    actions: [...?actions, const SizedBox(width: 8)],
  );
}

// ---------------------------------------------------------------------------
// Widgets
// ---------------------------------------------------------------------------

class SaveTextButton extends StatelessWidget {
  const SaveTextButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: const Text(
        'Save',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Gives every AppTextField / AppPickerField below it the white rounded
/// "bubble" look, without changing AppTextField or the global app theme.
class BubbleInputTheme extends StatelessWidget {
  const BubbleInputTheme({super.key, required this.child});

  final Widget child;

  static OutlineInputBorder _border(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          hintStyle: const TextStyle(color: ExpenseColors.hint),
          prefixIconColor: ExpenseColors.muted,
          suffixIconColor: ExpenseColors.muted,
          border: _border(ExpenseColors.border),
          enabledBorder: _border(ExpenseColors.border),
          focusedBorder: _border(ExpenseColors.green, 1.5),
        ),
      ),
      child: child,
    );
  }
}

/// Tappable field (date, category) that looks exactly like AppTextField:
/// same label style and the same theme InputDecoration, but opens a picker.
class AppPickerField extends StatelessWidget {
  const AppPickerField({
    super.key,
    required this.label,
    required this.onTap,
    this.value,
    this.hint,
    this.prefixIcon,
    this.child,
  });

  final String label;
  final VoidCallback onTap;
  final String? value;
  final String? hint;
  final IconData? prefixIcon;

  /// Custom content instead of [value] (e.g. a category pill).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final content =
        child ??
        (value == null
            ? null
            : Text(value!, style: Theme.of(context).textTheme.bodyLarge));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: appFieldLabelStyle),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: InputDecorator(
            isEmpty: content == null,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
              suffixIcon: const Icon(Icons.keyboard_arrow_down),
            ),
            child: content,
          ),
        ),
      ],
    );
  }
}

/// Section label styled like the AppTextField labels.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: appFieldLabelStyle)),
          ?trailing,
        ],
      ),
    );
  }
}

class CategoryPill extends StatelessWidget {
  const CategoryPill(this.category, {super.key});

  final String category;

  static (Color, Color) colorsFor(String category) {
    final stored = CategoryStore.byName(category);
    if (stored != null) return (stored.softColor, stored.color);
    if (category == 'Needs a category') {
      return (const Color(0xFFFFF3DC), const Color(0xFFAD6800));
    }
    return (const Color(0xFFE8ECE9), const Color(0xFF53615B));
  }

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = colorsFor(category);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: foreground,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            category,
            style: TextStyle(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class AddItemButton extends StatelessWidget {
  const AddItemButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          '+ Add item',
          style: TextStyle(
            color: ExpenseColors.green,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Prominent expense amount input.
class AmountInput extends StatelessWidget {
  const AmountInput({super.key, required this.controller, this.enabled = true});

  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final empty = controller.text.trim().isEmpty;

        final style = TextStyle(
          fontSize: 42,
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
          color: !enabled
              ? ExpenseColors.muted
              : empty
              ? ExpenseColors.hint
              : ExpenseColors.dark,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Keep the label and surrounding layout from your original
            // AmountInput implementation.
            TextField(
              controller: controller,
              enabled: enabled,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: style,
              decoration: const InputDecoration(
                hintText: '0.00',
                border: InputBorder.none,
              ),
            ),
          ],
        );
      },
    );
  }
}

class EditableItemTile extends StatelessWidget {
  const EditableItemTile({
    super.key,
    required this.item,
    required this.currency,
    this.showTotal = true,
    this.onEdit,
    this.onRemove,
  });

  final ReceiptLineItem item;
  final String currency;
  final bool showTotal;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ExpenseColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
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
                if (showTotal)
                  Text(
                    item.totalPrice == null
                        ? '—'
                        : formatExpenseAmount(item.totalPrice!, currency),
                    style: const TextStyle(
                      color: ExpenseColors.dark,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                IconButton(
                  onPressed: onRemove,
                  tooltip: 'Remove item',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: ExpenseColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RecurringToggleCard extends StatelessWidget {
  const RecurringToggleCard({
    super.key,
    required this.value,
    required this.onChanged,
    this.description = 'Repeat monthly from this date',
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ExpenseColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.repeat, color: ExpenseColors.green, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Recurring expense',
                  style: TextStyle(
                    color: ExpenseColors.dark,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    color: ExpenseColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
