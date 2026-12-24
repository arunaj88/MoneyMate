import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/savings_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/models/transaction_model.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_household_service.dart';
import '../helpers/fakes.dart';

void main() {
  final now = DateTime.now();
  DateTime month(int ago) => DateTime(now.year, now.month - ago);

  TransactionModel income(
    int ago, {
    String? householdId,
    int amount = 100000,
  }) => tx(
    id: 'income-$ago',
    type: TransactionType.income,
    amountMinor: amount,
    date: month(ago),
    householdId: householdId,
  );

  Future<void> openSavings(WidgetTester tester) async {
    final card = find.byKey(const Key('savingsOverviewCard'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'money left over from budget months has its own savings section',
    (tester) async {
      final app = TestHarness(
        withSavings: true,
        transactions: [
          for (var ago = 1; ago <= 4; ago++) income(ago),
          tx(
            id: 'last',
            amountMinor: 30000,
            date: month(1),
            budgetPeriod: BudgetPeriod.monthly,
          ),
          tx(
            id: 'over',
            amountMinor: 120000,
            date: month(2),
            budgetPeriod: BudgetPeriod.monthly,
          ),
        ],
      );
      app.budgets.targetSetAt = month(4);
      await app.budgets.setTarget(
        period: BudgetPeriod.monthly,
        amountMinor: 50000,
        effectiveFrom: month(4),
      );
      await app.pump(tester);
      await openSavings(tester);

      expect(find.text('Left over from budget months'), findsOneWidget);
      // 700 + 0 (overspent) + 1,000 + 1,000.
      expect(
        tester.widget<Text>(find.byKey(const Key('budgetSavingsTotal'))).data,
        'AED 2,700.00',
      );
      expect(find.text('AED 700.00'), findsOneWidget);
      expect(find.text('AED 200.00 overspent'), findsOneWidget);

      // The fourth month is behind "Show all".
      final oldest = find.text(
        PeriodUtils.cycleLabel(PeriodUtils.monthRange(month(4))),
      );
      expect(oldest, findsNothing);
      final showAll = find.byKey(const Key('budgetSavingsShowAll'));
      await tester.ensureVisible(showAll);
      await tester.pumpAndSettle();
      await tester.tap(showAll);
      await tester.pumpAndSettle();
      expect(oldest, findsOneWidget);

      // Goals are untouched.
      expect(app.savings!.entries, isEmpty);
    },
  );

  testWidgets('moves leftover budget money into a goal, never twice', (
    tester,
  ) async {
    final app = TestHarness(withSavings: true, transactions: [income(1)]);
    app.budgets.targetSetAt = month(1);
    await app.budgets.setTarget(
      period: BudgetPeriod.monthly,
      amountMinor: 100000,
      effectiveFrom: month(1),
    );
    await app.pump(tester);
    await openSavings(tester);

    Future<void> tapKey(String key) async {
      final finder = find.byKey(Key(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    // Without a goal, creating one is offered first.
    expect(find.byKey(const Key('moveBudgetSavings')), findsNothing);
    await tapKey('createGoalForBudgetSavings');
    await tester.enterText(find.byKey(const Key('goalNameField')), 'Japan');
    await tester.enterText(find.byKey(const Key('goalTargetField')), '5000');
    await tapKey('saveGoalButton');

    // The only goal and the whole leftover are filled in.
    await tapKey('moveBudgetSavings');
    final amount = find.byKey(const Key('moneyAmountField'));
    expect(tester.widget<TextFormField>(amount).controller!.text, '1000.00');
    await tester.enterText(amount, '1000.01');
    await tapKey('saveMoneyButton');
    expect(
      find.text('Only AED 1,000.00 is left over from your budget months'),
      findsOneWidget,
    );
    expect(app.savings!.entries, isEmpty);

    await tester.enterText(amount, '400');
    await tapKey('saveMoneyButton');
    final entry = app.savings!.entries.single;
    expect(entry.amountMinor, 40000);
    expect(entry.isFromBudget, isTrue);
    String moved() =>
        tester.widget<Text>(find.byKey(const Key('budgetSavingsMoved'))).data!;
    expect(moved(), 'AED 400.00 moved to goals · AED 600.00 left to move');

    // The rest, then nothing is left to move.
    await tapKey('moveBudgetSavings');
    expect(tester.widget<TextFormField>(amount).controller!.text, '600.00');
    // Another device moved some while the sheet was open.
    await app.savings!.addEntry(
      SavingsEntry(
        id: '${SavingsEntry.budgetIdPrefix}other',
        goalId: entry.goalId,
        type: SavingsEntryType.deposit,
        amountMinor: 10000,
        date: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tapKey('saveMoneyButton');
    expect(
      find.text('Only AED 500.00 is left over from your budget months now.'),
      findsOneWidget,
    );
    await tester.enterText(amount, '500');
    await tapKey('saveMoneyButton');
    expect(moved(), 'All of it has been moved to goals.');
    expect(find.byKey(const Key('moveBudgetSavings')), findsNothing);
    expect(
      app.savings!.entries.fold<int>(0, (s, e) => s + e.amountMinor),
      100000,
    );
  });

  testWidgets('household dashboard shows each budget month and leads to '
      'savings', (tester) async {
    final households = FakeHouseholdService(uid: testUser.uid);
    await households.createHousehold('Khan family');
    const home = 'house-1';
    final app = TestHarness(
      withSavings: true,
      households: households,
      transactions: [
        income(1, householdId: home),
        income(0, householdId: home, amount: 20000),
        tx(
          id: 'rent',
          amountMinor: 60000,
          date: month(1),
          householdId: home,
          budgetPeriod: BudgetPeriod.monthly,
        ),
        // Counts toward the weekly budget, but is spent all the same.
        tx(
          id: 'food',
          amountMinor: 5000,
          date: month(1),
          householdId: home,
          budgetPeriod: BudgetPeriod.weekly,
        ),
        // Leaves less available than was left over.
        tx(
          id: 'now',
          amountMinor: 30000,
          date: month(0),
          householdId: home,
          budgetPeriod: BudgetPeriod.monthly,
        ),
      ],
    );
    app.budgets.targetSetAt = month(1);
    await app.budgets.setTarget(
      period: BudgetPeriod.monthly,
      amountMinor: 50000,
      effectiveFrom: month(1),
      scope: const DataScope.household(home),
    );
    await app.pump(tester);
    final card = find.byKey(const Key('householdBudgetMonthCard'));
    expect(card, findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('viewScopeSelector')),
        matching: find.text('Household'),
      ),
    );
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);

    String text(String key) => tester.widget<Text>(find.byKey(Key(key))).data!;
    Future<void> tapKey(String key) async {
      final finder = find.byKey(Key(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    expect(find.text('Spent more than income'), findsOneWidget);
    expect(text('budgetMonthLeft'), 'AED 100.00');
    expect(text('budgetMonthTarget'), 'AED 200.00 left');
    expect(find.byKey(const Key('budgetMonthOpenSavings')), findsNothing);

    await tapKey('dashboardPreviousBudgetMonth');
    expect(
      text('dashboardBudgetMonth'),
      PeriodUtils.cycleLabel(PeriodUtils.monthRange(month(1))),
    );
    // 1,000 - 650, although the budget was exceeded.
    expect(text('budgetMonthLeft'), 'AED 350.00');
    expect(text('budgetMonthTarget'), 'AED 100.00 over');

    await tapKey('budgetMonthOpenSavings');
    expect(text('budgetSavingsTotal'), 'AED 350.00');

    // Only what is still available is filled in.
    await tapKey('createGoalForBudgetSavings');
    await tester.enterText(find.byKey(const Key('goalNameField')), 'Japan');
    await tester.enterText(find.byKey(const Key('goalTargetField')), '5000');
    await tapKey('saveGoalButton');
    await tapKey('moveBudgetSavings');
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('moneyAmountField')))
          .controller!
          .text,
      '250.00',
    );
    await tapKey('saveMoneyButton');
    expect(
      text('budgetSavingsMoved'),
      'AED 250.00 moved to goals · AED 100.00 left to move',
    );
  });

  testWidgets('explains itself before the first budget month ends', (
    tester,
  ) async {
    await TestHarness(withSavings: true).pump(tester);
    await openSavings(tester);
    expect(find.byKey(const Key('budgetSavingsEmpty')), findsOneWidget);
    expect(find.byKey(const Key('budgetSavingsTotal')), findsNothing);
  });
}
