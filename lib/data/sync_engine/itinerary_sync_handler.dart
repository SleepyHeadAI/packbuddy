part of 'sync_engine.dart';

/// Itinerary items (owned + every item of shared trips).
extension _ItinerarySyncHandler on _SyncPass {
  Future<void> deleteItineraryItems() async {
    // 1.5 Soft-deleted Itinerary Items
    final deletedItin = (await _dbHelper.getDeletedItineraryItems(userId: uid))
        .where((raw) => writable(raw['trip_id'] as String?))
        .toList();
    if (deletedItin.isNotEmpty) {
      for (final raw in deletedItin) {
        final id = raw['id'] as String;
        try {
          batch.delete(firestore.collection('itinerary_items').doc(id));
          await queueBatchOp(raw['trip_id'] as String?);
        } catch (_) {}
        itinIdsToHardDelete.add(id);
        processedItems++;
      }
    }
  }

  Future<void> reconcileItinerary() async {
    // 2.5 Itinerary Items (owned + every item of shared trips)
    final itinBases = await _dbHelper.getSyncBases('itinerary_items');
    final remoteItin = <String, Map<String, dynamic>>{};
    Map<String, dynamic> itinFromDoc(Map<String, dynamic> d) =>
        ItineraryItem.fromMap(d).toMap();
    try {
      collect(
        remoteItin,
        await pull(
          ['itinerary_items:owner'],
          firestore
              .collection('itinerary_items')
              .where('user_id', isEqualTo: uid),
        ),
        itinFromDoc,
        itinIdsToHardDelete,
      );
    } catch (e) {
      debugPrint('[SyncEngine] Itinerary pull notice: $e');
    }
    await pullShared(
      'itinerary_items',
      remoteItin,
      itinFromDoc,
      itinIdsToHardDelete,
    );

    final rawLocalItin = await _dbHelper.getItineraryItems(
      userId: uid,
      includeDeleted: false,
    );
    for (final localItem in rawLocalItin.map(ItineraryItem.fromMap)) {
      final stored = await syncRecord(
        'itinerary_items',
        localItem.id,
        local: localItem.toMap(),
        remote: remoteItin.remove(localItem.id),
        base: itinBases[localItem.id],
        canPush: writable(localItem.tripId),
      );
      if (stored != null) {
        itinToUpsertLocal.add(ItineraryItem.fromMap(stored));
      }
    }
    for (final entry in remoteItin.entries) {
      final stored = await syncRecord(
        'itinerary_items',
        entry.key,
        local: null,
        remote: entry.value,
        base: null,
        canPush: false,
      );
      if (stored != null) {
        itinToUpsertLocal.add(ItineraryItem.fromMap(stored));
      }
    }
  }
}
