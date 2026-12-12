import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_budget_tracking_app/features/auth/presentation/pages/login_page.dart';
import 'package:personal_budget_tracking_app/features/auth/presentation/pages/password_reset_page.dart';

void main() {
  testWidgets('login exposes forgot password and reaches reset screen', (
    tester,
  ) async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/forgot-password/');
      expect(jsonDecode(request.body), {'email': 'user@example.com'});
      return http.Response(
        jsonEncode({
          'message':
              'If an account exists for this email, password reset instructions have been sent.',
        }),
        200,
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: LoginPage()));
      expect(find.text('Forgot password?'), findsOneWidget);

      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot password?'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'user@example.com');
      await tester.tap(find.text('Send reset code'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'If an account exists for this email, password reset instructions have been sent.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Continue to reset password'));
      await tester.pumpAndSettle();
      expect(find.text('Reset password'), findsWidgets);
      expect(find.text('Reset code'), findsOneWidget);
    }, () => client);
  });

  testWidgets('forgot password shows generic success state', (tester) async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'message':
              'If an account exists for this email, password reset instructions have been sent.',
        }),
        200,
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: ForgotPasswordPage()));
      await tester.enterText(find.byType(TextFormField), 'unknown@example.com');
      await tester.tap(find.text('Send reset code'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'If an account exists for this email, password reset instructions have been sent.',
        ),
        findsOneWidget,
      );
    }, () => client);
  });

  testWidgets('reset password shows wrong-code error', (tester) async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/reset-password/');
      return http.Response(
        jsonEncode({'code': ['Invalid or expired reset code.']}),
        400,
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ResetPasswordPage(email: 'user@example.com'),
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '123456');
      await tester.enterText(fields.at(2), 'NewPassword123!');
      await tester.enterText(fields.at(3), 'NewPassword123!');
      await tester.tap(find.text('Reset password').last);
      await tester.pumpAndSettle();
      expect(find.text('Invalid or expired reset code.'), findsOneWidget);
    }, () => client);
  });

  testWidgets('password mismatch is rejected before submit', (tester) async {
    var requestSent = false;
    final client = MockClient((request) async {
      requestSent = true;
      return http.Response('{}', 500);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ResetPasswordPage(email: 'user@example.com'),
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '123456');
      await tester.enterText(fields.at(2), 'NewPassword123!');
      await tester.enterText(fields.at(3), 'DifferentPassword123!');
      await tester.tap(find.text('Reset password').last);
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match.'), findsOneWidget);
      expect(requestSent, isFalse);
    }, () => client);
  });

  testWidgets('successful reset returns to login with confirmation', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/forgot-password/') {
        return http.Response(
          jsonEncode({'message': 'Reset instructions sent.'}),
          200,
        );
      }
      expect(request.url.path, '/api/reset-password/');
      return http.Response(
        jsonEncode({'message': 'Password changed successfully. You can now log in.'}),
        200,
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: LoginPage()));
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'user@example.com');
      await tester.tap(find.text('Send reset code'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue to reset password'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '123456');
      await tester.enterText(fields.at(2), 'NewPassword123!');
      await tester.enterText(fields.at(3), 'NewPassword123!');
      await tester.tap(find.text('Reset password').last);
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(
        find.text('Password changed successfully. You can now log in.'),
        findsOneWidget,
      );
    }, () => client);
  });
}
