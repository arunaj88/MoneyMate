import 'package:money_mate/core/constants/app_constants.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';

/// Pure budget arithmetic.
///
/// * Remaining Budget = Target Amount − Total Expenses
/// * Budget Usage % = (Total Expenses / Target Amount) × 100
class BudgetCalculator {
  BudgetCalculator._();

  static int remaining(int targetMinor, int spentMinor) =>
      targetMinor - spentMinor;

  /// Returns null when there is no positive target.
  static double? usagePercent(int targetMinor, int spentMinor) {
    if (targetMinor <= 0) return null;
    return spentMinor / targetMinor * 100;
  }

  static BudgetAlertLevel alertLevelFor(double? usagePercent) {
    if (usagePercent == null) return BudgetAlertLevel.none;
    if (usagePercent >= AppConstants.exceededThreshold) {
      return BudgetAlertLevel.exceeded;
    }
    if (usagePercent >= AppConstants.warningThreshold) {
      return BudgetAlertLevel.warning;
    }
    if (usagePercent >= AppConstants.alertThreshold) {
      return BudgetAlertLevel.approaching;
    }
    return BudgetAlertLevel.none;
  }

  static BudgetStatus status({
    required BudgetPeriod period,
    required DateRange range,
    required int? targetMinor,
    required int spentMinor,
  }) {
    final hasTarget = targetMinor != null && targetMinor > 0;
    final usage = hasTarget ? usagePercent(targetMinor, spentMinor) : null;
    return BudgetStatus(
      period: period,
      range: range,
      targetMinor: hasTarget ? targetMinor : null,
      spentMinor: spentMinor,
      remainingMinor: hasTarget ? remaining(targetMinor, spentMinor) : null,
      usagePercent: usage,
      alertLevel: alertLevelFor(usage),
    );
  }

  /// Finds the target in effect for a period starting at [periodStart].
  ///
  /// [versions] may be in any order. Returns null when no version was
  /// effective yet, or when the effective version removed the target.
  static int? targetFor(List<BudgetTarget> versions, DateTime periodStart) {
    BudgetTarget? best;
    for (final v in versions) {
      if (v.effectiveFrom.isAfter(periodStart)) continue;
      if (best == null || v.effectiveFrom.isAfter(best.effectiveFrom)) {
        best = v;
      }
    }
    if (best == null || !best.isActive) return null;
    return best.amountMinor;
  }

  /// Finds the monthly target in effect for the monthly budget period
  /// [range]: the latest version effective before the period ends.
  ///
  /// Versions are normally created at the start of a period, where this is
  /// the same as [targetFor]. After the monthly start day changes, versions
  /// made under the old start day can fall inside a new period; such a
  /// version then applies to that whole period, so neither the current
  /// target nor any past one is lost.
  static int? monthlyTargetFor(List<BudgetTarget> versions, DateRange range) {
    final lastDay = range.lastDay;
    return targetFor(versions, lastDay);
  }

  /// Every finished monthly budget period since the first of [versions] was
  /// set, oldest first. The period containing [now] is still running and is
  /// not included.
  ///
  /// A target takes effect at the start of the period it is set in, so once
  /// the start day changes it can reach back into a period that was already
  /// over when it was set. Nobody was budgeting then and its expenses were
  /// mostly not recorded, so that period is left out rather than counted as
  /// almost entirely unspent.
  static List<DateRange> finishedMonths(
    List<BudgetTarget> versions,
    DateTime now, {
    int startDay = BudgetCycle.defaultStartDay,
  }) {
    if (versions.isEmpty) return const [];
    DateTime first(DateTime a, DateTime b) => a.isBefore(b) ? a : b;
    final earliest = versions.map((v) => v.effectiveFrom).reduce(first);
    final firstSetAt = versions.map((v) => v.updatedAt).reduce(first);
    final start = PeriodUtils.monthlyCycleRange(
      earliest,
      startDay: startDay,
    ).start;
    final current = PeriodUtils.monthlyCycleRange(
      now,
      startDay: startDay,
    ).start;
    final count =
        (current.year - start.year) * 12 + current.month - start.month;
    if (count <= 0) return const [];
    return [
      for (final range in PeriodUtils.lastMonthlyCycles(
        now,
        count + 1,
        startDay: startDay,
      ).take(count))
        if (range.end.isAfter(firstSetAt)) range,
    ];
  }

  /// Daily amount that can still be spent to stay on budget, including today.
  static int? dailyAllowance(BudgetStatus status, DateTime today) {
    if (!status.hasTarget || status.remainingMinor == null) return null;
    if (status.remainingMinor! <= 0) return 0;
    final daysLeft = PeriodUtils.daysBetween(
      PeriodUtils.dateOnly(today),
      status.range.end,
    );
    if (daysLeft <= 0) return 0;
    return status.remainingMinor! ~/ daysLeft;
  }

  static String alertTitle(BudgetAlertLevel level) {
    switch (level) {
      case BudgetAlertLevel.approaching:
        return 'Budget alert';
      case BudgetAlertLevel.warning:
        return 'Budget warning';
      case BudgetAlertLevel.exceeded:
        return 'Budget exceeded';
      case BudgetAlertLevel.none:
        return '';
    }
  }
}
