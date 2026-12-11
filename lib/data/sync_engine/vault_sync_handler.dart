part of 'sync_engine.dart';

/// Vault: document metadata to Firestore, encrypted file bytes to Storage (never Firestore, C4),
/// and restore of files missing on this device.
extension _VaultSyncHandler on _SyncPass {
  Future<void> deleteDocuments() async {
    // 1.3 Soft-deleted Documents strictly filtered by user_id
    final deletedDocs = await _dbHelper.getDeletedDocuments(userId: uid);
    if (deletedDocs.isNotEmpty) {
      final docSnaps = await Future.wait(
        deletedDocs.map((doc) async {
          try {
            return await firestore.collection('documents').doc(doc.id).get();
          } catch (e) {
            debugPrint('[SyncEngine] fetch deleted doc notice: $e');
            return null;
          }
        }),
      );
      for (var i = 0; i < deletedDocs.length; i++) {
        final doc = deletedDocs[i];
        final docSnap = docSnaps[i];
        if (docSnap != null && docSnap.exists && docSnap.data() != null) {
          try {
            final remoteDoc = Document.fromJson(docSnap.data()!);
            if (remoteDoc.updatedAt.isAfter(doc.updatedAt)) {
              docsToUpsertLocal.add(remoteDoc);
              processedItems++;
              continue;
            }
          } catch (e) {
            debugPrint('[SyncEngine] parse remote doc notice: $e');
          }
          // Delete any chunks subcollection in Firestore to keep database clean
          try {
            final chunksSnap = await firestore
                .collection('documents')
                .doc(doc.id)
                .collection('chunks')
                .get();
            for (final c in chunksSnap.docs) {
              batch.delete(c.reference);
              // Chunk rules read the parent document, which counts like a trip.
              await queueBatchOp('documents/${doc.id}');
            }
          } catch (_) {}

          // Delete binary file from Firebase Storage
          if (isFirebaseReady) {
            try {
              final storage = _storageInstance ?? FirebaseStorage.instance;
              final sp =
                  (doc.storagePath != null && doc.storagePath!.isNotEmpty)
                  ? doc.storagePath!
                  : 'users/$uid/vault/${doc.id}.bin';
              await storage.ref(sp).delete();
            } catch (_) {}
          }

          batch.delete(firestore.collection('documents').doc(doc.id));
          await queueBatchOp('documents/${doc.id}');
        }
        docIdsToHardDelete.add(doc.id);
        processedItems++;
      }
    }
  }

