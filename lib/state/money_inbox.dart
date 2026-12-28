import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../backup/auto_backup.dart';
import '../data/money_transaction.dart';
import '../data/task.dart';
import 'money_store.dart';
import 'merchant_history.dart';

class MoneyNotice {
  MoneyNotice.fromJson(Map<String, dynamic> row)
    : id = row['id'] as String,
      source = row['source'] as String,
      wallet = row['wallet'] as String,
      amount = row['amount'] as int,
      kind = row['kind'] as String,
      at = DateTime.fromMillisecondsSinceEpoch(row['at'] as int),
      merchantKey = row['source'] != 'Gmail' && row['kind'] == 'expense'
          ? validMerchantKey(row['merchantKey'])
          : null,
      review = row['review'] as bool;

  final String id, source, wallet, kind;
  final int amount;
  final DateTime at;
  final bool review;
  final String? merchantKey;

  MoneyTransaction get draft => MoneyTransaction(
    id: id,
    amount: amount,
    kind: kind,
    accountId: wallet,
    date: dateKey(at),
    time: at.toIso8601String().substring(11, 16),
    createdAt: at.millisecondsSinceEpoch,
    note: 'Notifikasi · $source',
    merchantKey: merchantKey,
  );

  bool resembles(MoneyTransaction tx) =>
      tx.amount.abs() == amount &&
      (tx.date == dateKey(at) ||
          (tx.createdAt - at.millisecondsSinceEpoch).abs() < 30 * 60000) &&
      (tx.kind == kind || tx.isTransfer || tx.id.startsWith('notice-'));
}

typedef TransferMatch = ({MoneyNotice notice, MoneyNotice other, bool posted});

/// Coinciding amounts alone never authorize a change to the ledger.
Map<String, TransferMatch> transferMatches(
  List<MoneyNotice> queue,
  List<MoneyTransaction> ledger,
  Map<String, String?> sources,
  Set<String> active,
) {
  final byAmount = <int, List<MoneyNotice>>{};
  final posted = <String>{};
  void add(MoneyNotice n) {
    if (n.merchantKey != null ||
        n.source == 'Gmail' ||
        !active.contains(n.wallet) ||
        sources[n.source] != n.wallet ||
        !const {'expense', 'income'}.contains(n.kind) ||
        n.amount <= 0) {
      return;
    }
    (byAmount[n.amount] ??= []).add(n);
  }

  final ids = ledger.map((tx) => tx.id).toSet();
  for (final n in queue) {
    if (!ids.contains(n.id)) add(n);
  }
  const prefix = 'Notifikasi · ';
  for (final tx in ledger) {
    if (!byAmount.containsKey(tx.amount) ||
        !tx.id.startsWith('notice-') ||
        tx.note?.startsWith(prefix) != true ||
        tx.categoryId != null ||
        tx.merchantKey != null ||
        tx.detail != null ||
        tx.isTransfer ||
        tx.toAccountId != null) {
      continue;
    }
    final other = MoneyNotice.fromJson({
      'id': tx.id,
      'source': tx.note!.substring(prefix.length),
      'wallet': tx.accountId,
      'kind': tx.kind,
      'amount': tx.amount,
      'at': tx.createdAt,
      'review': true,
    });
    if (other.draft.date != tx.date || other.draft.time != tx.time) continue;
    add(other);
    posted.add(tx.id);
  }
  final result = <String, TransferMatch>{};
  for (final bucket in byAmount.values) {
    for (final a in bucket) {
      if (posted.contains(a.id) || result.containsKey(a.id)) continue;
      bool near(MoneyNotice b, MoneyNotice c) =>
          b.id != c.id &&
          b.at.difference(c.at).abs() <= const Duration(minutes: 2);
      final candidates = bucket.where((b) => near(a, b));
      if (candidates.length != 1) continue;
      final b = candidates.single;
      if (a.wallet == b.wallet ||
          a.kind == b.kind ||
          bucket.where((c) => near(b, c)).length != 1) {
        continue;
      }
      final pair = (notice: a, other: b, posted: posted.contains(b.id));
      result[a.id] = pair;
      result[b.id] = pair;
    }
  }
  return result;
}

typedef PendingNotice = ({MoneyNotice notice, String reason});

/// The listener buffers only structured fields. All ledger writes go through
/// the same store as manual edits, including widget refresh and backups.
class MoneyInbox extends ChangeNotifier {
  static final instance = MoneyInbox();
  static const channel = MethodChannel('esok/money-inbox');
  MoneyStore? _store;
  bool granted = false;
  bool failed = false;
  Map<String, String?> sources = {};
  List<PendingNotice> pending = [];
  Map<String, TransferMatch> matches = {};
  Future<void> _tail = Future.value();
  final imported = ValueNotifier<MoneyTransaction?>(null);

