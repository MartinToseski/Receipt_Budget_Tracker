import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/user_profile_avatar.dart';
import '../../../expense_input/presentation/pages/expense_list_page.dart';
import '../../../expense_input/presentation/pages/expense_ui.dart';
import '../../../expense_input/presentation/pages/scan_receipt_page.dart';
import '../../../insights/presentation/pages/insights_page.dart';
import '../../../challenges/presentation/pages/challenges_page.dart';
import '../../category_store.dart';
import '../../data/category_service.dart';

const _mint = Color(0xFFDDF2EA);
const _track = Color(0xFFF4F6F4);

String _expenses(int n) => '$n ${n == 1 ? 'expense' : 'expenses'}';

/// Rounded square with a category icon on its soft colour.
class CategoryIconTile extends StatelessWidget {
  const CategoryIconTile(this.category, {super.key, this.size = 44});

  final Category category;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: category.softColor,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(category.icon, color: category.color, size: size / 2),
    );
  }
}

// ---------------------------------------------------------------------------
// 10 View categories
// ---------------------------------------------------------------------------

/// «boundary» CategoryIndex (robustness diagrams 2.1.1, 2.1.3–2.1.6).
class CategoryIndex extends StatefulWidget {
  const CategoryIndex({super.key});

  @override
  State<CategoryIndex> createState() => _CategoryIndexState();
}

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "2026-11" → "November".
String _monthName(String? month) {
  final number = int.tryParse(month?.split('-').last ?? '');
  return number != null && number >= 1 && number <= 12
      ? _monthNames[number - 1]
      : '';
}

