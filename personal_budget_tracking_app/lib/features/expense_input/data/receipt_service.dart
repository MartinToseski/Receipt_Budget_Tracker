import 'dart:convert';
import 'package:image_picker/image_picker.dart';

import 'package:http/http.dart' as http;

import '../../../../core/services/auth_service.dart';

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

    throw Exception('Request failed ($statusCode): $data');
  }

  static Future<Map<String, dynamic>> uploadImage(XFile file) async {
    final token = await AuthService().getToken();

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${AuthService.baseUrl}/api/receipts/upload/'),
    );

    request.headers.addAll({
      'Authorization': 'Token $token',
      'Accept': 'application/json',
    });

    final bytes = await file.readAsBytes();

    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        bytes,
        filename: file.name,
      ),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    final decoded = jsonDecode(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        decoded is Map
            ? decoded['detail'] ?? decoded['error'] ?? response.body
            : response.body,
      );
    }

    return Map<String, dynamic>.from(decoded);
  }

  Future<Map<String, dynamic>> saveReceipt({
    required int receiptId,
    required String merchant,
    required String date,
    required double amount,
    String category = '',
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
        'category': category,
        'items': items,
      }),
    );

    return Map<String, dynamic>.from(
      _decode(response.body, response.statusCode) as Map,
    );
  }
}
