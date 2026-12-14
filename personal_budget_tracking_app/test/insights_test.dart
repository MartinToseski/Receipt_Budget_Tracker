import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_list_page.dart';
import 'package:personal_budget_tracking_app/features/insights/presentation/pages/insights_page.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'auth_user': '{"full_name":"Test User","email":"test@example.com"}',
    });
  });

  testWidgets(
    'Dashboard and Analysis follow the selected end date and category',
    (tester) async {
      final api = _InsightsApi();
      await _viewport(tester, const Size(360, 800));
      await api.run(() async {
        await tester.pumpWidget(const MaterialApp(home: InsightsPage()));
        await tester.pumpAndSettle();
        await _selectDate(tester, '10/02/2025');
        expect(
          find.text('Donut \u00b7 1/10/2025 \u2013 2/10/2025'),
          findsOneWidget,
        );
        expect(find.text('food'), findsOneWidget);
        expect(find.text('63%'), findsOneWidget);
        expect(api.analysisCalls('2025-10-01', '2025-10-02'), isNotEmpty);

        await _tap(tester, find.text('Analysis'));
        expect(find.text('\u20ac20.00'), findsOneWidget);
        expect(find.text('Average expense: \u20ac13.33'), findsOneWidget);
        await _tap(tester, find.text('All categories'));
        await _tap(tester, find.text('food').last);
        expect(find.text('Total spending: \u20ac25.00'), findsOneWidget);
        expect(
          api.analysisCalls('2025-10-01', '2025-10-02', 'food'),
          isNotEmpty,
        );

        await _selectDate(tester, '10/11/2025');
        expect(find.text('Total spending: \u20ac25.00'), findsOneWidget);
        expect(find.text('\u20ac2.27'), findsOneWidget);
        expect(
          api.analysisCalls('2025-10-01', '2025-10-11', 'food'),
          isNotEmpty,
        );
        await _tap(tester, find.byType(DropdownButton<String>));
        await _tap(tester, find.text('All categories').last);
        expect(find.text('\u20ac3.64'), findsOneWidget);
        expect(find.text('Average expense: \u20ac13.33'), findsOneWidget);
        expect(find.textContaining('20/9/2025'), findsOneWidget);

        await _tap(tester, find.text('Dashboard'));
        expect(
          find.text('Donut \u00b7 1/10/2025 \u2013 11/10/2025'),
          findsOneWidget,
        );
        expect(
          find.text('Bars \u00b7 5/10/2025 \u2013 11/10/2025'),
          findsOneWidget,
        );
        expect(api.analysisCalls('2025-10-05', '2025-10-11'), isNotEmpty);
        await _tap(tester, find.text('Daily spending'));
        expect(find.text('5/10/2025'), findsOneWidget);
        expect(find.text('11/10/2025'), findsOneWidget);
        expect(find.widgetWithText(ListTile, '\u20ac0.00'), findsNWidgets(7));
        await tester.pageBack();
        await tester.pumpAndSettle();

        await _selectDate(tester, '11/03/2025');
        expect(api.analysisCalls('2025-11-01', '2025-11-03'), isNotEmpty);
        expect(api.analysisCalls('2025-10-28', '2025-11-03'), isNotEmpty);
        await _tap(tester, find.text('Daily spending'));
        expect(find.widgetWithText(ListTile, '\u20ac20.00'), findsOneWidget);
        expect(find.widgetWithText(ListTile, '\u20ac0.00'), findsNWidgets(6));
      });
    },
  );

  testWidgets('Analysis date picker rejects dates after today', (tester) async {
    await _InsightsApi().run(() async {
      await tester.pumpWidget(const MaterialApp(home: InsightsPage()));
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Select analysis end date'));
      final today = DateUtils.dateOnly(DateTime.now());
      expect(
        tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).lastDate,
        today,
      );
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      await _enterPickerDate(
        tester,
        '${tomorrow.month}/${tomorrow.day}/${tomorrow.year}',
      );
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(
        find.text(
          MaterialLocalizations.of(
            tester.element(find.byType(DatePickerDialog)),
          ).dateOutOfRangeLabel,
        ),
        findsOneWidget,
      );
      await _tap(tester, find.text('Cancel'));
    });
  });

  testWidgets(
    'Saved visualisations survive reload and support create, edit, and delete',
    (tester) async {
      final api = _InsightsApi();
      await _viewport(tester, const Size(800, 1400));
      await api.run(() async {
        await tester.pumpWidget(const MaterialApp(home: ExpenseListPage()));
        await _tap(tester, find.text('Insights'));
        await _selectDate(tester, '10/11/2025');
        expect(find.text('No saved visualisations yet.'), findsOneWidget);

        await _tap(tester, find.text('New visualisation'));
        await tester.enterText(find.byType(TextFormField), 'My trend');
        await _tap(tester, find.text('Line'));
        await _tap(tester, find.widgetWithText(FilterChip, 'food'));
        await _tap(tester, find.text('Create & add to dashboard'));
        expect(api.charts.values.single['chart_type'], 'line');
        expect(api.charts.values.single['categories'], ['food']);
        expect(api.charts.values.single['date_to'], '2025-10-11');

        await _restart(tester);
        await _tap(tester, find.text('My trend'));
        expect(
          api.requests.any(
            (request) =>
                request.method == 'GET' &&
                request.url.path == '/api/visualisations/1/',
          ),
          isTrue,
        );
        await _tap(tester, find.byTooltip('Edit visualisation'));
        await tester.enterText(find.byType(TextFormField), 'Updated trend');
        await _tap(tester, find.text('Bars'));
        await _tap(tester, find.widgetWithText(ListTile, 'To'));
        await _enterPickerDate(tester, '10/12/2025');
        await _tap(tester, find.widgetWithText(FilterChip, 'Uncategorised'));
        await _tap(tester, find.text('Save changes'));
        expect(api.charts.values.single['chart_type'], 'bar');
        expect(api.charts.values.single['date_to'], '2025-10-12');
        expect(api.charts.values.single['categories'], [
          'food',
          'Uncategorised',
        ]);

        await _restart(tester);
        await _tap(tester, find.text('Updated trend'));
        await _tap(tester, find.byTooltip('Delete visualisation'));
        await _tap(tester, find.text('Delete'));
        expect(api.charts, isEmpty);

        await _restart(tester);
        expect(find.text('Updated trend'), findsNothing);
        expect(find.text('No saved visualisations yet.'), findsOneWidget);
      });
    },
  );

  testWidgets('Visualisation name is required', (tester) async {
    final api = _InsightsApi();
    await _viewport(tester, const Size(800, 1400));
    await api.run(() async {
      await tester.pumpWidget(const MaterialApp(home: VisualisationFormPage()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '  ');
      await _tap(tester, find.text('Create & add to dashboard'));
      expect(find.text('Enter a name'), findsOneWidget);
      expect(api.charts, isEmpty);
    });
  });

  testWidgets(
    'Reports generate for the selected range and reload from history',
    (tester) async {
      final api = _InsightsApi();
      await _viewport(tester, const Size(360, 800));
      await api.run(() async {
        await tester.pumpWidget(const MaterialApp(home: InsightsPage()));
        await tester.pumpAndSettle();
        await _selectDate(tester, '10/11/2025');
        await _tap(tester, find.text('Reports'));
        expect(find.text('No monthly reports yet.'), findsOneWidget);
        for (final obsoleteLabel in [
          'Monthly report email',
          'Reports will be sent to:',
          'Send automatically',
          'Day of month',
          'Time of day',
          'Save',
          'Europe/Vilnius',
        ]) {
          expect(find.textContaining(obsoleteLabel), findsNothing);
        }
        expect(
          find.text('Unable to load report email settings.'),
          findsNothing,
        );
        expect(
          api.requests.any(
            (request) => request.url.path == '/api/report-email-schedule/',
          ),
          isFalse,
        );
        expect(find.textContaining('Report period:'), findsOneWidget);
        await _tap(tester, find.text('Generate report'));
        expect(api.generatedMonths, [(2025, 10)]);
        final reportRequest = api.requests.singleWhere(
          (request) =>
              request.method == 'POST' &&
              request.url.path == '/api/monthly-reports/',
        );
        expect(jsonDecode(reportRequest.body), {
          'date_from': '2025-10-01',
          'date_to': '2025-10-11',
        });
        expect(find.text('Total spending: \u20ac40.00'), findsOneWidget);
        expect(find.text('Average expense: \u20ac13.33'), findsOneWidget);

        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
        await _tap(tester, find.text('Send report by email'));
        expect(
          api.requests.any(
            (request) =>
                request.url.path == '/api/monthly-reports/1/send-email/',
          ),
          isTrue,
        );

        await _restart(tester);
        await _tap(tester, find.text('Reports'));
        await _tap(tester, find.text('Total spending: \u20ac40.00'));
        expect(
          api.requests.any(
            (request) => request.url.path == '/api/monthly-reports/1/',
          ),
          isTrue,
        );
        expect(find.text('Smallest expense: \u20ac10.00'), findsOneWidget);
        expect(find.text('food'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Report deletion confirms, preserves failures, and updates history on retry',
    (tester) async {
      final api = _InsightsApi()..failReportDelete = true;
      await _viewport(tester, const Size(800, 1000));
      await api.run(() async {
        await tester.pumpWidget(const MaterialApp(home: InsightsPage()));
        await tester.pumpAndSettle();
        await _selectDate(tester, '10/11/2025');
        await _tap(tester, find.text('Reports'));
        await _tap(tester, find.text('Generate report'));
        final report = find.text('Total spending: \u20ac40.00');
        final menu = find.byType(PopupMenuButton<String>);

        await _tap(tester, menu);
        await _tap(tester, find.text('Delete'));
        expect(find.text('Delete this report?'), findsOneWidget);
        expect(
          find.textContaining('Your expenses will not be affected.'),
          findsOneWidget,
        );
        await _tap(tester, find.text('Cancel'));
        expect(
          api.requests.where((request) => request.method == 'DELETE'),
          isEmpty,
        );
        expect(report, findsOneWidget);

        await _tap(tester, menu);
        await _tap(tester, find.text('Delete'));
        await _tap(tester, find.text('Delete'));
        expect(report, findsOneWidget);
        expect(find.text('Unable to delete report.'), findsOneWidget);

        api.failReportDelete = false;
        await _tap(tester, find.text('Retry'));
        expect(report, findsNothing);
        expect(find.text('Past reports'), findsOneWidget);
        expect(find.text('No monthly reports yet.'), findsOneWidget);
        expect(
          api.requests.where(
            (request) =>
                request.method == 'DELETE' &&
                request.url.path == '/api/monthly-reports/1/',
          ),
          hasLength(2),
        );
      });
    },
  );

  testWidgets('Reports show loading and retry after an API error', (
    tester,
  ) async {
    final api = _InsightsApi();
    final pending = Completer<http.Response>();
    api.nextReportList = pending.future;
    await api.run(() async {
      await tester.pumpWidget(const MaterialApp(home: InsightsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reports'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      pending.complete(http.Response('', 500));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load report history.'), findsOneWidget);
      await _tap(tester, find.text('Retry'));
      expect(find.text('No monthly reports yet.'), findsOneWidget);
    });
  });
}

Future<void> _viewport(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _selectDate(WidgetTester tester, String date) async {
  await _tap(tester, find.byTooltip('Select analysis end date'));
  await _enterPickerDate(tester, date);
}

Future<void> _enterPickerDate(WidgetTester tester, String date) async {
  final dialogContext = tester.element(find.byType(DatePickerDialog));
  await _tap(
    tester,
    find.byTooltip(
      MaterialLocalizations.of(dialogContext).inputDateModeButtonLabel,
    ),
  );
  await tester.enterText(
    find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.byType(TextFormField),
    ),
    date,
  );
  await _tap(tester, find.text('OK'));
}

Future<void> _restart(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  await tester.pumpWidget(const MaterialApp(home: InsightsPage()));
  await tester.pumpAndSettle();
}

class _InsightsApi {
  final requests = <http.Request>[];
  final charts = <int, Map<String, dynamic>>{};
  final generatedMonths = <(int, int)>[];
  final _reports = <String, Map<String, dynamic>>{};
  Future<http.Response>? nextReportList;
  int _chartId = 0;
  bool failReportDelete = false;

  Future<void> run(Future<void> Function() body) =>
      http.runWithClient(body, () => MockClient(_handle));

  Iterable<http.Request> analysisCalls(
    String from,
    String to, [
    String? category,
  ]) => requests.where((request) {
    final query = request.url.queryParameters;
    return request.url.path == '/api/spending-analysis/' &&
        query['date_from'] == from &&
        query['date_to'] == to &&
        query['category'] == category;
  });

  Future<http.Response> _handle(http.Request request) async {
    expect(request.headers['authorization'], 'Token test-token');
    requests.add(request);
    final endpoint = request.url.pathSegments[1];
    final id = request.url.pathSegments.length > 2
        ? int.tryParse(request.url.pathSegments[2])
        : null;
    final method = request.method;
    Map<String, dynamic> body() =>
        jsonDecode(request.body) as Map<String, dynamic>;
    switch (endpoint) {
      case 'expenses':
        return _json([]);
      case 'spending-analysis':
        return _json(
          _analysis(
            DateTime.parse(request.url.queryParameters['date_from']!),
            DateTime.parse(request.url.queryParameters['date_to']!),
            request.url.queryParametersAll['category'] ?? [],
          ),
        );
      case 'visualisations':
        if (method == 'GET') {
          return _json(id == null ? charts.values.toList() : charts[id]!);
        }
        if (method == 'DELETE') {
          charts.remove(id);
          return http.Response('', 204);
        }
        final key = id ?? ++_chartId;
        return _json(
          charts[key] = {'id': key, ...body()},
          id == null ? 201 : 200,
        );
      case 'monthly-reports':
        if (id != null && request.url.path.endsWith('/send-email/')) {
          return _json({'message': 'Report email sent.'});
        }
        if (method == 'DELETE') {
          if (failReportDelete) return http.Response('', 500);
          _reports.removeWhere((_, report) => report['id'] == id);
          return http.Response('', 204);
        }
        if (method == 'POST') {
          final from = DateTime.parse(body()['date_from'] as String);
          final to = DateTime.parse(body()['date_to'] as String);
          final key = '${body()['date_from']}/${body()['date_to']}';
          generatedMonths.add((from.year, from.month));
          final report = _reports.putIfAbsent(
            key,
            () => {
              'id': _reports.length + 1,
              'date_from': body()['date_from'],
              'date_to': body()['date_to'],
              'month': from.month,
              'year': from.year,
              'generated_at': '2025-11-04T12:00:00Z',
              ..._analysis(from, to, []),
            },
          );
          return _json(report, 201);
        }
        if (id != null) {
          return _json(
            _reports.values.singleWhere((report) => report['id'] == id),
          );
        }
        final pending = nextReportList;
        nextReportList = null;
        return pending ?? _json(_reports.values.toList());
      default:
        return http.Response('Unknown endpoint', 404);
    }
  }

  http.Response _json(Object value, [int status = 200]) =>
      http.Response(jsonEncode(value), status);

  Map<String, dynamic> _analysis(
    DateTime from,
    DateTime to,
    List<String> categories,
  ) {
    final fixtures = [
      (DateTime(2025, 10, 2), 'food', 15),
      (DateTime(2025, 10, 2), 'food', 10),
      (DateTime(2025, 10, 2), 'Uncategorised', 15),
      (DateTime(2025, 11, 3), 'food', 20),
    ];
    final amounts = <int>[];
    final daily = <DateTime, int>{};
    final byCategory = <String, int>{};
    for (final (date, category, amount) in fixtures) {
      if (date.isBefore(from) || date.isAfter(to)) continue;
      if (categories.isNotEmpty && !categories.contains(category)) continue;
      amounts.add(amount);
      daily.update(date, (value) => value + amount, ifAbsent: () => amount);
      byCategory.update(
        category,
        (value) => value + amount,
        ifAbsent: () => amount,
      );
    }
    amounts.sort();
    final total = amounts.fold<int>(0, (a, b) => a + b);
    final days = to.difference(from).inDays + 1;
    return {
      'expense_count': amounts.length,
      'total_spending': total.toStringAsFixed(2),
      'average_spending': amounts.isEmpty
          ? '0.00'
          : (total / amounts.length).toStringAsFixed(2),
      'daily_average': (total / days).toStringAsFixed(2),
      'min_spending': amounts.isEmpty
          ? '0.00'
          : amounts.first.toStringAsFixed(2),
      'max_spending': amounts.isEmpty
          ? '0.00'
          : amounts.last.toStringAsFixed(2),
      'top_category': byCategory.keys.firstOrNull ?? '',
      'category_totals': [
        for (final row in byCategory.entries)
          {'category': row.key, 'total': row.value.toStringAsFixed(2)},
      ],
      'daily_totals': [
        for (final row in daily.entries)
          {
            'date': row.key.toIso8601String(),
            'total': row.value.toStringAsFixed(2),
          },
      ],
      'trend': {
        'direction': amounts.isEmpty ? 'stable' : 'increasing',
        'percentage_change': null,
        'previous_total': '0.00',
        'previous_period': {
          'date_from': DateTime(
            from.year,
            from.month,
            from.day - days,
          ).toIso8601String(),
          'date_to': DateTime(
            from.year,
            from.month,
            from.day - 1,
          ).toIso8601String(),
        },
      },
    };
  }
}
