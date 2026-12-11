part of 'database_helper.dart';

/// Budget: expenses and settle-up records (v17).
mixin _BudgetDao {
  Future<Database> get database;
  String get _currentUserId;

  // ==========================================
  // EXPENSE CRUD OPERATIONS
  // ==========================================

  /// Inserts a new expense into SQLite strictly associating with userId
  Future<int> insertExpense(Expense expense, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (expense.userId.isNotEmpty ? expense.userId : _currentUserId);
    final expenseToSave = expense.userId == effectiveUserId
        ? expense
        : expense.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableExpenses,
      expenseToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves expenses. Can be filtered by tripId. Non-deleted by default.
  Future<List<Expense>> getExpenses({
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
      AppConstants.tableExpenses,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'date DESC',
    );
    return result.map((map) => Expense.fromMap(map)).toList();
  }

  /// Retrieves a single expense by ID
  Future<Expense?> getExpenseById(String id, {String? userId}) async {
    final db = await database;
    final maps = await db.query(
      AppConstants.tableExpenses,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return Expense.fromMap(maps.first);
    }
    return null;
  }

  /// Updates an existing expense
  Future<int> updateExpense(Expense expense, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (expense.userId.isNotEmpty ? expense.userId : _currentUserId);
    final updatedExpense = expense.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableExpenses,
      updatedExpense.toMap(),
      where: 'id = ?',
      whereArgs: [expense.id],
    );
  }

  /// Soft Delete: Marks expense as is_deleted = 1 and updates timestamp
  Future<int> deleteExpense(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted expense
  Future<int> restoreExpense(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard Delete: Permanently removes expense from SQLite (executed after cloud deletion)
  Future<int> hardDeleteExpense(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableExpenses,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Retrieves all expenses marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<Expense>> getDeletedExpenses({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableExpenses,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => Expense.fromMap(map)).toList();
  }

  /// Upsert an expense (insert or update)
  Future<void> upsertExpense(Expense expense, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (expense.userId.isNotEmpty ? expense.userId : _currentUserId);
    final expenseToSave = expense.userId == effectiveUserId
        ? expense
        : expense.copyWith(userId: effectiveUserId);
    await db.insert(
      AppConstants.tableExpenses,
      expenseToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ==========================================
  // SETTLEMENT OPERATIONS (v17)
  // ==========================================

  /// Inserts or replaces a settlement (local writes and remote pulls).
  Future<void> upsertSettlement(Settlement settlement) async {
    final db = await database;
    await db.insert(
      AppConstants.tableSettlements,
      settlement.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Settlements of one trip, or of every local trip when [tripId] is null (sync).
  Future<List<Settlement>> getSettlements({
    String? tripId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final conditions = [
      if (tripId != null) 'trip_id = ?',
      if (!includeDeleted) 'is_deleted = 0',
    ];
    final rows = await db.query(
      AppConstants.tableSettlements,
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: tripId != null ? [tripId] : null,
      orderBy: 'created_at DESC',
    );
    return rows.map(Settlement.fromMap).toList();
  }

  /// Undo of "mark as paid": soft delete, removed remotely by the next sync.
  Future<int> softDeleteSettlement(String id) async {
    final db = await database;
    return db.update(
      AppConstants.tableSettlements,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Settlement>> getDeletedSettlements() async {
    final db = await database;
    final rows = await db.query(
      AppConstants.tableSettlements,
      where: 'is_deleted = 1',
    );
    return rows.map(Settlement.fromMap).toList();
  }

  Future<int> hardDeleteSettlement(String id) async {
    final db = await database;
    return db.delete(
      AppConstants.tableSettlements,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
