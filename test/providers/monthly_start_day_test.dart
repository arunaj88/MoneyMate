import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/providers/auth_provider.dart';
import 'package:money_mate/providers/budget_provider.dart';
import 'package:money_mate/providers/category_provider.dart';
import 'package:money_mate/providers/household_provider.dart';
import 'package:money_mate/providers/report_provider.dart';
import 'package:money_mate/providers/settings_provider.dart';
import 'package:money_mate/providers/transaction_provider.dart';
import 'package:money_mate/providers/transaction_scope_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_household_service.dart';
import '../helpers/fakes.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

/// Monthly budgets that start on a chosen day, per scope.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Tuesday 1 Dec 2026; week = Mon 30 Nov – Sun 6 Dec.
  final now = DateTime(2026, 12, 1, 10);
  const home = DataScope.household('house-1');
  const personal = DataScope.personal();

  final seed = [
    // Personal, monthly budget.
    tx(
      id: 'p14',
      amountMinor: 1400,
      date: DateTime(2026, 11, 14, 23, 30),
      budgetPeriod: BudgetPeriod.monthly,
    ),
    tx(
      id: 'p15',
      amountMinor: 1500,
      date: DateTime(2026, 11, 15, 0, 5),
      budgetPeriod: BudgetPeriod.monthly,
    ),
    tx(
      id: 'pDec',
      amountMinor: 100,
      date: DateTime(2026, 12, 1, 9),
      budgetPeriod: BudgetPeriod.monthly,
    ),
    // Personal, weekly budget: never in a monthly figure.
    tx(
      id: 'pWeek',
      amountMinor: 7000,
      date: DateTime(2026, 11, 30, 12),
      budgetPeriod: BudgetPeriod.weekly,
    ),
    // Household, monthly budget.
    tx(
      id: 'h14',
      amountMinor: 20000,
      date: DateTime(2026, 11, 14, 12),
      householdId: 'house-1',
      createdBy: testUser.uid,
      budgetPeriod: BudgetPeriod.monthly,
    ),
    tx(
      id: 'hDec',
      amountMinor: 300,
      date: DateTime(2026, 12, 1, 8),
      householdId: 'house-1',
      createdBy: testUser.uid,
      budgetPeriod: BudgetPeriod.monthly,
    ),
  ];

  late SharedPreferences prefs;
  late AuthProvider auth;
  late HouseholdProvider household;
  late TransactionScopeProvider view;
  late InMemoryTransactionRepository repo;
  late InMemoryBudgetRepository budgetRepo;
  late TransactionProvider transactions;
  late CategoryProvider categories;
  late SettingsProvider settings;
  late BudgetProvider budgets;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final service = FakeHouseholdService(uid: testUser.uid);
    auth = AuthProvider(FakeAuthService(signedIn: testUser), prefs);
    await settle();
    household = HouseholdProvider(service: service, preferences: prefs)
      ..updateAuth(auth);
    await settle();
    expect(await household.createHousehold('Home'), isTrue);
    await settle();

    repo = InMemoryTransactionRepository(initial: seed);
    transactions = TransactionProvider(repo);
    view = TransactionScopeProvider(prefs)..updateHousehold(household);
    transactions.onScopeChanged(view);
    await transactions.load();
    categories = CategoryProvider(InMemoryCategoryRepository());
    await categories.load();
    settings = SettingsProvider(prefs);
    budgetRepo = InMemoryBudgetRepository();
    budgets = BudgetProvider(
      budgetRepository: budgetRepo,
      transactionRepository: repo,
      appSettingsRepository: InMemoryAppSettingsRepository(),
      clock: () => now,
    )..updateDependencies(settings, categories, transactions, household);
    await settle();
    await budgets.refresh();
  });

  tearDown(() {
    household.dispose();
    auth.dispose();
  });

  BudgetSet set(DataScope scope) => budgets.setFor(scope)!;

  test('start day 1 keeps calendar months (the default)', () {
    final p = set(personal);
    expect(p.monthlyStartDay, 1);
    expect(p.monthly.range, PeriodUtils.monthRange(now));
    expect(p.monthly.spentMinor, 100);
    expect(
      p.monthlyHistory[1].range,
      PeriodUtils.monthRange(DateTime(2026, 11)),
    );
    expect(p.monthlyHistory[1].spentMinor, 1400 + 1500);
  });

  test('start day 15 counts the 15th in the new period and the 14th in '
      'the previous one', () async {
    await budgets.setMonthlyStartDay(15);
    final p = set(personal);
    expect(p.monthlyStartDay, 15);
    expect(
      p.monthly.range,
      DateRange(DateTime(2026, 11, 15), DateTime(2026, 12, 15)),
    );
    expect(p.monthly.spentMinor, 1500 + 100);
    expect(
      p.monthlyHistory[1].range,
      DateRange(DateTime(2026, 10, 15), DateTime(2026, 11, 15)),
    );
    expect(p.monthlyHistory[1].spentMinor, 1400);
    // Each transaction is in exactly one period.
    final counted = p.monthlyHistory.fold<int>(0, (a, s) => a + s.spentMinor);
    expect(counted, 1400 + 1500 + 100);
  });

  test('personal and household start days are independent', () async {
    await budgets.setMonthlyStartDay(15);
    expect(set(home).monthlyStartDay, 1);
    expect(set(home).monthly.range, PeriodUtils.monthRange(now));
    expect(set(home).monthly.spentMinor, 300);

    budgets.selectScope(home);
    await budgets.setMonthlyStartDay(10);
    expect(set(home).monthlyStartDay, 10);
    expect(
      set(home).monthly.range,
      DateRange(DateTime(2026, 11, 10), DateTime(2026, 12, 10)),
    );
    expect(set(home).monthly.spentMinor, 20000 + 300);
    // The personal setting is untouched.
    expect(set(personal).monthlyStartDay, 15);
    expect(budgetRepo.monthlyStartDays, {'': 15, 'house-1': 10});
  });

  test('changing the start day regroups periods without touching '
      'transactions or targets', () async {
    final before = [for (final t in repo.items) t.toMap()];
    await budgets.setTarget(BudgetPeriod.monthly, 5000);
    final versionsBefore = List.of(budgetRepo.targets);

    await budgets.setMonthlyStartDay(15);
    expect(set(personal).monthly.targetMinor, 5000);
    expect(set(personal).monthly.spentMinor, 1600);
    expect(set(personal).monthly.remainingMinor, 3400);
    expect(set(personal).monthly.usagePercent, closeTo(32, 0.001));

    await budgets.setMonthlyStartDay(1);
    expect(set(personal).monthly.range, PeriodUtils.monthRange(now));
    expect(set(personal).monthly.spentMinor, 100);
    expect(set(personal).monthly.targetMinor, 5000);

    expect([for (final t in repo.items) t.toMap()], before);
    expect(repo.items, hasLength(seed.length));
    expect(budgetRepo.targets, versionsBefore);
  });

  test('a target changed after the start day moved replaces the current '
      "period's version", () async {
    await budgets.setTarget(BudgetPeriod.monthly, 5000); // effective 1 Dec
    await budgets.setMonthlyStartDay(15); // period 15 Nov – 14 Dec
    await budgets.setTarget(BudgetPeriod.monthly, 8000);
    expect(set(personal).monthly.targetMinor, 8000);
    expect(
      budgetRepo.targets.where((t) => t.period == BudgetPeriod.monthly),
      hasLength(1),
    );
    // The period before had no target.
    expect(set(personal).monthlyHistory[1].hasTarget, isFalse);
  });

  test('the weekly budget is unaffected by the monthly start day', () async {
    final weekly = set(personal).weekly;
    final weeklyHistory = [
      for (final s in set(personal).weeklyHistory) (s.range, s.spentMinor),
    ];
    await budgets.setMonthlyStartDay(20);
    expect(set(personal).weekly.range, weekly.range);
    expect(set(personal).weekly.spentMinor, 7000);
    expect([
      for (final s in set(personal).weeklyHistory) (s.range, s.spentMinor),
    ], weeklyHistory);
    // Weekly expenses never reach the monthly budget (20 Nov – 19 Dec).
    expect(set(personal).monthly.spentMinor, 100);
  });

  test('monthly category budgets follow the start day', () async {
    await budgets.saveCategoryBudget(
      categoryId: 'exp_food',
      period: BudgetPeriod.monthly,
      amountMinor: 10000,
    );
    expect(set(personal).categoryStatuses.single.status.spentMinor, 100);
    await budgets.setMonthlyStartDay(15);
    final status = set(personal).categoryStatuses.single.status;
    expect(status.range.start, DateTime(2026, 11, 15));
    // p15 + pDec, and the weekly pWeek: all of the category's spending.
    expect(status.spentMinor, 8600);
  });

  test('rejects days outside 1–31', () async {
    expect(() => budgets.setMonthlyStartDay(0), throwsArgumentError);
    expect(() => budgets.setMonthlyStartDay(32), throwsArgumentError);
  });

  group('reports', () {
    late ReportProvider report;

    Future<void> sync() async {
      report.updateDependencies(settings, categories, transactions, budgets);
      await settle();
      await report.refresh();
    }

    setUp(() async {
      report = ReportProvider(repo, clock: () => now);
      await sync();
    });

    test('"Budget month" matches the personal dashboard figure', () async {
      await budgets.setMonthlyStartDay(15);
      await sync();
      await report.selectPreset(ReportRangePreset.budgetMonth);
      final data = report.data!;
      expect(data.range, set(personal).monthly.range);
      expect(data.budgetMonthStartDay, 15);
      expect(
        data.allocation.monthlyMinor + data.allocation.unallocatedMinor,
        set(personal).monthly.spentMinor,
      );
      // The weekly expense is in the range but reported separately.
      expect(data.allocation.weeklyMinor, 7000);
    });

    test('monthly category budgets match the "Budget month" report', () async {
      await budgets.setMonthlyStartDay(15);
      await budgets.saveCategoryBudget(
        categoryId: 'exp_food',
        period: BudgetPeriod.monthly,
        amountMinor: 10000,
      );
      await sync();
      await report.selectPreset(ReportRangePreset.budgetMonth);
      final share = report.data!.categoryShares.single;
      // Weekly and monthly expenses are both in the category's total.
      expect(share.totalMinor, 8600);
      expect(
        set(personal).categoryStatuses.single.status.spentMinor,
        share.totalMinor,
      );
      // The overall monthly budget still counts monthly expenses only.
      expect(set(personal).monthly.spentMinor, 1600);
    });

    test('follows the household start day in the household view', () async {
      budgets.selectScope(home);
      await budgets.setMonthlyStartDay(10);
      await view.setView(ViewScope.shared);
      transactions.onScopeChanged(view);
      await settle();
      await sync();
      await report.selectPreset(ReportRangePreset.budgetMonth);
      final data = report.data!;
      expect(data.range, set(home).monthly.range);
      expect(
        data.allocation.monthlyMinor + data.allocation.unallocatedMinor,
        set(home).monthly.spentMinor,
      );
    });

    test('a changed start day updates the selected budget month', () async {
      await report.selectPreset(ReportRangePreset.budgetMonth);
      expect(report.range, PeriodUtils.monthRange(now));
      await budgets.setMonthlyStartDay(25);
      await sync();
      expect(
        report.range,
        DateRange(DateTime(2026, 11, 25), DateTime(2026, 12, 25)),
      );
      expect(report.data!.range, report.range);
    });

    test('earlier budget months can be chosen', () async {
      await budgets.setMonthlyStartDay(15);
      await sync();
      await report.selectBudgetMonth(1);
      expect(report.preset, ReportRangePreset.budgetMonth);
      expect(
        report.data!.range,
        DateRange(DateTime(2026, 10, 15), DateTime(2026, 11, 15)),
      );
      expect(report.data!.isCurrentBudgetMonth, isFalse);
      // Same period and figure as the budget history.
      final previous = set(personal).monthlyHistory[1];
      expect(report.data!.range, previous.range);
      expect(report.data!.allocation.monthlyMinor, previous.spentMinor);

      // It stays one month back when the start day changes.
      await budgets.setMonthlyStartDay(25);
      await sync();
      expect(
        report.data!.range,
        DateRange(DateTime(2026, 10, 25), DateTime(2026, 11, 25)),
      );

      // Choosing "Budget month" again goes back to the current one.
      await report.selectPreset(ReportRangePreset.budgetMonth);
      expect(report.budgetMonthsBack, 0);
      expect(report.data!.isCurrentBudgetMonth, isTrue);
      expect(report.data!.range, report.budgetMonths.first);
      expect(() => report.selectBudgetMonth(-1), throwsRangeError);
    });

    test('"This month" stays the calendar month', () async {
      await budgets.setMonthlyStartDay(15);
      await sync();
      await report.selectPreset(ReportRangePreset.thisMonth);
      expect(report.data!.range, PeriodUtils.monthRange(now));
      expect(report.data!.isBudgetMonth, isFalse);
    });
  });
}
