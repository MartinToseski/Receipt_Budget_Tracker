import 'package:flutter/material.dart';

import '../../../../core/services/auth_service.dart';
import '../../../../core/widgets/user_profile_avatar.dart';
import '../../../categories/category_store.dart';
import '../../../categories/presentation/categorisation_feedback.dart';
import '../../../categories/presentation/pages/categories_page.dart';
import '../../../challenges/presentation/pages/challenges_page.dart';
import '../../../insights/presentation/pages/insights_page.dart';

import '../../data/expense_service.dart';
import '../../data/recurring_expense_service.dart';
import '../../models/expense_model.dart';
import '../../models/recurring_expense_model.dart';

import 'create_expense_page.dart';
import 'scan_receipt_page.dart';
import 'expense_details_page.dart';
import 'expense_ui.dart';

enum _ExpenseFilter { all, month, category, uncategorised }

class ExpenseListPage extends StatefulWidget {
  const ExpenseListPage({super.key});

  @override
  State<ExpenseListPage> createState() => _ExpenseListPageState();
}

class _ExpenseListPageState extends State<ExpenseListPage> {
  static const green = Color(0xFF08785C);
  static const background = Color(0xFFF3F6F4);
  static const dark = Color(0xFF17231F);

  final AuthService _authService = const AuthService();
  final ExpenseService _expenseService = ExpenseService();
  final RecurringExpenseService _recurringService = RecurringExpenseService();

  String userName = 'User';

  _ExpenseFilter _filter = _ExpenseFilter.all;
  String? _selectedCategory;
  bool _loading = true;
  String? _error;
  bool _newestFirst = true;
  int _loadVersion = 0;
  bool _openingExpense = false;
  bool _hasLoadedSummary = false;
  int _scheduleLoadVersion = 0;
  bool _scheduleLoadFailed = false;

