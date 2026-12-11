part of 'database_helper.dart';

/// Sync metadata: delta cursors, Sync v2 bases and the pending-changes (outbox) breakdown.
mixin _SyncQueueDao {
  Future<Database> get database;
  String get _currentUserId;

  /// Retrieves the last synced timestamp (in milliseconds since epoch) from SQLite
  Future<int?> getLastSyncedAt({
    String key = 'sync_engine_last_synced_at',
  }) async {
    final db = await database;
    final results = await db.query(
      AppConstants.tableSyncMetadata,
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (results.isNotEmpty) {
      return (results.first['last_synced_at'] as num?)?.toInt();
    }
    return null;
  }

  /// Sets or updates the last synced timestamp in SQLite
  Future<void> setLastSyncedAt(
    int timestamp, {
    String key = 'sync_engine_last_synced_at',
  }) async {
    final db = await database;
    await db.insert(AppConstants.tableSyncMetadata, {
      'key': key,
      'value': DateTime.fromMillisecondsSinceEpoch(timestamp).toIso8601String(),
      'last_synced_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Sync v2 bases (see SyncMerge): the server JSON of each record as of its last sync, kept in
  // sync_metadata under `base:<collection>:<id>` so no schema change is needed.
  static String _basePrefix(String collection) => 'base:$collection:';

  /// All bases of [collection], keyed by record id.
  Future<Map<String, Map<String, dynamic>>> getSyncBases(
    String collection,
  ) async {
    final db = await database;
    final prefix = _basePrefix(collection);
    final rows = await db.query(
      AppConstants.tableSyncMetadata,
      columns: ['key', 'value'],
      where: 'substr(key, 1, ?) = ?',
      whereArgs: [prefix.length, prefix],
    );
    return {
      for (final row in rows)
        (row['key'] as String).substring(prefix.length):
            jsonDecode(row['value'] as String) as Map<String, dynamic>,
    };
  }

  Future<Map<String, dynamic>?> getSyncBase(
    String collection,
    String id,
  ) async {
    final db = await database;
    final rows = await db.query(
      AppConstants.tableSyncMetadata,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['${_basePrefix(collection)}$id'],
      limit: 1,
    );
    return rows.isEmpty
        ? null
        : jsonDecode(rows.first['value'] as String) as Map<String, dynamic>;
  }

  Future<void> setSyncBase(
    String collection,
    String id,
    Map<String, dynamic> json, {
    DatabaseExecutor? executor,
  }) async {
    await (executor ?? await database).insert(AppConstants.tableSyncMetadata, {
      'key': '${_basePrefix(collection)}$id',
      'value': jsonEncode(json),
      'last_synced_at': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSyncBase(
    String collection,
    String id, {
    DatabaseExecutor? executor,
  }) async {
    await (executor ?? await database).delete(
      AppConstants.tableSyncMetadata,
      where: 'key = ?',
      whereArgs: ['${_basePrefix(collection)}$id'],
    );
  }

  /// Calculates count of local records that have been modified or created
  /// since the last successful cloud synchronization.
  Future<Map<String, int>> getPendingChangesBreakdown({String? userId}) async {
    final uid = userId ?? _currentUserId;
    if (uid.isEmpty) {
      return {
        'trips': 0,
        'checklist': 0,
        'expenses': 0,
        'documents': 0,
        'total': 0,
      };
    }

    final lastSynced = await getLastSyncedAt() ?? 0;
    final db = await database;

    final tripsCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableTrips} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final checklistCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableChecklistItems} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final expensesCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableExpenses} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final documentsCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableDocuments} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final itineraryCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableItineraryItems} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final total =
        tripsCount +
        checklistCount +
        expensesCount +
        documentsCount +
        itineraryCount;
    return {
      'trips': tripsCount,
      'checklist': checklistCount,
      'expenses': expensesCount,
      'documents': documentsCount,
      'itinerary': itineraryCount,
      'total': total,
    };
  }
}
