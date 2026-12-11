part of 'sync_engine.dart';

/// Checklist items: field-level reconcile with cross-id canonical deduplication.
extension _ChecklistSyncHandler on _SyncPass {
  Future<void> deleteChecklistItems() async {
    // 1.4 Soft-deleted Checklist Items strictly filtered by user_id
    final deletedItems = (await _dbHelper.getDeletedChecklistItems(userId: uid))
        .where((i) => writable(i.tripId))
        .toList();
    for (final di in deletedItems) {
      final dKey =
          CanonicalPackingCatalog.resolveCanonicalKey(di.name) ??
          CanonicalPackingCatalog.normalize(di.name);
      deletedCanonicalMap['${di.tripId ?? ""}:::$dKey'] = di;
    }

    if (deletedItems.isNotEmpty) {
      final itemDocs = await Future.wait(
        deletedItems.map((item) async {
          try {
            return await firestore
                .collection('checklist_items')
                .doc(item.id)
                .get();
          } catch (e) {
            debugPrint('[SyncEngine] fetch deleted item notice: $e');
            return null;
          }
        }),
      );
      for (var i = 0; i < deletedItems.length; i++) {
        final item = deletedItems[i];
        final doc = itemDocs[i];
        if (doc != null && doc.exists && doc.data() != null) {
          try {
            final remoteItem = PackingItem.fromJson(doc.data()!);
            if (remoteItem.updatedAt.isAfter(item.updatedAt)) {
              itemsToUpsertLocal.add(remoteItem);
              processedItems++;
              continue;
            }
          } catch (e) {
            debugPrint('[SyncEngine] parse remote item notice: $e');
          }
          batch.delete(firestore.collection('checklist_items').doc(item.id));
          await queueBatchOp(item.tripId);
        }
        itemIdsToHardDelete.add(item.id);
        processedItems++;
      }
    }
  }

