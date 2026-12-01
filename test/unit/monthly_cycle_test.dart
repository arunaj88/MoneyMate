import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/services/budget_calculator.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';

/// Monthly budget cycles that start on a chosen day of the month.
void main() {
  DateRange cycle(DateTime date, int startDay) =>
      PeriodUtils.monthlyCycleRange(date, startDay: startDay);

  DateRange range(DateTime start, DateTime end) => DateRange(start, end);

  group('monthlyCycleRange', () {
    test('start day 1 is the calendar month', () {
      for (final d in [
        DateTime(2026, 1, 1),
        DateTime(2026, 2, 28, 23, 59),
        DateTime(2026, 12, 31),
      ]) {
        expect(cycle(d, 1), PeriodUtils.monthRange(d));
      }
    });

    test('start day 15 runs from the 15th to the 14th of the next month', () {
      expect(
        cycle(DateTime(2026, 11, 20), 15),
        range(DateTime(2026, 11, 15), DateTime(2026, 12, 15)),
      );
      expect(
        cycle(DateTime(2026, 12, 3), 15),
        range(DateTime(2026, 11, 15), DateTime(2026, 12, 15)),
      );
      expect(
        cycle(DateTime(2026, 12, 15), 15),
        range(DateTime(2026, 12, 15), DateTime(2027, 1, 15)),
      );
      expect(
        PeriodUtils.cycleLabel(cycle(DateTime(2026, 11, 20), 15)),
        '15 Nov – 14 Dec 2026',
      );
    });

    test('the 14th and the 15th fall in different periods', () {
      final on14 = cycle(DateTime(2026, 12, 14, 23, 59), 15);
      final on15 = cycle(DateTime(2026, 12, 15, 0, 0), 15);
      expect(on14.start, DateTime(2026, 11, 15));
      expect(on15.start, DateTime(2026, 12, 15));
      expect(on14.end, on15.start);
      expect(on14.contains(DateTime(2026, 12, 14, 23, 59)), isTrue);
      expect(on15.contains(DateTime(2026, 12, 14, 23, 59)), isFalse);
    });

    test('periods cross the year boundary', () {
      expect(
        cycle(DateTime(2027, 1, 10), 15),
        range(DateTime(2026, 12, 15), DateTime(2027, 1, 15)),
      );
      expect(
        PeriodUtils.cycleLabel(cycle(DateTime(2027, 1, 10), 15)),
        '15 Dec 2026 – 14 Jan 2027',
      );
    });

    test('day 31 uses the last day of shorter months', () {
      // 30-day month: starts on 30 April.
      expect(
        cycle(DateTime(2026, 5, 10), 31),
        range(DateTime(2026, 4, 30), DateTime(2026, 5, 31)),
      );
      // 28-day February.
      expect(
        cycle(DateTime(2026, 3, 1), 31),
        range(DateTime(2026, 2, 28), DateTime(2026, 3, 31)),
      );
      expect(
        cycle(DateTime(2026, 2, 27), 31),
        range(DateTime(2026, 1, 31), DateTime(2026, 2, 28)),
      );
      // 31-day month.
      expect(
        cycle(DateTime(2026, 8, 31), 31),
        range(DateTime(2026, 8, 31), DateTime(2026, 9, 30)),
      );
    });

    test('day 30 starts on the last day of February', () {
      expect(
        cycle(DateTime(2026, 3, 5), 30),
        range(DateTime(2026, 2, 28), DateTime(2026, 3, 30)),
      );
      expect(
        cycle(DateTime(2028, 3, 5), 30),
        range(DateTime(2028, 2, 29), DateTime(2028, 3, 30)),
      );
    });

    test('day 29 in leap and non-leap years', () {
      // 2028 is a leap year: February has a 29th.
      expect(
        cycle(DateTime(2028, 3, 1), 29),
        range(DateTime(2028, 2, 29), DateTime(2028, 3, 29)),
      );
      expect(
        cycle(DateTime(2028, 2, 28), 29),
        range(DateTime(2028, 1, 29), DateTime(2028, 2, 29)),
      );
      // 2026 is not: the period starts on 28 February.
      expect(
        cycle(DateTime(2026, 2, 28), 29),
        range(DateTime(2026, 2, 28), DateTime(2026, 3, 29)),
      );
      expect(
        cycle(DateTime(2026, 2, 27), 29),
        range(DateTime(2026, 1, 29), DateTime(2026, 2, 28)),
      );
    });

    test('every day of four years is in exactly one period, for every start '
        'day, with no gaps or overlaps', () {
      for (var startDay = 1; startDay <= 31; startDay++) {
        DateRange? previous;
        var day = DateTime(2025, 1, 1);
        final last = DateTime(2029, 1, 1);
        while (day.isBefore(last)) {
          final c = cycle(day, startDay);
          expect(c.contains(day), isTrue, reason: '$day / $startDay');
          expect(c.start.isBefore(c.end), isTrue);
          // 28–31 days long.
          expect(c.dayCount, inInclusiveRange(28, 31));
          if (previous != null && c != previous) {
            // A new period starts exactly where the previous one ended.
            expect(c.start, previous.end, reason: '$day / $startDay');
          }
          previous = c;
          day = DateTime(day.year, day.month, day.day + 1);
        }
      }
    });
  });

  group('lastMonthlyCycles', () {
    test('with day 1 matches lastMonths', () {
      final now = DateTime(2026, 3, 10);
      expect(
        PeriodUtils.lastMonthlyCycles(now, 6),
        PeriodUtils.lastMonths(now, 6),
      );
    });

    test('consecutive cycles ending with the current one', () {
      final cycles = PeriodUtils.lastMonthlyCycles(
        DateTime(2026, 3, 5),
        4,
        startDay: 31,
      );
      expect(cycles, [
        range(DateTime(2025, 11, 30), DateTime(2025, 12, 31)),
        range(DateTime(2025, 12, 31), DateTime(2026, 1, 31)),
        range(DateTime(2026, 1, 31), DateTime(2026, 2, 28)),
        range(DateTime(2026, 2, 28), DateTime(2026, 3, 31)),
      ]);
    });
  });

  test('ordinal day names', () {
    expect(
      [1, 2, 3, 4, 11, 12, 13, 15, 21, 22, 23, 29, 31].map(PeriodUtils.ordinal),
      [
        '1st',
        '2nd',
        '3rd',
        '4th',
        '11th',
        '12th',
        '13th',
        '15th',
        '21st',
        '22nd',
        '23rd',
        '29th',
        '31st',
      ],
    );
  });

  group('monthlyTargetFor', () {
    BudgetTarget version(DateTime from, int amount) => BudgetTarget(
      period: BudgetPeriod.monthly,
      amountMinor: amount,
      effectiveFrom: from,
      updatedAt: from,
    );

    test('matches targetFor for calendar months', () {
      final versions = [
        version(DateTime(2026, 9, 1), 1000),
        version(DateTime(2026, 11, 1), 2000),
      ];
      for (final month in PeriodUtils.lastMonths(DateTime(2026, 12, 1), 6)) {
        expect(
          BudgetCalculator.monthlyTargetFor(versions, month),
          BudgetCalculator.targetFor(versions, month.start),
        );
      }
    });

    test('a version set under an earlier start day applies to the period '
        'it falls in', () {
      // Set on 1 Dec with calendar months, then the start day became 15.
      final versions = [
        version(DateTime(2026, 11, 1), 1000),
        version(DateTime(2026, 12, 1), 5000),
      ];
      expect(
        BudgetCalculator.monthlyTargetFor(
          versions,
          range(DateTime(2026, 11, 15), DateTime(2026, 12, 15)),
        ),
        5000,
      );
      expect(
        BudgetCalculator.monthlyTargetFor(
          versions,
          range(DateTime(2026, 10, 15), DateTime(2026, 11, 15)),
        ),
        1000,
      );
      expect(
        BudgetCalculator.monthlyTargetFor(
          versions,
          range(DateTime(2026, 9, 15), DateTime(2026, 10, 15)),
        ),
        isNull,
      );
    });
  });
}
