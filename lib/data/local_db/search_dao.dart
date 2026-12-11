part of 'database_helper.dart';

/// Global search across every local table.
mixin _SearchDao {
  Future<Database> get database;
  String get _currentUserId;
  Future<List<Trip>> getTrips({String? userId, bool includeDeleted = false});

  /// Multi-table unified search across Trips, Checklist Items, Vault Documents, Expenses and
  /// Itinerary activities
  Future<List<Map<String, dynamic>>> globalSearch({
    required String query,
    String? userId,
    int limit = 50,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final db = await database;
    final term = '%$trimmed%';
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final results = <Map<String, dynamic>>[];

    final bool hasUid = effectiveUid.isNotEmpty;

    // 1. Trips
    final tripWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (title LIKE ? OR destination LIKE ? OR notes LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (title LIKE ? OR destination LIKE ? OR notes LIKE ?)';
    final tripArgs = hasUid
        ? [effectiveUid, term, term, term]
        : [term, term, term];

    final trips = await db.query(
      AppConstants.tableTrips,
      columns: [
        'id',
        'title',
        'destination',
        'country_code',
        'start_date',
        'end_date',
        'transport_mode',
        'updated_at',
      ],
      where: tripWhere,
      whereArgs: tripArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in trips) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'trip';
      results.add(map);
    }

    // 2. Checklist Items
    final itemWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (name LIKE ? OR category LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (name LIKE ? OR category LIKE ?)';
    final itemArgs = hasUid ? [effectiveUid, term, term] : [term, term];

    final items = await db.query(
      AppConstants.tableChecklistItems,
      columns: [
        'id',
        'trip_id',
        'name',
        'category',
        'quantity',
        'is_packed',
        'tag',
        'updated_at',
      ],
      where: itemWhere,
      whereArgs: itemArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in items) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'packingItem';
      results.add(map);
    }

    // 3. Documents
    final docWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)';
    final docArgs = hasUid
        ? [effectiveUid, term, term, term]
        : [term, term, term];

    final docs = await db.query(
      AppConstants.tableDocuments,
      columns: [
        'id',
        'trip_id',
        'title',
        'category',
        'sub_category',
        'file_type',
        'local_image_path',
        'updated_at',
      ],
      where: docWhere,
      whereArgs: docArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in docs) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'document';
      results.add(map);
    }

    // 4. Expenses
    final expWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)';
    final expArgs = hasUid
        ? [effectiveUid, term, term, term]
        : [term, term, term];

    final expenses = await db.query(
      AppConstants.tableExpenses,
      columns: [
        'id',
        'trip_id',
        'title',
        'amount',
        'currency',
        'category',
        'date',
        'updated_at',
      ],
      where: expWhere,
      whereArgs: expArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in expenses) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'expense';
      results.add(map);
    }

    // 5. Itinerary activities: every member's activities of the trips this account can see
    // (owned or shared), never those of deleted trips.
    final visibleTripIds = (await getTrips(userId: userId))
        .map((t) => t.id)
        .toList();
    if (visibleTripIds.isNotEmpty) {
      final activities = await db.query(
        AppConstants.tableItineraryItems,
        columns: [
          'id',
          'trip_id',
          'title',
          'location',
          'date',
          'time',
          'day_number',
          'category',
          'updated_at',
        ],
        where:
            'trip_id IN (${List.filled(visibleTripIds.length, '?').join(',')}) AND is_deleted = 0 '
            'AND (title LIKE ? OR location LIKE ? OR description LIKE ?)',
        whereArgs: [...visibleTripIds, term, term, term],
        orderBy: 'updated_at DESC',
        limit: limit,
      );
      for (final row in activities) {
        results.add({...row, 'search_type': 'itinerary'});
      }
    }

    // Sort combined results by updated_at descending
    results.sort((a, b) {
      final aTime = (a['updated_at'] as num?)?.toInt() ?? 0;
      final bTime = (b['updated_at'] as num?)?.toInt() ?? 0;
      return bTime.compareTo(aTime);
    });

    return results;
  }
}
