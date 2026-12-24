import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'package:money_mate/core/services/cloud_history_loader.dart';
import 'package:money_mate/core/services/cloud_transaction_store.dart';
import 'package:money_mate/core/services/historical_totals.dart';
import 'package:money_mate/core/services/transaction_calculator.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/category_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/models/report_models.dart';
import 'package:money_mate/models/transaction_model.dart';
import 'package:money_mate/repositories/transaction_repository.dart';
import 'package:money_mate/providers/budget_provider.dart';
import 'package:money_mate/providers/category_provider.dart';
import 'package:money_mate/providers/settings_provider.dart';
import 'package:money_mate/providers/transaction_provider.dart';

/// Quick date range choices for reports.
enum ReportRangePreset {
  thisWeek('This week'),
  thisMonth('This month'),

  /// A monthly budget period of the report's scope (personal or household),
  /// which starts on that budget's own start day: the current one, or an
  /// earlier one chosen with [ReportProvider.selectBudgetMonth].
  budgetMonth('Budget month'),
  lastMonth('Last month'),
  last3Months('Last 3 months'),
  last6Months('Last 6 months'),
  thisYear('This year'),
  custom('Custom');

  const ReportRangePreset(this.label);
  final String label;
}

/// Everything shown on the reports screen for the selected range.
class ReportData {
  const ReportData({
    required this.range,
    required this.totals,
    required this.dailyExpenses,
    required this.weeklyTotals,
    required this.monthlyTotals,
    required this.categoryShares,
    required this.currentMonth,
    required this.previousMonth,
    this.allocation = const BudgetAllocationTotals(),
    this.scope = const ScopeFilter.personal(),
    this.budgetMonthStartDay,
    this.isCurrentBudgetMonth = false,
  });

  /// Set when the range is a monthly budget period: the day of the month
  /// that budget starts on.
  final int? budgetMonthStartDay;

  /// Whether that period is the running one rather than an earlier one.
  final bool isCurrentBudgetMonth;

  bool get isBudgetMonth => budgetMonthStartDay != null;

  final DateRange range;

  /// Personal or household records the report was built from.
  final ScopeFilter scope;

  /// Income / expense totals for the selected range.
  final PeriodTotals totals;
  final List<DailyTotal> dailyExpenses;

  /// Last 8 weeks ending with the week containing the range end.
  final List<PeriodTotals> weeklyTotals;

  /// Last 6 months ending with the month containing the range end.
  final List<PeriodTotals> monthlyTotals;
  final List<CategoryShare> categoryShares;

  /// Month containing the end of the range, and the month before it.
  final PeriodTotals currentMonth;
  final PeriodTotals previousMonth;

  /// The range's expenses split by the budget each is counted against
  /// (each expense in exactly one part).
  final BudgetAllocationTotals allocation;

  int get savingsMinor => totals.netMinor;
  List<CategoryShare> get topCategories => categoryShares.take(5).toList();

  double? get expenseChangePercent => TransactionCalculator.percentChange(
    currentMonth.expenseMinor,
    previousMonth.expenseMinor,
  );
  double? get incomeChangePercent => TransactionCalculator.percentChange(
    currentMonth.incomeMinor,
    previousMonth.incomeMinor,
  );

  int get averageDailyExpenseMinor {
    final days = range.dayCount;
    return days <= 0 ? 0 : totals.expenseMinor ~/ days;
  }

  bool get isEmpty => totals.incomeMinor == 0 && totals.expenseMinor == 0;
}

/// Analytics for the reports screen, for the current view scope.
///
/// Ranges that reach back beyond the local retention window include the
/// older transactions from the cloud (when online); [historyNote] explains
/// when they could not be loaded.
class ReportProvider extends ChangeNotifier {
  ReportProvider(
    this._repository, {
    DateTime Function()? clock,
    TransactionHistorySource? history,
  }) : _clock = clock ?? DateTime.now,
       _history = history {
    _range = _rangeForPreset(_preset);
  }

  static const int weeksShown = 8;
  static const int monthsShown = 6;

  /// How many budget months can be chosen, the current one included.
  static const int budgetMonthsShown = 24;

  final TransactionRepository _repository;
  final DateTime Function() _clock;
  final TransactionHistorySource? _history;
  ScopeFilter _scope = const ScopeFilter.personal();
  int _dataVersion = 0;
  String? _historyNote;

  ReportRangePreset _preset = ReportRangePreset.thisMonth;
  late DateRange _range;
  ReportData? _data;

  /// Cloud-only transactions included in [_data] (older than the local
  /// retention window), kept so category drill-downs match the totals.
  List<TransactionModel> _older = const [];
  Set<String> _olderIds = const {};
  bool _isLoading = false;
  String? _error;
  int _loadToken = 0;
  Object? _dependencyKey;

