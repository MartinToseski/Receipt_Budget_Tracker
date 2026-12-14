import 'package:flutter_test/flutter_test.dart';
import 'package:personal_budget_tracking_app/features/challenges/challenge_store.dart';

void main() {
  test('challenge status uses the label supplied by the API', () {
    for (final label in ['Active', 'Upcoming', 'Finished', 'Inactive']) {
      final challenge = Challenge.fromJson({'id': 1, 'status': label});
      expect(challenge.statusLabel, label);
    }
  });

  test('challenge status falls back to dates for older responses', () {
    final today = DateTime.now();
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final yesterday = DateTime(today.year, today.month, today.day - 1);

    expect(
      Challenge.fromJson({'start_date': tomorrow.toIso8601String()})
          .statusLabel,
      'Upcoming',
    );
    expect(
      Challenge.fromJson({'end_date': yesterday.toIso8601String()}).statusLabel,
      'Finished',
    );
    expect(Challenge.fromJson({'is_active': false}).statusLabel, 'Inactive');
  });
}
