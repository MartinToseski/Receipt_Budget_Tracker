import 'package:flutter/material.dart';

import '../../../../core/services/auth_service.dart';
import '../../../../core/widgets/user_profile_avatar.dart';
import '../../../categories/presentation/pages/categories_page.dart';
import '../../../challenges/presentation/pages/challenges_page.dart';
import '../../../insights/presentation/pages/insights_page.dart';

import 'create_expense_page.dart';
import 'scan_receipt_page.dart';
import 'expense_details_page.dart';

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

  String userName = 'User';
  String userEmail = '';

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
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

        userEmail = savedUser['email']?.toString() ?? '';
      });
    } catch (error) {
      debugPrint('Unable to load user information: $error');
    }
  }

  String selectedFilter = 'All';

  final List<ExpenseItem> expenses = [
    ExpenseItem(
      merchant: 'Maxima',
      category: 'Groceries',
      dateLabel: 'Today',
      amount: 34.17,
      icon: Icons.shopping_cart_outlined,
      iconBackground: Color(0xFFDCEDE5),
      iconColor: Color(0xFF20A477),
      paymentMethod: 'Bank card',
      description: 'Groceries and household items',
    ),
    ExpenseItem(
      merchant: 'Caffeine',
      category: 'Needs a category',
      dateLabel: 'Today',
      amount: 3.90,
      icon: Icons.local_cafe_outlined,
      iconBackground: Color(0xFFE8ECE9),
      iconColor: Color(0xFF89958F),
      needsCategory: true,
      description: 'Coffee purchase',
    ),
    ExpenseItem(
      merchant: 'Bolt',
      category: 'Transport',
      dateLabel: 'Yesterday',
      amount: 6.40,
      icon: Icons.directions_car_outlined,
      iconBackground: Color(0xFFE1EAF4),
      iconColor: Color(0xFF4386D9),
      description: 'Transportation',
    ),
    ExpenseItem(
      merchant: 'Spotify',
      category: 'Subscriptions',
      dateLabel: 'Yesterday',
      amount: 10.99,
      icon: Icons.music_note_outlined,
      iconBackground: Color(0xFFECE3F7),
      iconColor: Color(0xFF9A5BE3),
      paymentMethod: 'Online payment',
      description: 'Monthly subscription',
    ),
    ExpenseItem(
      merchant: 'Lidl',
      category: 'Groceries',
      dateLabel: 'Yesterday',
      amount: 21.53,
      icon: Icons.shopping_cart_outlined,
      iconBackground: Color(0xFFDCEDE5),
      iconColor: Color(0xFF20A477),
      description: 'Groceries',
    ),
  ];

  List<ExpenseItem> get filteredExpenses {
    if (selectedFilter == 'All' ||
        selectedFilter == 'This month') {
      return expenses;
    }

    return expenses
        .where((expense) =>
            expense.category == selectedFilter)
        .toList();
  }

  void openCreateExpense() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CreateExpensePage(),
      ),
    );
  }

  void openReceiptScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ScanReceiptPage(),
      ),
    );
  }

  void openExpenseDetails(ExpenseItem expense) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseDetailsPage(
          expense: expense,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final todayExpenses = filteredExpenses
        .where((expense) => expense.dateLabel == 'Today')
        .toList();

    final yesterdayExpenses = filteredExpenses
        .where((expense) => expense.dateLabel == 'Yesterday')
        .toList();

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                            16, 16, 16, 110),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            _buildHeader(),
                            const SizedBox(height: 18),
                            _buildSpendingCard(),
                            const SizedBox(height: 14),
                            _buildCategoryNotification(),
                            const SizedBox(height: 14),
                            _buildFilters(),
                            const SizedBox(height: 20),

                            if (todayExpenses.isNotEmpty) ...[
                              _buildSectionTitle('Today'),
                              ...todayExpenses.map(_buildExpenseTile),
                              const SizedBox(height: 14),
                            ],

                            if (yesterdayExpenses.isNotEmpty) ...[
                              _buildSectionTitle('Yesterday'),
                              ...yesterdayExpenses.map(_buildExpenseTile),
                            ],
                          ]),
                        ),
                      ),
                    ],
                  ),

                  Positioned(
                    right: 16,
                    bottom: 14,
                    child: ElevatedButton.icon(
                      onPressed: openCreateExpense,
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text(
                        'Add manually',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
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
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF74817B),
          ),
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
              onPressed: () {},
              icon: const Icon(
                Icons.search,
                color: dark,
              ),
            ),
            UserProfileAvatar(
              userName: userName,
              userEmail: userEmail,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSpendingCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: green,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Spent in November',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.trending_down,
                      size: 13,
                      color: Colors.white,
                    ),
                    SizedBox(width: 4),
                    Text(
                      '12% vs Oct',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '€486.20',
            style: TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: const Row(
              children: [
                Expanded(
                  flex: 4,
                  child: SizedBox(
                    height: 7,
                    child: ColoredBox(
                      color: Color(0xFF8BD6B4),
                    ),
                  ),
                ),
                SizedBox(width: 4),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 7,
                    child: ColoredBox(
                      color: Color(0xFF82B9ED),
                    ),
                  ),
                ),
                SizedBox(width: 4),
                Expanded(
                  child: SizedBox(
                    height: 7,
                    child: ColoredBox(
                      color: Color(0xFFF4B76A),
                    ),
                  ),
                ),
                SizedBox(width: 4),
                Expanded(
                  child: SizedBox(
                    height: 7,
                    child: ColoredBox(
                      color: Color(0xFFC99CEB),
                    ),
                  ),
                ),
                SizedBox(width: 4),
                Expanded(
                  child: SizedBox(
                    height: 7,
                    child: ColoredBox(
                      color: Color(0xFFB6D7C8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryNotification() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
      ),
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
          const Expanded(
            child: Text(
              '2 expenses need a category',
              style: TextStyle(
                color: Color(0xFFAD6800),
                fontSize: 12,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                selectedFilter = 'Needs a category';
              });
            },
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFAD6800),
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize:
                  MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Review',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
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
          _filterChip(
            'This month',
            icon: Icons.calendar_today_outlined,
          ),
          const SizedBox(width: 7),
          _filterChip(
            'Category',
            icon: Icons.keyboard_arrow_down,
          ),
          const SizedBox(width: 7),
          _filterChip(
            'Sort',
            icon: Icons.tune,
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, {IconData? icon}) {
    final selected = selectedFilter == label;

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
                  ...[
                    'Groceries',
                    'Transport',
                    'Subscriptions',
                    'Needs a category',
                  ].map(
                    (category) => ListTile(
                      title: Text(category),
                      onTap: () {
                        setState(() {
                          selectedFilter = category;
                        });
                        Navigator.pop(sheetContext);
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        } else if (label == 'Sort') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Sorting will be implemented later.',
              ),
            ),
          );
        } else {
          setState(() {
            selectedFilter = label;
          });
        }
      },
      backgroundColor: selected ? green : Colors.white,
      side: BorderSide(
        color: selected
            ? green
            : const Color(0xFFE2E8E4),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(25),
      ),
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 16,
              color: selected
                  ? Colors.white
                  : const Color(0xFF65736C),
            ),
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : dark,
          fontSize: 12,
        ),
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

  Widget _buildExpenseTile(ExpenseItem expense) {
    return InkWell(
      onTap: () => openExpenseDetails(expense),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: expense.iconBackground,
              child: Icon(
                expense.icon,
                color: expense.iconColor,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.merchant,
                    style: const TextStyle(
                      color: dark,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (expense.needsCategory) ...[
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFBD7900),
                          size: 13,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          expense.needsCategory
                              ? 'Needs a category'
                              : '${expense.category} · ${expense.dateLabel}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: expense.needsCategory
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
              '-€${expense.amount.toStringAsFixed(2)}',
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

  Widget _buildBottomNavigation() {
    return Container(
      height: 76,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Color(0xFFE8EDE9),
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(
            Icons.receipt_long_outlined,
            'Expenses',
            active: true,
          ),

          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CategoriesPage(),
                ),
              );
            },
            child: _navItem(
              Icons.sell_outlined,
              'Categories',
            ),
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
                MaterialPageRoute(
                  builder: (_) => const InsightsPage(),
                ),
              );
            },
            child: _navItem(
              Icons.bar_chart_outlined,
              'Insights',
            ),
          ),

          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ChallengesPage(),
                ),
              );
            },
            child: _navItem(
              Icons.emoji_events_outlined,
              'Challenges',
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    String label, {
    bool active = false,
  }) {
    return Opacity(
      opacity: active ? 1 : 0.45,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: active
                ? green
                : const Color(0xFF53615B),
            size: 22,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: active
                  ? green
                  : const Color(0xFF53615B),
              fontSize: 10,
              fontWeight: active
                  ? FontWeight.bold
                  : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}