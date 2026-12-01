import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/services/cloud_history_loader.dart';
import 'package:money_mate/core/services/cloud_transaction_store.dart';
import 'package:money_mate/core/services/transaction_sync_service.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/models/transaction_model.dart';
import 'package:money_mate/providers/auth_provider.dart';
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

/// Cloud-only records older than the local retention window.
class _FakeHistory implements TransactionHistorySource {
  _FakeHistory(this.items);

  final List<TransactionModel> items;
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
    return OlderTransactions(
      items: [
        for (final t in items)
          if (scope.accepts(t.scope, t.householdId) && !t.date.isBefore(start))
            t,
      ],
      cutoff: DateTime(2000),
    );
  }
}

/// The category drill-down lists exactly the expenses behind the report's
/// category total, for the report's scope and range.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Wednesday 25 Nov 2026.
  final now = DateTime(2026, 11, 25, 10);
  final nov = DateTime(2026, 11, 10, 12);
  final oct = DateTime(2026, 10, 15, 12);
  const utilities = 'exp_utilities';

  late SharedPreferences prefs;
  late AuthProvider auth;
  late HouseholdProvider household;
  late TransactionScopeProvider scope;
  late InMemoryTransactionRepository repo;
  late TransactionProvider transactions;
  late CategoryProvider categories;
  late SettingsProvider settings;
  late _FakeHistory history;
  late ReportProvider report;

  final seed = [
    tx(id: 'pu1', amountMinor: 1000, date: nov, categoryId: utilities),
    tx(
      id: 'pu2',
      amountMinor: 2500,
      date: nov.add(const Duration(days: 3)),
      categoryId: utilities,
      budgetPeriod: BudgetPeriod.weekly,
    ),
    tx(id: 'pf', amountMinor: 9000, date: nov, categoryId: 'exp_food'),
    tx(
      id: 'pi',
      amountMinor: 50000,
      date: nov,
      type: TransactionType.income,
      categoryId: utilities,
    ),
    tx(id: 'pOct', amountMinor: 700, date: oct, categoryId: utilities),
    tx(
      id: 'hu',
      amountMinor: 4000,
      date: nov,
      categoryId: utilities,
      householdId: 'house-1',
      createdBy: testUser.uid,
    ),
    tx(
      id: 'other-house',
      amountMinor: 8000,
      date: nov,
      categoryId: utilities,
      householdId: 'house-2',
    ),
  ];

  Future<void> sync() async {
    report.updateDependencies(settings, categories, transactions);
    await settle();
    await report.refresh();
  }

  int shareOf(String categoryId) => report.data!.categoryShares
      .firstWhere((s) => s.category.id == categoryId)
      .totalMinor;

  Future<List<String>> ids(String categoryId) async => [
    for (final t in await report.categoryTransactions(categoryId)) t.id,
  ];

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
    scope = TransactionScopeProvider(prefs)..updateHousehold(household);
    transactions.onScopeChanged(scope);
    await transactions.load();
    categories = CategoryProvider(InMemoryCategoryRepository());
    await categories.load();
    settings = SettingsProvider(prefs);
    history = _FakeHistory([]);
    report = ReportProvider(repo, clock: () => now, history: history);
    await sync();
  });

  tearDown(() {
    scope.dispose();
    household.dispose();
    auth.dispose();
  });

  test('personal: only personal Utilities expenses in the range', () async {
    expect(await ids(utilities), ['pu2', 'pu1']);
    final items = await report.categoryTransactions(utilities);
    final total = items.fold<int>(0, (s, t) => s + t.amountMinor);
    expect(total, 3500);
    expect(total, shareOf(utilities));
    // Other categories are excluded and have their own list.
    expect(await ids('exp_food'), ['pf']);
  });

  test('household: only this household\'s Utilities expenses', () async {
    await scope.setView(ViewScope.shared);
    transactions.onScopeChanged(scope);
    await transactions.load();
    await sync();

    expect(report.data!.scope, const ScopeFilter.shared('house-1'));
    expect(await ids(utilities), ['hu']);
    expect(shareOf(utilities), 4000);
  });

  test('changing the range changes the list', () async {
    await report.selectPreset(ReportRangePreset.lastMonth);
    expect(await ids(utilities), ['pOct']);
    expect(shareOf(utilities), 700);

    await report.setCustomRange(DateTime(2026, 10, 1), DateTime(2026, 11, 30));
    expect(await ids(utilities), ['pu2', 'pu1', 'pOct']);
    expect(shareOf(utilities), 4200);
  });

  test('weekly and monthly allocations are both included, as in the '
      'category total', () async {
    final items = await report.categoryTransactions(utilities);
    expect(
      items.map((t) => t.budgetPeriod),
      containsAll(<BudgetPeriod?>[BudgetPeriod.weekly, null]),
    );
  });

  test('edits and deletes are reflected after the report refreshes', () async {
    final pu1 = repo.items.firstWhere((t) => t.id == 'pu1');
    await transactions.updateTransaction(pu1.copyWith(amountMinor: 1500));
    await sync();
    expect(shareOf(utilities), 4000);
    expect(
      (await report.categoryTransactions(
        utilities,
      )).fold<int>(0, (s, t) => s + t.amountMinor),
      4000,
    );

    await transactions.deleteTransaction('pu2');
    await sync();
    expect(await ids(utilities), ['pu1']);
    expect(shareOf(utilities), 1500);
  });

  test('cloud-only history in the range is listed and matches the total; '
      'offline it is left out of both', () async {
    final old = tx(
      id: 'cloud',
      amountMinor: 300,
      date: nov.add(const Duration(days: 1)),
      categoryId: utilities,
    );
    history.items.add(old);
    await report.refresh();
    expect(await ids(utilities), ['pu2', 'cloud', 'pu1']);
    expect(report.isCloudOnly('cloud'), isTrue);
    expect(report.isCloudOnly('pu1'), isFalse);
    expect(shareOf(utilities), 3800);

    history.offline = true;
    await report.refresh();
    expect(report.historyNote, isNotNull);
    expect(await ids(utilities), ['pu2', 'pu1']);
    expect(shareOf(utilities), 3500);
  });
}
