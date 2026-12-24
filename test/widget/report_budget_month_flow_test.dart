import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('previous budget months are chosen without the calendar', (
    tester,
  ) async {
    final months = PeriodUtils.lastMonthlyCycles(
      DateTime.now(),
      3,
      startDay: 24,
    ).reversed.toList();
    final app = TestHarness(
      transactions: [
        for (final (i, amount) in [1100, 2200, 3300].indexed)
          tx(
            id: 't$i',
            amountMinor: amount,
            date: months[i].start,
            budgetPeriod: BudgetPeriod.monthly,
          ),
      ],
    );
    app.budgets.monthlyStartDays[''] = 24;
    await app.pump(tester);
    await openTab(tester, 'Reports');
    expect(find.byKey(const Key('pickBudgetMonth')), findsNothing);

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    void expectMonth(int i, String spent) {
      expect(
        tester.widget<Text>(find.byKey(const Key('selectedBudgetMonth'))).data,
        PeriodUtils.cycleLabel(months[i]),
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(
                const Key('budgetMonthCountedTotal'),
                skipOffstage: false,
              ),
            )
            .data,
        spent,
      );
    }

    await tap(find.widgetWithText(ChoiceChip, 'Budget month'));
    expectMonth(0, 'AED 11.00');
    // The running month is the latest one.
    final next = find.byKey(const Key('nextBudgetMonth'));
    expect(tester.widget<IconButton>(next).onPressed, isNull);

    await tap(find.byKey(const Key('previousBudgetMonth')));
    expectMonth(1, 'AED 22.00');

    await tap(find.byKey(const Key('pickBudgetMonth')));
    expect(find.text('Choose a budget month'), findsOneWidget);
    await tap(find.byKey(const Key('budgetMonth-2')));
    expectMonth(2, 'AED 33.00');

    await tap(next);
    expectMonth(1, 'AED 22.00');
  });
}
