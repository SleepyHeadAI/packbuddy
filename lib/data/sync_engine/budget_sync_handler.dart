part of 'sync_engine.dart';

/// Budget: expenses (owned + shared trips) and settle-up records (v17).
extension _BudgetSyncHandler on _SyncPass {
  Future<void> deleteExpenses() async {
    // 1.2 Soft-deleted Expenses strictly filtered by user_id
    final deletedExpenses = (await _dbHelper.getDeletedExpenses(userId: uid))
        .where((e) => writable(e.tripId))
        .toList();
    if (deletedExpenses.isNotEmpty) {
      final expenseDocs = await Future.wait(
        deletedExpenses.map((expense) async {
          try {
            return await firestore.collection('expenses').doc(expense.id).get();
          } catch (e) {
            debugPrint('[SyncEngine] fetch deleted expense notice: $e');
            return null;
          }
        }),
      );
      for (var i = 0; i < deletedExpenses.length; i++) {
        final expense = deletedExpenses[i];
        final doc = expenseDocs[i];
        if (doc != null && doc.exists && doc.data() != null) {
          try {
            final remoteExpense = Expense.fromJson(doc.data()!);
            if (remoteExpense.updatedAt.isAfter(expense.updatedAt)) {
              expensesToUpsertLocal.add(remoteExpense);
              processedItems++;
              continue;
            }
          } catch (e) {
            debugPrint('[SyncEngine] parse remote expense notice: $e');
          }
          batch.delete(firestore.collection('expenses').doc(expense.id));
          await queueBatchOp(expense.tripId);
        }
        expenseIdsToHardDelete.add(expense.id);
        processedItems++;
      }
    }
  }

  Future<void> deleteSettlements() async {
    // 1.6 Undone settlements ("mark as paid" undo): deleted remotely, then locally
    for (final settlement in await _dbHelper.getDeletedSettlements()) {
      if (writable(settlement.tripId)) {
        batch.delete(firestore.collection('settlements').doc(settlement.id));
        await queueBatchOp(settlement.tripId);
      }
      settlementIdsToHardDelete.add(settlement.id);
      processedItems++;
    }
  }

  Future<void> reconcileExpenses() async {
    // 2.2 Expenses (owned + every expense of shared trips)
    final expenseBases = await _dbHelper.getSyncBases('expenses');
    final remoteExpenses = <String, Map<String, dynamic>>{};
    Map<String, dynamic> expenseFromDoc(Map<String, dynamic> d) =>
        Expense.fromJson(d).toJson();
    try {
      collect(
        remoteExpenses,
        await pull([
          'expenses:owner',
        ], firestore.collection('expenses').where('user_id', isEqualTo: uid)),
        expenseFromDoc,
        expenseIdsToHardDelete,
      );
    } catch (e) {
      debugPrint('[SyncEngine] Expense pull notice: $e');
    }
    await pullShared(
      'expenses',
      remoteExpenses,
      expenseFromDoc,
      expenseIdsToHardDelete,
    );

    final localExpenses = await _dbHelper.getExpenses(
      userId: uid,
      includeDeleted: false,
    );
    for (final localExpense in localExpenses) {
      final stored = await syncRecord(
        'expenses',
        localExpense.id,
        local: localExpense.toJson(),
        remote: remoteExpenses.remove(localExpense.id),
        base: expenseBases[localExpense.id],
        canPush: writable(localExpense.tripId),
      );
      if (stored != null) expensesToUpsertLocal.add(Expense.fromJson(stored));
    }
    for (final entry in remoteExpenses.entries) {
      final stored = await syncRecord(
        'expenses',
        entry.key,
        local: null,
        remote: entry.value,
        base: null,
        canPush: false,
      );
      if (stored != null) expensesToUpsertLocal.add(Expense.fromJson(stored));
    }
  }

  Future<void> reconcileSettlements() async {
    // 2.6 Settlements of shared trips (v17). Records are immutable, so only presence and the
    // undo flag sync: pull new ones, apply remote undos, push the ones this user recorded.
    final settlementBases = await _dbHelper.getSyncBases('settlements');
    final remoteSettlements = <String, Map<String, dynamic>>{};
    await pullShared(
      'settlements',
      remoteSettlements,
      (d) => Settlement.fromMap(d).toJson(),
      settlementIdsToHardDelete,
    );
    final localSettlements = await _dbHelper.getSettlements();
    final localSettlementIds = localSettlements.map((e) => e.id).toSet();
    for (final settlement in localSettlements) {
      final remote = remoteSettlements[settlement.id];
      if (remote != null) {
        if (remote['is_deleted'] == 1) {
          settlementIdsToHardDelete.add(settlement.id);
        } else {
          confirmedBases[('settlements', settlement.id)] = remote;
        }
      } else if (!settlementBases.containsKey(settlement.id) &&
          settlement.userId == uid &&
          writable(settlement.tripId)) {
        await syncRecord(
          'settlements',
          settlement.id,
          local: settlement.toJson(),
          remote: null,
          base: null,
          canPush: true,
        );
      }
    }
    for (final entry in remoteSettlements.entries) {
      if (localSettlementIds.contains(entry.key) ||
          entry.value['is_deleted'] == 1) {
        continue;
      }
      settlementsToUpsertLocal.add(Settlement.fromMap(entry.value));
      confirmedBases[('settlements', entry.key)] = entry.value;
      processedItems++;
    }
  }
}