  void attach(MoneyStore store) {
    _store = store;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await refresh();
    });
    unawaited(refresh());
  }

  void detach() {
    imported.value = null;
    channel.setMethodCallHandler(null);
    _store = null;
  }

  Future<void> _serial(Future<void> Function() action) {
    return _tail = _tail.then((_) async {
      try {
        failed = false;
        await action();
      } on MissingPluginException {
        failed = true;
      } catch (_) {
        // Do not log financial fields. Keep unacknowledged items for retry.
        failed = true;
      }
      notifyListeners();
    });
  }

  Future<void> refresh() => _serial(_read);

  Future<void> configure(String source, String? wallet) => _serial(() async {
    await channel.invokeMethod<void>('configure', {
      'source': source,
      'wallet': wallet,
    });
    await _read();
  });

  Future<void> settings() =>
      _serial(() => channel.invokeMethod<void>('settings'));

  Future<void> finish(String id) => _serial(() async {
    await channel.invokeMethod<void>('finish', id);
    await _read();
  });

  Future<void> clear() => _serial(() async {
    await channel.invokeMethod<void>('clear');
    pending = [];
    matches = {};
    imported.value = null;
    sources = {for (final name in sources.keys) name: null};
  });

  Future<bool> undoImport(String id) async {
    var undone = false;
    await _serial(() async {
      final store = _store;
      if (store == null || AutoBackup.recovery.blocksBackup) return;
      // A retry after a failed acknowledgement must not re-insert this row.
      await channel.invokeMethod<void>('finish', id);
      undone = await store.undoImport(id);
      if (imported.value?.id == id) imported.value = null;
      await _read();
    });
    return undone;
  }

  Future<void> confirmTransfer(TransferMatch pair) => _serial(() async {
    if (AutoBackup.recovery.blocksBackup) return;
    await _read();
    final store = _store;
    final fresh = matches[pair.notice.id];
    if (store == null ||
        fresh == null ||
        fresh.other.id != pair.other.id ||
        fresh.posted != pair.posted ||
        fresh.notice.wallet != pair.notice.wallet ||
        fresh.other.wallet != pair.other.wallet ||
        fresh.notice.amount != pair.notice.amount ||
        fresh.notice.kind != pair.notice.kind) {
      return;
    }
    final a = fresh.notice, b = fresh.other;
    final expense = a.kind == 'expense' ? a : b;
    final income = a.kind == 'income' ? a : b;
    final tx = (fresh.posted ? b : expense).draft.copyWith(
      kind: 'transfer',
      accountId: expense.wallet,
      toAccountId: income.wallet,
      note: 'Transfer · ${expense.source} → ${income.source}',
    );
    if (fresh.posted) {
      await store.updateTransaction(tx);
    } else {
      await store.addTransaction(tx);
    }
    await channel.invokeMethod<void>('finish', a.id);
    if (!fresh.posted) await channel.invokeMethod<void>('finish', b.id);
    await _read();
  });

  Future<void> _read() async {
    final store = _store;
    if (store == null || AutoBackup.recovery.blocksBackup) return;
    final data = (await channel.invokeMapMethod<String, dynamic>('read'))!;
    granted = data['granted'] as bool;
    sources = Map<String, String?>.from(data['sources'] as Map);
    final entries = (jsonDecode(data['entries'] as String) as List)
        .cast<Map<String, dynamic>>()
        .map(MoneyNotice.fromJson)
        .toList();
    final ledger = entries.isEmpty
        ? <MoneyTransaction>[]
        : List<MoneyTransaction>.of(await store.allTransactions());
    final next = <PendingNotice>[];
    final pairs = granted
        ? transferMatches(
            entries,
            ledger,
            sources,
            store.activeAccounts.map((a) => a.id).toSet(),
          )
        : <String, TransferMatch>{};
    MerchantHistory? history;
    final additions = <MoneyTransaction>[];
    final acknowledged = <String>{};
    final activeWallets = store.activeAccounts.map((a) => a.id).toSet();
    final savedIds = ledger.map((tx) => tx.id).toSet();
    for (final item in entries) {
      if (_store != store) return;
      if (!savedIds.contains(item.id)) {
        final active = activeWallets.contains(item.wallet);
        final duplicate = ledger.any(item.resembles);
        final reason = switch (item) {
          _ when pairs.containsKey(item.id) =>
            'Kemungkinan transfer antardompet',
          _ when duplicate => 'Nominal serupa sudah tercatat',
          _ when item.source == 'Gmail' => 'Cek pengirim dan dompet',
          _ when !active || sources[item.source] != item.wallet =>
            'Pilih dompet',
          _ when item.review || !granted => 'Cek jenis transaksi',
          _ => null,
        };
        if (reason != null) {
          // A duplicate stays a draft even if its counterpart is later deleted.
          if (!item.review) await channel.invokeMethod<void>('review', item.id);
          next.add((notice: item, reason: reason));
          continue;
        }
        final key = item.merchantKey;
        final category = key == null
            ? null
            : (history ??= MerchantHistory(
                ledger,
                store.expenseCategories,
              )).forNotice(key);
        final saved = item.draft.copyWith(
          categoryId: category,
          autoImported: true,
        );
        additions.add(saved);
        savedIds.add(saved.id);
        ledger.add(saved);
      }
      acknowledged.add(item.id);
    }
    if (_store != store || AutoBackup.recovery.blocksBackup) return;
    if (additions.isNotEmpty) await store.addImports(additions);
    for (final id in acknowledged) {
      await channel.invokeMethod<void>('finish', id);
    }
    if (additions.isNotEmpty && _store == store) {
      imported.value = additions.last;
    }
    matches = pairs;
    pending = next.reversed.toList();
  }
}
