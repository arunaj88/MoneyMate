import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/models/transaction_model.dart';
import 'package:money_mate/providers/auth_provider.dart';
import 'package:money_mate/providers/budget_provider.dart';
import 'package:money_mate/providers/category_provider.dart';
import 'package:money_mate/providers/household_provider.dart';
import 'package:money_mate/providers/settings_provider.dart';
import 'package:money_mate/providers/transaction_provider.dart';
import 'package:money_mate/providers/transaction_scope_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_household_service.dart';
import '../helpers/fakes.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

/// Each expense counts only toward the weekly or the monthly budget it was
/// allocated to, in its own scope (personal or household).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Wednesday 25 Nov 2026; week = Mon 23 – Sun 29 Nov.
  final now = DateTime(2026, 11, 25, 10);
  final thisWeek = DateTime(2026, 11, 24, 12);
  const home = DataScope.household('house-1');
  const personal = DataScope.personal();

  late SharedPreferences prefs;
  late AuthProvider auth;
  late HouseholdProvider household;
  late InMemoryTransactionRepository repo;
  late TransactionProvider transactions;
  late BudgetProvider budgets;

  /// Spent amounts as (personal weekly, personal monthly, household weekly,
  /// household monthly).
  Future<(int, int, int, int)> spent() async {
    await budgets.refresh();
    final p = budgets.setFor(personal)!;
    final h = budgets.setFor(home)!;
    return (
      p.weekly.spentMinor,
      p.monthly.spentMinor,
      h.weekly.spentMinor,
      h.monthly.spentMinor,
    );
  }

  Future<TransactionModel> add(
    int amountMinor,
    BudgetPeriod period, {
    bool shared = false,
  }) => transactions.addTransaction(
    type: TransactionType.expense,
    amountMinor: amountMinor,
    categoryId: 'exp_food',
    date: thisWeek,
    budgetPeriod: period,
    scope: shared ? TransactionScope.shared : TransactionScope.personal,
    householdId: shared ? 'house-1' : null,
    createdBy: testUser.uid,
    createdByName: 'Sam Lee',
  );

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

    repo = InMemoryTransactionRepository();
    transactions = TransactionProvider(repo);
    final scope = TransactionScopeProvider(prefs)..updateHousehold(household);
    transactions.onScopeChanged(scope);
    await transactions.load();
    final categories = CategoryProvider(InMemoryCategoryRepository());
    await categories.load();
    budgets =
        BudgetProvider(
          budgetRepository: InMemoryBudgetRepository(),
          transactionRepository: repo,
          appSettingsRepository: InMemoryAppSettingsRepository(),
          clock: () => now,
        )..updateDependencies(
          SettingsProvider(prefs),
          categories,
          transactions,
          household,
        );
    await settle();
    expect(budgets.householdId, 'house-1');
  });

  tearDown(() {
    household.dispose();
    auth.dispose();
  });

  test(
    'a personal weekly expense raises only personal weekly spending',
    () async {
      await add(1000, BudgetPeriod.weekly);
      expect(await spent(), (1000, 0, 0, 0));
    },
  );

  test(
    'a personal monthly expense raises only personal monthly spending',
    () async {
      await add(2000, BudgetPeriod.monthly);
      expect(await spent(), (0, 2000, 0, 0));
    },
  );

  test(
    'a household weekly expense raises only household weekly spending',
    () async {
      await add(3000, BudgetPeriod.weekly, shared: true);
      expect(await spent(), (0, 0, 3000, 0));
    },
  );

  test(
    'a household monthly expense raises only household monthly spending',
    () async {
      await add(4000, BudgetPeriod.monthly, shared: true);
      expect(await spent(), (0, 0, 0, 4000));
    },
  );

  test('scopes and periods never mix', () async {
    await add(1000, BudgetPeriod.weekly);
    await add(2000, BudgetPeriod.monthly);
    await add(3000, BudgetPeriod.weekly, shared: true);
    await add(4000, BudgetPeriod.monthly, shared: true);
    expect(await spent(), (1000, 2000, 3000, 4000));
  });

  test('remaining amounts follow the allocation', () async {
    budgets.selectScope(personal);
    await budgets.setTarget(BudgetPeriod.weekly, 5000);
    await budgets.setTarget(BudgetPeriod.monthly, 20000);
    await add(1500, BudgetPeriod.weekly);
    await add(6000, BudgetPeriod.monthly);
    await budgets.refresh();
    expect(budgets.weekly!.targetMinor, 5000);
    expect(budgets.weekly!.remainingMinor, 3500);
    expect(budgets.monthly!.targetMinor, 20000);
    expect(budgets.monthly!.remainingMinor, 14000);
  });

  test('editing a personal expense from weekly to monthly moves it', () async {
    final t = await add(1200, BudgetPeriod.weekly);
    expect(await spent(), (1200, 0, 0, 0));
    await transactions.updateTransaction(
      t.copyWith(budgetPeriod: () => BudgetPeriod.monthly),
      updatedBy: testUser.uid,
    );
    expect(await spent(), (0, 1200, 0, 0));
    expect(repo.items, hasLength(1));
    expect(repo.items.single.budgetPeriod, BudgetPeriod.monthly);
  });

  test('editing a household expense from monthly to weekly moves it', () async {
    final t = await add(800, BudgetPeriod.monthly, shared: true);
    expect(await spent(), (0, 0, 0, 800));
    await transactions.updateTransaction(
      t.copyWith(budgetPeriod: () => BudgetPeriod.weekly),
      updatedBy: testUser.uid,
    );
    expect(await spent(), (0, 0, 800, 0));
    expect(repo.items, hasLength(1));
  });

  test('deleting removes the amount from the right budget', () async {
    final pw = await add(100, BudgetPeriod.weekly);
    final hm = await add(200, BudgetPeriod.monthly, shared: true);
    await add(300, BudgetPeriod.monthly);
    await add(400, BudgetPeriod.weekly, shared: true);
    expect(await spent(), (100, 300, 400, 200));

    await transactions.deleteTransaction(pw.id);
    expect(await spent(), (0, 300, 400, 200));
    await transactions.deleteTransaction(hm.id);
    expect(await spent(), (0, 300, 400, 0));
  });

  test('category budgets count only expenses of their period', () async {
    budgets.selectScope(personal);
    await budgets.saveCategoryBudget(
      categoryId: 'exp_food',
      period: BudgetPeriod.weekly,
      amountMinor: 10000,
    );
    await add(700, BudgetPeriod.weekly);
    await add(900, BudgetPeriod.monthly);
    await budgets.refresh();
    expect(budgets.categoryStatuses.single.status.spentMinor, 700);
  });

  test('expenses from before allocation keep counting toward both', () async {
    // Stored by an older app version: no budget period.
    repo.items.add(tx(id: 'old', amountMinor: 5000, date: thisWeek));
    repo.items.add(
      tx(id: 'old-h', amountMinor: 700, date: thisWeek, householdId: 'house-1'),
    );
    await add(100, BudgetPeriod.weekly);
    await add(200, BudgetPeriod.monthly);
    expect(await spent(), (5100, 5200, 700, 700));
  });

  test('editing an unallocated expense keeps it unallocated', () async {
    repo.items.add(tx(id: 'old', amountMinor: 5000, date: thisWeek));
    await transactions.load();
    final old = repo.items.single;
    await transactions.updateTransaction(
      old.copyWith(note: 'Groceries'),
      updatedBy: testUser.uid,
    );
    expect(repo.items.single.budgetPeriod, isNull);
    expect(await spent(), (5000, 5000, 0, 0));
  });

  test('an expense needs an allocation; income never has one', () async {
    expect(
      () => transactions.addTransaction(
        type: TransactionType.expense,
        amountMinor: 100,
        categoryId: 'exp_food',
        date: thisWeek,
      ),
      throwsArgumentError,
    );
    final income = await transactions.addTransaction(
      type: TransactionType.income,
      amountMinor: 100000,
      categoryId: 'inc_salary',
      date: thisWeek,
      budgetPeriod: BudgetPeriod.weekly,
    );
    expect(income.budgetPeriod, isNull);
    expect(await spent(), (0, 0, 0, 0));
  });

  test('history totals use the allocation of each period', () async {
    // Last week: one weekly and one monthly expense (same month).
    final lastWeek = DateTime(2026, 11, 17);
    repo.items.addAll([
      tx(
        id: 'w',
        amountMinor: 300,
        date: lastWeek,
        budgetPeriod: BudgetPeriod.weekly,
      ),
      tx(
        id: 'm',
        amountMinor: 900,
        date: lastWeek,
        budgetPeriod: BudgetPeriod.monthly,
      ),
    ]);
    await budgets.refresh();
    final set = budgets.setFor(personal)!;
    expect(set.weeklyHistory[1].range.start, DateTime(2026, 11, 16));
    expect(set.weeklyHistory[1].spentMinor, 300);
    expect(set.monthly.spentMinor, 900);
  });
}
