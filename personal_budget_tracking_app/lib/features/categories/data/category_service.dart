import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/services/auth_service.dart';
import '../category_store.dart';

const _genericError = 'Something went wrong. Please try again.';

/// Error with a plain message; [fieldErrors] holds per-field messages from a 400.
class CategoryException implements Exception {
  CategoryException(this.message, [this.fieldErrors = const {}]);

  final String message;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

class CategoryList {
  CategoryList(this.month, this.uncategorisedCount, this.categories);

  final String month;
  final int uncategorisedCount;
  final List<Category> categories;
}

/// HTTP client for the categorisation API (`/api/categories/`, `/api/expenses/{id}/category/`).
class CategoryService {
  CategoryService({this._client, AuthService? authService})
    : _authService = authService ?? const AuthService();

  final http.Client? _client;
  final AuthService _authService;

  static const _timeout = Duration(seconds: 10);

  Future<CategoryList> list({String? month}) async {
    final data =
        await _send('GET', 'categories/summary/', query: {'month': ?month})
            as Map;
    return CategoryList(
      data['month'] as String,
      data['uncategorised_count'] as int,
      [
        for (final json in data['categories'] as List)
          Category.fromJson(Map<String, dynamic>.from(json)),
      ],
    );
  }

  Future<Category> create({required String name, required String icon}) async {
    final data = await _send(
      'POST',
      'categories/',
      body: {'name': name, 'icon': icon},
    );
    return Category.fromJson(Map<String, dynamic>.from(data));
  }

  Future<Category> update(int id, {String? name, String? icon}) async {
    final data = await _send(
      'PATCH',
      'categories/$id/',
      body: {'name': ?name, 'icon': ?icon},
    );
    return Category.fromJson(Map<String, dynamic>.from(data));
  }

  /// Returns how many expenses moved to the default category.
  Future<int> delete(int id) async {
    final data = await _send('DELETE', 'categories/$id/') as Map;
    return data['moved_expenses'] as int;
  }

  /// Returns false when the expense already had this category.
  Future<bool> assignToExpense(int expenseId, int categoryId) async {
    final data = await _send(
      'PUT',
      'expenses/$expenseId/category/',
      body: {'category_id': categoryId},
    ) as Map;
    return data['changed'] == true;
  }

  Future<void> retryCategorisation(int expenseId) =>
      _send('POST', 'expenses/$expenseId/categorisation/');

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final token = await _authService.getToken();
    if (token == null || token.isEmpty) {
      throw CategoryException('Your session has expired. Please log in again.');
    }
    final uri = Uri.parse(
      '${AuthService.baseUrl}/api/$path',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Token $token',
      });
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      final client = _client ?? http.Client();
      try {
        response = await http.Response.fromStream(
          await client.send(request).timeout(_timeout),
        );
      } finally {
        if (_client == null) client.close();
      }
    } on TimeoutException {
      throw CategoryException(
        'The server did not answer. Check your connection and try again.',
      );
    } on http.ClientException {
      throw CategoryException(
        'Can’t reach the server. Check your connection and try again.',
      );
    }
    return _decode(response);
  }

  dynamic _decode(http.Response response) {
    final status = response.statusCode;
    dynamic data;
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(response.body);
      } on FormatException {
        throw CategoryException(_genericError);
      }
    }
    if (status >= 200 && status < 300) return data;
    if (status == 401)
      throw CategoryException('Your session has expired. Please log in again.');
    if (status == 404)
      throw CategoryException(
        'This item no longer exists. Refresh and try again.',
      );

    final fieldErrors = <String, String>{};
    if (data is Map) {
      for (final entry in data.entries) {
        final value = entry.value;
        fieldErrors['${entry.key}'] = value is List
            ? value.join(' ')
            : '$value';
      }
    }
    final message =
        fieldErrors['detail'] ??
        (fieldErrors.isEmpty ? _genericError : fieldErrors.values.join('\n'));
    throw CategoryException(message, fieldErrors);
  }
}
