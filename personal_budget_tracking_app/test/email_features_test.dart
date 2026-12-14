import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_budget_tracking_app/features/auth/presentation/pages/email_verification_page.dart';
import 'package:personal_budget_tracking_app/features/auth/presentation/pages/registration_page.dart';
import 'package:personal_budget_tracking_app/features/insights/data/spending_analysis_service.dart';

void main() {
  testWidgets('registration sends a username and opens verification', (
    tester,
  ) async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/register/');
      expect(jsonDecode(request.body), {
        'username': 'new-user',
        'email': 'new@example.com',
        'password': 'StrongPassword123!',
        'confirm_password': 'StrongPassword123!',
      });
      return http.Response('{}', 201);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: RegistrationPage()));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'new-user');
      await tester.enterText(fields.at(1), 'new@example.com');
      await tester.enterText(fields.at(2), 'StrongPassword123!');
      await tester.enterText(fields.at(3), 'StrongPassword123!');
      final submit = find.text('Create account').last;
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.byType(EmailVerificationPage), findsOneWidget);
    }, () => client);
  });

  testWidgets('verification screen accepts a code and shows server errors', (
    tester,
  ) async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/verify-email/');
      expect(jsonDecode(request.body), {
        'email': 'new@example.com',
        'code': '123456',
      });
      return http.Response(
        jsonEncode({'detail': 'Invalid verification code.'}),
        400,
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: EmailVerificationPage(email: 'new@example.com'),
        ),
      );
      await tester.enterText(find.byType(TextFormField), '123456');
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();
      expect(find.text('Invalid verification code.'), findsOneWidget);
    }, () => client);
  });

  test(
    'monthly schedule parses the actual verified email and serializes settings',
    () {
      final schedule = MonthlyReportEmailSchedule.fromJson({
        'enabled': true,
        'day_of_month': 31,
        'send_time': '18:30:00',
      'timezone': 'Europe/Vilnius',
        'verified_email': 'real@example.com',
        'last_sent_at': null,
      });

      expect(schedule.verifiedEmail, 'real@example.com');
      expect(schedule.dayOfMonth, 31);
      expect(schedule.sendTime.hour, 18);
      expect(schedule.sendTime.minute, 30);
      expect(schedule.toJson(), {
        'enabled': true,
        'day_of_month': 31,
        'send_time': '18:30:00',
      });
    },
  );
}
