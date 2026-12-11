part of 'sync_engine.dart';

/// Live listeners of one shared trip (K7 window): the trip document and its trip-scoped records,
/// merged into SQLite as snapshots arrive.
extension _SharedTripListener on SyncEngine {
  void _attachSharedTripListeners(String tripId) {
    if (_sharedTripSubscriptions.containsKey(tripId) ||
        _leavingTripIds.contains(tripId)) {
      return;
    }
    bool isFirebaseReady = false;
    try {
      isFirebaseReady = Firebase.apps.isNotEmpty;
    } catch (_) {}
    if (!isFirebaseReady && _firestoreInstance == null) return;
    final firestore = _firestoreInstance ?? FirebaseFirestore.instance;

    final subs = <StreamSubscription>[];

    // 1. Listen to shared trip document itself
    final tripSub = firestore
        .collection('trips')
        .doc(tripId)
        .snapshots()
        .listen(
          (snap) async {
            if (!snap.exists || snap.data() == null) return;
            try {
              final updatedTrip = Trip.fromJson(snap.data()!);
              final currentUid = _currentUid;
              if (updatedTrip.isDeleted) {
                await _dbHelper.hardDeleteTrip(tripId);
              } else {
                final localDeleted = await _dbHelper.getDeletedTrips();
                final isLocallyDeleted = localDeleted.any(
                  (d) =>
                      d.id == updatedTrip.id &&
                      !updatedTrip.updatedAt.isAfter(d.updatedAt),
                );
                if (!isLocallyDeleted) {
                  final local = await _dbHelper.getTripById(
                    tripId,
                    userId: currentUid,
                  );
                  await _dbHelper.insertTrip(
                    Trip.fromJson(
                      await _absorbRemote(
                        'trips',
                        updatedTrip.toJson(),
                        local?.toJson(),
                      ),
                    ),
                  );
                }
              }
              if (currentUid != null) {
                ref
                    ?.read(tripControllerProvider.notifier)
                    .loadTrips(userId: currentUid);
              }
            } catch (e) {
              debugPrint('[SyncEngine] Real-time trip update error: $e');
            }
          },
          onError: (e) {
            debugPrint('[SyncEngine] Trip snapshot error: $e');
            if (e is FirebaseException && e.code == 'permission-denied') {
              purgeIfRemovedFromSharedTrip(tripId);
            }
          },
        );
    subs.add(tripSub);

    // 2. Listen to checklist items for this trip
    final itemsSub = firestore
        .collection('checklist_items')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<PackingItem>? localDeleted;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                if (docChange.type == DocumentChangeType.removed) {
                  await _dbHelper.hardDeleteChecklistItem(docChange.doc.id);
                  changed = true;
                } else {
                  final item = PackingItem.fromJson(data);
                  if (item.isDeleted) {
                    await _dbHelper.hardDeleteChecklistItem(docChange.doc.id);
                  } else {
                    localDeleted ??= await _dbHelper.getDeletedChecklistItems();
                    final isLocallyDeleted = localDeleted.any(
                      (d) =>
                          d.id == item.id &&
                          !item.updatedAt.isAfter(d.updatedAt),
                    );
                    if (!isLocallyDeleted) {
                      final local = await _dbHelper.getChecklistItemById(
                        item.id,
                      );
                      await _dbHelper.insertChecklistItem(
                        PackingItem.fromJson(
                          await _absorbRemote(
                            'checklist_items',
                            item.toJson(),
                            local?.toJson(),
                          ),
                        ),
                      );
                    }
                  }
                  changed = true;
                }
              } catch (e) {
                debugPrint(
                  '[SyncEngine] Real-time checklist item sync error: $e',
                );
              }
            }
            if (changed) {
              final currentUid =
                  _authInstance?.currentUser?.uid ??
                  FirebaseAuth.instance.currentUser?.uid;
              if (currentUid != null) {
                ref
                    ?.read(checklistControllerProvider.notifier)
                    .loadItems(userId: currentUid);
              }
            }
          },
          onError: (e) =>
              debugPrint('[SyncEngine] Checklist snapshot error: $e'),
        );
    subs.add(itemsSub);

    // 3. Listen to expenses for this trip
    final expensesSub = firestore
        .collection('expenses')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<Expense>? localDeleted;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                if (docChange.type == DocumentChangeType.removed) {
                  await _dbHelper.hardDeleteExpense(docChange.doc.id);
                  changed = true;
                } else {
                  final exp = Expense.fromJson(data);
                  if (exp.isDeleted) {
                    await _dbHelper.hardDeleteExpense(docChange.doc.id);
                  } else {
                    localDeleted ??= await _dbHelper.getDeletedExpenses();
                    final isLocallyDeleted = localDeleted.any(
                      (d) =>
                          d.id == exp.id && !exp.updatedAt.isAfter(d.updatedAt),
                    );
                    if (!isLocallyDeleted) {
                      final local = await _dbHelper.getExpenseById(exp.id);
                      await _dbHelper.insertExpense(
                        Expense.fromJson(
                          await _absorbRemote(
                            'expenses',
                            exp.toJson(),
                            local?.toJson(),
                          ),
                        ),
                      );
                    }
                  }
                  changed = true;
                }
              } catch (e) {
                debugPrint('[SyncEngine] Real-time expense sync error: $e');
              }
            }
            if (changed) {
              try {
                ref
                    ?.read(expenseControllerProvider(tripId).notifier)
                    .loadExpenses();
              } catch (_) {}
            }
          },
          onError: (e) => debugPrint('[SyncEngine] Expense snapshot error: $e'),
        );
    subs.add(expensesSub);

    // 4. Listen to itinerary items for this shared trip
    final itinSub = firestore
        .collection('itinerary_items')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<Map<String, dynamic>>? localDeleted;
            List<Map<String, dynamic>>? localRows;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                if (docChange.type == DocumentChangeType.removed) {
                  await _dbHelper.hardDeleteItineraryItem(docChange.doc.id);
                  changed = true;
                } else {
                  data['id'] = docChange.doc.id;
                  final item = ItineraryItem.fromMap(data);
                  if (item.isDeleted) {
                    await _dbHelper.hardDeleteItineraryItem(docChange.doc.id);
                  } else {
                    localDeleted ??= await _dbHelper.getDeletedItineraryItems();
                    final isLocallyDeleted = localDeleted.any(
                      (d) =>
                          d['id'] == item.id &&
                          !item.updatedAt.isAfter(
                            DateTime.fromMillisecondsSinceEpoch(
                              (d['updated_at'] as num).toInt(),
                            ),
                          ),
                    );
                    if (!isLocallyDeleted) {
                      final local =
                          (localRows ??= await _dbHelper
                                  .getItineraryItemsByTrip(tripId))
                              .where((row) => row['id'] == item.id)
                              .map((row) => ItineraryItem.fromMap(row).toMap())
                              .firstOrNull;
                      await _dbHelper.insertItineraryItem(
                        await _absorbRemote(
                          'itinerary_items',
                          item.toMap(),
                          local,
                        ),
                      );
                    }
                  }
                  changed = true;
                }
              } catch (e) {
                debugPrint(
                  '[SyncEngine] Real-time itinerary item sync error: $e',
                );
              }
            }
            if (changed) {
              try {
                ref
                    ?.read(itineraryControllerFamily(tripId).notifier)
                    .loadItinerary();
              } catch (_) {}
            }
          },
          onError: (e) =>
              debugPrint('[SyncEngine] Itinerary snapshot error: $e'),
        );
    subs.add(itinSub);

    // 5. Listen to settlements ("mark as paid") for this shared trip (v17)
    final settlementSub = firestore
        .collection('settlements')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<Settlement>? localDeleted;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                final settlement = Settlement.fromMap({
                  ...data,
                  'id': docChange.doc.id,
                });
                if (docChange.type == DocumentChangeType.removed ||
                    settlement.isDeleted) {
                  await _dbHelper.hardDeleteSettlement(settlement.id);
                } else if (!(localDeleted ??= await _dbHelper
                        .getDeletedSettlements())
                    .any((d) => d.id == settlement.id)) {
                  await _dbHelper.upsertSettlement(
                    settlement,
                  ); // a pending local undo wins
                }
                changed = true;
              } catch (e) {
                debugPrint('[SyncEngine] Real-time settlement sync error: $e');
              }
            }
            if (changed) {
              try {
                ref
                    ?.read(expenseControllerProvider(tripId).notifier)
                    .loadExpenses();
              } catch (_) {}
            }
          },
          onError: (e) =>
              debugPrint('[SyncEngine] Settlement snapshot error: $e'),
        );
    subs.add(settlementSub);

    _sharedTripSubscriptions[tripId] = subs;
    debugPrint(
      '[SyncEngine] Started real-time live stream for shared trip $tripId',
    );
  }
}
