import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/movements.dart';
import '../../models/stock_item.dart';
import 'app_database.dart';

class StockSnapshot<T> {
  StockSnapshot(List<T> records, this.syncedAt)
    : records = List<T>.unmodifiable(records);

  final List<T> records;
  final DateTime syncedAt;
}

class StockLocalDataSource {
  StockLocalDataSource(this._database);

  final AppDatabase _database;
  static const _table = 'stock_snapshots';

  Future<StockSnapshot<StockItem>?> readPastilles(String accountKey) =>
      _read(accountKey, 'pastilles', StockItem.fromJson);

  Future<StockSnapshot<Movement>?> readMovements(String accountKey) =>
      _read(accountKey, 'movements', Movement.fromJson);

  Future<void> savePastilles(
    String accountKey,
    StockSnapshot<StockItem> snapshot,
  ) => _replace(accountKey, 'pastilles', snapshot, (item) => item.toJson());

  Future<void> saveMovements(
    String accountKey,
    StockSnapshot<Movement> snapshot,
  ) => _replace(
    accountKey,
    'movements',
    snapshot,
    (movement) => movement.toJson(),
  );

  Future<StockSnapshot<T>?> _read<T>(
    String accountKey,
    String dataset,
    T Function(Map<String, dynamic>) decode,
  ) async {
    final database = await _database.connection;
    final rows = await database.query(
      _table,
      where: 'account_key = ? AND dataset = ?',
      whereArgs: [accountKey, dataset],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.single;
    final records = jsonDecode(row['records'] as String) as List;
    final syncedAt = DateTime.fromMillisecondsSinceEpoch(
      row['synced_at'] as int,
      isUtc: true,
    );
    return StockSnapshot(
      records.map((record) => decode(record as Map<String, dynamic>)).toList(),
      syncedAt,
    );
  }

  Future<void> _replace<T>(
    String accountKey,
    String dataset,
    StockSnapshot<T> snapshot,
    Map<String, dynamic> Function(T) encode,
  ) async {
    final records = jsonEncode(snapshot.records.map(encode).toList());
    final database = await _database.connection;
    await database.transaction((transaction) async {
      await transaction.insert(_table, {
        'account_key': accountKey,
        'dataset': dataset,
        'records': records,
        'synced_at': snapshot.syncedAt.millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
}
