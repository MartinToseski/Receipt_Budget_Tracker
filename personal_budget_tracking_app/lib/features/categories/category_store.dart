import 'package:flutter/material.dart';

/// Spending category. Demo only: lives in memory, never saved.
class Category {
  Category({
    required this.name,
    required this.color,
    required this.icon,
    this.spent = 0,
    this.expenseCount = 0,
    this.monthlyLimit,
    this.isDefault = false,
  });

  String name;
  Color color;
  IconData icon;
  double spent; // this month
  int expenseCount;
  double? monthlyLimit;

  /// "Uncategorised" — receives expenses auto-sorting can't place.
  final bool isDefault;

  Color get softColor => color.withValues(alpha: 0.12);
}

/// Colours and icons offered when creating / editing a category.
const categoryColors = [
  Color(0xFF2E9E6B),
  Color(0xFF3B7DD8),
  Color(0xFFE8833A),
  Color(0xFF8A5CD6),
  Color(0xFFD6577F),
  Color(0xFF5B6B7A),
  Color(0xFF9C6B3E),
];

const categoryIcons = [
  Icons.restaurant,
  Icons.shopping_cart_outlined,
  Icons.directions_car_outlined,
  Icons.home_outlined,
  Icons.movie_outlined,
  Icons.music_note_outlined,
  Icons.coffee_outlined,
  Icons.card_giftcard_outlined,
];

const uncategorised = 'Uncategorised';

/// Shared for the lifetime of the app, like the insights store.
class CategoryStore {
  CategoryStore._();

  static final categories = _seed();

  /// Restores the demo data (used by tests).
  static void reset() => categories
    ..clear()
    ..addAll(_seed());

  static Category? byName(String name) {
    for (final c in categories) {
      if (c.name.toLowerCase() == name.trim().toLowerCase()) return c;
    }
    return null;
  }

  static Category get defaultCategory => categories.firstWhere((c) => c.isDefault);

  static double get totalSpent =>
      categories.fold(0, (sum, c) => sum + c.spent);

  /// Highest spend first, as on the categories screen.
  static List<Category> get sorted =>
      [...categories]..sort((a, b) => b.spent.compareTo(a.spent));

  /// Deletes [category]; its expenses move to "Uncategorised".
  static void delete(Category category) {
    if (category.isDefault) return;
    defaultCategory
      ..spent += category.spent
      ..expenseCount += category.expenseCount;
    categories.remove(category);
  }

  static List<Category> _seed() => [
    Category(name: 'Groceries', color: const Color(0xFF2E9E6B), icon: Icons.shopping_cart_outlined, spent: 184.60, expenseCount: 14),
    Category(name: 'Housing', color: const Color(0xFF5B6B7A), icon: Icons.home_outlined, spent: 120.00, expenseCount: 1),
    Category(name: 'Eating out', color: const Color(0xFFE8833A), icon: Icons.restaurant, spent: 71.30, expenseCount: 6),
    Category(name: 'Transport', color: const Color(0xFF3B7DD8), icon: Icons.directions_car_outlined, spent: 48.20, expenseCount: 9),
    Category(name: 'Subscriptions', color: const Color(0xFF8A5CD6), icon: Icons.music_note_outlined, spent: 28.97, expenseCount: 3),
    Category(name: 'Coffee', color: const Color(0xFF9C6B3E), icon: Icons.coffee_outlined, spent: 25.23, expenseCount: 7, monthlyLimit: 30),
    Category(name: uncategorised, color: const Color(0xFF9AA3A0), icon: Icons.inbox_outlined, spent: 7.90, expenseCount: 2, isDefault: true),
  ];
}