class _CategoryIndexState extends State<CategoryIndex> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await CategoryStore.load();
    } on Exception catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _create() async {
    final created = await showCreateCategorySheet(context);
    if (created != null && mounted) await _load();
  }

  Future<void> _open(Category category) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditCategoryPage(category: category)),
    );
    if (mounted) await _load();
  }

  Widget _body() {
    if (_loading && CategoryStore.categories.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ExpenseColors.muted,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(label: 'Try again', onPressed: _load),
            ],
          ),
        ),
      );
    }

    final categories = CategoryStore.sorted;
    final maxSpent = categories.isEmpty ? 0.0 : categories.first.spent;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
          children: [
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Total this month',
                    value: formatEuro(CategoryStore.totalSpent),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    label: uncategorised,
                    value: _expenses(CategoryStore.uncategorisedCount),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sorted by total spent',
                    style: TextStyle(
                      color: ExpenseColors.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  _monthName(CategoryStore.month),
                  style: const TextStyle(
                    color: ExpenseColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (maxSpent == 0) ...[
              _whiteCard(
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'No expenses this month yet. Add an expense to see your '
                  'spending by category.',
                  style: TextStyle(
                    color: ExpenseColors.muted,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _whiteCard(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (var i = 0; i < categories.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, color: ExpenseColors.border),
                    _CategoryRow(
                      category: categories[i],
                      share: maxSpent == 0 ? 0 : categories[i].spent / maxSpent,
                      onTap: () => _open(categories[i]),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: expenseAppBar(
        title: const Text(
          'Categories',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Search',
            onPressed: () => showDemoSnackBar(
              context,
              'Search is not connected in this UI demo.',
            ),
            icon: const Icon(Icons.search, color: ExpenseColors.dark),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: UserProfileAvatar(),
          ),
        ],
      ),
      body: Stack(
        children: [
          _body(),
          Positioned(
            right: 20,
            bottom: 20,
            child: ElevatedButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add, size: 20),
              label: const Text(
                'New category',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _mint,
                foregroundColor: ExpenseColors.green,
                elevation: 3,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const _BottomNav(),
    );
  }
}

Widget _whiteCard({required Widget child, EdgeInsets? padding}) => Container(
  padding: padding,
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: ExpenseColors.border),
  ),
  child: child,
);

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return _whiteCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: ExpenseColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: ExpenseColors.dark,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.share,
    required this.onTap,
  });

  final Category category;
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const strong = TextStyle(
      color: ExpenseColors.dark,
      fontSize: 15,
      fontWeight: FontWeight.w600,
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            CategoryIconTile(category),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(category.name, style: strong)),
                      Text(formatEuro(category.spent), style: strong),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: share,
                          minHeight: 6,
                          color: category.color,
                          backgroundColor: _track,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        _expenses(category.expenseCount),
                        style: const TextStyle(
                          color: ExpenseColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav();

  @override
  Widget build(BuildContext context) {
    Widget item(
      IconData icon,
      String label, {
      VoidCallback? onTap,
      bool active = false,
    }) {
      final color = active ? ExpenseColors.green : ExpenseColors.muted;
      return Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 30,
                decoration: BoxDecoration(
                  color: active ? _mint : null,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ExpenseColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              item(
                Icons.receipt_long_outlined,
                'Expenses',
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => ExpenseListPage()),
                ),
              ),
              item(Icons.sell_outlined, 'Categories', active: true),
              Expanded(
                child: Center(
                  child: Material(
                    color: ExpenseColors.green,
                    borderRadius: BorderRadius.circular(20),
                    elevation: 4,
                    shadowColor: ExpenseColors.green.withValues(alpha: 0.5),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ScanReceiptPage(),
                        ),
                      ),
                      child: const SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(
                          Icons.document_scanner_outlined,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              item(
                Icons.bar_chart_outlined,
                'Insights',
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const InsightsPage()),
                ),
              ),
              item(
                Icons.emoji_events_outlined,
                'Challenges',
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const ChallengesPage()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 11 Create category (bottom sheet)
// ---------------------------------------------------------------------------

/// Opens the "New category" sheet; returns the created category, if any.
Future<Category?> showCreateCategorySheet(BuildContext context) {
  return showModalBottomSheet<Category>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: CategoryForm(
          header: Row(
            children: [
              const Expanded(
                child: Text(
                  'New category',
                  style: TextStyle(
                    color: ExpenseColors.dark,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(sheetContext),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          submitLabel: 'Create',
          onSubmit: (name, icon) async {
            final category = await CategoryStore.service.create(
              name: name,
              icon: icon,
            );
            if (sheetContext.mounted) Navigator.pop(sheetContext, category);
          },
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// 12 Update category
// ---------------------------------------------------------------------------

class EditCategoryPage extends StatelessWidget {
  const EditCategoryPage({super.key, required this.category});

  final Category category;

  Future<void> _delete(BuildContext context) async {
    if (category.isDefault) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => _CategoryDialog(
          icon: Icons.info_outline,
          iconColor: ExpenseColors.green,
          iconBackground: _mint,
          title: 'This category can’t be deleted',
          message:
              '“${category.name}” is the default category. Expenses land here '
              'when automatic sorting can’t pick a category.',
          actions: [
            AppButton(
              label: 'Got it',
              onPressed: () => Navigator.pop(dialogContext),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _CategoryDialog(
        icon: Icons.delete_outline,
        iconColor: ExpenseColors.danger,
        iconBackground: ExpenseColors.dangerSoft,
        title: 'Delete “${category.name}”?',
        message:
            'Its ${_expenses(category.expenseCount)} '
            '(${formatEuro(category.spent)}) will move to '
            '${CategoryStore.defaultCategory.name}. Expenses are not deleted.',
        actions: [
          AppButton(
            label: 'Cancel',
            isOutlined: true,
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: ExpenseColors.danger,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Delete',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final moved = await CategoryStore.service.delete(category.id!);
      messenger.showSnackBar(
        SnackBar(content: Text('${_expenses(moved)} moved to $uncategorised.')),
      );
      if (context.mounted) Navigator.pop(context);
    } on Exception catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: expenseAppBar(
        title: const Text('Edit category'),
        actions: [
          IconButton(
            tooltip: 'Delete category',
            onPressed: () => _delete(context),
            icon: const Icon(Icons.delete_outline, color: ExpenseColors.danger),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: CategoryForm(
                initial: category,
                header: Column(
                  children: [
                    CategoryIconTile(category, size: 72),
                    const SizedBox(height: 10),
                    Text(
                      '${_expenses(category.expenseCount)} · '
                      '${formatEuro(category.spent)} this month',
                      style: const TextStyle(
                        color: ExpenseColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                note: category.isDefault
                    ? 'This is the default category. Its name can’t change; '
                          'you can change its icon.'
                    : 'Renaming changes how new receipts are auto-sorted into '
                          'this category.',
                submitLabel: 'Save changes',
                onSubmit: (name, icon) async {
                  await CategoryStore.service.update(
                    category.id!,
                    name: category.isDefault ? null : name,
                    icon: icon,
                  );
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared form: name and icon (11 + 12)
// ---------------------------------------------------------------------------

/// Saves on the server; throws [CategoryException] with field errors on failure.
typedef CategorySubmit = Future<void> Function(String name, String iconKey);

/// «boundary» CategoryForm (robustness diagrams 2.1.3 and 2.1.5).
class CategoryForm extends StatefulWidget {
  const CategoryForm({
    super.key,
    required this.header,
    required this.submitLabel,
    required this.onSubmit,
    this.initial,
    this.note,
  });

  final Widget header;
  final String submitLabel;
  final CategorySubmit onSubmit;
  final Category? initial;
  final String? note;

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late String _icon = widget.initial?.iconKey ?? categoryStyles.keys.first;
  bool _submitted = false;
  bool _saving = false;
  String? _serverNameError;
  String? _nameAtServerError;

  bool get _isDefault => widget.initial?.isDefault ?? false;

  @override
  void initState() {
    super.initState();
    // Re-validate the name while typing (duplicate check).
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? get _nameError {
    final name = _name.text.trim();
    if (name.isEmpty) return _submitted ? 'Enter a name' : null;
    // Fast local feedback; the server decides.
    final existing = CategoryStore.byName(name);
    if (existing != null && existing.id != widget.initial?.id) {
      return 'A category with this name already exists';
    }
    return name == _nameAtServerError ? _serverNameError : null;
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!_isDefault && _nameError != null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await widget.onSubmit(_name.text.trim(), _icon);
    } on CategoryException catch (e) {
      final nameError = e.fieldErrors['name'];
      if (nameError != null) {
        _serverNameError = nameError;
        _nameAtServerError = _name.text.trim();
      } else {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on Exception catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => _saving = false);
  }

  static const _label = TextStyle(
    color: ExpenseColors.muted,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    return BubbleInputTheme(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.header,
          const SizedBox(height: 18),
          if (_isDefault) ...[
            const Text('Name', style: _label),
            const SizedBox(height: 6),
            Text(
              '${widget.initial!.name} (default category)',
              style: const TextStyle(color: ExpenseColors.dark, fontSize: 15),
            ),
          ] else
            AppTextField(
              label: 'Name',
              hint: 'e.g. Coffee',
              controller: _name,
              errorText: _nameError,
            ),
          const SizedBox(height: 18),
          const Text('Icon', style: _label),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: (icon, color))
                  in categoryStyles.entries)
                _IconChoice(
                  icon: icon,
                  color: color,
                  selected: key == _icon,
                  onTap: () => setState(() => _icon = key),
                ),
            ],
          ),
          if (widget.note != null) ...[
            const SizedBox(height: 16),
            _whiteCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: ExpenseColors.green,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.note!,
                      style: const TextStyle(
                        color: ExpenseColors.muted,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cancel',
                  isOutlined: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: widget.submitLabel,
                  isLoading: _saving,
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

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : ExpenseColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Icon(
          icon,
          size: 22,
          color: selected ? color : ExpenseColors.label,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 13 Delete category (confirm) / 14 Default category can't be deleted
// ---------------------------------------------------------------------------

/// Confirmation and info dialogs of the delete flow (UC4). Part of the «boundary» CategoryIndex.
class _CategoryDialog extends StatelessWidget {
  const _CategoryDialog({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.message,
    required this.actions,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: iconBackground,
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ExpenseColors.dark,
                fontSize: 19,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ExpenseColors.muted,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: actions[i]),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