  Future<void> reconcileChecklist() async {
    // 2.4 Checklist Items (field-level, with Cross-ID Canonical Deduplication)
    await _dbHelper.deduplicateChecklistItems(userId: uid);
    final itemBases = await _dbHelper.getSyncBases('checklist_items');
    final remoteItemsMap = <String, PackingItem>{};
    final remoteItemJson = <String, Map<String, dynamic>>{};
    try {
      collect(
        remoteItemJson,
        await pull(
          ['checklist_items:owner'],
          firestore
              .collection('checklist_items')
              .where('user_id', isEqualTo: uid),
        ),
        (d) => PackingItem.fromJson(d).toJson(),
        itemIdsToHardDelete,
      );
    } catch (e) {
      debugPrint('[SyncEngine] Checklist pull notice: $e');
    }
    for (final entry in remoteItemJson.entries) {
      if (entry.value['is_deleted'] != 1) {
        remoteItemsMap[entry.key] = PackingItem.fromJson(entry.value);
      }
    }

    final localItems = await _dbHelper.getChecklistItems(
      userId: uid,
      includeDeleted: false,
    );
    final localItemsMap = <String, PackingItem>{
      for (final i in localItems) i.id: i,
    };

    // Map local items by canonical key for cross-id deduplication
    final localCanonicalMap = <String, PackingItem>{};
    for (final i in localItems) {
      final key =
          CanonicalPackingCatalog.resolveCanonicalKey(i.name) ??
          CanonicalPackingCatalog.normalize(i.name);
      localCanonicalMap['${i.tripId ?? ""}:::$key'] = i;
    }

    // Remote items deduplication against duplicate Firestore documents
    final remoteGroups = <String, List<PackingItem>>{};
    for (final rItem in remoteItemsMap.values) {
      final rKey =
          CanonicalPackingCatalog.resolveCanonicalKey(rItem.name) ??
          CanonicalPackingCatalog.normalize(rItem.name);
      final groupKey = '${rItem.tripId ?? ""}:::$rKey';

      // Check if this item was deleted locally
      final deletedMatch = deletedCanonicalMap[groupKey];
      if (deletedMatch != null &&
          !rItem.updatedAt.isAfter(deletedMatch.updatedAt) &&
          writable(rItem.tripId)) {
        // User deleted this canonical item locally and remote is not newer!
        // Purge duplicate remote doc from Firestore and skip upsert
        batch.delete(firestore.collection('checklist_items').doc(rItem.id));
        await queueBatchOp(rItem.tripId);
        continue;
      }

      remoteGroups.putIfAbsent(groupKey, () => []).add(rItem);
    }

    final sanitizedRemoteMap = <String, PackingItem>{};
    for (final entry in remoteGroups.entries) {
      final group = entry.value;
      if (group.length > 1 && writable(group.first.tripId)) {
        group.sort((a, b) {
          if (a.isPacked != b.isPacked) return a.isPacked ? -1 : 1;
          final aDet = a.id.startsWith('default_') || a.id.startsWith('tpl_');
          final bDet = b.id.startsWith('default_') || b.id.startsWith('tpl_');
          if (aDet != bDet) return aDet ? -1 : 1;
          return b.updatedAt.compareTo(a.updatedAt);
        });
        // Delete remote duplicate docs from Firestore
        for (var i = 1; i < group.length; i++) {
          batch.delete(
            firestore.collection('checklist_items').doc(group[i].id),
          );
          await queueBatchOp(group[i].tripId);
        }
      }
      sanitizedRemoteMap[group.first.id] = group.first;
    }

    for (final localItem in localItems) {
      final remoteItem = sanitizedRemoteMap[localItem.id];
      if (remoteItem == null) {
        final isCleared = PreferencesService.instance.hasClearedChecklist(
          uid: uid,
        );
        if (isCleared && localItem.id.startsWith('default_')) {
          itemIdsToHardDelete.add(localItem.id);
          continue;
        }
      }
      final stored = await syncRecord(
        'checklist_items',
        localItem.id,
        local: localItem.copyWith(userId: uid).toJson(),
        // A remote soft-delete still merges in (it is filtered out of the dedup groups).
        remote:
            (remoteItem != null ||
                remoteItemJson[localItem.id]?['is_deleted'] == 1)
            ? remoteItemJson[localItem.id]
            : null,
        base: itemBases[localItem.id],
        canPush: writable(localItem.tripId),
      );
      if (stored != null) {
        itemsToUpsertLocal.add(PackingItem.fromJson(stored));
      }
    }

    for (final entry in sanitizedRemoteMap.entries) {
      if (itemIdsToHardDelete.contains(entry.key)) continue;
      if (!localItemsMap.containsKey(entry.key)) {
        final rItem = entry.value;
        final rKey =
            CanonicalPackingCatalog.resolveCanonicalKey(rItem.name) ??
            CanonicalPackingCatalog.normalize(rItem.name);
        final groupKey = '${rItem.tripId ?? ""}:::$rKey';

        final deletedMatch = deletedCanonicalMap[groupKey];
        if (deletedMatch != null &&
            !rItem.updatedAt.isAfter(deletedMatch.updatedAt) &&
            writable(rItem.tripId)) {
          batch.delete(firestore.collection('checklist_items').doc(rItem.id));
          await queueBatchOp(rItem.tripId);
          continue;
        }

        if (localCanonicalMap.containsKey(groupKey) && writable(rItem.tripId)) {
          // Duplicate item with different ID between remote and local!
          // Prefer packed state and delete legacy remote doc from Firestore
          final matchingLocal = localCanonicalMap[groupKey]!;
          if (rItem.isPacked && !matchingLocal.isPacked) {
            final updatedLocal = matchingLocal.copyWith(
              isPacked: true,
              updatedAt: DateTime.now(),
            );
            itemsToUpsertLocal.add(updatedLocal);
            await syncRecord(
              'checklist_items',
              matchingLocal.id,
              local: updatedLocal.copyWith(userId: uid).toJson(),
              remote: null,
              base: itemBases[matchingLocal.id],
              canPush: true,
            );
          }
          batch.delete(firestore.collection('checklist_items').doc(rItem.id));
          await queueBatchOp(rItem.tripId);
        } else {
          final stored = await syncRecord(
            'checklist_items',
            rItem.id,
            local: null,
            remote: remoteItemJson[rItem.id],
            base: null,
            canPush: false,
          );
          if (stored != null) {
            itemsToUpsertLocal.add(PackingItem.fromJson(stored));
          }
        }
      }
    }
  }
}
