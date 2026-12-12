import 'dart:convert';

import 'package:image_picker/image_picker.dart';

import 'package:http/http.dart' as http;

import '../../../core/services/auth_service.dart';

class ReceiptService {
  ReceiptService({AuthService? authService})
    : _authService = authService ?? const AuthService();

  final AuthService _authService;

  Uri _endpoint(String path) =>
      Uri.parse('${AuthService.baseUrl}/api/receipts/$path');

  Future<String> _token() async {
    final token = await _authService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Your session has expired. Please log in again.');
    }

    return token;
  }

  dynamic _decode(String body, int statusCode) {
    dynamic data;

    try {
      data = body.isEmpty ? null : jsonDecode(body);
    } catch (_) {
      throw Exception('The server returned an invalid response.');
    }

    if (statusCode >= 200 && statusCode < 300) {
      return data;
    }

    if (statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }

    if (statusCode == 403) {
      throw Exception('You are not authorized to perform this action.');
    }

    if (data is Map && data['detail'] != null) {
      throw Exception(data['detail'].toString());
    }

    if (data is Map && data['error'] != null) {
      throw Exception(data['error'].toString());
    }

    if (data is Map && data['image'] is List) {
      throw Exception((data['image'] as List).join(' '));
    }

    throw Exception('Request failed ($statusCode): $data');
  }

  Future<Map<String, dynamic>> uploadImage(XFile file) async {
    final token = await _token();

    final request = http.MultipartRequest('POST', _endpoint('upload/'));

    request.headers.addAll({
      'Authorization': 'Token $token',
      'Accept': 'application/json',
    });

    final bytes = await file.readAsBytes();

    request.files.add(
      http.MultipartFile.fromBytes('image', bytes, filename: file.name),
    );

    final client = http.Client();
    final http.Response response;
    try {
      response = await http.Response.fromStream(await client.send(request));
    } finally {
      client.close();
    }

    return Map<String, dynamic>.from(
      _decode(response.body, response.statusCode) as Map,
    );
  }

  Future<Map<String, dynamic>> retryDraft(int receiptId) async {
    final response = await http.post(
      _endpoint('$receiptId/'),
      headers: {'Authorization': 'Token ${await _token()}'},
    );
    return Map<String, dynamic>.from(
      _decode(response.body, response.statusCode) as Map,
    );
  }

  Future<void> discardDraft(int receiptId) async {
    final response = await http.delete(
      _endpoint('$receiptId/'),
      headers: {'Authorization': 'Token ${await _token()}'},
    );
    if (response.statusCode != 404) _decode(response.body, response.statusCode);
  }

  Future<Map<String, dynamic>> saveReceipt({
    required int receiptId,
    required String merchant,
    required String date,
    required double amount,
    required String currency,
    String category = '',
    bool recurring = false,
    String? frequency,
    required List<Map<String, dynamic>> items,
  }) async {
    final response = await http.post(
      _endpoint('$receiptId/save/'),
      headers: {
        'Authorization': 'Token ${await _token()}',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'merchant': merchant,
        'date': date,
        'amount': amount.toStringAsFixed(2),
        'currency': currency,
        'category': category,
        'recurring': recurring,
        'frequency': ?frequency,
        'items': items,
      }),
    );

    return Map<String, dynamic>.from(
      _decode(response.body, response.statusCode) as Map,
    );
  }
}
