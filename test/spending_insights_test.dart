import 'package:flutter_test/flutter_test.dart';
import 'package:jadwal/data/category.dart';
import 'package:jadwal/data/money_transaction.dart';
import 'package:jadwal/data/payday_dao.dart';
import 'package:jadwal/state/merchant_history.dart';
import 'package:jadwal/state/spending_insights.dart';

MoneyTransaction _row(
  String date, {
  int amount = 50000,
  String? label = 'Spotify',
  String? key,
  String? category = 'music',
  bool auto = false,
  String kind = 'expense',
  String account = 'main',
}) => MoneyTransaction(
  id: date,
  amount: amount,
  kind: kind,
  accountId: account,
  date: date,
  createdAt: DateTime.parse(date).millisecondsSinceEpoch,
  note: label,
  merchantKey: key,
  categoryId: category,
  autoImported: auto,
);

void main() {
  const categories = [
    MoneyCategory(
      id: 'music',
      name: 'Musik',
      kind: 'expense',
      sortOrder: 0,
      archived: false,
      createdAt: 0,
    ),
    MoneyCategory(
      id: 'food',
      name: 'Makanan',
      kind: 'expense',
      sortOrder: 1,
      archived: false,
      createdAt: 1,
    ),
    MoneyCategory(
      id: 'old',
      name: 'Lama',
      kind: 'expense',
      sortOrder: 2,
      archived: true,
      createdAt: 2,
    ),
  ];

  test('merchant names use the same key as Android and only manual categories teach', () {
    final key = merchantKey(merchantName("McDonald's")!);
    expect(
      key,
      '7411dae0d6496adbdd83ccf6ff9278e1e1c1f159ed9c359f2f8447c39771dae9',
    );
    final history = MerchantHistory([
      _row('2026-02-02', label: "McDonald's", category: 'music'),
      _row(
        '2026-03-01',
        label: 'Notifikasi · DANA',
        key: key,
        category: 'food',
      ),
      _row('2026-04-02', label: 'MCDONALDS', category: 'music', auto: true),
      _row('2026-05-02', label: 'Bioskop', category: 'old'),
      _row('2026-05-02', label: 'Gaji', kind: 'income'),
    ], categories);
    expect(history.forNote('mc donalds'), 'food');
    expect(history.forNotice(key), 'food');
    for (final label in [
      'McD',
      'Notifikasi · DANA',
      'Gaji',
      'Bioskop',
      'Kopi',
      '0123456789',
    ]) {
      expect(history.forNote(label), isNull);
    }
    final tx = _row('2026-12-28', key: key, auto: true);
    expect(MoneyTransaction.fromMap(tx.toMap()).autoImported, isTrue);
    expect(MoneyTransaction.fromJson(tx.toJson()).merchantKey, key);
    expect(tx.copyWith(kind: 'transfer').merchantKey, isNull);
  });

  test('weekly spending includes calendar boundaries, excludes transfers, adjustments and future entries', () {
    final week = WeeklySpend.from([
      _row('2026-12-20'),
      _row('2026-12-21', amount: 100),
      _row('2026-12-27', amount: 50),
      _row('2026-12-28', amount: 20, category: 'food'),
      _row('2027-01-03', amount: 60),
      _row('2027-01-04'),
      for (final kind in ['transfer', 'adjustment', 'income'])
        _row('2027-01-02', kind: kind),
    ], DateTime(2027, 1, 3, 21));
    expect(week.total, 80);
    expect(week.previous, 150);
    expect(week.topCategory, 'music');
  });

  final rows = [_row('2026-12-31'), _row('2027-01-31'), _row('2027-02-28')];
  List<SubscriptionSuggestion> detect(
    Iterable<MoneyTransaction> series, {
    List<PlannedBill> bills = const [],
  }) => detectSubscriptions(
    rows: series,
    bills: bills,
    accounts: {'main'},
    today: DateTime(2027, 3, 1),
  );

  test('subscriptions follow month end, merge explicit notification keys, and respect tracked bills', () {
    final suggestion = detect(rows).single;
    expect(suggestion.next, DateTime(2027, 3, 31));
    expect(suggestion.name, 'Spotify');
    final key = merchantKey('spotify');
    expect(
      detect([
        rows[0],
        rows[1],
        _row('2027-02-28', label: 'Notifikasi · GoPay', key: key),
      ]).single.name,
      'Spotify',
    );
    expect(
      detect(
        rows,
        bills: const [
          PlannedBill(
            id: 'x',
            name: 'Spotify',
            amount: 50000,
            accountId: 'main',
            date: '2027-03-31',
            monthly: true,
          ),
        ],
      ),
      isEmpty,
    );
    expect(
      detect(rows.map((t) => t.copyWith(note: 'Notifikasi · BCA'))),
      isEmpty,
    );
    expect(detect(rows.map((t) => t.copyWith(accountId: 'closed'))), isEmpty);
  });

  test(
    'reject short, noisy, skipped, expired or non-monthly payment histories',
    () {
      expect(detect(rows.take(2)), isEmpty);
      expect(detect([...rows, _row('2027-02-01')]), isEmpty);
      expect(detect([rows[0], rows[1], _row('2027-02-08')]), isEmpty);
      expect(
        detect([rows[0], rows[1], _row('2027-02-28', amount: 90000)]),
        isEmpty,
      );
      expect(
        detect([rows[0], rows[1], _row('2027-02-28', kind: 'transfer')]),
        isEmpty,
      );
      expect(
        detect([_row('2026-12-01'), _row('2026-12-30'), rows[2]]),
        isEmpty,
      );
      expect(
        detectSubscriptions(
          rows: rows,
          bills: const [],
          accounts: {'main'},
          today: DateTime(2027, 5, 1),
        ),
        isEmpty,
      );
    },
  );
}
