part of 'database_helper.dart';

/// Visited countries of the world travel map (offline-first).
mixin _TravelMapDao {
  Future<Database> get database;
  String get _currentUserId;

  // ==========================================
  // TRAVEL MAP CRUD OPERATIONS (OFFLINE-FIRST)
  // ==========================================

  /// Inserts or updates a marked country in local SQLite
  Future<int> insertOrUpdateTravelMapCountry({
    required String code,
    required String status,
    String? userId,
    DateTime? visitedDate,
    String? notes,
    DateTime? updatedAt,
  }) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final now = updatedAt ?? DateTime.now();
    final row = <String, dynamic>{
      'code': code.toUpperCase().trim(),
      'user_id': effectiveUid,
      'status': status,
      'visited_date': visitedDate?.millisecondsSinceEpoch,
      'notes': notes,
      'updated_at': now.millisecondsSinceEpoch,
      'is_deleted': 0,
    };

    return await db.insert(
      AppConstants.tableTravelMap,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes a marked country for a user from local SQLite
  Future<int> deleteTravelMapCountry(String code, {String? userId}) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.delete(
      AppConstants.tableTravelMap,
      where: 'user_id = ? AND code = ?',
      whereArgs: [effectiveUid, code.toUpperCase().trim()],
    );
  }

  /// Soft deletes a marked country for synchronization
  Future<int> softDeleteTravelMapCountry(String code, {String? userId}) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableTravelMap,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'user_id = ? AND code = ?',
      whereArgs: [effectiveUid, code.toUpperCase().trim()],
    );
  }

  /// Retrieves all marked countries for a user from local SQLite
  Future<List<Map<String, dynamic>>> getTravelMapCountries({
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    if (effectiveUid.isNotEmpty) {
      if (includeDeleted) {
        return await db.query(
          AppConstants.tableTravelMap,
          where: 'user_id = ?',
          whereArgs: [effectiveUid],
        );
      }
      return await db.query(
        AppConstants.tableTravelMap,
        where: 'user_id = ? AND is_deleted = 0',
        whereArgs: [effectiveUid],
      );
    }

    if (includeDeleted) {
      return await db.query(
        AppConstants.tableTravelMap,
        where: 'user_id = \'\' OR user_id IS NULL',
      );
    }
    return await db.query(
      AppConstants.tableTravelMap,
      where: '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0',
    );
  }
}
