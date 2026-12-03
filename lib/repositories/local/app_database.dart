import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({this._factory, this._filePath});

  final DatabaseFactory? _factory;
  final String? _filePath;
  Future<Database>? _connection;

  Future<Database> get connection =>
      _connection ??= _open().onError((Object error, StackTrace stackTrace) {
        _connection = null;
        Error.throwWithStackTrace(error, stackTrace);
      });

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    final filePath =
        _filePath ??
        path.join(await factory.getDatabasesPath(), 'istock_cache.db');
    return factory.openDatabase(
      filePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (database, _) => database.execute('''
          CREATE TABLE stock_snapshots (
            account_key TEXT NOT NULL,
            dataset TEXT NOT NULL,
            records TEXT NOT NULL,
            synced_at INTEGER NOT NULL,
            PRIMARY KEY (account_key, dataset)
          )
        '''),
      ),
    );
  }

  Future<void> close() async {
    final pending = _connection;
    _connection = null;
    if (pending != null) await (await pending).close();
  }
}
