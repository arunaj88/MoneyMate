import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_mate/core/constants/app_constants.dart';
import 'package:money_mate/core/database/app_database.dart';
import 'package:money_mate/core/services/transaction_sync_service.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/models/sync_models.dart';
import 'package:money_mate/repositories/budget_repository.dart';
import 'package:money_mate/repositories/settings_sync_repository.dart';
import 'package:money_mate/repositories/sync_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_cloud_store.dart';

const me = 'uid-husband';
const partner = 'uid-wife';
const hid = 'house-1';

/// The monthly budget start day: stored in SQLite, changed offline, and
/// synchronised through the existing budgets collection.
void main() {
  sqfliteFfiInit();

  const home = DataScope.household(hid);
  const personal = DataScope.personal();
  const personalPartition = CloudPartition.personal(me);
  final sharedPartition = CloudPartition.household(me, hid);

  test('v9 → v10 adds the setting table; unset scopes use day 1', () async {
    final dir = await Directory.systemTemp.createTemp('money_mate_v10');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'test.db');
    final factory = databaseFactoryFfiNoIsolate;
    final v9 = await AppDatabase.openAtPath(factory, path, version: 9);
    await SqliteBudgetRepository(v9).setTarget(
      period: BudgetPeriod.monthly,
      amountMinor: 5000,
      effectiveFrom: DateTime(2026, 11),
    );
    await v9.close();

    final v10 = await AppDatabase.openAtPath(factory, path);
    addTearDown(v10.close);
    expect(await v10.db.getVersion(), AppConstants.databaseVersion);
    final repo = SqliteBudgetRepository(v10);
    expect(await repo.getMonthlyStartDay(), 1);
    expect(await repo.getMonthlyStartDay(scope: home), 1);
    // Existing targets are untouched.
    expect(
      (await repo.getTargetVersions(BudgetPeriod.monthly)).single.amountMinor,
      5000,
    );
    // Only days 1–31 can be stored.
    await expectLater(
      v10.db.insert(Tables.budgetSettings, {
        'household_id': '',
        'monthly_start_day': 32,
        'updated_at': 1,
      }),
      throwsA(isA<DatabaseException>()),
    );
    expect(() => repo.setMonthlyStartDay(0), throwsArgumentError);
  });

  group('sync', () {
    late AppDatabase db;
    late SqliteBudgetRepository budgets;
    late InMemoryCloudStore cloud;
    late InMemoryRecordStore records;
    late TransactionSyncService sync;

    setUp(() async {
      db = await AppDatabase.openInMemory(databaseFactoryFfiNoIsolate);
      budgets = SqliteBudgetRepository(db);
      cloud = InMemoryCloudStore();
      records = InMemoryRecordStore();
      sync = TransactionSyncService(
        local: SqliteLocalSyncStore(db),
        cloud: cloud,
        settings: SqliteSettingsSyncStore(db),
        records: records,
      );
    });

    tearDown(() => db.close());

    CloudRecord? cycleDoc(CloudPartition partition) =>
        records.docs(partition, CloudRecordKind.budgets)[BudgetCycle.cloudId];

    Future<String?> syncStatus(DataScope scope) async {
      final rows = await db.db.query(
        Tables.budgetSettings,
        where: 'household_id = ?',
        whereArgs: [scope.storageKey],
      );
      return rows.isEmpty ? null : rows.first['sync_status'] as String?;
    }

    CloudRecord remoteCycle(int day, int updatedAtMs) => CloudRecord(
      id: BudgetCycle.cloudId,
      data: {
        'kind': 'cycle',
        'period': 'monthly',
        'startDay': day,
        'updatedBy': partner,
      },
      updatedAtMs: updatedAtMs,
    );

    test('a change made offline is uploaded when the connection returns, '
        'personal and household separately', () async {
      records.offline = true;
      cloud.offline = true;
      await budgets.setMonthlyStartDay(15);
      await budgets.setMonthlyStartDay(25, scope: home, updatedBy: me);
      // Saved locally straight away.
      expect(await budgets.getMonthlyStartDay(), 15);
      expect(await budgets.getMonthlyStartDay(scope: home), 25);
      await sync.synchronize(me, householdId: hid);
      expect(await syncStatus(personal), 'pending');
      expect(cycleDoc(personalPartition), isNull);

      records.offline = false;
      cloud.offline = false;
      final result = await sync.synchronize(me, householdId: hid);
      expect(result.outcome, SyncOutcome.completed);

      expect(cycleDoc(personalPartition)!.data['startDay'], 15);
      expect(cycleDoc(personalPartition)!.data['kind'], 'cycle');
      expect(cycleDoc(sharedPartition)!.data['startDay'], 25);
      expect(cycleDoc(sharedPartition)!.data['updatedBy'], me);
      expect(await syncStatus(personal), 'synced');
      expect(await syncStatus(home), 'synced');
    });

    test('a household member receives the shared start day; the personal '
        'one is never affected', () async {
      await budgets.setMonthlyStartDay(15);
      await sync.synchronize(me, householdId: hid);
      records.putRemote(
        sharedPartition,
        CloudRecordKind.budgets,
        remoteCycle(10, DateTime.now().millisecondsSinceEpoch + 1000),
      );
      await sync.synchronize(me, householdId: hid);
      expect(await budgets.getMonthlyStartDay(scope: home), 10);
      expect(await budgets.getMonthlyStartDay(), 15);
      expect(await syncStatus(home), 'synced');
    });

    test('last writer wins: an older cloud value never overwrites a newer '
        'local change', () async {
      records.putRemote(
        sharedPartition,
        CloudRecordKind.budgets,
        remoteCycle(10, 1000),
      );
      await sync.synchronize(me, householdId: hid);
      expect(await budgets.getMonthlyStartDay(scope: home), 10);

      // Changed here later (offline): the newer local value is kept and
      // replaces the cloud one, so every member ends with one setting.
      await budgets.setMonthlyStartDay(20, scope: home, updatedBy: me);
      await sync.synchronize(me, householdId: hid);
      expect(await budgets.getMonthlyStartDay(scope: home), 20);
      expect(cycleDoc(sharedPartition)!.data['startDay'], 20);

      // A stale copy from the cloud is ignored.
      records.putRemote(
        sharedPartition,
        CloudRecordKind.budgets,
        remoteCycle(5, 2000),
      );
      await sync.synchronize(me, householdId: hid);
      expect(await budgets.getMonthlyStartDay(scope: home), 20);
    });

    test('invalid cloud values are ignored', () async {
      for (final day in [0, 32, null]) {
        records.putRemote(
          personalPartition,
          CloudRecordKind.budgets,
          CloudRecord(
            id: BudgetCycle.cloudId,
            data: {'kind': 'cycle', 'period': 'monthly', 'startDay': day},
            updatedAtMs: DateTime.now().millisecondsSinceEpoch + 1000,
          ),
        );
        await sync.synchronize(me);
        expect(await budgets.getMonthlyStartDay(), 1);
      }
    });

    test('older security rules that reject the start day do not hold back '
        'targets; it stays pending and is sent later', () async {
      records.deniedIds.add(BudgetCycle.cloudId);
      await budgets.setTarget(
        period: BudgetPeriod.monthly,
        amountMinor: 5000,
        effectiveFrom: DateTime(2026, 12),
      );
      await budgets.setMonthlyStartDay(15);
      final result = await sync.synchronize(me);
      expect(result.outcome, SyncOutcome.completed);
      final docs = records.docs(personalPartition, CloudRecordKind.budgets);
      expect(docs.keys, isNot(contains(BudgetCycle.cloudId)));
      expect(
        docs.values.where((r) => r.data['kind'] == 'target'),
        hasLength(1),
      );
      expect(await syncStatus(personal), 'pending');

      records.deniedIds.clear();
      await sync.synchronize(me);
      expect(cycleDoc(personalPartition)!.data['startDay'], 15);
      expect(await syncStatus(personal), 'synced');
    });
  });
}
