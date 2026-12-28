import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/category.dart';
import '../data/money_transaction.dart';

final _invalid = RegExp(r"[^a-z0-9 &'’.-]|\d{4}");
final _separator = RegExp('[^a-z0-9]');
final _letters = RegExp('[a-z]');
final _hash = RegExp(r'^[0-9a-f]{64}$');
const _generic = {
  'makan',
  'kopi',
  'minum',
  'belanja',
  'bayar',
  'lainnya',
  'cash',
  'qris',
  'toko',
  'merchant',
  'saldo',
  'tagihan',
  'transfer',
  'tunai',
  'sarapan',
  'makanmalam',
  'makansiang',
};

String? merchantName(String? label) {
  final text = label?.trim().toLowerCase();
  if (text == null || text.length > 47 || _invalid.hasMatch(text)) return null;
  final key = text.replaceAll(_separator, '');
  if (key.length > 42 ||
      _generic.contains(key) ||
      _letters.allMatches(key).length < 3) {
    return null;
  }
  return key;
}

String? validMerchantKey(Object? key) =>
    key is String && _hash.hasMatch(key) ? key : null;

// Matches the Android parser. Only a digest crosses the notification bridge.
String merchantKey(String normalized) =>
    sha256.convert(utf8.encode('esok:merchant:v1:$normalized')).toString();

/// Exact matches only. A user correction supersedes older decisions and an
/// untouched automatic entry never teaches the next one.
class MerchantHistory {
  MerchantHistory(
    Iterable<MoneyTransaction> ledger,
    Iterable<MoneyCategory> categories,
  ) {
    final active = {
      for (final c in categories)
        if (!c.archived && c.kind == 'expense') c.id,
    };
    for (final tx in ledger) {
      if (!tx.isExpense || tx.autoImported || !active.contains(tx.categoryId)) {
        continue;
      }
      final name = merchantName(tx.note);
      if (name != null) _remember(_byName, name, tx);
      final key = validMerchantKey(tx.merchantKey);
      if (key != null) _remember(_byKey, key, tx);
    }
  }

  final _byName = <String, MoneyTransaction>{};
  final _byKey = <String, MoneyTransaction>{};
  bool _indexed = false;

  void _remember(
    Map<String, MoneyTransaction> map,
    String key,
    MoneyTransaction tx,
  ) {
    if (tx.createdAt > (map[key]?.createdAt ?? -1)) map[key] = tx;
  }

  String? forNote(String text) {
    final name = merchantName(text);
    if (name == null) return null;
    final manual = _byName[name];
    final notice = _byKey.isEmpty ? null : _byKey[merchantKey(name)];
    return (notice != null && notice.createdAt > (manual?.createdAt ?? -1)
            ? notice
            : manual)
        ?.categoryId;
  }

  String? forNotice(String key) {
    if (!_indexed) {
      _byName.forEach((name, tx) => _remember(_byKey, merchantKey(name), tx));
      _indexed = true;
    }
    return _byKey[key]?.categoryId;
  }
}
