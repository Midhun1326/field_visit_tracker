import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart' as sqflite;

class AppDatabase {
  AppDatabase({
    this.databaseName = 'field_visit_tracker.db',
    sqflite.DatabaseFactory? databaseFactory,
  }) : _databaseFactory = databaseFactory;

  final String databaseName;
  final sqflite.DatabaseFactory? _databaseFactory;
  sqflite.Database? _database;

  Future<sqflite.Database> get database async {
    if (_database != null) {
      return _database!;
    }

    final factory = _databaseFactory ?? sqflite.databaseFactory;
    final databasesPath = await factory.getDatabasesPath();
    final databasePath = path.join(databasesPath, databaseName);

    _database = await factory.openDatabase(
      databasePath,
      options: sqflite.OpenDatabaseOptions(
        version: 1,
        onCreate: (database, version) async {
          await database.execute('''
            CREATE TABLE visits (
              id TEXT PRIMARY KEY,
              shop_name TEXT NOT NULL,
              outcome TEXT NOT NULL,
              visited_at TEXT NOT NULL,
              note TEXT,
              sync_status TEXT NOT NULL,
              attempt_count INTEGER NOT NULL DEFAULT 0,
              synced_at TEXT
            )
          ''');
          await database.execute(
            'CREATE INDEX idx_visits_visited_at ON visits (visited_at)',
          );
        },
      ),
    );

    return _database!;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
