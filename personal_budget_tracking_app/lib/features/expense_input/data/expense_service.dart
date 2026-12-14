import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/services/auth_service.dart';
import '../models/expense_model.dart';

class ExpenseNotFoundException implements Exception {
  const ExpenseNotFoundException();

  @override
  String toString() => 'Expense not found.';
}

class ExpenseService {
  ExpenseService({AuthService? authService})
    : _authService = authService ?? const AuthService();

  final AuthService _authService;

  Uri _endpoint(String path) {
    return Uri.parse('${AuthService.baseUrl}/api/expenses/$path');
  }

  Future<Map<String, String>> _headers() async {
    final token = await _authService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Your session has expired. Please log in again.');
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Token $token',
    };
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode == 204) {
      return null;
    }

    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }

    if (response.statusCode == 403) {
      throw Exception('You are not authorized to perform this action.');
    }

    if (response.statusCode == 404) {
      throw const ExpenseNotFoundException();
    }

    final dynamic data;
    try {
      data = jsonDecode(response.body);
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    throw Exception(_errorMessage(data));
  }

  String _errorMessage(dynamic data) {
    if (data is Map) {
      if (data['detail'] != null) {
        return data['detail'].toString();
      }

      return data.entries
          .map((entry) {
            final value = entry.value;
            return '$entry: ${value is List ? value.join(', ') : value}';
          })
          .join('\n');
    }

    return 'Something went wrong. Please try again.';
  }

  // GET ALL EXPENSES

  Future<List<ExpenseRecord>> getExpenses({
    String? dateFrom,
    String? dateTo,
    String? category,
    bool uncategorised = false,
  }) async {
    final params = <String, String>{};

    if (dateFrom != null) params['date_from'] = dateFrom;
    if (dateTo != null) params['date_to'] = dateTo;
    if (category != null) params['category'] = category;
    if (uncategorised) params['uncategorised'] = 'true';

    final uri = _endpoint('')
        .replace(queryParameters: params.isEmpty ? null : params);

    final response = await http.get(uri, headers: await _headers());

    final data = _decode(response);

    return (data as List)
        .map((json) => ExpenseRecord.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  // GET ONE EXPENSE

  Future<ExpenseRecord> getExpense(int id) async {
    final response = await http.get(
      _endpoint('$id/'),
      headers: await _headers(),
    );

    return ExpenseRecord.fromJson(Map<String, dynamic>.from(_decode(response)));
  }

  // CREATE EXPENSE

  Future<ExpenseRecord> createExpense(ExpenseRecord expense) async {
    final path = expense.source == 'receipt' ? 'from-receipt/' : '';
    final payload = expense.toJson();
    if (path.isNotEmpty) payload.remove('recurring');
    final response = await http.post(
      _endpoint(path),
      headers: await _headers(),
      body: jsonEncode(payload),
    );

    return ExpenseRecord.fromJson(Map<String, dynamic>.from(_decode(response)));
  }

  // UPDATE EXPENSE

  Future<ExpenseRecord> updateExpense(ExpenseRecord expense) async {
    if (expense.id == null) {
      throw Exception('Cannot update an expense without an ID.');
    }

    final response = await http.put(
      _endpoint('${expense.id}/'),
      headers: await _headers(),
      body: jsonEncode(expense.toJson()..remove('recurring')),
    );

    return ExpenseRecord.fromJson(Map<String, dynamic>.from(_decode(response)));
  }

  // DELETE EXPENSE

  Future<void> deleteExpense(int id) async {
    final response = await http.delete(
      _endpoint('$id/'),
      headers: await _headers(),
    );

    _decode(response);
  }
}
