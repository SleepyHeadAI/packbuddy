part of 'sync_engine.dart';

/// Shared state of one full sync run: the open Firestore batch, the staged local writes of
/// every collection and the delta cursors. The collection handlers (`*_sync_handler.dart`) fill
/// it in the fixed order [SyncEngine._executeSync] calls them; [applyLocal] lands it in SQLite.
class _SyncPass {
  _SyncPass(
    this.engine,
    this.firestore, {
    required this.uid,
    required this.isFirebaseReady,
    required this.myEmail,
    required this.readOnlyTripIds,
    required this.stats,
  }) : batch = firestore.batch();

  final SyncEngine engine;
  final FirebaseFirestore firestore;
  final String uid;
  final bool isFirebaseReady;
  final String? myEmail;

  /// Viewer trips are read-only in firestore.rules: no write is ever queued for them, since a
  /// single rejected write fails the whole batch and would stall every later sync.
  final Set<String> readOnlyTripIds;
  final SyncRunStats stats;

  DatabaseHelper get _dbHelper => engine._dbHelper;
  FirebaseStorage? get _storageInstance => engine._storageInstance;

  int processedItems = 0;

  // Firestore WriteBatch: Queue all remote mutations into batches
  WriteBatch batch;
  int batchOpCount = 0;
  // D1: any failed batch means remote state is incomplete, so the delta cursors and
  // last_synced_at must not advance (the next sync re-reads and retries).
  bool batchCommitFailed = false;

  // Sync v2 bases (server JSON per record after this sync, see SyncMerge). A pushed record's
  // base only counts once its batch committed; all land in SQLite with the local upserts.
  final pendingBases = <(String, String), Map<String, dynamic>>{};
  final confirmedBases = <(String, String), Map<String, dynamic>>{};

  // K2: trips (or parent vault documents) the open batch writes under; see [batchFull].
  final batchTrips = <String>{};

  // Queue lists for local SQLite atomic transaction
  final tripIdsToHardDelete = <String>[];
  final tripsToUpsertLocal = <Trip>[];

  final expenseIdsToHardDelete = <String>[];
  final expensesToUpsertLocal = <Expense>[];

  final docIdsToHardDelete = <String>[];
  final docsToUpsertLocal = <Document>[];

  final itemIdsToHardDelete = <String>[];
  final itemsToUpsertLocal = <PackingItem>[];

  final itinIdsToHardDelete = <String>[];
  final itinToUpsertLocal = <ItineraryItem>[];

  final settlementIdsToHardDelete = <String>[];
  final settlementsToUpsertLocal = <Settlement>[];

  /// Checklist items deleted locally, by `tripId:::canonicalKey` (step 1 -> step 2 dedup).
  final deletedCanonicalMap = <String, PackingItem>{};

  /// Local trips at reconcile time; shared ones get live listeners after the sync.
  List<Trip> localTrips = const [];

  /// Collaborative trips whose records are read per trip (see [pullShared]).
  List<String> sharedTripIds = const [];

  /// #14: vault files whose upload was skipped for quota / size reasons.
  int quotaSkippedFiles = 0;
  final resolvedDocsToUpsert = <VaultDocument>[];

  bool writable(String? tripId) =>
      tripId == null || !readOnlyTripIds.contains(tripId);

  Future<void> commitPendingBatch() async {
    if (batchOpCount == 0) return;
    try {
      await batch.commit();
      confirmedBases.addAll(pendingBases);
    } catch (e, stack) {
      batchCommitFailed = true;
      debugPrint(
        '[SyncEngine] Batch commit FAILED (cursors will not advance): $e',
      );
      CrashReporter.recordNonFatal(
        e,
        stack,
        stage: 'sync_batch_commit',
        keys: {
          'sync_stage': 'batch_commit',
          'sync_batch_ops': batchOpCount,
          'sync_batch_trips': batchTrips.length,
        },
      );
    } finally {
      pendingBases.clear();
      batch = firestore.batch();
      batchOpCount = 0;
      batchTrips.clear();
    }
  }

  /// Call after adding a write to [batch]; [tripId] is the trip the rules check it against.
  Future<void> queueBatchOp([String? tripId]) async {
    batchOpCount++;
    if (tripId != null && tripId.isNotEmpty) batchTrips.add(tripId);
    if (SyncEngine.batchFull(batchOpCount, batchTrips.length)) {
      await commitPendingBatch();
    }
  }

