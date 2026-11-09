import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_list_page.dart';
import 'package:personal_budget_tracking_app/features/insights/presentation/pages/insights_page.dart';

void main() {
  testWidgets('Insights navigation and visualisation CRUD', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: ExpenseListPage()));
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Spending by category'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('New visualisation'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('New visualisation'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'My trend');
    await tester.tap(find.text('Line'));
    await tester.scrollUntilVisible(
      find.text('Create & add to dashboard'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Create & add to dashboard'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('My trend'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('My trend'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit visualisation'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Updated trend');
    await tester.scrollUntilVisible(
      find.text('Save changes'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Updated trend'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Updated trend'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete visualisation'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The chart will be removed from your dashboard. Your expense data stays untouched.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Updated trend'), findsNothing);
  });
  testWidgets('Visualisation name is required', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: VisualisationFormPage()));
    await tester.enterText(find.byType(TextFormField), '  ');
    await tester.scrollUntilVisible(
      find.text('Create & add to dashboard'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Create & add to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);
  });
  testWidgets('Insights tabs fit a phone viewport', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: InsightsPage()));

    await tester.tap(find.text('Analysis'));
    await tester.pumpAndSettle();
    expect(find.text('Daily average'), findsOneWidget);

    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Past reports'), findsOneWidget);
  });
}
