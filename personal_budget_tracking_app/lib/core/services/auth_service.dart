import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AuthService {
  const AuthService();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';

  Uri _endpoint(String path) {
    final uri = Uri.parse('$baseUrl$path');

    final validScheme = kDebugMode
        ? uri.scheme == 'http' || uri.scheme == 'https'
        : uri.scheme == 'https';

    if (!validScheme || uri.host.isEmpty) {
      throw Exception('Please configure a valid API URL.');
    }

    return uri;
  }

  // REGISTER
  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    try {
      final response = await http.post(
        _endpoint('/api/register/'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'username': username.trim(),
          'email': email.trim(),
          'password': password,
          'confirm_password': confirmPassword,
        }),
      );

      final data = _decodeResponse(response);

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

  // VERIFY EMAIL
  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    try {
      final response = await http.post(
        _endpoint('/api/verify-email/'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'email': email.trim(), 'code': code.trim()}),
      );
      final data = _decodeResponse(response);
      if (response.statusCode == 200) return;
      if (response.statusCode == 400) {
        throw AuthException(_errorMessage(data));
      }
      throw Exception(data['detail'] ?? 'Email verification failed.');
    } on AuthException {
      rethrow;
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    } on http.ClientException {
      throw Exception('Unable to connect to the verification server.');
    }
  }

  // RESEND VERIFICATION
  Future<String> resendVerification({required String email}) async {
    try {
      final response = await http.post(
        _endpoint('/api/resend-verification/'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'email': email.trim()}),
      );
      final data = _decodeResponse(response);
      if (response.statusCode == 200) {
        return data['message']?.toString() ?? 'A new code was sent.';
      }
      if (response.statusCode == 400 || response.statusCode == 429) {
        throw AuthException(_errorMessage(data));
      }
      throw Exception(data['detail'] ?? 'Unable to resend the code.');
    } on AuthException {
      rethrow;
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    } on http.ClientException {
      throw Exception('Unable to connect to the verification server.');
    }
  }

  // FORGOT PASSWORD
  Future<String> requestPasswordReset({required String email}) async {
    try {
      final response = await http.post(
        _endpoint('/api/forgot-password/'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'email': email.trim()}),
      );
      final data = _decodeResponse(response);
      if (response.statusCode == 200) {
        return data['message']?.toString() ??
            'If an account exists for this email, password reset instructions have been sent.';
      }
      if (response.statusCode == 400) {
        throw PasswordResetException(data);
      }
      throw Exception(data['detail'] ?? 'Unable to request a password reset.');
    } on PasswordResetException {
      rethrow;
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    } on http.ClientException {
      throw Exception('Unable to connect to the password reset server.');
    }
  }

  // RESET PASSWORD
  Future<String> resetPassword({
    required String email,
    required String code,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      final response = await http.post(
        _endpoint('/api/reset-password/'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'email': email.trim(),
          'code': code.trim(),
          'new_password': newPassword,
          'confirm_password': confirmPassword,
        }),
      );
      final data = _decodeResponse(response);
      if (response.statusCode == 200) {
        return data['message']?.toString() ??
            'Password changed successfully. You can now log in.';
      }
      if (response.statusCode == 400) {
        throw PasswordResetException(data);
      }
      throw Exception(data['detail'] ?? 'Unable to reset your password.');
    } on PasswordResetException {
      rethrow;
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    } on http.ClientException {
      throw Exception('Unable to connect to the password reset server.');
    }
  }

  // LOGIN
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final uri = _endpoint('/api/login/');
    final timeout = Duration(seconds: uri.host.endsWith('.onrender.com') ? 90 : 15);
    try {
      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(timeout);

      final data = _decodeResponse(response);

      if (response.statusCode == 200) {
        final token = data['token'];
        final user = data['user'];

        if (token is! String || token.isEmpty || user is! Map) {
          throw Exception('Invalid login response from server.');
        }

        await _storage.write(key: _tokenKey, value: token);
        await _storage.write(key: _userKey, value: jsonEncode(user));

        return data;
      }

      if (response.statusCode == 400 || response.statusCode == 401) {
        throw AuthException(_errorMessage(data));
      }

      throw Exception(data['detail'] ?? 'Login failed. Please try again.');
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw Exception(
        'The login request timed out. Check the server connection.',
      );
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    } on http.ClientException {
      throw Exception('Unable to connect to the login server.');
    }
  }

  // GET SAVED USER
  Future<Map<String, dynamic>?> getSavedUser() async {
    final userJson = await _storage.read(key: _userKey);

    if (userJson == null) return null;

    try {
      final decoded = jsonDecode(userJson);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      await clearSession();
      return null;
    } on FormatException {
      await clearSession();
      return null;
    }
  }

  // GET TOKEN
  Future<String?> getToken() async {
    return _storage.read(key: _tokenKey);
  }

  // CHECK LOGIN STATUS
  Future<bool> isLoggedIn() async {
    return await getToken() != null;
  }

  // CLEAR SESSION
  Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }

  // VALIDATE SESSION
  Future<Map<String, dynamic>?> validateSession() async {
    final token = await getToken();

    if (token == null) return null;

    try {
      final response = await http.get(
        _endpoint('/api/me/'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Token $token',
        },
      );

      if (await getToken() != token) return null;

      if (response.statusCode == 200) {
        final user = _decodeResponse(response);

        await _storage.write(key: _userKey, value: jsonEncode(user));

        return user;
      }

      if (response.statusCode == 401) {
        await clearSession();
        return null;
      }

      throw Exception('Unable to verify your login session.');
    } on http.ClientException {
      throw Exception('Unable to connect to the authentication server.');
    } on FormatException {
      throw Exception('The server returned an invalid response.');
    }
  }

  // LOGOUT
  Future<void> logout() async {
    final token = await getToken();

    if (token == null) {
      await clearSession();
      return;
    }

    try {
      final response = await http.post(
        _endpoint('/api/logout/'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Token $token',
        },
      );

      if (response.statusCode != 200 && response.statusCode != 401) {
        throw Exception('Unable to log out from the server.');
      }
    } on http.ClientException {
      throw Exception('Unable to contact the server. Please try again.');
    } finally {
      await clearSession();
    }
  }

  Future<Map<String, dynamic>?> getCurrentUserProfile() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return null;

    final user = await getSavedUser();
    if (await getToken() != token) return null;
    if (user == null || (user['email']?.toString().trim().isEmpty ?? true)) {
      return validateSession();
    }
    return user;
  }

  // GET CURRENT USER NAME
  Future<String> getCurrentUserName() async {
    final user = await getSavedUser();

    return user?['username']?.toString() ??
        user?['full_name']?.toString() ??
        user?['name']?.toString() ??
        'User';
  }

  // GET CURRENT USER EMAIL
  Future<String> getCurrentUserEmail() async {
    final user = await getSavedUser();

    return user?['email']?.toString() ?? '';
  }

  // DECODE SERVER RESPONSE
  Map<String, dynamic> _decodeResponse(http.Response response) {
    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid server response.');
    }

    return decoded;
  }

  // ERROR MESSAGE
  String _errorMessage(Map<String, dynamic> data) {
    if (data['detail'] != null) {
      return data['detail'].toString();
    }

    return data.entries
        .map((entry) {
          final value = entry.value;

          if (value is List) {
            return value.join(' ');
          }

          return value.toString();
        })
        .join('\n');
  }
}

// AUTHENTICATION EXCEPTION
class AuthException implements Exception {
  AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

// REGISTRATION EXCEPTION
class RegistrationException implements Exception {
  RegistrationException(this.errors);

  final Map<String, dynamic> errors;

  String get message {
    return errors.entries
        .map((entry) {
          final value = entry.value;

          if (value is List) {
            return value.join(' ');
          }

          return value.toString();
        })
        .join('\n');
  }

  @override
  String toString() => message;
}

class PasswordResetException implements Exception {
  PasswordResetException(this.errors);

  final Map<String, dynamic> errors;

  String get message {
    return errors.entries
        .map((entry) {
          final value = entry.value;

          if (value is List) {
            return value.join(' ');
          }

          return value.toString();
        })
        .join('\n');
  }

  @override
  String toString() => message;
}