  // Delta cursors: each query reads past the newest `server_updated_at` it saw last time, so
  // device clock skew can never hide a change. A query without a cursor (first sync, a newly
  // shared trip) reads everything once; cursors advance only when every batch committed.
  final newCursors = <String, int>{};
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> pull(
    List<String> cursorKeys,
    Query<Map<String, dynamic>> query,
  ) async {
    final known = [
      for (final key in cursorKeys)
        await _dbHelper.getLastSyncedAt(key: 'cursor:$key'),
    ];
    final since = known.any((c) => c == null || c <= 0)
        ? 0
        : known.whereType<int>().reduce(math.min);
    stats.queries++;
    QuerySnapshot<Map<String, dynamic>> snap;
    if (since > 0) {
      try {
        snap = await query
            .where(
              SyncMerge.serverStamp,
              isGreaterThan: Timestamp.fromMicrosecondsSinceEpoch(since),
            )
            .get();
      } catch (e) {
        debugPrint(
          '[SyncEngine] Delta query fallback to full read (index missing?): $e',
        );
        snap = await query.get();
      }
    } else {
      snap = await query.get();
    }
    stats.docsRead += snap.docs.length;
    // 1 marks "read in full once": documents without a stamp predate Sync v2 and are unchanged.
    var newest = math.max(since, 1);
    for (final doc in snap.docs) {
      final stamp = doc.data()[SyncMerge.serverStamp];
      if (stamp is Timestamp) {
        newest = math.max(newest, stamp.microsecondsSinceEpoch);
      }
    }
    for (var i = 0; i < cursorKeys.length; i++) {
      newCursors[cursorKeys[i]] = math.max(known[i] ?? 0, newest);
    }
    return snap.docs;
  }

  // Server documents of one collection as normalized model JSON, keyed by document id.
  // Soft-deleted ones stay in: a remote deletion merges into the local copy like any edit.
  void collect(
    Map<String, Map<String, dynamic>> into,
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    Map<String, dynamic> Function(Map<String, dynamic> data) normalize,
    List<String> hardDeleted,
  ) {
    for (final doc in docs) {
      if (hardDeleted.contains(doc.id)) continue;
      try {
        final data = Map<String, dynamic>.from(doc.data());
        final id = data['id']?.toString();
        data['id'] = (id != null && id.isNotEmpty) ? id : doc.id;
        into[doc.id] = normalize(data);
      } catch (e) {
        debugPrint(
          '[SyncEngine] ${doc.reference.parent.id} parsing notice: $e',
        );
      }
    }
  }

  // Field-level reconcile of one record. Returns the JSON to store locally, or null when the
  // local copy is already current. Writes go to the batch; the new base is staged with them.
  Future<Map<String, dynamic>?> syncRecord(
    String collection,
    String id, {
    required Map<String, dynamic>? local,
    required Map<String, dynamic>? remote,
    required Map<String, dynamic>? base,
    required bool canPush,
    Set<String> exclude = const {},
  }) async {
    if (local == null) {
      if (remote == null || remote['is_deleted'] == 1) return null;
      confirmedBases[(collection, id)] = remote;
      processedItems++;
      return remote;
    }
    var target = local;
    var reference = base;
    Map<String, dynamic>? toStore;
    if (remote != null) {
      final result = SyncMerge.merge(local: local, remote: remote, base: base);
      stats.conflicts += result.conflicts;
      target = result.merged;
      reference = remote;
      if (SyncMerge.differs(target, local)) toStore = target;
    } else if (base != null && !SyncMerge.differs(local, base)) {
      return null; // unchanged on both sides
    }
    final writes = canPush
        ? SyncMerge.writes(target, reference, exclude: exclude)
        : const <Map<String, Object?>>[];
    if (writes.isEmpty) {
      if (reference != null) confirmedBases[(collection, id)] = reference;
    } else {
      final docRef = firestore.collection(collection).doc(id);
      for (final write in writes) {
        batch.set(docRef, write, SetOptions(merge: true));
      }
      stats.writes += writes.length;
      // The server copy after these writes; excluded (owner-only) fields keep the server value.
      pendingBases[(collection, id)] = {
        ...target,
        for (final key in exclude)
          if (reference != null && reference.containsKey(key))
            key: reference[key],
      };
      batchOpCount += writes.length - 1;
      await queueBatchOp(
        collection == 'trips'
            ? id
            : (target['trip_id'] ?? reference?['trip_id']) as String?,
      );
    }
    if (toStore != null || writes.isNotEmpty) processedItems++;
    return toStore;
  }

  /// Trip-scoped records of shared trips, read per trip in `whereIn` chunks (not N+1).
  Future<void> pullShared(
    String collection,
    Map<String, Map<String, dynamic>> into,
    Map<String, dynamic> Function(Map<String, dynamic> data) normalize,
    List<String> hardDeleted,
  ) async {
    for (
      var i = 0;
      i < sharedTripIds.length;
      i += SyncEngine.whereInChunkSize
    ) {
      final chunk = sharedTripIds.sublist(
        i,
        math.min(i + SyncEngine.whereInChunkSize, sharedTripIds.length),
      );
      try {
        collect(
          into,
          await pull([
            for (final id in chunk) '$collection:trip:$id',
          ], firestore.collection(collection).where('trip_id', whereIn: chunk)),
          normalize,
          hardDeleted,
        );
      } catch (e) {
        debugPrint('[SyncEngine] Shared $collection pull notice: $e');
      }
    }
  }

