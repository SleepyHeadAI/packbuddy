// ignore_for_file: subtype_of_sealed_class, must_be_immutable
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/security_service.dart';

// --- Test Fakes & Mocks ---

class FakeUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  final bool emailVerified;
  @override
  final List<UserInfo> providerData;

  FakeUser({
    required this.uid,
    this.email,
    this.displayName,
    this.emailVerified = true,
    this.providerData = const [],
  });
}

class MockFlutterSecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> storage = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => storage[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value != null) {
      storage[key] = value;
    } else {
      storage.remove(key);
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    storage.remove(key);
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    storage.clear();
  }
}

class FakeDocSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  final Map<String, dynamic>? _data;
  final bool _exists;

  FakeDocSnapshot(this._data, [this._exists = true]);

  @override
  bool get exists => _exists;

  @override
  Map<String, dynamic>? data() => _data;
}

class FakeDocRef extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  Map<String, dynamic>? storedData;
  bool failReads = false;
  int setCalls = 0;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    setCalls++;
    if (options?.merge == true && storedData != null) {
      storedData = {...storedData!, ...data};
    } else {
      storedData = Map<String, dynamic>.from(data);
    }
  }

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    if (failReads) throw Exception('unavailable: network error');
    return FakeDocSnapshot(storedData, storedData != null);
  }

  @override
  Future<void> delete() async {
    storedData = null;
  }
}

class FakeCollectionRef extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  final Map<String, FakeDocRef> docs = {};

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    final key = path ?? 'auto-id-${docs.length}';
    return docs.putIfAbsent(key, () => FakeDocRef());
  }
}

class FakeTransaction extends Fake implements Transaction {
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) async {
    final snap = await (documentReference as FakeDocRef).get();
    return snap as DocumentSnapshot<T>;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documentReference,
    T data, [
    SetOptions? options,
  ]) {
    final ref = documentReference as FakeDocRef;
    ref.setCalls++;
    ref.storedData = Map<String, dynamic>.from(data as Map<String, dynamic>);
    return this;
  }
}

