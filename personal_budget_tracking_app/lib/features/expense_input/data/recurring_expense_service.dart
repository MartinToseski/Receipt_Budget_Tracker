import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/services/auth_service.dart';
import '../models/recurring_expense_model.dart';

class RecurringExpenseService {
  RecurringExpenseService({AuthService? authService})
    : _authService = authService ?? const AuthService();

  final AuthService _authService;

  Uri _endpoint([String id = '']) {
    return Uri.parse('${AuthService.baseUrl}/api/recurring-expenses/$id');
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
    if (response.statusCode == 204 || response.body.isEmpty) {
      return null;
    }

    final data = jsonDecode(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }

    if (response.statusCode == 403) {
      throw Exception('You are not authorized to perform this action.');
    }

    if (data is Map && data['detail'] != null) {
      throw Exception(data['detail'].toString());
    }

    if (data is Map) {
      throw Exception(
        data.entries.map((entry) => '${entry.key}: ${entry.value}').join('\n'),
      );
    }

    throw Exception('Request failed: ${response.statusCode}');
  }

  Future<List<RecurringExpenseRecord>> getAll() async {
    final response = await http.get(_endpoint(), headers: await _headers());

    final data = _decode(response) as List;

    return data
        .map(
          (item) =>
              RecurringExpenseRecord.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<RecurringExpenseRecord> getSchedule(int id) async {
    final response = await http.get(
      _endpoint('$id/'),
      headers: await _headers(),
    );
    return RecurringExpenseRecord.fromJson(
      Map<String, dynamic>.from(_decode(response)),
    );
  }

  Future<RecurringExpenseRecord> create(RecurringExpenseRecord record) async {
    final response = await http.post(
      _endpoint(),
      headers: await _headers(),
      body: jsonEncode(record.toJson()),
    );

    return RecurringExpenseRecord.fromJson(
      Map<String, dynamic>.from(_decode(response)),
    );
  }

  Future<RecurringExpenseRecord> update(
    RecurringExpenseRecord record, {
    bool keepCurrentCategory = false,
  }) async {
    if (record.id == null) {
      throw Exception('Recurring expense ID is missing.');
    }

    final payload = record.toJson();
    if (keepCurrentCategory) payload.remove('category');
    return _update(record.id!, payload);
  }

  Future<RecurringExpenseRecord> setActive(int id, bool isActive) =>
      _update(id, {'is_active': isActive});

  Future<RecurringExpenseRecord> setCategory(int id, String category) =>
      _update(id, {'category': category});

  Future<RecurringExpenseRecord> _update(
    int id,
    Map<String, dynamic> payload,
  ) async {
    final response = await http.patch(
      _endpoint('$id/'),
      headers: await _headers(),
      body: jsonEncode(payload),
    );

    return RecurringExpenseRecord.fromJson(
      Map<String, dynamic>.from(_decode(response)),
    );
  }

  Future<void> delete(int id) async {
    final response = await http.delete(
      _endpoint('$id/'),
      headers: await _headers(),
    );

    _decode(response);
  }
}
