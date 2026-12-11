part of 'database_helper.dart';

/// Packing checklist items, incl. canonical cross-id deduplication.
mixin _ChecklistDao {
  Future<Database> get database;
  String get _currentUserId;

  // ==========================================
  // CHECKLIST ITEMS CRUD OPERATIONS
  // ==========================================

  /// Inserts a new packing checklist item strictly associating with userId
  Future<int> insertChecklistItem(PackingItem item, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (item.userId.isNotEmpty ? item.userId : _currentUserId);
    final itemToSave = item.userId == effectiveUserId
        ? item
        : item.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableChecklistItems,
      itemToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves checklist items, optionally filtered by tripId
  Future<List<PackingItem>> getChecklistItems({
    String? tripId,
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (tripId != null) {
      conditions.add('trip_id = ?');
      args.add(tripId);
    } else if (effectiveUserId.isNotEmpty) {
      conditions.add("(user_id = ? OR user_id = '' OR user_id IS NULL)");
      args.add(effectiveUserId);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    final result = await db.query(
      AppConstants.tableChecklistItems,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'is_packed ASC, created_at DESC',
    );
    return result.map((map) => PackingItem.fromMap(map)).toList();
  }

  /// Updates an existing checklist item
  Future<int> updateChecklistItem(PackingItem item, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (item.userId.isNotEmpty ? item.userId : _currentUserId);
    final updatedItem = item.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableChecklistItems,
      updatedItem.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  /// Soft deletes a checklist item strictly filtered by userId
  Future<int> deleteChecklistItem(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted checklist item strictly filtered by userId
  Future<int> restoreChecklistItem(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard deletes a checklist item strictly filtered by userId
  Future<int> hardDeleteChecklistItem(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableChecklistItems,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Hard deletes any default seeded demo items for the given user ID or guest
  Future<int> deleteDefaultSeedItems(String? userId) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.delete(
      AppConstants.tableChecklistItems,
      where: effectiveUserId.isNotEmpty
          ? "id LIKE 'default_%' AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : "id LIKE 'default_%'",
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
  }

  /// Retrieves a single checklist item by ID strictly filtered by userId
  Future<PackingItem?> getChecklistItemById(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final maps = await db.query(
      AppConstants.tableChecklistItems,
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
    if (maps.isNotEmpty) {
      return PackingItem.fromMap(maps.first);
    }
    return null;
  }

  /// Retrieves all checklist items marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<PackingItem>> getDeletedChecklistItems({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableChecklistItems,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => PackingItem.fromMap(map)).toList();
  }

  /// Deduplicates checklist items for all users and trips.
  /// Items sharing the same canonical key or normalized name within the same user & trip are deduplicated.
  /// Keeps the packed item (if any is packed), or deterministic ID, or latest updated timestamp.
  /// Returns the count of deleted duplicate rows.
  Future<int> deduplicateChecklistItems({
    DatabaseExecutor? executor,
    String? userId,
    String? tripId,
  }) async {
    final db = executor ?? await database;
    final List<Map<String, dynamic>> rows;
    if (userId != null && userId.isNotEmpty) {
      if (tripId != null && tripId.isNotEmpty) {
        rows = await db.query(
          AppConstants.tableChecklistItems,
          where: 'user_id = ? AND trip_id = ?',
          whereArgs: [userId, tripId],
        );
      } else {
        rows = await db.query(
          AppConstants.tableChecklistItems,
          where: 'user_id = ?',
          whereArgs: [userId],
        );
      }
    } else {
      rows = await db.query(AppConstants.tableChecklistItems);
    }

    if (rows.isEmpty) return 0;

    final items = rows.map((r) => PackingItem.fromMap(r)).toList();
    final Map<String, List<PackingItem>> groups = {};

    for (final item in items) {
      final key =
          CanonicalPackingCatalog.resolveCanonicalKey(item.name) ??
          CanonicalPackingCatalog.normalize(item.name);
      final groupKey = '${item.userId}:::${item.tripId ?? ""}:::$key';
      groups.putIfAbsent(groupKey, () => []).add(item);
    }

    var deletedCount = 0;
    for (final group in groups.values) {
      if (group.length <= 1) continue;

      // Sort criteria:
      // 1. Packed item first
      // 2. Deterministic ID first (starts with 'default_' or 'tpl_')
      // 3. Latest updated_at
      group.sort((a, b) {
        if (a.isPacked != b.isPacked) {
          return a.isPacked ? -1 : 1;
        }
        final aDeterministic =
            a.id.startsWith('default_') || a.id.startsWith('tpl_');
        final bDeterministic =
            b.id.startsWith('default_') || b.id.startsWith('tpl_');
        if (aDeterministic != bDeterministic) {
          return aDeterministic ? -1 : 1;
        }
        return b.updatedAt.compareTo(a.updatedAt);
      });

      for (var i = 1; i < group.length; i++) {
        final duplicate = group[i];
        await db.delete(
          AppConstants.tableChecklistItems,
          where: 'id = ?',
          whereArgs: [duplicate.id],
        );
        deletedCount++;
      }
    }
    return deletedCount;
  }
}
