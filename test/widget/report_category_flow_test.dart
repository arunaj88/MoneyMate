import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/transaction_model.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_household_service.dart';
import '../helpers/fakes.dart';

void main() {
  final now = DateTime.now();
  // Inside this month whatever day the test runs.
  final day = DateTime(now.year, now.month, 1, 12);
  const utilities = 'exp_utilities';

  String text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  Future<void> openUtilities(WidgetTester tester) async {
    final row = find.byKey(const ValueKey('topCategory-$utilities'));
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  testWidgets('tapping a top category lists its expenses with matching '
      'totals, and delete updates them', (tester) async {
    final harness = TestHarness(
      transactions: [
        tx(
          id: 'u1',
          amountMinor: 12000,
          date: day,
          categoryId: utilities,
          note: 'Electricity',
        ),
        tx(
          id: 'u2',
          amountMinor: 8000,
          date: day,
          categoryId: utilities,
          note: 'Water',
        ),
        tx(id: 'f', amountMinor: 5000, date: day, note: 'Pizza'),
        tx(
          id: 'i',
          amountMinor: 900000,
          date: day,
          type: TransactionType.income,
          categoryId: 'inc_salary',
        ),
      ],
    );
    await harness.pump(tester);
    await openTab(tester, 'Reports');
    await openUtilities(tester);

    expect(find.text('Utilities transactions'), findsOneWidget);
    expect(text(tester, 'categoryTotal'), 'AED 200.00');
    expect(text(tester, 'categoryCount'), '2');
    expect(text(tester, 'categoryAverage'), 'AED 100.00');
    expect(text(tester, 'categoryScopeLabel'), 'Personal');
    expect(find.textContaining('Electricity'), findsOneWidget);
    expect(find.textContaining('Water'), findsOneWidget);
    // Other categories and income are not listed.
    expect(find.textContaining('Pizza'), findsNothing);

    // Delete through the existing action: list and totals refresh.
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(text(tester, 'categoryCount'), '1');
    expect(
      harness.transactions.items.where((t) => t.id.startsWith('u')),
      hasLength(1),
    );
    final left = harness.transactions.items.firstWhere(
      (t) => t.id.startsWith('u'),
    );
    expect(
      text(tester, 'categoryTotal'),
      left.id == 'u1' ? 'AED 120.00' : 'AED 80.00',
    );

    // Back to Reports, with the Highest spending row updated too.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Highest spending categories'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('topCategory-$utilities')),
        matching: find.text(left.id == 'u1' ? 'AED 120.00' : 'AED 80.00'),
      ),
      findsOneWidget,
    );
    // The selected period is kept.
    final chip = find.widgetWithText(ChoiceChip, 'This month');
    await tester.scrollUntilVisible(
      chip,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
  });

  testWidgets('editing from the category list updates its total', (
    tester,
  ) async {
    final harness = TestHarness(
      transactions: [
        tx(
          id: 'u1',
          amountMinor: 12000,
          date: day,
          categoryId: utilities,
          note: 'Electricity',
          budgetPeriod: BudgetPeriod.monthly,
        ),
      ],
    );
    await harness.pump(tester);
    await openTab(tester, 'Reports');
    await openUtilities(tester);
    expect(text(tester, 'categoryTotal'), 'AED 120.00');

    await tester.tap(find.textContaining('Electricity'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('amountField')), '150');
    final save = find.byKey(const Key('saveTransactionButton'));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Utilities transactions'), findsOneWidget);
    expect(text(tester, 'categoryTotal'), 'AED 150.00');
    expect(harness.transactions.items.single.amountMinor, 15000);
  });

  testWidgets('household reports list only household expenses', (tester) async {
    final households = FakeHouseholdService(uid: testUser.uid);
    await households.createHousehold('Khan family');
    await TestHarness(
      households: households,
      transactions: [
        tx(
          id: 'p',
          amountMinor: 3000,
          date: day,
          categoryId: utilities,
          note: 'My phone',
        ),
        tx(
          id: 'h',
          amountMinor: 7000,
          date: day,
          categoryId: utilities,
          note: 'House power',
          householdId: 'house-1',
          createdBy: testUser.uid,
        ),
      ],
    ).pump(tester);
    await openTab(tester, 'Reports');
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('viewScopeSelector')),
        matching: find.text('Household'),
      ),
    );
    await tester.pumpAndSettle();
    await openUtilities(tester);

    expect(text(tester, 'categoryScopeLabel'), 'Household');
    expect(text(tester, 'categoryTotal'), 'AED 70.00');
    expect(text(tester, 'categoryCount'), '1');
    expect(find.textContaining('House power'), findsOneWidget);
    expect(find.textContaining('My phone'), findsNothing);
  });
}
