
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AuthService {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://YOUR-BACKEND-DOMAIN.com',
  );

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final uri = Uri.parse('$baseUrl/api/register/');

    // HTTP is allowed only during local development.
    final isValidScheme = kDebugMode
        ? (uri.scheme == 'http' || uri.scheme == 'https')
        : uri.scheme == 'https';

    if (!isValidScheme ||
        uri.host == 'YOUR-BACKEND-DOMAIN.com' ||
        uri.host.isEmpty) {
      throw Exception('Please configure a valid API URL.');
    }

    try {
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'full_name': fullName.trim(),
          'email': email.trim(),
          'password': password,
          'confirm_password': confirmPassword,
        }),
      );

      final Map<String, dynamic> data =
          jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 201) {
        return data;
      }

      if (response.statusCode == 400) {
        throw RegistrationException(data);
      }

      throw Exception(
        data['detail'] ?? 'Registration failed. Please try again.',
      );
    } on RegistrationException {
      rethrow;
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    } on http.ClientException {
      throw Exception('Unable to connect to the registration server.');
    }
  }
}

class RegistrationException implements Exception {
  RegistrationException(this.errors);

  final Map<String, dynamic> errors;

  String get message {
    final messages = errors.entries.map((entry) {
      final value = entry.value;

      if (value is List) {
        return value.join(' ');
      }

      return value.toString();
    }).join('\n');

    return messages.isEmpty
        ? 'Please check your registration details.'
        : messages;
  }

  @override
  String toString() => message;
}
