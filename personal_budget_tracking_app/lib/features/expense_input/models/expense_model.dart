class ExpenseRecord {
  final int? id;
  final String merchant;
  final double amount;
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
      id: json['id'] as int,
      merchant: json['merchant']?.toString() ?? '',
      amount: double.parse(json['amount'].toString()),
      date: DateTime.parse(json['date'].toString()),
      category: json['category']?.toString() ?? '',
      recurring: json['recurring'] as bool? ?? false,
      source: json['source']?.toString() ?? 'manual',
      items: (json['items'] as List<dynamic>? ?? [])
          .map(
            (item) => ExpenseItemRecord.fromJson(item as Map<String, dynamic>),
          )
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
      'date': _formatDate(date),
      'category': category,
      'recurring': recurring,
      'items': items.map((item) => item.toJson()).toList(),
      'source': source,
    };
  }

  double get calculatedTotal {
    if (items.isEmpty) return amount;

    return items.fold<double>(0, (total, item) => total + item.amount);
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
  final String name;
  final String detail;
  final double amount;
  final String category;
  final bool isSummary;

  const ExpenseItemRecord({
    this.id,
    required this.name,
    this.detail = '',
    required this.amount,
    this.category = '',
    this.isSummary = false,
  });

  factory ExpenseItemRecord.fromJson(Map<String, dynamic> json) {
    return ExpenseItemRecord(
      id: json['id'] as int?,
      name: json['name']?.toString() ?? '',
      detail: json['detail']?.toString() ?? '',
      amount: double.parse(json['amount'].toString()),
      category: json['category']?.toString() ?? '',
      isSummary: json['is_summary'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'detail': detail,
      'amount': amount.toStringAsFixed(2),
      'category': category,
      'is_summary': isSummary,
    };
  }
}
