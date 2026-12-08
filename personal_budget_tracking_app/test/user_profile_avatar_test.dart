import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_budget_tracking_app/core/widgets/user_profile_avatar.dart';

const _mert = {'full_name': 'Mert Kaya', 'email': 'mert@gmail.com'};
const _testUser = {'full_name': 'Test User', 'email': 'test@example.com'};

void main() {
  testWidgets(
    'Profile shows the saved account and switches after logout and login',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'auth_token': 'mert-token',
        'auth_user': jsonEncode(_mert),
      });
      final requests = <String>[];
      await http.runWithClient(
        () async {
          await _pumpAvatar(tester);
          expect(find.text('M'), findsOneWidget);
          await _openProfile(tester);
          expect(find.text('Mert Kaya'), findsOneWidget);
          expect(find.text('mert@gmail.com'), findsOneWidget);
          expect(find.text('sasha@gmail.com'), findsNothing);
          expect(find.text('sasha@example.com'), findsNothing);
          expect(requests, isEmpty);

          await tester.tap(find.text('Log out'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Log out'));
          await tester.pumpAndSettle();
          expect(find.text('Welcome back'), findsOneWidget);

          final fields = find.byType(TextFormField);
          await tester.enterText(fields.at(0), 'test@example.com');
          await tester.enterText(fields.at(1), 'testing1234');
          await tester.ensureVisible(find.text('Sign in'));
          await tester.tap(find.text('Sign in'));
          await tester.pumpAndSettle();
          expect(find.text('T'), findsOneWidget);
          await _openProfile(tester);
          expect(find.text('Test User'), findsOneWidget);
          expect(find.text('test@example.com'), findsOneWidget);
          expect(find.text('mert@gmail.com'), findsNothing);
          expect(requests, containsAllInOrder(['/api/logout/', '/api/login/']));
          expect(requests, isNot(contains('/api/me/')));
        },
        () => MockClient((request) async {
          final path = request.url.path;
          requests.add(path);
          switch (path) {
            case '/api/logout/':
              expect(request.headers['authorization'], 'Token mert-token');
              return http.Response('{}', 200);
            case '/api/login/':
              expect(jsonDecode(request.body)['email'], 'test@example.com');
              return http.Response(
                jsonEncode({'token': 'test-token', 'user': _testUser}),
                200,
              );
            case '/api/expenses/':
              expect(request.headers['authorization'], 'Token test-token');
              return http.Response('[]', 200);
          }
          fail('Unexpected request to $path');
        }),
      );
    },
  );

  testWidgets(
    'Token-only session restores profile and saves it across remounts',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
      var profileRequests = 0;
      await http.runWithClient(
        () async {
          await _pumpAvatar(tester);
          await _openProfile(tester);
          expect(find.text('test@example.com'), findsOneWidget);
          expect(profileRequests, 1);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          await _pumpAvatar(tester);
          await _openProfile(tester);
          expect(find.text('Test User'), findsOneWidget);
          expect(find.text('test@example.com'), findsOneWidget);
          expect(profileRequests, 1);
        },
        () => MockClient((request) async {
          expect(request.url.path, '/api/me/');
          expect(request.headers['authorization'], 'Token test-token');
          profileRequests++;
          return http.Response(jsonEncode(_testUser), 200);
        }),
      );
    },
  );
}

Future<void> _pumpAvatar(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(0.7)),
        child: child!,
      ),
      home: const Scaffold(body: Center(child: UserProfileAvatar())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openProfile(WidgetTester tester) async {
  await tester.tap(find.byType(UserProfileAvatar));
  await tester.pumpAndSettle();
}
