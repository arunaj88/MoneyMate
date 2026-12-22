import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('the monthly budget start day is chosen on the budget screen '
      'and shown on the dashboard', (tester) async {
    final now = DateTime.now();
    final cycle = PeriodUtils.monthlyCycleRange(now, startDay: 15);
    final harness = TestHarness(
      transactions: [
        // First day of the new period: counted in it.
        tx(
          id: 'start',
          amountMinor: 4200,
          date: cycle.start.add(const Duration(hours: 9)),
          budgetPeriod: BudgetPeriod.monthly,
        ),
        // The day before: the previous period.
        tx(
          id: 'before',
          amountMinor: 99900,
          date: cycle.start.subtract(const Duration(hours: 2)),
          budgetPeriod: BudgetPeriod.monthly,
        ),
      ],
    );
    await harness.budgets.upsertCategoryBudget(
      CategoryBudget(
        id: 'food',
        categoryId: 'exp_food',
        period: BudgetPeriod.monthly,
        amountMinor: 50000,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await harness.pump(tester);
    await openTab(tester, 'Budget');
    await tester.tap(find.text('Monthly').first);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('monthlyStartDayText'))).data,
      'Your monthly budget starts on the 1st of every month.',
    );

    await tester.tap(find.byKey(const Key('changeMonthlyStartDay')));
    await tester.pumpAndSettle();
    // Nothing to save until another day is picked.
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('saveMonthlyStartDay')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('startDay-31')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('starts on the last day of the month'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('startDay-15')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('startDayPreviewPeriod'))).data,
      'Period now: ${PeriodUtils.cycleLabel(cycle)}',
    );

    await tester.tap(find.byKey(const Key('saveMonthlyStartDay')));
    await tester.pumpAndSettle();
    // The change is explained before it is saved.
    expect(find.text('Change monthly start date?'), findsOneWidget);
    expect(
      find.textContaining('Transactions, their dates and amounts'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Change'));
    await tester.pumpAndSettle();

    expect(harness.budgets.monthlyStartDays, {'': 15});
    expect(
      tester.widget<Text>(find.byKey(const Key('monthlyStartDayText'))).data,
      'Your monthly budget starts on the 15th of every month.',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('monthlyCurrentPeriod'))).data,
      'Current period: ${PeriodUtils.cycleLabel(cycle)}',
    );
    // Only the expense from the start of the period is counted.
    expect(find.textContaining('You have spent AED 42.00'), findsOneWidget);
    // Category budgets name the same budget month and count its spending.
    expect(
      find.text(
        'Monthly limits · ${PeriodUtils.cycleLabel(cycle)}\n'
        'Counts all expenses in each category',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('AED 42.00 of AED 500.00', skipOffstage: false),
      findsOneWidget,
    );
    // Transactions are untouched.
    expect(harness.transactions.items, hasLength(2));

    await openTab(tester, 'Dashboard');
    final subtitle = find.text(
      '${PeriodUtils.cycleLabel(cycle)} · starts on the 15th',
    );
    await tester.scrollUntilVisible(
      subtitle,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(subtitle, findsOneWidget);
  });
}
