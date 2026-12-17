import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/visit.dart';

class VisitRepository {
  VisitRepository(this.database);

  final AppDatabase database;

  Future<void> saveVisit(Visit visit) async {
    final db = await database.database;
    await db.insert(
      'visits',
      visit.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Visit?> getVisit(String id) async {
    final db = await database.database;
    final rows = await db.query(
      'visits',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return Visit.fromMap(rows.first);
  }

  Future<List<Visit>> getVisits() async {
    final db = await database.database;
    final rows = await db.query('visits', orderBy: 'visited_at DESC');
    return rows.map(Visit.fromMap).toList();
  }

  Future<List<Visit>> getTodaysVisits([DateTime? now]) async {
    final localNow = now ?? DateTime.now();
    final startOfDay = DateTime(localNow.year, localNow.month, localNow.day);
    final startOfTomorrow = startOfDay.add(const Duration(days: 1));

    final db = await database.database;
    final rows = await db.query(
      'visits',
      where: 'visited_at >= ? AND visited_at < ?',
      whereArgs: [startOfDay.toIso8601String(), startOfTomorrow.toIso8601String()],
      orderBy: 'visited_at DESC',
    );

    return rows.map(Visit.fromMap).toList();
  }

  Future<List<Visit>> getVisitsBySyncStatus(SyncStatus status) async {
    final db = await database.database;
    final rows = await db.query(
      'visits',
      where: 'sync_status = ?',
      whereArgs: [status.name],
      orderBy: 'visited_at DESC',
    );

    return rows.map(Visit.fromMap).toList();
  }

  Future<void> updateVisitStatus(
    String id,
    SyncStatus status, {
    int? attemptCount,
    DateTime? syncedAt,
  }) async {
    final db = await database.database;
    final values = <String, Object?>{
      'sync_status': status.name,
      'synced_at': status == SyncStatus.synced
          ? (syncedAt ?? DateTime.now()).toIso8601String()
          : null,
    };

    if (attemptCount != null) {
      values['attempt_count'] = attemptCount;
    }

    await db.update(
      'visits',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> resetSyncingVisitsToPending() async {
    final db = await database.database;
    await db.update(
      'visits',
      {
        'sync_status': SyncStatus.pending.name,
        'synced_at': null,
      },
      where: 'sync_status = ?',
      whereArgs: [SyncStatus.syncing.name],
    );
  }

  Future<void> deleteVisit(String id) async {
    final db = await database.database;
    await db.delete(
      'visits',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
