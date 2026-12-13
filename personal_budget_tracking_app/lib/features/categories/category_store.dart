import 'package:flutter/material.dart';

import 'data/category_service.dart';

/// Icon key (stored on the server) → icon and its fixed colour.
/// The server stores no colour, so the colour comes from the icon.
const categoryStyles = <String, (IconData, Color)>{
  'shopping_cart': (Icons.shopping_cart_outlined, Color(0xFF2E9E6B)),
  'restaurant': (Icons.restaurant, Color(0xFFE8833A)),
  'directions_car': (Icons.directions_car_outlined, Color(0xFF3B7DD8)),
  'home': (Icons.home_outlined, Color(0xFF5B6B7A)),
  'movie': (Icons.movie_outlined, Color(0xFFD6577F)),
  'music_note': (Icons.music_note_outlined, Color(0xFF8A5CD6)),
  'coffee': (Icons.coffee_outlined, Color(0xFF9C6B3E)),
  'card_giftcard': (Icons.card_giftcard_outlined, Color(0xFFD6577F)),
  'inbox': (Icons.inbox_outlined, Color(0xFF9AA3A0)),
};

const uncategorised = 'Uncategorised';

/// «entity» Category, as the server sends it (`GET /api/categories/summary/`).
class Category {
  Category({
    this.id,
    required this.name,
    required this.iconKey,
    this.spent = 0,
    this.expenseCount = 0,
    this.isDefault = false,
    this.createdAt,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'] as int?,
    name: json['name']?.toString() ?? '',
    iconKey: json['icon']?.toString() ?? 'inbox',
    spent: double.tryParse('${json['spent']}') ?? 0,
    expenseCount: json['expense_count'] as int? ?? 0,
    isDefault: json['is_default'] == true,
    createdAt: DateTime.tryParse('${json['created_at']}'),
  );

  final int? id;
  String name;
  String iconKey;
  double spent; // selected month
  int expenseCount;
  final DateTime? createdAt;

  /// "Uncategorised" — receives expenses auto-sorting can't place.
  final bool isDefault;

  Map<String, dynamic> toJson() => {'name': name, 'icon': iconKey};

  (IconData, Color) get _style =>
      categoryStyles[iconKey] ?? categoryStyles['inbox']!;
  IconData get icon => _style.$1;
  Color get color => _style.$2;
  Color get softColor => color.withValues(alpha: 0.12);
}

/// API-backed cache of the user's categories, shared for the lifetime of the app.
class CategoryStore {
  CategoryStore._();

  /// Replaced in tests.
  static CategoryService service = CategoryService();

  static final categories = <Category>[];
  static int uncategorisedCount = 0;

  /// `YYYY-MM` of the loaded totals.
  static String? month;

  static Future<void> load({String? month}) async {
    final result = await service.list(month: month);
    categories
      ..clear()
      ..addAll(result.categories);
    uncategorisedCount = result.uncategorisedCount;
    CategoryStore.month = result.month;
  }

  static Category? byName(String name) {
    for (final c in categories) {
      if (c.name.toLowerCase() == name.trim().toLowerCase()) return c;
    }
    return null;
  }

  static Category get defaultCategory =>
      categories.firstWhere((c) => c.isDefault);

  static double get totalSpent => categories.fold(0, (sum, c) => sum + c.spent);

  /// Highest spend first, as on the categories screen.
  static List<Category> get sorted => [...categories]
    ..sort((a, b) {
      final bySpent = b.spent.compareTo(a.spent);
      return bySpent != 0
          ? bySpent
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
}