  Future<void> reconcileDocuments() async {
    // 2.3 Documents (private vault metadata; file bytes go to Storage, never Firestore)
    final docBases = await _dbHelper.getSyncBases('documents');
    final remoteDocs = <String, Map<String, dynamic>>{};
    try {
      collect(
        remoteDocs,
        await pull([
          'documents:owner',
        ], firestore.collection('documents').where('user_id', isEqualTo: uid)),
        (d) => Document.fromJson(d).toJson(),
        docIdsToHardDelete,
      );
    } catch (e) {
      debugPrint('[SyncEngine] Document pull notice: $e');
    }

    final localDocs = await _dbHelper.getDocuments(
      userId: uid,
      includeDeleted: false,
    );

    final isProUser = PreferencesService.instance.isProUser(uid: uid);
    int runningVaultBytes = await _dbHelper.getTotalVaultStorageBytes(
      userId: uid,
    );

    for (final localDoc in localDocs) {
      var docToPush = localDoc;
      // Upload to Firebase Storage with AES-256 binary encryption. If the upload can't happen
      // now, the document is left for the next sync: file bytes are never written to Firestore (C4).
      if ((docToPush.storagePath == null || docToPush.storagePath!.isEmpty) &&
          docToPush.localImagePath.isNotEmpty) {
        if (!isFirebaseReady) continue;
        try {
          final f = File(docToPush.localImagePath);
          // #10: async file IO so large vault files never block the UI thread (ANR).
          if (await f.exists()) {
            final bytes = await f.readAsBytes();
            final security = SecurityService.instance;
            // Files already in the current AES-GCM format (encrypted with this user's key at
            // add time) are uploaded as-is; legacy/plain files are (re-)encrypted once.
            final alreadyGcm = security.isGcmEncrypted(bytes);
            final plainSize = alreadyGcm
                ? bytes.length -
                      SecurityService.headerLength -
                      SecurityService.gcmNonceLength -
                      SecurityService.gcmTagLength
                : null;

            Uint8List? rawBytes;
            if (!alreadyGcm) {
              rawBytes = security.isEncrypted(bytes)
                  ? await security.decryptBytes(bytes, userId: docToPush.userId)
                  : bytes;
            }
            final fileSize = plainSize ?? rawBytes!.length;

            // #14: 10 MB single-file limit & cloud quota (50MB Free / 5GB Pro). Skip ONLY the
            // file upload; metadata is still pushed below and the UI gets a quota flag.
            if (fileSize > ProFeatureGate.kMaxSingleFileBytes ||
                !ProFeatureGate.canSyncToCloud(
                  isPro: isProUser,
                  totalCloudBytes: runningVaultBytes + fileSize,
                )) {
              debugPrint(
                '[SyncEngine] Cloud quota / file size limit reached for doc ${docToPush.id}. Skipping file upload only.',
              );
              quotaSkippedFiles++;
              throw const _QuotaSkip();
            }

            runningVaultBytes += fileSize;
            final encryptedBytes = alreadyGcm
                ? bytes
                : await security.encryptBytes(rawBytes!, userId: uid);
            final rawLength = fileSize;
            final ext = p
                .extension(docToPush.localImagePath)
                .replaceAll('.', '')
                .toLowerCase();
            final storagePath = 'users/$uid/vault/${docToPush.id}.bin';

            try {
              final storage = _storageInstance ?? FirebaseStorage.instance;
              await storage
                  .ref(storagePath)
                  .putData(
                    encryptedBytes,
                    SettableMetadata(contentType: 'application/octet-stream'),
                  );
            } catch (storageErr) {
              debugPrint(
                '[SyncEngine] Storage upload failed for ${docToPush.id}; retry on next sync: $storageErr',
              );
              runningVaultBytes -= rawLength;
              continue;
            }
            docToPush = docToPush.copyWith(
              storagePath: storagePath,
              fileSizeBytes: rawLength,
              fileExtension: ext.isNotEmpty
                  ? ext
                  : (docToPush.isPdf ? 'pdf' : 'jpg'),
              clearCloudData: true,
            );
            docsToUpsertLocal.add(docToPush);
          }
        } on _QuotaSkip {
          // Fall through: metadata push still happens (file stays local until space is available).
        } catch (e) {
          debugPrint(
            '[SyncEngine] Vault upload preparation failed for ${docToPush.id}; retry on next sync: $e',
          );
          continue;
        }
      }

      // Metadata only: any legacy plaintext payload is stripped (and cleared remotely, since
      // the field differs from the server copy).
      final stored = await syncRecord(
        'documents',
        docToPush.id,
        local: docToPush.copyWith(userId: uid, clearCloudData: true).toJson(),
        remote: remoteDocs.remove(docToPush.id),
        base: docBases[docToPush.id],
        canPush: true,
      );
      if (stored != null) docsToUpsertLocal.add(Document.fromJson(stored));
    }
    for (final entry in remoteDocs.entries) {
      final stored = await syncRecord(
        'documents',
        entry.key,
        local: null,
        remote: entry.value,
        base: null,
        canPush: false,
      );
      if (stored != null) docsToUpsertLocal.add(Document.fromJson(stored));
    }
  }

