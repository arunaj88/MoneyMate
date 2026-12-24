import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_household_service.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('shortcuts open savings, lending, repeats and household', (
    tester,
  ) async {
    await TestHarness(
      withSavings: true,
      withLoans: true,
      households: FakeHouseholdService(uid: testUser.uid),
    ).pump(tester);

    for (final (key, title) in [
      ('quickSavings', 'Savings'),
      ('quickLending', 'Money lent'),
      ('quickRecurring', 'Recurring transactions'),
      ('quickHousehold', 'Household'),
    ]) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(title)),
        findsOneWidget,
        reason: key,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('unavailable areas have no shortcut', (tester) async {
    await TestHarness().pump(tester);
    expect(find.byKey(const Key('quickSavings')), findsNothing);
    expect(find.byKey(const Key('quickLending')), findsNothing);
    expect(find.byKey(const Key('quickHousehold')), findsNothing);
    expect(find.byKey(const Key('quickRecurring')), findsOneWidget);
  });
}
