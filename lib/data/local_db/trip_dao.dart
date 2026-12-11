part of 'database_helper.dart';

/// Trips (account isolation #16, soft delete) and their day-by-day itinerary items.
mixin _TripDao {
  Future<Database> get database;
  String get _currentUserId;
  String? get _currentUserEmail;

  // ==========================================
  // TRIP CRUD OPERATIONS
  // ==========================================

  /// Inserts a new trip into SQLite strictly associating with userId
  Future<int> insertTrip(Trip trip, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (trip.userId.isNotEmpty ? trip.userId : _currentUserId);
    final tripToSave = trip.userId == effectiveUserId
        ? trip
        : trip.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableTrips,
      tripToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Migrates all guest/offline data (where user_id is empty or null) to the given authenticated userId
  Future<void> migrateGuestDataToUser(String uid) async {
    if (uid.isEmpty) return;
    try {
      final db = await database;
      await db.transaction((txn) async {
        await txn.update(
          AppConstants.tableTrips,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableExpenses,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        // Purge dummy default seed items created under guest mode so they never contaminate user's account
        await txn.delete(
          AppConstants.tableChecklistItems,
          where: "(user_id = ? OR user_id IS NULL) AND id LIKE 'default_%'",
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableChecklistItems,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableDocuments,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableTravelMap,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
      });
    } catch (e) {
      debugPrint('[DatabaseHelper] migrateGuestDataToUser notice: $e');
    }
  }

  /// Retrieves trips. By default only active (non-deleted) trips are returned.
  Future<List<Trip>> getTrips({
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (effectiveUserId.isNotEmpty) {
      conditions.add(DatabaseHelper._tripOwnerOrShareCandidateSql);
      args.add(effectiveUserId);
    } else {
      conditions.add(DatabaseHelper._guestTripsSql);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    final result = await db.query(
      AppConstants.tableTrips,
      where: conditions.join(' AND '),
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'start_date DESC',
    );
    final trips = result.map((map) => Trip.fromMap(map)).toList();
    if (effectiveUserId.isEmpty) return trips;
    final email = _currentUserEmail;
    return trips
        .where(
          (t) =>
              DatabaseHelper.isTripVisibleTo(t, effectiveUserId, email: email),
        )
        .toList();
  }

  /// Retrieves a single trip by ID
  Future<Trip?> getTripById(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>['id = ?'];
    final args = <dynamic>[id];

    if (effectiveUserId.isNotEmpty) {
      conditions.add(DatabaseHelper._tripOwnerOrShareCandidateSql);
      args.add(effectiveUserId);
    } else {
      conditions.add(DatabaseHelper._guestTripsSql);
    }

    final maps = await db.query(
      AppConstants.tableTrips,
      where: conditions.join(' AND '),
      whereArgs: args,
    );
    if (maps.isEmpty) return null;
    final trip = Trip.fromMap(maps.first);
    if (effectiveUserId.isEmpty) return trip;
    return DatabaseHelper.isTripVisibleTo(
          trip,
          effectiveUserId,
          email: _currentUserEmail,
        )
        ? trip
        : null;
  }

  /// Updates an existing trip
  Future<int> updateTrip(Trip trip, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (trip.userId.isNotEmpty ? trip.userId : _currentUserId);
    final updatedTrip = trip.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableTrips,
      updatedTrip.toMap(),
      where: 'id = ?',
      whereArgs: [trip.id],
    );
  }

  /// Soft Delete: Marks trip as is_deleted = 1 and cascades soft-delete to associated expenses and checklist items
  Future<int> deleteTrip(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final now = DateTime.now().millisecondsSinceEpoch;

    final condition = effectiveUserId.isNotEmpty
        ? "trip_id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL) AND is_deleted = 0"
        : 'trip_id = ? AND is_deleted = 0';
    final args = effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id];

    // 1. Soft-delete associated expenses
    await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 1, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    // 2. Soft-delete associated checklist items
    await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 1, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    // 3. Soft-delete the trip itself
    return await db.update(
      AppConstants.tableTrips,
      {'is_deleted': 1, 'updated_at': now},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted trip and its child records
  Future<int> restoreTrip(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final now = DateTime.now().millisecondsSinceEpoch;

    final condition = effectiveUserId.isNotEmpty
        ? "trip_id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
        : 'trip_id = ?';
    final args = effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id];

    await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 0, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 0, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    return await db.update(
      AppConstants.tableTrips,
      {'is_deleted': 0, 'updated_at': now},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard Delete: Permanently removes trip from SQLite (executed after cloud deletion)
  Future<int> hardDeleteTrip(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableTrips,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Retrieves all trips marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<Trip>> getDeletedTrips({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableTrips,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => Trip.fromMap(map)).toList();
  }

  /// Upsert a trip (insert or update)
  Future<void> upsertTrip(Trip trip, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (trip.userId.isNotEmpty ? trip.userId : _currentUserId);
    final tripToSave = trip.userId == effectiveUserId
        ? trip
        : trip.copyWith(userId: effectiveUserId);
    await db.insert(
      AppConstants.tableTrips,
      tripToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ==========================================
  // ITINERARY CRUD OPERATIONS (DAY-BY-DAY)
  // ==========================================

  /// Inserts a new itinerary activity in local SQLite
  Future<int> insertItineraryItem(Map<String, dynamic> row) async {
    final db = await database;
    final rowCopy = Map<String, dynamic>.from(row);
    if (!rowCopy.containsKey('user_id') ||
        (rowCopy['user_id'] as String).isEmpty) {
      rowCopy['user_id'] = _currentUserId;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    rowCopy['created_at'] = rowCopy['created_at'] ?? now;
    rowCopy['updated_at'] = now;
    rowCopy['is_deleted'] = 0;

    // Filter to valid SQLite table columns to prevent unknown column exceptions
    const validColumns = {
      'id',
      'user_id',
      'trip_id',
      'day_number',
      'date',
      'time',
      'end_time',
      'title',
      'description',
      'location',
      'category',
      'cost',
      'currency',
      'is_completed',
      'created_at',
      'updated_at',
      'is_deleted',
      'created_by_name',
      'order_index',
    };
    rowCopy.removeWhere((key, _) => !validColumns.contains(key));

    return await db.insert(
      AppConstants.tableItineraryItems,
      rowCopy,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves itinerary activities for a trip, sorted by day_number, order_index, time, and created_at.
  /// Seamlessly returns all activities belonging to this trip so collaborative partners see all changes.
  Future<List<Map<String, dynamic>>> getItineraryItemsByTrip(
    String tripId, {
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    if (includeDeleted) {
      return await db.query(
        AppConstants.tableItineraryItems,
        where: 'trip_id = ?',
        whereArgs: [tripId],
        orderBy: 'day_number ASC, order_index ASC, time ASC, created_at ASC',
      );
    }
    return await db.query(
      AppConstants.tableItineraryItems,
      where: 'trip_id = ? AND is_deleted = 0',
      whereArgs: [tripId],
      orderBy: 'day_number ASC, order_index ASC, time ASC, created_at ASC',
    );
  }

  /// Retrieves soft-deleted itinerary activities for two-way cloud synchronization
  Future<List<Map<String, dynamic>>> getDeletedItineraryItems({
    String? userId,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    if (effectiveUserId.isNotEmpty) {
      return await db.query(
        AppConstants.tableItineraryItems,
        where: 'is_deleted = 1 AND (user_id = ? OR user_id = \'\')',
        whereArgs: [effectiveUserId],
        orderBy: 'updated_at DESC',
      );
    }
    return await db.query(
      AppConstants.tableItineraryItems,
      where: 'is_deleted = 1',
      orderBy: 'updated_at DESC',
    );
  }

  /// Retrieves all itinerary activities for a user or trip
  Future<List<Map<String, dynamic>>> getItineraryItems({
    String? tripId,
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (tripId != null && tripId.isNotEmpty) {
      conditions.add('trip_id = ?');
      args.add(tripId);
    } else if (userId != null && userId.isNotEmpty) {
      conditions.add('(user_id = ? OR user_id = \'\')');
      args.add(userId);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    return await db.query(
      AppConstants.tableItineraryItems,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'day_number ASC, order_index ASC, time ASC, created_at ASC',
    );
  }

  /// Updates an existing itinerary activity
  Future<int> updateItineraryItem(Map<String, dynamic> row) async {
    final db = await database;
    final rowCopy = Map<String, dynamic>.from(row);
    rowCopy['updated_at'] = DateTime.now().millisecondsSinceEpoch;
    final id = rowCopy['id'] as String;

    // Filter to valid SQLite table columns to prevent unknown column exceptions
    const validColumns = {
      'id',
      'user_id',
      'trip_id',
      'day_number',
      'date',
      'time',
      'end_time',
      'title',
      'description',
      'location',
      'category',
      'cost',
      'currency',
      'is_completed',
      'created_at',
      'updated_at',
      'is_deleted',
      'created_by_name',
      'order_index',
    };
    rowCopy.removeWhere((key, _) => !validColumns.contains(key));

    return await db.update(
      AppConstants.tableItineraryItems,
      rowCopy,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Toggles an itinerary activity's completed status
  Future<int> toggleItineraryItemCompletion(String id, bool isCompleted) async {
    final db = await database;
    return await db.update(
      AppConstants.tableItineraryItems,
      {
        'is_completed': isCompleted ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Soft deletes an itinerary activity
  Future<int> deleteItineraryItem(String id) async {
    final db = await database;
    return await db.update(
      AppConstants.tableItineraryItems,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Hard deletes an itinerary activity (permanent)
  Future<int> hardDeleteItineraryItem(String id) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableItineraryItems,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