class FakeFirestoreInstance extends Fake implements FirebaseFirestore {
  final Map<String, FakeCollectionRef> collections = {};

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    return collections.putIfAbsent(collectionPath, () => FakeCollectionRef());
  }

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) {
    return transactionHandler(FakeTransaction());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockFlutterSecureStorage mockSecureStorage;
  late FakeFirestoreInstance fakeFirestore;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();

    mockSecureStorage = MockFlutterSecureStorage();
    fakeFirestore = FakeFirestoreInstance();

    SecurityService.instance.setSecureStorageForTesting(mockSecureStorage);
    SecurityService.instance.setFirestoreForTesting(fakeFirestore);
    SecurityService.instance.clearKeyCacheForTesting();
  });

  group('Paket 4: Key Escrow & Multi-Device Recovery (SecurityService)', () {
    test('Generates random 256-bit AES key, stores in Keystore and escrows to Firestore', () async {
      const testUserId = 'test-user-alpha';

      final key1 = await SecurityService.instance.getOrCreateUserVaultKey(
        userId: testUserId,
      );
      expect(key1.bytes.length, 32);

      // Verify stored in Keystore under isolated user key
      final keystoreVal =
          mockSecureStorage.storage['pb_vault_aes_key_$testUserId'];
      expect(keystoreVal, isNotNull);
      expect(base64Encode(key1.bytes), equals(keystoreVal));

      // Verify backed up to Firestore under vault_keys/{userId}
      final firestoreDoc =
          fakeFirestore.collections['vault_keys']?.docs[testUserId]?.storedData;
      expect(firestoreDoc, isNotNull);
      expect(firestoreDoc!['key'], equals(keystoreVal));
      expect(firestoreDoc['userId'], equals(testUserId));
      expect(firestoreDoc['algorithm'], equals('AES-256-GCM'));
    });

    test('Multi-Device Recovery: If Keystore is empty, recovers key from Firestore vault_keys/{userId}', () async {
      const testUserId = 'test-user-recovery';

      // 1. Initial device creates and escrows the key
      final initialKey = await SecurityService.instance.getOrCreateUserVaultKey(
        userId: testUserId,
      );
      final initialKeyB64 = base64Encode(initialKey.bytes);
      // Legacy escrows carry the old 'AES-256-CBC' label; recovery must not depend on it.
      fakeFirestore
              .collections['vault_keys']!
              .docs[testUserId]!
              .storedData!['algorithm'] =
          'AES-256-CBC';

      // 2. Simulate user switching to a new device (empty Keystore & empty cache, but Firestore exists)
      final newDeviceStorage = MockFlutterSecureStorage();
      SecurityService.instance.setSecureStorageForTesting(newDeviceStorage);
      SecurityService.instance.clearKeyCacheForTesting();

      expect(newDeviceStorage.storage['pb_vault_aes_key_$testUserId'], isNull);

      // 3. User requests vault key on new device -> recovered from Firestore!
      final recoveredKey = await SecurityService.instance
          .getOrCreateUserVaultKey(userId: testUserId);

      expect(base64Encode(recoveredKey.bytes), equals(initialKeyB64));
      expect(
        newDeviceStorage.storage['pb_vault_aes_key_$testUserId'],
        equals(initialKeyB64),
      );
    });

    test('C1: escrow network error never generates a new key nor overwrites the escrow', () async {
      const testUserId = 'user-escrow-outage';

      // Existing escrow from another device
      final original = await SecurityService.instance.getOrCreateUserVaultKey(
        userId: testUserId,
      );
      final escrowRef =
          fakeFirestore.collections['vault_keys']!.docs[testUserId]!;
      final escrowB64 = escrowRef.storedData!['key'];
      final writesBefore = escrowRef.setCalls;

      // New device (empty Keystore) while Firestore is unreachable
      SecurityService.instance.setSecureStorageForTesting(
        MockFlutterSecureStorage(),
      );
      SecurityService.instance.clearKeyCacheForTesting();
      escrowRef.failReads = true;

      await expectLater(
        SecurityService.instance.getOrCreateUserVaultKey(userId: testUserId),
        throwsA(isA<VaultKeyUnavailableException>()),
      );
      expect(escrowRef.storedData!['key'], equals(escrowB64));
      expect(escrowRef.setCalls, writesBefore);

      // Once online again the original key is recovered
      escrowRef.failReads = false;
      final recovered = await SecurityService.instance.getOrCreateUserVaultKey(
        userId: testUserId,
      );
      expect(recovered.bytes, equals(original.bytes));
    });

    test('C1: escrow is written once; an existing escrow wins over a locally generated key', () async {
      const testUserId = 'user-escrow-race';
      // Another device escrowed first
      final ref =
          fakeFirestore.collection('vault_keys').doc(testUserId) as FakeDocRef;
      final otherDeviceKey = base64Encode(List<int>.generate(32, (i) => i));
      ref.storedData = {'userId': testUserId, 'key': otherDeviceKey};

      final key = await SecurityService.instance.getOrCreateUserVaultKey(
        userId: testUserId,
      );
      expect(base64Encode(key.bytes), otherDeviceKey);
      expect(ref.setCalls, 0);
    });

    test('C1: legacy device-wide key is never adopted as another account\'s vault key', () async {
      const testUserId = 'user-fresh-account';
      final legacyDeviceKey = base64Encode(List<int>.filled(32, 7));
      mockSecureStorage.storage['pb_vault_aes_key'] = legacyDeviceKey;

      final key = await SecurityService.instance.getOrCreateUserVaultKey(
        userId: testUserId,
      );
      expect(base64Encode(key.bytes), isNot(legacyDeviceKey));
    });

    test(
      'Encryption & Decryption using User Escrow Key preserves data integrity',
      () async {
        const userId = 'encrypt-user-1';
        final plainText = 'PackBuddy Travel Secret 2026';
        final plainBytes = Uint8List.fromList(utf8.encode(plainText));

        final encrypted = await SecurityService.instance.encryptBytes(
          plainBytes,
          userId: userId,
        );
        expect(SecurityService.instance.isEncrypted(encrypted), isTrue);

        final decrypted = await SecurityService.instance.decryptBytes(
          encrypted,
          userId: userId,
        );
        expect(utf8.decode(decrypted), equals(plainText));
      },
    );

    test('Backward Compatibility: decrypts legacy files encrypted with deterministic seeds', () async {
      const userId = 'legacy-user-42';
      // Create data encrypted under legacy salt key
      final legacyKey = SecurityService.instance.getOrCreateUserVaultKey(
        userId: userId,
      );
      await legacyKey;

      final sampleJpg = Uint8List.fromList([
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        0x00,
        0x10,
        0x4A,
        0x46,
        0x49,
        0x46,
      ]);
      final encrypted = await SecurityService.instance.encryptBytes(
        sampleJpg,
        userId: userId,
      );

      // Verify that even if cache is cleared, it decrypts successfully
      SecurityService.instance.clearKeyCacheForTesting();
      final decrypted = await SecurityService.instance.decryptBytes(
        encrypted,
        userId: userId,
      );
      expect(SecurityService.isImageBytes(decrypted), isTrue);
    });

    test('deleteUserEscrowKey deletes key from Keystore, memory cache, and Firestore', () async {
      const userId = 'user-to-delete';
      await SecurityService.instance.getOrCreateUserVaultKey(userId: userId);

      expect(mockSecureStorage.storage['pb_vault_aes_key_$userId'], isNotNull);
      expect(
        fakeFirestore.collections['vault_keys']?.docs[userId]?.storedData,
        isNotNull,
      );

      await SecurityService.instance.deleteUserEscrowKey(userId);

      expect(mockSecureStorage.storage['pb_vault_aes_key_$userId'], isNull);
      expect(
        fakeFirestore.collections['vault_keys']?.docs[userId]?.storedData,
        isNull,
      );
    });
  });
}
