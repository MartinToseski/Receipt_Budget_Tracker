class ExpenseRecord {
  final int? id;
  final String merchant;
  final double amount;
  final String currency;
  final DateTime date;
  final String category;
  final bool recurring;
  final List<ExpenseItemRecord> items;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String source;

  const ExpenseRecord({
    required this.id,
    required this.merchant,
    required this.amount,
    this.currency = 'EUR',
    required this.date,
    this.category = '',
    this.recurring = false,
    this.items = const [],
    this.createdAt,
    this.updatedAt,
    this.source = 'manual',
  });

  factory ExpenseRecord.fromJson(Map<String, dynamic> json) {
    return ExpenseRecord(
      id: json['id'] as int?,
      merchant: json['merchant']?.toString() ?? '',
      amount: _parseDouble(json['amount']) ?? 0,
      currency: json['currency']?.toString() ?? 'EUR',
      date: DateTime.parse(json['date'].toString()),
      category: json['category']?.toString() ?? '',
      recurring: json['recurring'] as bool? ?? false,
      source: json['source']?.toString() ?? 'manual',
      items: (json['items'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ExpenseItemRecord.fromJson)
          .toList(),
      createdAt: json['created_at'] == null
          ? null
          : DateTime.parse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.parse(json['updated_at'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'merchant': merchant,
      'amount': amount.toStringAsFixed(2),
      'currency': currency,
      'date': _formatDate(date),
      'category': category,
      'recurring': recurring,
      'items': items.map((item) => item.toJson()).toList(),
      'source': source,
    };
  }

  double get calculatedTotal {
    if (items.isEmpty) return amount;

    final itemTotal = items.fold<double>(
      0,
      (total, item) => total + (item.totalPrice ?? 0),
    );

    return itemTotal;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) return null;
    return double.tryParse(value.toString().replaceAll(',', '.'));
  }

  static String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }
}

class ExpenseItemRecord {
  final int? id;
  final String productName;
  final double quantity;
  final double? unitPrice;
  final double? totalPrice;
  final String category;

  // Legacy information retained for older expense records.
  final String detail;
  final bool isSummary;

  const ExpenseItemRecord({
    this.id,
    required this.productName,
    this.quantity = 1,
    this.unitPrice,
    this.totalPrice,
    this.category = '',
    this.detail = '',
    this.isSummary = false,
  });

  factory ExpenseItemRecord.fromJson(Map<String, dynamic> json) {
    double? parse(dynamic value) {
      if (value == null || value.toString().trim().isEmpty) return null;
      return double.tryParse(value.toString().replaceAll(',', '.'));
    }

    return ExpenseItemRecord(
      id: json['id'] as int?,
      productName: (json['product_name'] ?? json['name'] ?? '').toString(),
      quantity: parse(json['quantity']) ?? 1,
      unitPrice: parse(json['unit_price']),
      totalPrice: parse(json['total_price'] ?? json['amount']),
      category: json['category']?.toString() ?? '',
      detail: json['detail']?.toString() ?? '',
      isSummary: json['is_summary'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'product_name': productName,
      'quantity': quantity.toString(),
      'unit_price': unitPrice?.toString(),
      'total_price': totalPrice?.toString(),
      'category': category,
    };
  }

  // Compatibility getters for existing pages that still display the old
  // ReceiptLineItem-style properties.
  String get name => productName;

  double get amount => totalPrice ?? 0;
}
