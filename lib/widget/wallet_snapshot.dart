import 'dart:io';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../ui/wallet_print.dart';

import '../data/account_dao.dart';
import '../data/payday_dao.dart';
import '../data/task.dart';

/// Project unpaid occurrences in due order within each wallet. A linked
/// payment has already affected the ledger and must not be subtracted again.
List<Map<String, Object>> upcomingBills(
  PaydayPlan plan,
  Map<String, int> balances,
  DateTime today,
) {
  final active = {...balances};
  final paid = {for (final p in plan.payments) (p.billId, p.dueDate)};
  final first = dateKey(today);
  final end = dateKey(DateTime(today.year + 1, today.month, today.day + 1));
  final dates =
      [
        for (final bill in plan.bills)
          if (active.containsKey(bill.accountId))
            for (final due in bill.dueBefore(
              first,
              bill.date.compareTo(end) >= 0
                  ? dateKey(
                      DateTime.parse(bill.date).add(const Duration(days: 2)),
                    )
                  : end,
            ))
              if (!paid.contains((bill.id, due))) (bill: bill, date: due),
      ]..sort((a, b) {
        final day = a.date.compareTo(b.date);
        return day != 0 ? day : a.bill.id.compareTo(b.bill.id);
      });
  return [
    for (final entry in dates)
      {
        'id': entry.bill.id,
        'date': entry.date,
        'account': entry.bill.accountId,
        'name': entry.bill.name,
        'short':
            active.update(entry.bill.accountId, (v) => v - entry.bill.amount) <
            0,
      },
  ];
}

Future<Map<String, Object>> walletSnapshot(
  Database db,
  DateTime now,
  String? favorite,
  bool masked,
) => db.transaction((txn) async {
  final accounts = await AccountDao(txn).active();
  if (accounts.isEmpty) return <String, Object>{'bills': []};
  final wallet =
      accounts.where((a) => a.id == favorite).firstOrNull ?? accounts.first;
  final plan = await PaydayDao.readFrom(txn);
  final balances = {for (final a in accounts) a.id: a.openingBalance};
  final rows = await txn.rawQuery("""
    SELECT wallet, SUM(delta) AS change FROM (
      SELECT account_id AS wallet,
        CASE kind WHEN 'income' THEN amount WHEN 'adjustment' THEN amount
          WHEN 'transfer' THEN -amount WHEN 'expense' THEN -amount ELSE 0 END AS delta
      FROM transactions
      UNION ALL
      SELECT to_account_id, amount FROM transactions WHERE kind='transfer'
    ) GROUP BY wallet
  """);
  for (final row in rows) {
    final id = row['wallet'];
    if (id is String && balances.containsKey(id)) {
      balances[id] = balances[id]! + (row['change'] as int);
    }
  }
  final wallets = [
    for (final account in accounts)
      <String, Object>{
        'wallet': account.name,
        'walletId': account.id,
        'defaultDesign': WalletArt.of(account, null).name,
        if (!masked) 'balance': balances[account.id]!,
      },
  ];
  return <String, Object>{
    ...wallets.firstWhere((row) => row['walletId'] == wallet.id),
    'wallets': wallets,
    'bills': upcomingBills(plan, balances, now),
  };
});

/// Render each distinct finish at most once. User photos stay in the app.
Future<void> attachWalletPrints(
  Map<String, Object> snapshot,
  String? Function(String) selection,
) async {
  final wallets = snapshot['wallets'] as List<Map<String, Object>>?;
  if (wallets == null) return;
  final prints = <WalletArt, Map<String, Object>>{};
  for (final data in wallets) {
    final selected = selection(data['walletId'] as String);
    final art =
        WalletArt.fromSelection(selected) ??
        WalletArt.values.byName(data['defaultDesign'] as String);
    if (!prints.containsKey(art)) {
      final asset = <String, Object>{};
      await attachWidgetPrint(asset, art);
      prints[art] = asset;
    }
    data.addAll(prints[art]!);
    if (data['walletId'] == snapshot['walletId']) snapshot.addAll(prints[art]!);
  }
}

// Cache only the printed background. Never rasterize balances, user photos or
// account names into files shared with the Android widget host.
Future<void> attachWidgetPrint(
  Map<String, Object> data,
  WalletArt design,
) async {
  try {
    final dir = await getApplicationSupportDirectory();
    final name = 'wallet-print-1-${design.name}.png';
    final file = File('${dir.path}/$name');
    if (!await file.exists()) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)..scale(1.5);
      const size = ui.Size(340, 214);
      canvas.clipRRect(
        ui.RRect.fromRectAndRadius(
          ui.Offset.zero & size,
          const ui.Radius.circular(19),
        ),
      );
      WalletPrint(
        design,
        0,
        brightness: ui.Brightness.dark,
        longAmount: true,
      ).paint(canvas, size);
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(510, 321);
        try {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) return;
          final temp = await File('${file.path}.tmp')
              .writeAsBytes(png.buffer.asUint8List());
          await temp.rename(file.path);
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    }
    data['print'] = name;
    data['ink'] = design.ink.toARGB32();
  } on Exception {
    // Keep the native widget functional when disk space is low.
  }
}
