import 'dart:math' as math;

import '../data/money_transaction.dart';
import '../data/payday_dao.dart';
import '../data/task.dart';
import 'merchant_history.dart';

class WeeklySpend {
  const WeeklySpend(this.total, this.previous, this.topCategory);
  final int total;
  final int previous;
  final String? topCategory;

  /// Rolling calendar days in local time, including today but no future entries.
  factory WeeklySpend.from(Iterable<MoneyTransaction> rows, DateTime today) {
    String offset(int days) =>
        dateKey(DateTime(today.year, today.month, today.day + days));
    final end = offset(0), start = offset(-6), before = offset(-13);
    var current = 0, previous = 0;
    final byCategory = <String, int>{};
    for (final tx in rows) {
      if (!tx.isExpense ||
          tx.date.compareTo(before) < 0 ||
          tx.date.compareTo(end) > 0) {
        continue;
      }
      if (tx.date.compareTo(start) < 0) {
        previous += tx.amount;
      } else {
        current += tx.amount;
        if (tx.categoryId case final id?) {
          byCategory[id] = (byCategory[id] ?? 0) + tx.amount;
        }
      }
    }
    final top = byCategory.entries.fold<MapEntry<String, int>?>(
      null,
      (best, e) => e.value > (best?.value ?? 0) ? e : best,
    );
    return WeeklySpend(current, previous, top?.key);
  }
}

typedef SubscriptionSuggestion = ({
  String? name,
  String accountId,
  int amount,
  DateTime next,
});

final _knownServices = {
  for (final label in [
    'Spotify',
    'Netflix',
    'YouTube Premium',
    'Google One',
    'Apple Music',
    'iCloud',
    'Disney Plus',
    'Vidio',
    'Prime Video',
    'Canva',
    'ChatGPT',
    'HBO Max',
  ])
    merchantKey(merchantName(label)!): label,
};

/// Require one charge in each of three consecutive calendar months. Multiple
/// payments in a month are more likely to be regular shopping than a plan.
List<SubscriptionSuggestion> detectSubscriptions({
  required Iterable<MoneyTransaction> rows,
  required Iterable<PlannedBill> bills,
  required Set<String> accounts,
  required DateTime today,
}) {
  final cutoff = dateKey(DateTime(today.year, today.month - 3));
  final end = dateKey(today);
  final recent = rows.where(
    (tx) =>
        tx.isExpense &&
        tx.amount > 0 &&
        accounts.contains(tx.accountId) &&
        tx.date.compareTo(cutoff) >= 0 &&
        tx.date.compareTo(end) <= 0,
  );
  final native = recent.any((tx) => tx.merchantKey != null);
  final hashes = <String, String>{};
  final grouped = <(String, String), List<MoneyTransaction>>{};
  for (final tx in recent) {
    final name = merchantName(tx.note);
    final key =
        validMerchantKey(tx.merchantKey) ??
        (native && name != null
            ? hashes.putIfAbsent(name, () => merchantKey(name))
            : name);
    if (key == null) continue;
    (grouped[(tx.accountId, key)] ??= []).add(tx);
  }

  final suggestions = <SubscriptionSuggestion>[];
  int month(DateTime day) => day.year * 12 + day.month;
  int lastDay(DateTime date) => DateTime(date.year, date.month + 1, 0).day;
  for (final entry in grouped.entries) {
    final series = entry.value;
    if (series.length < 3) continue;
    series.sort((a, b) => b.date.compareTo(a.date));
    final latest = series.first;
    final dates = series.take(3).map((tx) => DateTime.parse(tx.date)).toList();
    if (month(dates[0]) - month(dates[1]) != 1 ||
        month(dates[1]) - month(dates[2]) != 1 ||
        (series.length > 3 &&
            series[3].date.substring(0, 7) == series[2].date.substring(0, 7))) {
      continue;
    }
    if (series
        .take(3)
        .any(
          (tx) => (tx.amount - latest.amount).abs() * 100 > latest.amount * 5,
        )) {
      continue;
    }
    final days = dates.map((d) => d.day).toList()..sort();
    final atEnd = dates.every((d) => d.day == lastDay(d));
    final anchor = atEnd ? 31 : days[1];
    if (dates.any((d) => (math.min(anchor, lastDay(d)) - d.day).abs() > 2)) {
      continue;
    }
    final first = DateTime(dates.first.year, dates.first.month + 1);
    final next = DateTime(
      first.year,
      first.month,
      math.min(anchor, lastDay(first)),
    );
    if (next.isBefore(dateOnly(today))) continue;
    final label =
        series
            .where((tx) => merchantName(tx.note) != null)
            .firstOrNull
            ?.note
            ?.trim() ??
        _knownServices[entry.key.$2];
    final tracked = bills.any(
      (bill) =>
          bill.accountId == latest.accountId &&
          bill.monthly &&
          ((label != null && merchantName(bill.name) == merchantName(label)) ||
              (bill.amount == latest.amount &&
                  (DateTime.parse(bill.date).day - next.day).abs() <= 2)),
    );
    if (!tracked) {
      suggestions.add((
        name: label,
        accountId: latest.accountId,
        amount: latest.amount,
        next: next,
      ));
    }
  }
  return suggestions..sort((a, b) => a.next.compareTo(b.next));
}
