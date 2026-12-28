import 'package:sqflite/sqflite.dart';

import 'money_transaction.dart';

class MoneyTransactionDao {
  MoneyTransactionDao(this._db);

  final DatabaseExecutor _db;

  Future<List<MoneyTransaction>> between(String start, String end) async {
    final rows = await _db.query(
      'transactions',
      where: 'date BETWEEN ? AND ?',
      whereArgs: [start, end],
      orderBy: 'date DESC, created_at DESC',
    );
    return rows.map(MoneyTransaction.fromMap).toList();
  }

  Future<List<MoneyTransaction>> forDate(String date) async {
    final rows = await _db.query(
      'transactions',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'created_at DESC',
    );
    return rows.map(MoneyTransaction.fromMap).toList();
  }

  Future<List<MoneyTransaction>> all() async {
    final rows = await _db.query(
      'transactions',
      orderBy: 'date DESC, created_at DESC',
    );
    return rows.map(MoneyTransaction.fromMap).toList();
  }

  Future<MoneyTransaction?> byId(String id) async {
    final rows = await _db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MoneyTransaction.fromMap(rows.first);
  }

  Future<int> countAll() async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS c FROM transactions');
    return rows.first['c'] as int? ?? 0;
  }

  Future<void> insert(MoneyTransaction transaction) async {
    await _db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertImports(List<MoneyTransaction> rows) async {
    if (rows.isEmpty) return;
    final batch = _db.batch();
    for (final tx in rows) {
      // The same notice can survive an interrupted acknowledgement. Never
      // replace its existing row, especially if it was edited since import.
      batch.insert(
        'transactions',
        tx.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> update(MoneyTransaction transaction) async {
    await _db.update(
      'transactions',
      transaction.copyWith(autoImported: false).toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  // One conditional write protects edits and linked bills even if the undo
  // affordance was already on screen when the user changed the transaction.
  Future<bool> undoImport(String id) async {
    if (!id.startsWith('notice-')) return false;
    final count = await _db.delete(
      'transactions',
      where:
          "id = ? AND auto_import = 1 AND kind IN ('expense', 'income') "
          'AND NOT EXISTS (SELECT 1 FROM planned_bill_payments WHERE transaction_id = ?)',
      whereArgs: [id, id],
    );
    return count == 1;
  }

  Future<void> delete(String id) async {
    await _db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAll() async {
    await _db.delete('transactions');
  }
}
