class RecurringExpenseRecord {
  const RecurringExpenseRecord({
    required this.id,
    required this.name,
    required this.amount,
    this.currency = 'EUR',
    required this.category,
    required this.startDate,
    required this.frequency,
    required this.nextDueDate,
    required this.isActive,
  });

  final int? id;
  final String name;
  final double amount;
  final String currency;
  final String category;
  final DateTime startDate;
  final String frequency;
  final DateTime nextDueDate;
  final bool isActive;

  factory RecurringExpenseRecord.fromJson(Map<String, dynamic> json) {
    return RecurringExpenseRecord(
      id: json['id'] as int?,
      name: json['name']?.toString() ?? '',
      amount: double.parse(json['amount'].toString()),
      currency: json['currency']?.toString() ?? 'EUR',
      category: json['category']?.toString() ?? '',
      startDate: DateTime.parse(json['start_date'].toString()),
      frequency: json['frequency']?.toString() ?? 'monthly',
      nextDueDate: DateTime.parse(json['next_due_date'].toString()),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'amount': amount.toStringAsFixed(2),
      'currency': currency,
      'category': category,
      'start_date': _formatDate(startDate),
      'frequency': frequency,
      'is_active': isActive,
    };
  }

  static String _formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}
