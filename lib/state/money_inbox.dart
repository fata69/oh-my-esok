import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../backup/auto_backup.dart';
import '../data/money_transaction.dart';
import '../data/task.dart';
import 'money_store.dart';

class MoneyNotice {
  MoneyNotice.fromJson(Map<String, dynamic> row)
    : id = row['id'] as String,
      source = row['source'] as String,
      wallet = row['wallet'] as String,
      amount = row['amount'] as int,
      kind = row['kind'] as String,
      at = DateTime.fromMillisecondsSinceEpoch(row['at'] as int),
      review = row['review'] as bool;

  final String id, source, wallet, kind;
  final int amount;
  final DateTime at;
  final bool review;

  MoneyTransaction get draft => MoneyTransaction(
    id: id,
    amount: amount,
    kind: kind,
    accountId: wallet,
    date: dateKey(at),
    time: at.toIso8601String().substring(11, 16),
    createdAt: at.millisecondsSinceEpoch,
    note: 'Notifikasi · $source',
  );

  bool resembles(MoneyTransaction tx) =>
      tx.amount.abs() == amount &&
      (tx.date == dateKey(at) ||
          (tx.createdAt - at.millisecondsSinceEpoch).abs() < 30 * 60000) &&
      (tx.kind == kind || tx.isTransfer || tx.id.startsWith('notice-'));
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
  Future<void> _tail = Future.value();

  void attach(MoneyStore store) {
    _store = store;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await refresh();
    });
    unawaited(refresh());
  }

  void detach() {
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
    sources = {for (final name in sources.keys) name: null};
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
    for (final item in entries) {
      if (_store != store) return;
      if (!ledger.any((tx) => tx.id == item.id)) {
        final active = store.activeAccounts.any((a) => a.id == item.wallet);
        final duplicate = ledger.any(item.resembles);
        final reason = switch (item) {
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
        await store.addTransaction(item.draft);
        ledger.add(item.draft);
      }
      await channel.invokeMethod<void>('finish', item.id);
    }
    pending = next.reversed.toList();
  }
}
