part of 'sync_engine.dart';

/// Trips: soft-deleted push (step 1) and owner + collaborator reconcile (step 2).
extension _TripSyncHandler on _SyncPass {
  Future<void> deleteTrips() async {
    // 1.1 Soft-deleted Trips strictly filtered by user_id
    final deletedTrips = await _dbHelper.getDeletedTrips(userId: uid);
    if (deletedTrips.isNotEmpty) {
      final tripDocs = await Future.wait(
        deletedTrips.map((trip) async {
          try {
            return await firestore.collection('trips').doc(trip.id).get();
          } catch (e) {
            debugPrint('[SyncEngine] fetch deleted trip notice: $e');
            return null;
          }
        }),
      );
      for (var i = 0; i < deletedTrips.length; i++) {
        final trip = deletedTrips[i];
        final doc = tripDocs[i];
        if (doc != null && doc.exists && doc.data() != null) {
          try {
            final remoteTrip = Trip.fromJson(doc.data()!);
            if (remoteTrip.updatedAt.isAfter(trip.updatedAt)) {
              tripsToUpsertLocal.add(remoteTrip);
              processedItems++;
              continue;
            }
          } catch (e) {
            debugPrint('[SyncEngine] parse remote trip notice: $e');
          }
          batch.delete(firestore.collection('trips').doc(trip.id));
          await queueBatchOp(trip.id);
        }
        tripIdsToHardDelete.add(trip.id);
        processedItems++;
      }
    }
  }

  Future<void> reconcileTrips() async {
    // 2.1 Trips: owned (canonical `user_id`) + shared where the user is a collaborator
    final tripBases = await _dbHelper.getSyncBases('trips');
    final remoteTrips = <String, Map<String, dynamic>>{};
    Map<String, dynamic> tripFromDoc(Map<String, dynamic> d) =>
        Trip.fromJson(d).toJson();
    try {
      collect(
        remoteTrips,
        await pull([
          'trips:owner',
        ], firestore.collection('trips').where('user_id', isEqualTo: uid)),
        tripFromDoc,
        tripIdsToHardDelete,
      );
    } catch (e) {
      debugPrint('[SyncEngine] Trip pull notice: $e');
    }
    final userEmail = myEmail;
    for (final member in [
      uid,
      if (userEmail != null && userEmail.isNotEmpty) userEmail,
    ]) {
      try {
        collect(
          remoteTrips,
          await pull(
            ['trips:member:$member'],
            firestore
                .collection('trips')
                .where('collaborators', arrayContains: member),
          ),
          tripFromDoc,
          tripIdsToHardDelete,
        );
      } catch (e) {
        debugPrint('[SyncEngine] Shared trip pull notice: $e');
      }
    }

    localTrips = await _dbHelper.getTrips(userId: uid, includeDeleted: false);
    for (final localTrip in localTrips) {
      final stored = await syncRecord(
        'trips',
        localTrip.id,
        local: localTrip.toJson(),
        remote: remoteTrips.remove(localTrip.id),
        base: tripBases[localTrip.id],
        canPush: writable(localTrip.id),
        // Membership fields are owner-only in the rules; other members never send them.
        exclude: localTrip.isOwnedBy(uid)
            ? const {}
            : SyncMerge.ownerOnlyFields,
      );
      if (stored != null) tripsToUpsertLocal.add(Trip.fromJson(stored));
    }
    for (final entry in remoteTrips.entries) {
      final stored = await syncRecord(
        'trips',
        entry.key,
        local: null,
        remote: entry.value,
        base: null,
        canPush: false,
      );
      if (stored != null) tripsToUpsertLocal.add(Trip.fromJson(stored));
    }

    // Trip-scoped records of shared trips are read per trip (whereIn chunks of 30, not N+1);
    // each trip keeps its own cursor so a newly joined trip is read in full once.
    // Trips pulled just now count too, so a fresh device gets their records in its first sync.
    sharedTripIds = {
      for (final t in [...localTrips, ...tripsToUpsertLocal])
        if (t.isCollaborative && !t.isDeleted) t.id,
    }.toList();
  }
}
