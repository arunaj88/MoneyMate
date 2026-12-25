import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/providers/budget_provider.dart';
import 'package:money_mate/providers/category_provider.dart';
import 'package:money_mate/providers/dashboard_provider.dart';
import 'package:money_mate/providers/settings_provider.dart';
import 'package:money_mate/providers/transaction_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fakes.dart';

/// The dashboard's month figures start again with every budget month.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemoryBudgetRepository budgets;
  late InMemoryTransactionRepository repo;
  late DashboardProvider dashboard;
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 12, 24, 10);
    budgets = InMemoryBudgetRepository();
    repo = InMemoryTransactionRepository(
      initial: [
        tx(id: 'nov', amountMinor: 700, date: DateTime(2026, 11, 26)),
        tx(id: 'dec', amountMinor: 1000, date: DateTime(2026, 12, 10)),
        tx(id: 'new', amountMinor: 50, date: DateTime(2026, 12, 25, 9)),
      ],
    );
    dashboard = DashboardProvider(
      repo,
      budgetRepository: budgets,
      clock: () => now,
    );
  });

  test('a new calendar month starts from zero', () async {
    now = DateTime(2026, 12, 31, 23, 59);
    await dashboard.refresh();
    expect(dashboard.data!.month.expenseMinor, 1050);

    now = DateTime(2027, 1, 1);
    await dashboard.refresh();
    expect(dashboard.data!.month.expenseMinor, 0);
    expect(dashboard.data!.monthCategoryShares, isEmpty);
    expect(dashboard.data!.previousMonthExpenseMinor, 1050);
  });

  test('the month starts again on the budget start day', () async {
    await budgets.setMonthlyStartDay(25);
    await dashboard.refresh();
    expect(dashboard.data!.month.expenseMinor, 1700);

    now = DateTime(2026, 12, 25, 10);
    await dashboard.refresh();
    final data = dashboard.data!;
    expect(
      data.month.range,
      DateRange(DateTime(2026, 12, 25), DateTime(2027, 1, 25)),
    );
    expect(data.month.expenseMinor, 50);
    expect(data.previousMonthExpenseMinor, 1700);
    expect(data.monthCategoryShares.single.totalMinor, 50);
    expect(data.averageDailyExpense(now), 50);
    // The balance is all-time money and is not reset.
    expect(data.balanceMinor, -1750);
  });

  test("a household's start day does not affect the personal month", () async {
    await budgets.setMonthlyStartDay(
      25,
      scope: const DataScope.household('house-1'),
    );
    now = DateTime(2026, 12, 25, 10);
    await dashboard.refresh();
    expect(dashboard.data!.month.expenseMinor, 1050);
  });

  test('changing the start day updates the dashboard', () async {
    now = DateTime(2026, 12, 25, 10);
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider(await SharedPreferences.getInstance());
    final categories = CategoryProvider(InMemoryCategoryRepository());
    final transactions = TransactionProvider(repo);
    final budgetProvider = BudgetProvider(
      budgetRepository: budgets,
      transactionRepository: repo,
      appSettingsRepository: InMemoryAppSettingsRepository(),
      clock: () => now,
    );
    void wire() => dashboard.updateDependencies(
      settings,
      categories,
      transactions,
      null,
      budgetProvider,
    );
    budgetProvider.addListener(wire);
    wire();
    await pumpEventQueue();
    expect(dashboard.data!.month.expenseMinor, 1050);

    await budgetProvider.setMonthlyStartDay(25);
    await pumpEventQueue();
    expect(dashboard.data!.month.expenseMinor, 50);
  });
}