  Future<void> restoreVaultFiles() async {
    // Restore missing files for documents pulled from cloud vault
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final vaultDir = Directory(p.join(appDir.path, 'vault_docs'));
      if (!await vaultDir.exists()) {
        await vaultDir.create(recursive: true);
      }

      for (final doc in docsToUpsertLocal) {
        var updatedDoc = doc;
        final localFile = File(doc.filePath);
        final fileExists = await localFile.exists();

        if (!fileExists) {
          Uint8List? fileBytes;

          // 1. Prioritize restoring from Firebase Storage
          if (isFirebaseReady) {
            try {
              final storage = _storageInstance ?? FirebaseStorage.instance;
              final sp =
                  (doc.storagePath != null && doc.storagePath!.isNotEmpty)
                  ? doc.storagePath!
                  : 'users/${doc.userId}/vault/${doc.id}.bin';
              final data = await storage.ref(sp).getData();
              if (data != null && data.isNotEmpty) {
                fileBytes = SecurityService.instance.isEncrypted(data)
                    ? await SecurityService.instance.decryptBytes(
                        data,
                        userId: doc.userId,
                      )
                    : data;
              }
            } catch (e) {
              debugPrint(
                '[SyncEngine] Storage download notice, falling back to legacy chunks: $e',
              );
            }
          }

          // 2. Legacy fallback: cloudDataBase64
          if (fileBytes == null &&
              doc.cloudDataBase64 != null &&
              doc.cloudDataBase64!.isNotEmpty) {
            try {
              fileBytes = base64Decode(doc.cloudDataBase64!);
            } catch (_) {}
          } else if (fileBytes == null && doc.fileSizeBytes > 0) {
            // 3. Legacy fallback: chunks subcollection in Firestore
            try {
              QuerySnapshot<Map<String, dynamic>>? chunksSnap;
              try {
                chunksSnap = await firestore
                    .collection('documents')
                    .doc(doc.id)
                    .collection('chunks')
                    .orderBy('index')
                    .get();
              } catch (e) {
                debugPrint(
                  '[SyncEngine] ordered chunks query notice, trying unindexed get: $e',
                );
                chunksSnap = await firestore
                    .collection('documents')
                    .doc(doc.id)
                    .collection('chunks')
                    .get();
              }

              if (chunksSnap.docs.isNotEmpty) {
                final sortedDocs = chunksSnap.docs.toList()
                  ..sort((a, b) {
                    final idxA = (a.data()['index'] as num?)?.toInt() ?? 0;
                    final idxB = (b.data()['index'] as num?)?.toInt() ?? 0;
                    return idxA.compareTo(idxB);
                  });
                final buffer = StringBuffer();
                for (final c in sortedDocs) {
                  final piece = c.data()['chunk'] as String?;
                  if (piece != null && piece.isNotEmpty) buffer.write(piece);
                }
                final chunkedStr = buffer.toString().trim();
                if (chunkedStr.isNotEmpty) {
                  var cleanChunked = chunkedStr;
                  if (cleanChunked.contains(',')) {
                    cleanChunked = cleanChunked.split(',').last;
                  }
                  fileBytes = base64Decode(cleanChunked);
                }
              }
            } catch (e) {
              debugPrint('[SyncEngine] Error restoring chunked document: $e');
            }
          }

          if (fileBytes != null) {
            try {
              final ext =
                  doc.fileExtension ??
                  (doc.filePath.split('.').length > 1
                      ? doc.filePath.split('.').last
                      : 'bin');
              final restoredPath = p.join(
                vaultDir.path,
                '${doc.id}_restored.$ext',
              );
              final restoredFile = File(restoredPath);
              final encryptedBytes = await SecurityService.instance
                  .encryptBytes(fileBytes, userId: doc.userId);
              await restoredFile.writeAsBytes(encryptedBytes);

              String? migratedStoragePath = doc.storagePath;
              // Auto-migration: if document was recovered from legacy chunks/base64, migrate to Firebase Storage
              if ((migratedStoragePath == null ||
                      migratedStoragePath.isEmpty) &&
                  isFirebaseReady) {
                try {
                  final storage = _storageInstance ?? FirebaseStorage.instance;
                  final sp = 'users/${doc.userId}/vault/${doc.id}.bin';
                  await storage
                      .ref(sp)
                      .putData(
                        encryptedBytes,
                        SettableMetadata(
                          contentType: 'application/octet-stream',
                        ),
                      );
                  migratedStoragePath = sp;
                } catch (migErr) {
                  debugPrint(
                    '[SyncEngine] Auto-migration to Firebase Storage notice: $migErr',
                  );
                }
              }

              updatedDoc = doc.copyWith(
                filePath: restoredPath,
                storagePath: migratedStoragePath,
              );
            } catch (e) {
              debugPrint('[SyncEngine] Error writing restored file: $e');
            }
          }
        }
        resolvedDocsToUpsert.add(updatedDoc);
      }
    } catch (e) {
      debugPrint(
        '[SyncEngine] Error preparing vault directory for restore: $e',
      );
      resolvedDocsToUpsert.addAll(docsToUpsertLocal);
    }
  }
}
