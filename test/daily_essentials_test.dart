import 'package:flutter_test/flutter_test.dart';
import 'package:jadwal/data/account.dart';
import 'package:jadwal/data/category.dart';
import 'package:jadwal/data/task_dao.dart';
import 'package:jadwal/data/task.dart';
import 'package:jadwal/parse/quick_transaction.dart';
import 'package:jadwal/state/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/day_review_fixture.dart';

void main() {
  Account wallet(String name, {bool archived = false}) => Account(
    id: name,
    name: name,
    type: name == 'Tunai' ? 'cash' : 'bank',
    sortOrder: 0,
    archived: archived,
    createdAt: 0,
  );
  final accounts = [
    wallet('Tunai'),
    wallet('BCA'),
    wallet('DANA'),
    wallet('Lama', archived: true),
  ];
  QuickTransaction? parse(String input) =>
      parseQuickTransaction(input, accounts, const [
        MoneyCategory(
          id: 'drink',
          name: 'Minuman',
          kind: 'expense',
          sortOrder: 0,
          archived: false,
          createdAt: 0,
        ),
      ]);
  test(
    'quick entry resolves local amounts, categories and wallet direction',
    () {
      expect(parse('kopi 25k cash'), (
        amount: 25000,
        kind: 'expense',
        note: 'kopi',
        categoryId: 'drink',
        from: 'Tunai',
        to: null,
      ));
      expect(parse('bensin 50rb bca')?.from, 'BCA');
      expect(parse('bensin Rp 50.000 BCA')?.amount, 50000);
      expect(parse('gaji 5jt')?.kind, 'income');
      expect(parse('gaji 5,25 juta')?.amount, 5250000);
      expect(parse('transfer 200k bca ke dana'), (
        amount: 200000,
        kind: 'transfer',
        note: '',
        categoryId: null,
        from: 'BCA',
        to: 'DANA',
      ));
      for (final input in [
        '0',
        '-5k',
        '2k 4k',
        '5.3jt',
        '5000000000000',
        'transfer 2k bca ke bca',
        'transfer 2k lama ke DANA',
        'transfer 2k bca ke abc',
      ]) {
        expect(parse(input), isNull, reason: input);
      }
    },
  );

  test(
    'wallet and per-account reserve survive a fresh settings store',
    () async {
      SharedPreferences.setMockInitialValues({});
      final before = SettingsStore();
      await before.rememberWallet('BCA');
      await before.setReserve('BCA', 100000);
      final after = SettingsStore();
      await after.init();
      expect(after.lastWallet, 'BCA');
      expect(after.reserveFor('BCA'), 100000);
      expect(after.reserveFor('Tunai'), 0);
      before.dispose();
      after.dispose();
    },
  );
  test(
    'rollover keeps clock time, skips a concurrent completion and syncs once',
    () async {
      final f = DayReviewFixture(
        tasks: [
          for (final id in ['a', 'b', 'c']) DayReviewFixture.task(id: id),
        ],
      );
      addTearDown(f.store.dispose);
      f.onReconcile = () => f.dao.setDone('b', true);
      final result = await f.service.rollover(
        {'a', 'b', 'c'},
        DayReviewFixture.date,
        DateTime(2026, 11, 16),
      );
      expect(result.moved, ['a', 'c']);
      expect(f.dao.rows['b']!.scheduledDate, '2026-11-15');
      expect(f.scheduled.map((t) => t.scheduledTime), ['19:30', '19:30']);
      expect(f.events.where((s) => s == 'widget'), hasLength(1));
      expect(result.issues, isEmpty);
    },
  );
  test('search indexes stored tasks and the next non-skipped occurrence', () {
    final rule = DayReviewFixture.task(id: 'r')
        .copyWith(repeatWeekdays: [1, 2, 3, 4, 5, 6, 7]);
    final skipped = Task.fromMap({
      ...rule.occurrenceOn('2026-11-15').toMap(),
      'is_skipped': 1,
    });
    final found = TaskDao.searchable([
      rule,
      skipped,
      DayReviewFixture.task(),
    ], DayReviewFixture.date);
    expect(found.map((t) => t.id), ['note', 'occ:r:2026-11-16']);
  });
}