  List<ExpenseRecord> expenses = [];
  List<ExpenseRecord> _matchingExpenses = [];
  List<RecurringExpenseRecord> _schedules = [];

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
    _refreshList();
  }

  Future<void> _refreshList() async {
    await Future.wait([_loadExpenses(), _loadSchedules()]);
  }

  Future<void> _loadSchedules() async {
    final version = ++_scheduleLoadVersion;
    try {
      final schedules = await _recurringService.getAll();
      if (!mounted || version != _scheduleLoadVersion) return;
      setState(() {
        _schedules = schedules;
        _scheduleLoadFailed = false;
      });
    } catch (error) {
      if (!mounted || version != _scheduleLoadVersion) return;
      setState(() => _scheduleLoadFailed = true);
    }
  }

  Future<void> _watchScheduleCategory(RecurringExpenseRecord schedule) async {
    final id = schedule.id;
    if (id == null || !_needsCategory(schedule.category)) return;
    final interval = CategorisationFeedback.interval;
    for (
      var waited = interval;
      waited <= CategorisationFeedback.limit;
      waited += interval
    ) {
      await Future<void>.delayed(interval);
      if (!mounted) return;
      try {
        final updated = await _recurringService.getSchedule(id);
        if (!mounted) return;
        if (!_needsCategory(updated.category)) {
          await _loadSchedules();
          return;
        }
      } catch (_) {
        return;
      }
    }
  }

  Future<void> _loadCurrentUser() async {
    try {
      final savedUser = await _authService.getSavedUser();

      if (!mounted || savedUser == null) return;

      setState(() {
        userName =
            savedUser['full_name']?.toString() ??
            savedUser['name']?.toString() ??
            'User';
      });
    } catch (error) {
      debugPrint('Unable to load user information: $error');
    }
  }

  Future<void> _loadExpenses({bool refreshSummary = true}) async {
    final loadVersion = ++_loadVersion;
    final filter = _filter;
    final category = _selectedCategory;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      var all = expenses;
      if (filter == _ExpenseFilter.all ||
          refreshSummary ||
          !_hasLoadedSummary) {
        all = await _expenseService.getExpenses();
      }
      if (refreshSummary) await CategoryStore.load().catchError((_) {});
      if (!mounted || loadVersion != _loadVersion) return;

      final now = DateTime.now();
      final matches = switch (filter) {
        _ExpenseFilter.all => all,
        _ExpenseFilter.month => await _expenseService.getExpenses(
          dateFrom: DateTime(
            now.year,
            now.month,
            1,
          ).toIso8601String().substring(0, 10),
          dateTo: DateTime(
            now.year,
            now.month + 1,
            0,
          ).toIso8601String().substring(0, 10),
        ),
        _ExpenseFilter.category => await _expenseService.getExpenses(
          category: category,
        ),
        _ExpenseFilter.uncategorised => await _expenseService.getExpenses(
          uncategorised: true,
        ),
      };

      if (!mounted || loadVersion != _loadVersion) return;

      setState(() {
        expenses = all;
        _hasLoadedSummary = true;
        _matchingExpenses = matches;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || loadVersion != _loadVersion) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _selectFilter(_ExpenseFilter filter, {String? category}) {
    setState(() {
      _filter = filter;
      _selectedCategory = category;
    });
    _loadExpenses(refreshSummary: false);
  }

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _isThisMonth(ExpenseRecord expense) {
    final now = DateTime.now();
    return expense.date.year == now.year && expense.date.month == now.month;
  }

  List<ExpenseRecord> get filteredExpenses {
    final result = _matchingExpenses.toList();

    result.sort((a, b) {
      // First compare the actual expense dates.
      final dateComparison = DateTime(
        a.date.year,
        a.date.month,
        a.date.day,
      ).compareTo(DateTime(b.date.year, b.date.month, b.date.day));

      if (dateComparison != 0) {
        return _newestFirst ? -dateComparison : dateComparison;
      }

      // If expenses have the same date, use creation timestamps
      // to establish a consistent order.
      final aCreated = a.createdAt ?? a.date;
      final bCreated = b.createdAt ?? b.date;

      final createdComparison = aCreated.compareTo(bCreated);

      return _newestFirst ? -createdComparison : createdComparison;
    });

    return result;
  }

  List<String> get availableCategories {
    final categories = [
      ...expenses.map((expense) => expense.category.trim()),
      ..._schedules.map((schedule) => schedule.category.trim()),
    ].where((category) => !_needsCategory(category)).toSet().toList()..sort();

    return categories;
  }

  List<RecurringExpenseRecord> get matchingSchedules {
    final now = DateTime.now();
    return _schedules.where((schedule) {
      final category = schedule.category.trim();
      return switch (_filter) {
        _ExpenseFilter.all => true,
        _ExpenseFilter.month =>
          schedule.isActive &&
              schedule.nextDueDate.year == now.year &&
              schedule.nextDueDate.month == now.month,
        _ExpenseFilter.category =>
          category.toLowerCase() == _selectedCategory?.toLowerCase(),
        _ExpenseFilter.uncategorised => _needsCategory(category),
      };
    }).toList();
  }

  Map<String, double> get monthlyTotals {
    final totals = <String, double>{};
    for (final expense in expenses.where(_isThisMonth)) {
      totals.update(
        expense.currency,
        (total) => total + expense.amount,
        ifAbsent: () => expense.amount,
      );
    }
    return totals;
  }

  int get uncategorisedCount {
    return expenses.where((expense) => _needsCategory(expense.category)).length;
  }

  bool _needsCategory(String category) =>
      category.trim().isEmpty ||
      category.trim().toLowerCase() == uncategorised.toLowerCase();

  String _dateGroup(ExpenseRecord expense) {
    final today = _dateOnly(DateTime.now());
    final date = _dateOnly(expense.date);

    if (date == today) return 'Today';
    if (date == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    }

    return 'Earlier';
  }

  String _formatDate(DateTime date) {
    const months = [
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

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _monthName(DateTime date) {
    const months = [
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

    return months[date.month - 1];
  }

  Future<void> openCreateExpense() async {
    final saved = await Navigator.push<CreatedExpense>(
      context,
      MaterialPageRoute(builder: (_) => const CreateExpensePage()),
    );

    if (saved != null && mounted) {
      _refreshList();
      if (saved.expense case final expense?) {
        await openExpenseDetails(expense, newlyCreated: true);
      } else if (saved.schedule case final schedule?) {
        showDemoSnackBar(context, 'Recurring expense scheduled.');
        _watchScheduleCategory(schedule);
      }
    }
  }

  Future<void> openReceiptScanner() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ScanReceiptPage(
          onScheduleCreated: _watchScheduleCategory,
          onCategorised: () {
            if (mounted) _refreshList();
          },
        ),
      ),
    );
    if (saved == true && mounted) await _refreshList();
  }

  Future<void> _openSchedule(RecurringExpenseRecord schedule) async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseDetailsPage.recurring(schedule: schedule),
      ),
    );
    if (changed == true && mounted) await _loadSchedules();
  }

  Future<void> openExpenseDetails(
    ExpenseRecord expense, {
    bool newlyCreated = false,
  }) async {
    final id = expense.id;
    if (id == null || _openingExpense) return;
    _openingExpense = true;
    final ExpenseRecord current;
    try {
      current = newlyCreated ? expense : await _expenseService.getExpense(id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to open expense: $error')));
      if (error is ExpenseNotFoundException) await _loadExpenses();
      return;
    } finally {
      _openingExpense = false;
    }

    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseDetailsPage(
          expense: current,
          watchCategorisation: newlyCreated,
          onCategorised: () {
            if (mounted) _refreshList();
          },
        ),
      ),
    );

    if (result == true && mounted) {
      await _loadExpenses();
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = filteredExpenses;
    final schedules = matchingSchedules;

    final todayExpenses = visible
        .where((expense) => _dateGroup(expense) == 'Today')
        .toList();

    final yesterdayExpenses = visible
        .where((expense) => _dateGroup(expense) == 'Yesterday')
        .toList();

    final earlierExpenses = visible
        .where((expense) => _dateGroup(expense) == 'Earlier')
        .toList();

    final sections = _newestFirst
        ? [
            MapEntry('Today', todayExpenses),
            MapEntry('Yesterday', yesterdayExpenses),
            MapEntry('Earlier', earlierExpenses),
          ]
        : [
            MapEntry('Earlier', earlierExpenses),
            MapEntry('Yesterday', yesterdayExpenses),
            MapEntry('Today', todayExpenses),
          ];

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  RefreshIndicator(
                    onRefresh: _refreshList,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                          sliver: SliverList(
                            delegate: SliverChildListDelegate([
                              _buildHeader(),
                              const SizedBox(height: 18),
                              _buildSpendingCard(),
                              const SizedBox(height: 14),
                              if (!_loading &&
                                  _error == null &&
                                  uncategorisedCount > 0) ...[
                                _buildCategoryNotification(),
                                const SizedBox(height: 14),
                              ],
                              _buildFilters(),
                              const SizedBox(height: 20),

                              if (schedules.isNotEmpty) ...[
                                _buildSectionTitle('Recurring expenses'),
                                for (final schedule in schedules)
                                  _buildExpenseRow(
                                    name: schedule.name,
                                    category: schedule.category,
                                    date: schedule.nextDueDate,
                                    amount: schedule.amount,
                                    currency: schedule.currency,
                                    scheduleIsActive: schedule.isActive,
                                    onTap: () => _openSchedule(schedule),
                                  ),
                                const SizedBox(height: 14),
                              ],
                              if (_scheduleLoadFailed)
                                TextButton(
                                  onPressed: _loadSchedules,
                                  child: const Text(
                                    'Retry loading recurring expenses',
                                  ),
                                ),
                              if (_loading)
                                const Padding(
                                  padding: EdgeInsets.all(40),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else if (_error != null)
                                _buildError()
                              else if (visible.isEmpty && schedules.isEmpty)
                                _buildEmptyState()
                              else ...[
                                for (final section in sections)
                                  if (section.value.isNotEmpty) ...[
                                    _buildSectionTitle(section.key),
                                    ...section.value.map(_buildExpenseTile),
                                    const SizedBox(height: 14),
                                  ],
                              ],
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: 14,
                    child: ElevatedButton.icon(
                      onPressed: openCreateExpense,
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text(
                        'Add manually',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDDF2EA),
                        foregroundColor: green,
                        elevation: 3,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hi, $userName',
          style: const TextStyle(fontSize: 12, color: Color(0xFF74817B)),
        ),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Expenses',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: dark,
                ),
              ),
            ),
            IconButton(
              onPressed: _refreshList,
              tooltip: 'Refresh expenses',
              icon: const Icon(Icons.refresh, color: dark),
            ),
            const UserProfileAvatar(),
          ],
        ),
      ],
    );
  }

  Widget _buildSpendingCard() {
    final now = DateTime.now();
    final totals = monthlyTotals;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: green,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Spent in ${_monthName(now)}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 4),
          for (final entry in (totals.isEmpty ? {'EUR': 0.0} : totals).entries)
            Text(
              formatExpenseAmount(entry.value, entry.key),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 29,
                fontWeight: FontWeight.bold,
              ),
            ),
          const SizedBox(height: 8),
          Text(
            '${expenses.where(_isThisMonth).length} expenses this month',
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryNotification() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3DC),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 17,
            color: Color(0xFFAD6800),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '$uncategorisedCount expenses need a category',
              style: const TextStyle(color: Color(0xFFAD6800), fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () {
              _selectFilter(_ExpenseFilter.uncategorised);
            },
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFAD6800),
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Review',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _filterChip('All'),
          const SizedBox(width: 7),
          _filterChip('This month', icon: Icons.calendar_today_outlined),
          const SizedBox(width: 7),
          _filterChip('Category', icon: Icons.keyboard_arrow_down),
          const SizedBox(width: 7),
          _filterChip(
            _newestFirst ? 'Newest' : 'Oldest',
            icon: Icons.swap_vert,
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, {IconData? icon}) {
    final selected = switch (label) {
      'All' => _filter == _ExpenseFilter.all,
      'This month' => _filter == _ExpenseFilter.month,
      'Category' =>
        _filter == _ExpenseFilter.category ||
            _filter == _ExpenseFilter.uncategorised,
      _ => false,
    };

    return ActionChip(
      onPressed: () {
        if (label == 'Category') {
          showModalBottomSheet(
            context: context,
            builder: (sheetContext) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Choose category',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ListTile(
                    title: const Text('All categories'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _selectFilter(_ExpenseFilter.all);
                    },
                  ),
                  ListTile(
                    title: const Text('Needs a category'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _selectFilter(_ExpenseFilter.uncategorised);
                    },
                  ),
                  ...availableCategories.map(
                    (category) => ListTile(
                      title: Text(category),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _selectFilter(
                          _ExpenseFilter.category,
                          category: category,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        } else if (label == 'Newest' || label == 'Oldest') {
          setState(() => _newestFirst = !_newestFirst);
        } else {
          _selectFilter(
            label == 'All' ? _ExpenseFilter.all : _ExpenseFilter.month,
          );
        }
      },
      backgroundColor: selected ? green : Colors.white,
      side: BorderSide(color: selected ? green : const Color(0xFFE2E8E4)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : const Color(0xFF65736C),
            ),
      label: Text(
        label == 'Category' && selected
            ? _selectedCategory ?? 'Needs a category'
            : label,
        style: TextStyle(color: selected ? Colors.white : dark, fontSize: 12),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: Color(0xFF65736C),
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildExpenseTile(ExpenseRecord expense) => _buildExpenseRow(
    name: expense.merchant,
    category: expense.category,
    date: expense.date,
    amount: expense.amount,
    currency: expense.currency,
    onTap: () => openExpenseDetails(expense),
  );

  Widget _buildExpenseRow({
    required String name,
    required String category,
    required DateTime date,
    required double amount,
    required String currency,
    required VoidCallback onTap,
    bool? scheduleIsActive,
  }) {
    final uncategorised = _needsCategory(category);
    final icon = expenseCategoryIcon(category);
    final categoryLabel = uncategorised ? 'Needs a category' : category;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: const Color(0xFFDCEDE5),
              child: Icon(icon, color: const Color(0xFF20A477), size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: const TextStyle(
                            color: dark,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (scheduleIsActive case final active?) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: active
                              ? 'Active schedule'
                              : 'Inactive schedule',
                          child: Icon(
                            Icons.circle,
                            size: 8,
                            color: active
                                ? ExpenseColors.green
                                : ExpenseColors.danger,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (uncategorised) ...[
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFBD7900),
                          size: 13,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          '$categoryLabel · ${_formatDate(date)}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: uncategorised
                                ? const Color(0xFFBD7900)
                                : const Color(0xFF7A8781),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '-${formatExpenseAmount(amount, currency)}',
              style: const TextStyle(
                color: dark,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 38,
            color: Color(0xFF89958F),
          ),
          const SizedBox(height: 12),
          const Text(
            'Could not load expenses',
            style: TextStyle(color: dark, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            _error ?? 'Unknown error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF7A8781), fontSize: 12),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _loadExpenses,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    if (_filter != _ExpenseFilter.all) {
      return Center(
        child: TextButton(
          onPressed: () => _selectFilter(_ExpenseFilter.all),
          child: const Text('No matching expenses. Clear filters'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 42,
            color: Color(0xFF89958F),
          ),
          const SizedBox(height: 12),
          const Text(
            'No expenses found',
            style: TextStyle(color: dark, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          const Text(
            'Add an expense to see it here.',
            style: TextStyle(color: Color(0xFF7A8781), fontSize: 12),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: openCreateExpense,
            icon: const Icon(Icons.add),
            label: const Text('Add expense'),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      height: 76,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE8EDE9))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.receipt_long_outlined, 'Expenses', active: true),
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CategoriesPage()),
              );
            },
            child: _navItem(Icons.sell_outlined, 'Categories'),
          ),
          GestureDetector(
            onTap: openReceiptScanner,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: green,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: green.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.document_scanner_outlined,
                color: Colors.white,
                size: 27,
              ),
            ),
          ),
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InsightsPage()),
              );
            },
            child: _navItem(Icons.bar_chart_outlined, 'Insights'),
          ),
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ChallengesPage()),
              );
            },
            child: _navItem(Icons.emoji_events_outlined, 'Challenges'),
          ),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, {bool active = false}) {
    return Opacity(
      opacity: active ? 1 : 0.45,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: active ? green : const Color(0xFF53615B), size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: active ? green : const Color(0xFF53615B),
              fontSize: 10,
              fontWeight: active ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
