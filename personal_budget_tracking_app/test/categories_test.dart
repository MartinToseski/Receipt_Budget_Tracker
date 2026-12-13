import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_budget_tracking_app/features/categories/category_store.dart';
import 'package:personal_budget_tracking_app/features/categories/data/category_service.dart';
import 'package:personal_budget_tracking_app/features/categories/presentation/categorisation_feedback.dart';
import 'package:personal_budget_tracking_app/features/categories/presentation/pages/categories_page.dart';
import 'package:personal_budget_tracking_app/features/expense_input/models/expense_model.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_details_page.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_list_page.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_ui.dart';

/// In-memory stand-in for the categorisation API (section 7.2 of the spec).
class FakeApi {
  FakeApi({bool empty = false}) {
    var id = 0;
    for (final (name, icon, spent, count) in [
      ('Groceries', 'shopping_cart', 184.60, 14),
      ('Housing', 'home', 120.00, 1),
      ('Eating out', 'restaurant', 71.30, 6),
      ('Transport', 'directions_car', 48.20, 9),
      ('Subscriptions', 'music_note', 28.97, 3),
      ('Coffee', 'coffee', 25.23, 7),
      (uncategorised, 'inbox', 7.90, 2),
    ]) {
      categories.add({
        'id': ++id,
        'name': name,
        'icon': icon,
        'is_default': name == uncategorised,
        'created_at': '2026-11-01T10:00:00Z',
        'spent': (empty ? 0 : spent).toStringAsFixed(2),
        'expense_count': empty ? 0 : count,
      });
    }
  }

  final categories = <Map<String, dynamic>>[];
  final requests = <http.Request>[];
  Map<String, dynamic> expense = {
    'id': 5,
    'merchant': 'Maxima',
    'amount': '3.20',
    'date': '2026-11-08',
    'category': 'Groceries',
    'recurring': false,
    'items': [],
  };

  late final client = MockClient((request) async {
    requests.add(request);
    return _handle(request);
  });

  Map<String, dynamic> _byId(String id) => categories.firstWhere((c) => '${c['id']}' == id);

  http.Response _json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status);

  http.Response _handle(http.Request request) {
    final path = request.url.path.replaceFirst('/api/', '');
    final body = request.body.isEmpty ? <String, dynamic>{} : jsonDecode(request.body) as Map<String, dynamic>;
    final id = RegExp(r'\d+').firstMatch(path)?.group(0) ?? '';

    switch ((request.method, path.replaceAll(RegExp(r'\d+'), '{id}'))) {
      case ('GET', 'categories/summary/'):
        final sorted = [...categories]..sort((a, b) => double.parse(b['spent']).compareTo(double.parse(a['spent'])));
        return _json({
          'month': '2026-11',
          'total_spent': '0',
          'uncategorised_count': categories.firstWhere((c) => c['is_default'] == true)['expense_count'],
          'categories': sorted,
        });
      case ('POST', 'categories/'):
        final name = '${body['name']}'.trim();
        if (categories.any((c) => '${c['name']}'.toLowerCase() == name.toLowerCase())) {
          return _json({
            'name': ['A category with this name already exists.'],
          }, 400);
        }
        final created = {
          'id': categories.length + 100,
          'name': name,
          'icon': body['icon'],
          'is_default': false,
          'created_at': '2026-11-30T10:00:00Z',
          'spent': '0.00',
          'expense_count': 0,
        };
        categories.add(created);
        return _json(created, 201);
      case ('PATCH', 'categories/{id}/'):
        return _json(_byId(id)..addAll(body));
      case ('DELETE', 'categories/{id}/'):
        final category = _byId(id);
        if (category['is_default'] == true) {
          return _json({'detail': 'The default category can’t be deleted.'}, 409);
        }
        final fallback = categories.firstWhere((c) => c['is_default'] == true);
        fallback['expense_count'] += category['expense_count'];
        categories.remove(category);
        return _json({'moved_expenses': category['expense_count'], 'default_category_id': fallback['id']});
      case ('PUT', 'expenses/{id}/category/'):
        final category = _byId('${body['category_id']}');
        expense['category'] = category['name'];
        return _json({'expense_id': int.parse(id), 'category': category, 'changed': true});
      case ('GET', 'expenses/{id}/'):
        return _json(expense);
      case ('GET', 'expenses/'):
        return _json([]);
    }
    return _json({'detail': 'Not found.'}, 404);
  }
}

