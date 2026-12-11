part of 'database_helper.dart';

/// Vault document metadata (file bytes live encrypted on disk / in Storage).
mixin _VaultDao {
  Future<Database> get database;
  String get _currentUserId;

  // ==========================================
  // DOCUMENT VAULT CRUD OPERATIONS
  // ==========================================

  /// Inserts a new document into SQLite strictly associating with userId
  Future<int> insertDocument(Document document, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (document.userId.isNotEmpty ? document.userId : _currentUserId);
    final docToSave = document.userId == effectiveUserId
        ? document
        : document.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableDocuments,
      docToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves documents. By default only active (non-deleted) documents are returned.
  Future<List<Document>> getDocuments({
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
      AppConstants.tableDocuments,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'created_at DESC',
    );
    return result.map((map) => Document.fromMap(map)).toList();
  }

  /// Computes the total storage size in bytes of active documents for a given user
  Future<int> getTotalVaultStorageBytes({String? userId}) async {
    final docs = await getDocuments(userId: userId, includeDeleted: false);
    var total = 0;
    for (final doc in docs) {
      total += doc.fileSizeBytes;
    }
    return total;
  }

  /// Retrieves a single document by ID
  Future<Document?> getDocumentById(String id, {String? userId}) async {
    final db = await database;
    final maps = await db.query(
      AppConstants.tableDocuments,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return Document.fromMap(maps.first);
    }
    return null;
  }

  /// Updates an existing document
  Future<int> updateDocument(Document document, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (document.userId.isNotEmpty ? document.userId : _currentUserId);
    final updatedDoc = document.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableDocuments,
      updatedDoc.toMap(),
      where: 'id = ?',
      whereArgs: [document.id],
    );
  }

  /// Soft Delete: Marks document as is_deleted = 1 and updates timestamp
  Future<int> deleteDocument(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableDocuments,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted document
  Future<int> restoreDocument(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableDocuments,
      {'is_deleted': 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard Delete: Permanently removes document from SQLite (executed after cloud deletion)
  Future<int> hardDeleteDocument(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableDocuments,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Retrieves all documents marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<Document>> getDeletedDocuments({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableDocuments,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => Document.fromMap(map)).toList();
  }
}
