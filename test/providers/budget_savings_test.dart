import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/services/cloud_history_loader.dart';
import 'package:money_mate/core/services/cloud_transaction_store.dart';
import 'package:money_mate/core/services/transaction_sync_service.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/models/transaction_model.dart';
import 'package:money_mate/providers/budget_provider.dart';

import '../helpers/fakes.dart';

class _FakeHistory implements TransactionHistorySource {
  final List<TransactionModel> items = [];
  bool offline = false;

  @override
  bool get isAvailable => true;

  @override
  Future<DateTime> localCutoff() async => DateTime(2000);

  @override
  Future<HistoryResult> loadOlder({
    required TransactionFilter filter,
    required Map<String, String> categoryNames,
    Object? cursor,
  }) => throw UnimplementedError();

  @override
  Future<OlderTransactions> olderTransactions({
    required ScopeFilter scope,
    required DateTime start,
    required Map<String, String> categoryNames,
    required int version,
  }) async {
    if (offline) throw const CloudUnavailableException('offline');
    return OlderTransactions(items: items, cutoff: DateTime(2000));
  }
}

/// Income minus expenses of each finished budget month.
void main() {
  const personal = DataScope.personal();
  const home = DataScope.household('house-1');
  var now = DateTime(2026, 12, 24, 10);

  late InMemoryTransactionRepository repo;
  late InMemoryBudgetRepository budgetRepo;
  late _FakeHistory history;
  late BudgetProvider budgets;

  TransactionModel monthly(
    String id,
    int amount,
    DateTime date, {
    String? householdId,
  }) => tx(
    id: id,
    amountMinor: amount,
    date: date,
    householdId: householdId,
    budgetPeriod: BudgetPeriod.monthly,
  );

  TransactionModel income(int amount, DateTime date, {String? householdId}) =>
      tx(
        id: 'income-$date-$householdId',
        type: TransactionType.income,
        amountMinor: amount,
        date: date,
        householdId: householdId,
      );

  /// Sets a target at [setAt], by default when it takes effect.
  Future<void> target(
    int amount,
    DateTime from, {
    DataScope scope = personal,
    DateTime? setAt,
  }) {
    budgetRepo.targetSetAt = setAt ?? from;
    return budgetRepo.setTarget(
      period: BudgetPeriod.monthly,
      amountMinor: amount,
      effectiveFrom: from,
      scope: scope,
    );
  }

  setUp(() {
    now = DateTime(2026, 12, 24, 10);
    repo = InMemoryTransactionRepository();
    budgetRepo = InMemoryBudgetRepository();
    history = _FakeHistory();
    budgets = BudgetProvider(
      budgetRepository: budgetRepo,
      transactionRepository: repo,
      appSettingsRepository: InMemoryAppSettingsRepository(),
      history: history,
      clock: () => now,
    );
  });

  tearDown(() => budgets.dispose());

  test('nothing is saved without a target or a finished month', () async {
    expect((await budgets.loadSavings(personal)).months, isEmpty);
    await target(10000, DateTime(2026, 12));
    final savings = await budgets.loadSavings(personal);
    expect(savings.months, isEmpty);
    expect(savings.totalMinor, 0);
  });

  test('adds up what was left; the running month is excluded', () async {
    await target(10000, DateTime(2026, 10));
    repo.items.addAll([
      for (final m in [10, 11, 12]) income(10000, DateTime(2026, m, 2)),
      monthly('oct', 4000, DateTime(2026, 10, 5)),
      monthly('nov', 7500, DateTime(2026, 11, 30, 23, 59)),
      monthly('dec', 100, DateTime(2026, 12)),
      // Weekly budget: spent all the same.
      tx(
        id: 'week',
        amountMinor: 900,
        date: DateTime(2026, 11, 10),
        budgetPeriod: BudgetPeriod.weekly,
      ),
    ]);
    final savings = await budgets.loadSavings(personal);
    expect(savings.months.map(BudgetSavings.savedIn), [1600, 6000]);
    expect(savings.totalMinor, 7600);
    expect(savings.isComplete, isTrue);

    // December is added once it ends.
    now = DateTime(2027);
    expect((await budgets.loadSavings(personal)).totalMinor, 7600 + 9900);
  });

  test('an overspent month saves nothing and takes nothing away', () async {
    await target(10000, DateTime(2026, 10));
    repo.items.addAll([
      income(10000, DateTime(2026, 10, 2)),
      income(10000, DateTime(2026, 11, 2)),
      monthly('nov', 15000, DateTime(2026, 11, 3)),
    ]);
    final savings = await budgets.loadSavings(personal);
    expect(savings.months.first.netMinor, -5000);
    expect(savings.totalMinor, 10000);
  });

  test('months without a target are skipped; its amount does not matter, '
      'however long ago', () async {
    await target(10000, DateTime(2025, 12));
    await target(0, DateTime(2026, 2));
    await target(3000, DateTime(2026, 11));
    repo.items.addAll([
      income(1000, DateTime(2025, 12, 2)),
      income(2000, DateTime(2026, 1, 2)),
      income(9000, DateTime(2026, 3, 2)),
      income(5000, DateTime(2026, 11, 2)),
    ]);
    final savings = await budgets.loadSavings(personal);
    expect(savings.months.map((m) => m.range.start), [
      DateTime(2026, 11),
      DateTime(2026),
      DateTime(2025, 12),
    ]);
    expect(savings.totalMinor, 8000);
  });

  test('follows the monthly start day', () async {
    await budgetRepo.setMonthlyStartDay(25);
    await target(10000, DateTime(2026, 10, 25));
    repo.items.addAll([
      income(10000, DateTime(2026, 10, 25)),
      income(10000, DateTime(2026, 11, 25)),
      monthly('in', 1000, DateTime(2026, 11, 24, 12)),
      monthly('running', 2000, DateTime(2026, 11, 25)),
    ]);
    var savings = await budgets.loadSavings(personal);
    expect(
      savings.months.single.range,
      DateRange(DateTime(2026, 10, 25), DateTime(2026, 11, 25)),
    );
    expect(savings.totalMinor, 9000);
    now = DateTime(2026, 12, 25);
    savings = await budgets.loadSavings(personal);
    expect(savings.totalMinor, 9000 + 8000);
  });

  test('a month that was over before the budget was set is not counted '
      'when the start day changes', () async {
    // Set on 24 Nov for the calendar month; the start day then moves to the
    // 24th, so the target reaches back into 24 Oct - 23 Nov.
    await target(
      700000,
      DateTime(2026, 11),
      scope: home,
      setAt: DateTime(2026, 11, 24, 9, 10),
    );
    await budgetRepo.setMonthlyStartDay(24, scope: home);
    repo.items.addAll([
      income(9000, DateTime(2026, 11, 2), householdId: 'house-1'),
      income(700000, DateTime(2026, 11, 25), householdId: 'house-1'),
      monthly('first', 2250, DateTime(2026, 11, 23, 9), householdId: 'house-1'),
      monthly('rest', 600000, DateTime(2026, 12, 4), householdId: 'house-1'),
    ]);
    final savings = await budgets.loadSavings(home);
    expect(
      savings.months.single.range,
      DateRange(DateTime(2026, 11, 24), DateTime(2026, 12, 24)),
    );
    expect(savings.totalMinor, 100000);
  });

  test('personal and household are separate', () async {
    await target(10000, DateTime(2026, 11));
    await target(50000, DateTime(2026, 11), scope: home);
    repo.items.addAll([
      income(10000, DateTime(2026, 11, 2)),
      income(50000, DateTime(2026, 11, 2), householdId: 'house-1'),
      monthly('p', 1000, DateTime(2026, 11, 3)),
      monthly('h', 20000, DateTime(2026, 11, 3), householdId: 'house-1'),
    ]);
    expect((await budgets.loadSavings(personal)).totalMinor, 9000);
    expect((await budgets.loadSavings(home)).totalMinor, 30000);
  });

  test('counts cloud-only transactions, and says so when it cannot', () async {
    await target(10000, DateTime(2026, 8));
    history.items.addAll([
      income(10000, DateTime(2026, 8, 2)),
      monthly('aug', 9000, DateTime(2026, 8, 9)),
    ]);
    var savings = await budgets.loadSavings(personal);
    expect(savings.totalMinor, 1000);
    expect(savings.isComplete, isTrue);

    history.offline = true;
    savings = await budgets.loadSavings(personal);
    expect(savings.isComplete, isFalse);
  });
}