late FakeApi api;

Future<void> _pump(WidgetTester tester, Widget home) async {
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  // ExpenseService uses the global http functions; route them to the fake too.
  await http.runWithClient(() async {
    await tester.pumpWidget(MaterialApp(home: home));
    await tester.pumpAndSettle();
  }, () => api.client);
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'auth_user': '{"full_name":"Test User","email":"test@example.com"}',
    });
    api = FakeApi();
    CategoryStore.service = CategoryService(client: api.client);
    CategoryStore.categories.clear();
  });

  testWidgets('list loads from the server, sorted by spent', (tester) async {
    await _pump(tester, const CategoryIndex());

    expect(api.requests.single.headers['Authorization'], 'Token test-token');
    expect(find.text('€486.20'), findsOneWidget);
    expect(find.text('November'), findsOneWidget);
    final groceries = tester.getTopLeft(find.text('Groceries')).dy;
    final coffee = tester.getTopLeft(find.text('Coffee')).dy;
    expect(groceries, lessThan(coffee));
    expect(find.textContaining('No expenses this month yet'), findsNothing);
  });

  testWidgets('empty state shows when no category has expenses', (tester) async {
    api = FakeApi(empty: true);
    CategoryStore.service = CategoryService(client: api.client);
    await _pump(tester, const CategoryIndex());

    expect(find.textContaining('No expenses this month yet'), findsOneWidget);
  });

  testWidgets('load error shows a message and Try again', (tester) async {
    CategoryStore.service = CategoryService(client: MockClient((_) async => http.Response('<html>oops', 500)));
    await _pump(tester, const CategoryIndex());

    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    CategoryStore.service = CategoryService(client: api.client);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
  });

  testWidgets('Categories tab opens from the expense list', (tester) async {
    await _pump(tester, const ExpenseListPage());

    await http.runWithClient(() async {
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();
    }, () => api.client);

    expect(find.text('Sorted by total spent'), findsOneWidget);
    expect(find.text('€486.20'), findsOneWidget);
  });

  testWidgets('New category rejects duplicates, then is created', (tester) async {
    await _pump(tester, const CategoryIndex());

    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    // Known locally: fast feedback without a request.
    await tester.enterText(find.byType(TextField).first, 'eating out');
    await tester.pump();
    expect(find.text('A category with this name already exists'), findsOneWidget);

    // Created on another device after the list loaded: the server rejects it.
    api.categories.add({
      'id': 50,
      'name': 'Pets',
      'icon': 'home',
      'is_default': false,
      'created_at': null,
      'spent': '0.00',
      'expense_count': 0,
    });
    await tester.enterText(find.byType(TextField).first, 'pets');
    await tester.pump();
    await tester.ensureVisible(find.text('Create'));
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('A category with this name already exists.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Gifts');
    await tester.pump();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    final post = api.requests.lastWhere((r) => r.method == 'POST');
    expect(jsonDecode(post.body), {'name': 'Gifts', 'icon': 'shopping_cart'});
    expect(api.requests.last.method, 'GET'); // reloaded after create
    expect(find.text('Gifts'), findsOneWidget);
  });

  testWidgets('Edit renames, delete confirms, default cannot be deleted', (tester) async {
    await _pump(tester, const CategoryIndex());

    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Coffee & snacks');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(api.requests.any((r) => r.method == 'PATCH' && r.url.path == '/api/categories/6/'), isTrue);
    expect(find.text('Coffee & snacks'), findsOneWidget);

    await tester.tap(find.text('Coffee & snacks'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('Delete “Coffee & snacks”?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(api.requests.where((r) => r.method == 'DELETE').single.url.path, '/api/categories/6/');
    expect(find.text('7 expenses moved to Uncategorised.'), findsOneWidget);
    expect(find.text('Coffee & snacks'), findsNothing);
    // Transport row, Uncategorised row and the Uncategorised card.
    expect(find.text('9 expenses'), findsNWidgets(3));

    await tester.tap(find.text(uncategorised).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('default category'), findsWidgets);
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('This category can’t be deleted'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(api.requests.where((r) => r.method == 'DELETE'), hasLength(1));
  });

  test('expense icon comes from the category, not from its name', () async {
    await CategoryStore.load();
    // The old name guess gave a shopping cart for "coffee".
    expect(expenseCategoryIcon('coffee'), Icons.coffee_outlined);
    expect(expenseCategoryIcon('Unknown shop'), Icons.receipt_long_outlined);
  });

  group('ExpenseDetailsPage changes the category', () {
    final expense = ExpenseRecord(
      id: 5,
      merchant: 'Maxima',
      amount: 3.20,
      date: DateTime(2026, 11, 8),
      category: 'Groceries',
    );

    Future<void> pick(WidgetTester tester, String name) async {
      await http.runWithClient(() async {
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name).last);
        await tester.tap(find.text('Assign'));
        await tester.pumpAndSettle();
      }, () => api.client);
    }

    testWidgets('same category sends no request', (tester) async {
      await CategoryStore.load();
      await _pump(tester, ExpenseDetailsPage(expense: expense));
      api.requests.clear();

      await pick(tester, 'Groceries');

      expect(api.requests, isEmpty);
    });

    testWidgets('other category sends one PUT and refreshes', (tester) async {
      await CategoryStore.load();
      await _pump(tester, ExpenseDetailsPage(expense: expense));
      api.requests.clear();

      await pick(tester, 'Transport');

      final puts = api.requests.where((r) => r.method == 'PUT').toList();
      expect(puts.single.url.path, '/api/expenses/5/category/');
      expect(jsonDecode(puts.single.body), {'category_id': 4});
      expect(api.requests.where((r) => r.method == 'GET' && r.url.path == '/api/expenses/5/'), hasLength(1));
      expect(find.text('Category updated to Transport.'), findsOneWidget);
    });
  });

  group('CategorisationFeedback (UC2)', () {
    Future<ScaffoldMessengerState> pumpHome(WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('home'))));
      return tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger));
    }

    var changes = 0;

    Future<void> watchFor(WidgetTester tester, Duration time, {String chosen = ''}) async {
      changes = 0;
      final messenger = await pumpHome(tester);
      await http.runWithClient(() async {
        CategorisationFeedback.watch(messenger, 5, chosenCategory: chosen, onChange: () => changes++);
        for (var t = Duration.zero; t <= time; t += const Duration(seconds: 1)) {
          await tester.pump(const Duration(seconds: 1));
        }
      }, () => api.client);
    }

    testWidgets('shows the toast when the server assigned a category', (tester) async {
      api.expense['category'] = '';
      Future<void>.delayed(const Duration(seconds: 3), () => api.expense['category'] = 'Groceries');
      await watchFor(tester, const Duration(seconds: 5));
      expect(find.text('Saved to Groceries'), findsOneWidget);
      expect(changes, 1); // the caller (expense list) refreshes
      await tester.pump(const Duration(seconds: 5)); // closes by itself, although it has an action
      await tester.pumpAndSettle();
      expect(find.text('Saved to Groceries'), findsNothing);
    });

    testWidgets('says the expense needs a category after the time limit', (tester) async {
      api.expense['category'] = '';
      await watchFor(tester, const Duration(seconds: 16));
      expect(find.text('This expense needs a category.'), findsOneWidget);
      expect(changes, 0);
      expect(api.requests.where((r) => r.url.path == '/api/expenses/5/'), hasLength(7));
    });

    testWidgets('does nothing when the user chose the category', (tester) async {
      await watchFor(tester, const Duration(seconds: 16), chosen: 'Transport');
      expect(api.requests, isEmpty);
    });
  });
}