  int _firstDayOfWeek = DateTime.monday;
  int _monthlyStartDay = BudgetCycle.defaultStartDay;
  int _budgetMonthsBack = 0;
  Map<String, CategoryModel> _categories = const {};

  ReportRangePreset get preset => _preset;
  DateRange get range => _range;
  ReportData? get data => _data;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Set when older cloud transactions could not be included.
  String? get historyNote => _historyNote;

  /// Which budget month the "Budget month" report shows: 0 is the current
  /// one, 1 the one before it, and so on.
  int get budgetMonthsBack => _budgetMonthsBack;

  /// The budget months that can be chosen, newest first; the index is the
  /// value for [selectBudgetMonth].
  List<DateRange> get budgetMonths => PeriodUtils.lastMonthlyCycles(
    _clock(),
    budgetMonthsShown,
    startDay: _monthlyStartDay,
  ).reversed.toList(growable: false);

  String get rangeLabel {
    final f = DateFormat('d MMM yyyy');
    return '${f.format(_range.start)} – ${f.format(_range.lastDay)}';
  }

  void updateDependencies(
    SettingsProvider settings,
    CategoryProvider categories,
    TransactionProvider transactions, [
    BudgetProvider? budgets,
  ]) {
    final firstDayChanged = settings.firstDayOfWeek != _firstDayOfWeek;
    _firstDayOfWeek = settings.firstDayOfWeek;
    _categories = categories.byId;
    _scope = transactions.scopeFilter;
    _dataVersion = transactions.dataVersion;
    final household = _scope.householdId;
    final startDay =
        budgets?.monthlyStartDayFor(
          !_scope.includePersonal && household != null
              ? DataScope.household(household)
              : const DataScope.personal(),
        ) ??
        BudgetCycle.defaultStartDay;
    _monthlyStartDay = startDay;
    if ((firstDayChanged && _preset == ReportRangePreset.thisWeek) ||
        _preset == ReportRangePreset.budgetMonth) {
      _range = _rangeForPreset(_preset);
    }
    final key = (
      transactions.dataVersion,
      categories.version,
      settings.firstDayOfWeek,
      _scope,
      _preset == ReportRangePreset.budgetMonth ? _monthlyStartDay : null,
    );
    if (key == _dependencyKey) return;
    _dependencyKey = key;
    Future.microtask(refresh);
  }

  DateRange _rangeForPreset(ReportRangePreset preset) {
    final now = _clock();
    final today = PeriodUtils.dateOnly(now);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    switch (preset) {
      case ReportRangePreset.thisWeek:
        return PeriodUtils.weekRange(now, firstWeekday: _firstDayOfWeek);
      case ReportRangePreset.thisMonth:
        return PeriodUtils.monthRange(now);
      case ReportRangePreset.budgetMonth:
        return budgetMonths[_budgetMonthsBack];
      case ReportRangePreset.lastMonth:
        return PeriodUtils.monthRange(DateTime(now.year, now.month - 1));
      case ReportRangePreset.last3Months:
        return DateRange(DateTime(now.year, now.month - 2), tomorrow);
      case ReportRangePreset.last6Months:
        return DateRange(DateTime(now.year, now.month - 5), tomorrow);
      case ReportRangePreset.thisYear:
        return PeriodUtils.yearRange(now);
      case ReportRangePreset.custom:
        return _range;
    }
  }

  Future<void> selectPreset(ReportRangePreset preset) async {
    if (preset == ReportRangePreset.custom) return;
    _budgetMonthsBack = 0;
    _preset = preset;
    _range = _rangeForPreset(preset);
    await refresh();
  }

  /// Shows the budget month [monthsBack] months before the current one.
  Future<void> selectBudgetMonth(int monthsBack) async {
    RangeError.checkValueInInterval(
      monthsBack,
      0,
      budgetMonthsShown - 1,
      'monthsBack',
    );
    _budgetMonthsBack = monthsBack;
    _preset = ReportRangePreset.budgetMonth;
    _range = _rangeForPreset(_preset);
    await refresh();
  }

  /// [start] and [end] are inclusive calendar days.
  Future<void> setCustomRange(DateTime start, DateTime end) async {
    final s = PeriodUtils.dateOnly(start.isBefore(end) ? start : end);
    final e = PeriodUtils.dateOnly(start.isBefore(end) ? end : start);
    _preset = ReportRangePreset.custom;
    _range = DateRange(s, DateTime(e.year, e.month, e.day + 1));
    await refresh();
  }

