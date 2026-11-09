import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_budget_tracking_app/features/categories/category_store.dart';
import 'package:personal_budget_tracking_app/features/categories/presentation/pages/categories_page.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_list_page.dart';

Future<void> _pumpCategories(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const MaterialApp(home: CategoriesPage()));
}

void main() {
  setUp(CategoryStore.reset);

  test('deleting a category moves its spend to Uncategorised', () {
    final coffee = CategoryStore.byName('coffee')!;
    final before = CategoryStore.totalSpent;

    CategoryStore.delete(coffee);
    CategoryStore.delete(CategoryStore.defaultCategory); // ignored

    expect(CategoryStore.byName('Coffee'), isNull);
    expect(CategoryStore.defaultCategory.spent, closeTo(7.90 + 25.23, 0.001));
    expect(CategoryStore.defaultCategory.expenseCount, 9);
    expect(CategoryStore.totalSpent, closeTo(before, 0.001));
  });

  testWidgets('Categories tab opens from the expense list', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: ExpenseListPage()));

    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();

    expect(find.text('Sorted by total spent'), findsOneWidget);
    expect(find.text('€486.20'), findsOneWidget);
  });

  testWidgets('New category rejects duplicates, then is created', (tester) async {
    await _pumpCategories(tester);

    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'eating out');
    await tester.pump();
    expect(find.text('A category with this name already exists'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Pets');
    await tester.pump();
    await tester.ensureVisible(find.text('Create'));
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(CategoryStore.byName('Pets'), isNotNull);
    expect(find.text('Pets'), findsOneWidget);
  });

  testWidgets('Edit renames, delete confirms, default cannot be deleted', (tester) async {
    await _pumpCategories(tester);

    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Coffee & snacks');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Coffee & snacks'), findsOneWidget);

    await tester.tap(find.text('Coffee & snacks'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('Delete “Coffee & snacks”?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Coffee & snacks'), findsNothing);
    expect(find.text('9 expenses'), findsNWidgets(2)); // Transport + Uncategorised

    await tester.tap(find.text('Uncategorised'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('This category can’t be deleted'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(CategoryStore.byName('Uncategorised'), isNotNull);
  });
}
