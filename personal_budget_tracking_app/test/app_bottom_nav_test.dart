import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_budget_tracking_app/core/widgets/app_bottom_nav.dart';

void main() {
  testWidgets('shows every tab, and the current tab opens no new screen', (
    tester,
  ) async {
    final observer = _PushCounter();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: const Scaffold(
          bottomNavigationBar: AppBottomNav(current: AppTab.categories),
        ),
      ),
    );
    for (final label in ['Expenses', 'Categories', 'Insights', 'Challenges']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byIcon(Icons.document_scanner_outlined), findsOneWidget);

    final pushesBefore = observer.pushes;
    await tester.tap(find.text('Categories'));
    await tester.pump();
    expect(observer.pushes, pushesBefore);
  });
}

class _PushCounter extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushes++;
}