  Future<void> refresh() async {
    final token = ++_loadToken;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final range = _range;
      final anchor = range.lastDay;
      final weeks = PeriodUtils.lastWeeks(
        anchor,
        weeksShown,
        firstWeekday: _firstDayOfWeek,
      );
      final months = PeriodUtils.lastMonths(anchor, monthsShown);

      final scope = _scope;
      final results = await Future.wait([
        _repository.totalsForRanges([range], scope: scope),
        _repository.dailyTotals(
          type: TransactionType.expense,
          range: range,
          scope: scope,
        ),
        _repository.totalsForRanges(weeks, scope: scope),
        _repository.totalsForRanges(months, scope: scope),
        _repository.totalsByCategory(
          type: TransactionType.expense,
          range: range,
          scope: scope,
        ),
        _repository.allocationTotals(range: range, scope: scope),
      ]);
      final earliest = [
        range.start,
        weeks.first.start,
        months.first.start,
      ].reduce((a, b) => a.isBefore(b) ? a : b);
      final older = await _olderTransactions(scope, earliest);
      if (token != _loadToken) return;

      _older = older;
      _olderIds = {for (final t in older) t.id};
      final monthlyTotals = HistoricalTotals.addToPeriods(
        results[3] as List<PeriodTotals>,
        older,
      );
      _data = ReportData(
        range: range,
        totals: HistoricalTotals.addToPeriods(
          results[0] as List<PeriodTotals>,
          older,
        ).first,
        dailyExpenses: HistoricalTotals.addToDaily(
          results[1] as List<DailyTotal>,
          older,
          TransactionType.expense,
          range,
        ),
        weeklyTotals: HistoricalTotals.addToPeriods(
          results[2] as List<PeriodTotals>,
          older,
        ),
        monthlyTotals: monthlyTotals,
        categoryShares: TransactionCalculator.toShares(
          HistoricalTotals.addToCategories(
            results[4] as List<CategoryTotal>,
            older,
            TransactionType.expense,
            range,
          ),
          _categories,
        ),
        currentMonth: monthlyTotals[monthlyTotals.length - 1],
        previousMonth: monthlyTotals[monthlyTotals.length - 2],
        allocation:
            (results[5] as BudgetAllocationTotals) +
            TransactionCalculator.allocationTotals(older, range: range),
        scope: scope,
        budgetMonthStartDay: _preset == ReportRangePreset.budgetMonth
            ? _monthlyStartDay
            : null,
        isCurrentBudgetMonth:
            _preset == ReportRangePreset.budgetMonth && _budgetMonthsBack == 0,
      );
    } catch (e) {
      if (token != _loadToken) return;
      _error = 'Could not build reports. Please try again.';
      debugPrint('ReportProvider.refresh failed: $e');
    } finally {
      if (token == _loadToken) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// The expenses behind [categoryId]'s total in the current report: the
  /// same range, scope and expense-only rule as [ReportData.categoryShares],
  /// newest first. Reads the local database plus the cloud-only records the
  /// report already loaded, so it works offline and fetches nothing new.
  Future<List<TransactionModel>> categoryTransactions(String categoryId) async {
    final data = _data;
    final range = data?.range ?? _range;
    final scope = data?.scope ?? _scope;
    final local = await _repository.getTransactions(
      filter: TransactionFilter(
        type: TransactionType.expense,
        categoryIds: {categoryId},
        start: range.start,
        end: range.end,
        scope: scope,
      ),
    );
    final localIds = {for (final t in local) t.id};
    final older = data == null ? const <TransactionModel>[] : _older;
    return [
      ...local,
      for (final t in older)
        if (t.type == TransactionType.expense &&
            t.categoryId == categoryId &&
            range.contains(t.date) &&
            !localIds.contains(t.id))
          t,
    ]..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });
  }

  /// True for a transaction in the report that is only stored in the cloud.
  bool isCloudOnly(String id) => _olderIds.contains(id);

  /// Cloud-only transactions from [start] up to the retention cutoff; empty
  /// (with [historyNote] set) when they cannot be loaded.
  Future<List<TransactionModel>> _olderTransactions(
    ScopeFilter scope,
    DateTime start,
  ) async {
    _historyNote = null;
    final history = _history;
    if (history == null || !history.isAvailable) return const [];
    try {
      final result = await history.olderTransactions(
        scope: scope,
        start: start,
        categoryNames: {for (final c in _categories.values) c.id: c.name},
        version: _dataVersion,
      );
      return result.items;
    } on CloudUnavailableException {
      _historyNote =
          'Offline: older transactions that are only stored in the cloud '
          'are not included.';
    } on CloudHistoryUnavailableException catch (e) {
      _historyNote = e.message;
    } catch (e) {
      debugPrint('Loading report history failed: $e');
      _historyNote = 'Older transactions could not be loaded.';
    }
    return const [];
  }
}