  /// Lands the staged writes in SQLite atomically and advances the cursors (D1).
  Future<void> applyLocal(int syncStartTime) async {
    // Final sanity filtering: ensure no queued deleted IDs are in upsert lists!
    tripsToUpsertLocal.removeWhere((t) => tripIdsToHardDelete.contains(t.id));
    expensesToUpsertLocal.removeWhere(
      (e) => expenseIdsToHardDelete.contains(e.id),
    );
    resolvedDocsToUpsert.removeWhere((d) => docIdsToHardDelete.contains(d.id));
    itemsToUpsertLocal.removeWhere((i) => itemIdsToHardDelete.contains(i.id));

    // SQLite Transactions: Atomic update on local SQLite to avoid UI freezing
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      // 1. Execute queued local hard deletes
      for (final id in tripIdsToHardDelete) {
        await txn.delete(
          AppConstants.tableTrips,
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      for (final id in expenseIdsToHardDelete) {
        await txn.delete(
          AppConstants.tableExpenses,
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      for (final id in docIdsToHardDelete) {
        await txn.delete(
          AppConstants.tableDocuments,
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      for (final id in itemIdsToHardDelete) {
        await txn.delete(
          AppConstants.tableChecklistItems,
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      for (final id in itinIdsToHardDelete) {
        await txn.delete(
          AppConstants.tableItineraryItems,
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      for (final id in settlementIdsToHardDelete) {
        await txn.delete(
          AppConstants.tableSettlements,
          where: 'id = ?',
          whereArgs: [id],
        );
      }

      // 2. Execute queued local upserts (LWW remote wins & new remote items)
      for (final trip in tripsToUpsertLocal) {
        try {
          final effectiveTrip = trip.userId.isNotEmpty
              ? trip
              : trip.copyWith(userId: uid);
          await txn.insert(
            AppConstants.tableTrips,
            effectiveTrip.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } catch (e) {
          debugPrint('[SyncEngine] Local trip upsert error: $e');
        }
      }
      for (final expense in expensesToUpsertLocal) {
        try {
          final effectiveExpense = expense.userId.isNotEmpty
              ? expense
              : expense.copyWith(userId: uid);
          await txn.insert(
            AppConstants.tableExpenses,
            effectiveExpense.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } catch (e) {
          debugPrint('[SyncEngine] Local expense upsert error: $e');
        }
      }
      for (final doc in resolvedDocsToUpsert) {
        try {
          await txn.insert(
            AppConstants.tableDocuments,
            doc.copyWith(userId: uid).toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } catch (e) {
          debugPrint('[SyncEngine] Local document upsert error: $e');
        }
      }
      for (final item in itemsToUpsertLocal) {
        try {
          await txn.insert(
            AppConstants.tableChecklistItems,
            item.copyWith(userId: uid).toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } catch (e) {
          debugPrint('[SyncEngine] Local checklist item upsert error: $e');
        }
      }
      for (final item in itinToUpsertLocal) {
        try {
          final effectiveItem = item.userId.isNotEmpty
              ? item
              : item.copyWith(userId: uid);
          await txn.insert(
            AppConstants.tableItineraryItems,
            effectiveItem.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } catch (e) {
          debugPrint('[SyncEngine] Local itinerary upsert error: $e');
        }
      }

      for (final settlement in settlementsToUpsertLocal) {
        try {
          await txn.insert(
            AppConstants.tableSettlements,
            settlement.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } catch (e) {
          debugPrint('[SyncEngine] Local settlement upsert error: $e');
        }
      }

      // Deduplicate checklist items atomically in SQLite after sync upsert
      await _dbHelper.deduplicateChecklistItems(executor: txn, userId: uid);

      // 3. Sync v2 bases: atomic with the upserts above, dropped for hard-deleted records
      for (final entry in confirmedBases.entries) {
        await _dbHelper.setSyncBase(
          entry.key.$1,
          entry.key.$2,
          entry.value,
          executor: txn,
        );
      }
      for (final (collection, ids) in [
        ('trips', tripIdsToHardDelete),
        ('expenses', expenseIdsToHardDelete),
        ('documents', docIdsToHardDelete),
        ('checklist_items', itemIdsToHardDelete),
        ('itinerary_items', itinIdsToHardDelete),
        ('settlements', settlementIdsToHardDelete),
      ]) {
        for (final id in ids) {
          await _dbHelper.deleteSyncBase(collection, id, executor: txn);
        }
      }

      // 4. Advance the delta cursors and last_synced_at only when every batch committed (D1)
      if (!batchCommitFailed) {
        final syncedAt = DateTime.fromMillisecondsSinceEpoch(syncStartTime)
            .toIso8601String();
        for (final entry in {
          ...newCursors.map((k, v) => MapEntry('cursor:$k', v)),
          'sync_engine_last_synced_at': syncStartTime,
        }.entries) {
          await txn.insert(AppConstants.tableSyncMetadata, {
            'key': entry.key,
            'value': syncedAt,
            'last_synced_at': entry.value,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      } else {
        debugPrint(
          '[SyncEngine] Skipping cursor / last_synced_at update: at least one batch failed.',
        );
      }
    });
  }
}
