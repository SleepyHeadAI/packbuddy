// Phase 6: Sync engine v2 — one canonical owner query, server-time delta cursors and a
// field-level three-way merge (offline edits never overwrite server-side membership changes).
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/data/local_db/database_helper.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/data/sync_engine/sync_merge.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settlement.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/features/vault/domain/document.dart';

import '../support/unwrapped_source.dart';

const _owner = 'owner-1';
const _member = 'member-1';
final _t0 = DateTime(2026, 11, 1, 10);

class _User extends Fake implements User {
  _User(this.uid);
  @override
  final String uid;
  @override
  String? get email => null;
}

class _Auth extends Fake implements FirebaseAuth {
  _Auth(this.currentUser);
  @override
  final User? currentUser;
}

class _Engine extends SyncEngine {
  _Engine({required super.firestore, required String uid})
    : super(dbHelper: DatabaseHelper.instance, auth: _Auth(_User(uid)));
  @override
  Future<bool> hasInternetConnection() async => true;
}

Trip _trip({
  String id = 't1',
  String userId = _owner,
  String title = 'Rome',
  DateTime? updatedAt,
  List<String> collaborators = const [],
  Map<String, String> roles = const {},
  bool shared = false,
}) => Trip(
  id: id,
  userId: userId,
  title: title,
  destination: 'Rome',
  startDate: DateTime(2026, 12, 1),
  endDate: DateTime(2026, 12, 8),
  defaultCurrency: 'EUR',
  budgetLimit: 1000,
  createdAt: _t0,
  updatedAt: updatedAt ?? _t0,
  isShared: shared,
  collaborators: collaborators,
  memberRoles: roles,
);

Expense _expense({
  String id = 'e1',
  String userId = _owner,
  String title = 'Dinner',
  double amount = 40,
  DateTime? updatedAt,
}) => Expense(
  id: id,
  userId: userId,
  tripId: 't1',
  title: title,
  amount: amount,
  currency: 'EUR',
  category: 'Food',
  date: _t0,
  createdAt: _t0,
  updatedAt: updatedAt ?? _t0,
);

Map<String, dynamic> _stamped(Map<String, dynamic> json) => {
  ...json,
  SyncMerge.serverStamp: FieldValue.serverTimestamp(),
};

/// Server-side change as the Cloud Function / another member would write it.
Future<void> _remote(
  FakeFirebaseFirestore fs,
  String collection,
  String id,
  Map<String, dynamic> fields,
) async {
  await Future<void>.delayed(
    const Duration(milliseconds: 2),
  ); // distinct server stamps
  await fs
      .collection(collection)
      .doc(id)
      .set(_stamped(fields), SetOptions(merge: true));
}

Future<SyncRunStats> _sync(SyncEngine engine) async {
  await Future<void>.delayed(const Duration(milliseconds: 2));
  await engine.forceSync();
  engine.cancelAllSharedTripListeners();
  expect(
    engine.state.status,
    SyncStatus.upToDate,
    reason: engine.state.errorMessage,
  );
  return engine.lastRunStats;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late FakeFirebaseFirestore fs;
  final db_ = DatabaseHelper.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await PreferencesService.init();
    db = await databaseFactoryFfiNoIsolate.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        singleInstance: false,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    await db_.createSchemaForTesting(db);
    DatabaseHelper.setDatabaseForTesting(db);
    fs = FakeFirebaseFirestore();
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
  });

  SyncEngine engineFor(String uid) {
    final engine = _Engine(firestore: fs, uid: uid);
    addTearDown(engine.dispose);
    return engine;
  }

  group('1. One canonical owner query (no user_id / userId double read)', () {
    test('each collection is queried once by user_id and every document is read once', () async {
      // Documents as the app writes them: both owner spellings on every record.
      await fs.collection('trips').doc('t1').set(_stamped(_trip().toJson()));
      await fs
          .collection('expenses')
          .doc('e1')
          .set(_stamped(_expense().toJson()));
      await fs
          .collection('expenses')
          .doc('e2')
          .set(_stamped(_expense(id: 'e2').toJson()));
      await fs
          .collection('checklist_items')
          .doc('c1')
          .set(
            _stamped(
              PackingItem(
                id: 'c1',
                userId: _owner,
                tripId: 't1',
                name: 'Socks',
                category: 'Clothing',
                createdAt: _t0,
                updatedAt: _t0,
              ).toJson(),
            ),
          );
      await fs
          .collection('itinerary_items')
          .doc('i1')
          .set(
            _stamped(
              ItineraryItem(
                id: 'i1',
                userId: _owner,
                tripId: 't1',
                dayNumber: 1,
                date: '2026-12-01',
                title: 'Colosseum',
                createdAt: _t0,
                updatedAt: _t0,
              ).toMap(),
            ),
          );
      await fs
          .collection('documents')
          .doc('d1')
          .set(
            _stamped(
              Document(
                id: 'd1',
                userId: _owner,
                title: 'Passport',
                category: 'ID',
                localImagePath: '',
                createdAt: _t0,
                updatedAt: _t0,
              ).toJson(),
            ),
          );
      // Pre-v2 legacy document with only the camelCase owner field: no longer read (no migration).
      await fs
          .collection('expenses')
          .doc('legacy')
          .set(_stamped({'id': 'legacy', 'userId': _owner, 'trip_id': 't1'}));

      final stats = await _sync(engineFor(_owner));

      // 5 owner queries (trips, expenses, documents, checklist, itinerary) + 1 collaborator query.
      expect(stats.queries, 6);
      // 6 records, each read exactly once (v1 read every one of them twice).
      expect(stats.docsRead, 6);
      expect(stats.writes, 0);
      expect((await db_.getTrips(userId: _owner)).map((t) => t.id), ['t1']);
      expect((await db_.getExpenses(userId: _owner)).map((e) => e.id).toSet(), {
        'e1',
        'e2',
      });
      expect(await db_.getExpenseById('legacy'), isNull);

      final source = readSource('lib/data/sync_engine');
      expect(source, isNot(contains("where('userId'")));
      expect(source, isNot(contains('fetchDualDocs')));
    });

    test('the next sync reads only changed documents (server-stamp delta) and writes nothing', () async {
      await fs.collection('trips').doc('t1').set(_stamped(_trip().toJson()));
      await fs
          .collection('expenses')
          .doc('e1')
          .set(_stamped(_expense().toJson()));
      final engine = engineFor(_owner);
      await _sync(engine);

      final idle = await _sync(engine);
      expect(idle.docsRead, 0, reason: 'nothing changed since the cursor');
      expect(
        idle.writes,
        0,
        reason: 'a pulled record round-trips without spurious diffs',
      );

      // A change written by a device whose clock is far behind is still picked up: the cursor is
      // the server commit time, not the client `updated_at`.
      await _remote(fs, 'expenses', 'e1', {
        'title': 'Pizza',
        'updated_at': _t0
            .subtract(const Duration(days: 30))
            .millisecondsSinceEpoch,
      });
      final delta = await _sync(engine);
      expect(delta.docsRead, 1);
      expect((await db_.getExpenseById('e1'))!.title, 'Pizza');
    });

    test('firestore.indexes.json covers every v2 query and drops the userId duplicates', () {
      final idx = jsonDecode(
        File('firestore.indexes.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final keys = (idx['indexes'] as List)
          .map(
            (i) =>
                '${i['collectionGroup']}|${(i['fields'] as List).map((f) => f['fieldPath']).join(',')}',
          )
          .toSet();
      for (final c in [
        'trips',
        'expenses',
        'documents',
        'checklist_items',
        'itinerary_items',
      ]) {
        expect(keys, contains('$c|user_id,server_updated_at'));
      }
      expect(keys, contains('trips|collaborators,server_updated_at'));
      for (final c in ['expenses', 'itinerary_items', 'settlements']) {
        expect(keys, contains('$c|trip_id,server_updated_at'));
      }
      expect(keys.where((k) => k.contains('userId')), isEmpty);
    });
  });

  group('2. Field-level merge: offline edits vs. server changes', () {
    Future<SyncEngine> syncedOwnerTrip({
      List<String> members = const [],
      Map<String, String> roles = const {},
    }) async {
      final trip = _trip(shared: true, collaborators: members, roles: roles);
      await db_.insertTrip(trip);
      final engine = engineFor(_owner);
      await _sync(engine); // pushes the trip and records its base
      return engine;
    }

    for (final localIsNewer in [true, false]) {
      test(
        'offline title/budget edit keeps a member who joined by invite meanwhile (local newer: $localIsNewer)',
        () async {
          final engine = await syncedOwnerTrip();
          final joinedAt = _t0.add(const Duration(hours: 2));
          final editedAt = localIsNewer
              ? joinedAt.add(const Duration(hours: 1))
              : joinedAt.subtract(const Duration(hours: 1));

          // joinTripByInvite on the server: arrayUnion + timestamps, nothing else.
          await _remote(fs, 'trips', 't1', {
            'collaborators': FieldValue.arrayUnion([_member]),
            'updated_at': joinedAt.millisecondsSinceEpoch,
            'updatedAt': joinedAt.toIso8601String(),
          });
          // Owner, offline, edits title and budget.
          final local = (await db_.getTripById('t1', userId: _owner))!;
          await db_.insertTrip(
            local.copyWith(
              title: 'Rome & Florence',
              budgetLimit: 1500,
              updatedAt: editedAt,
            ),
          );

          await _sync(engine);

          final remote = (await fs.collection('trips').doc('t1').get()).data()!;
          expect(remote['collaborators'], [
            _member,
          ], reason: 'the joined member must survive');
          expect(remote['title'], 'Rome & Florence');
          expect(remote['budgetLimit'], 1500);
          final merged = (await db_.getTripById('t1', userId: _owner))!;
          expect(merged.collaborators, [_member]);
          expect(merged.title, 'Rome & Florence');
          expect(merged.budgetLimit, 1500);
        },
      );
    }

    test('owner removes one member offline while another joins: both changes apply', () async {
      final engine = await syncedOwnerTrip(
        members: ['old-member'],
        roles: {'old-member': 'viewer'},
      );
      await _remote(fs, 'trips', 't1', {
        'collaborators': FieldValue.arrayUnion([_member]),
      });
      final local = (await db_.getTripById('t1', userId: _owner))!;
      await db_.insertTrip(
        local.copyWith(
          collaborators: [],
          memberRoles: {},
          updatedAt: _t0.add(const Duration(hours: 1)),
        ),
      );

      await _sync(engine);

      final remote = (await fs.collection('trips').doc('t1').get()).data()!;
      expect(remote['collaborators'], [_member]);
      expect(
        remote['memberRoles'],
        isEmpty,
        reason: 'the removed member\'s role entry is dropped',
      );
      expect((await db_.getTripById('t1', userId: _owner))!.collaborators, [
        _member,
      ]);
    });

    test('roles merge per member: offline role change + server-side role change of another member', () async {
      final engine = await syncedOwnerTrip(
        members: ['a', 'b'],
        roles: {'a': 'editor', 'b': 'editor'},
      );
      await _remote(fs, 'trips', 't1', {
        'memberRoles': {'a': 'editor', 'b': 'viewer'},
        'updated_at': _t0.add(const Duration(hours: 3)).millisecondsSinceEpoch,
      });
      final local = (await db_.getTripById('t1', userId: _owner))!;
      await db_.insertTrip(
        local.copyWith(
          memberRoles: {'a': 'viewer', 'b': 'editor'},
          updatedAt: _t0.add(const Duration(hours: 1)),
        ),
      );

      await _sync(engine);

      expect(
        (await fs.collection('trips').doc('t1').get()).data()!['memberRoles'],
        {'a': 'viewer', 'b': 'viewer'},
      );
      expect((await db_.getTripById('t1', userId: _owner))!.memberRoles, {
        'a': 'viewer',
        'b': 'viewer',
      });
    });

    test('two members edit different fields of the same expense: no overwrite either way', () async {
      final engine = await syncedOwnerTrip(members: [_member]);
      await db_.insertExpense(_expense());
      await _sync(engine);

      await _remote(fs, 'expenses', 'e1', {
        'amount': 55.0,
        'updated_at': _t0.add(const Duration(hours: 5)).millisecondsSinceEpoch,
      });
      final local = (await db_.getExpenseById('e1'))!;
      await db_.insertExpense(
        local.copyWith(
          title: 'Dinner at Mario',
          updatedAt: _t0.add(const Duration(hours: 1)),
        ),
      );

      final stats = await _sync(engine);

      final remote = (await fs.collection('expenses').doc('e1').get()).data()!;
      expect(remote['amount'], 55.0);
      expect(remote['title'], 'Dinner at Mario');
      final merged = (await db_.getExpenseById('e1'))!;
      expect([merged.title, merged.amount], ['Dinner at Mario', 55.0]);
      expect(stats.conflicts, 0);
    });

    test('same field edited on both sides: the newer edit wins', () async {
      final engine = await syncedOwnerTrip();
      await _remote(fs, 'trips', 't1', {
        'title': 'Server title',
        'updated_at': _t0.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      });
      final local = (await db_.getTripById('t1', userId: _owner))!;
      await db_.insertTrip(
        local.copyWith(
          title: 'Local title',
          updatedAt: _t0.add(const Duration(hours: 2)),
        ),
      );

      final stats = await _sync(engine);

      expect(stats.conflicts, 1);
      expect(
        (await fs.collection('trips').doc('t1').get()).data()!['title'],
        'Local title',
      );
      expect(
        (await db_.getTripById('t1', userId: _owner))!.title,
        'Local title',
      );
    });

    test(
      'only changed fields are written, each with the server timestamp',
      () async {
        final engine = await syncedOwnerTrip();
        await fs.collection('trips').doc('t1').update({
          'notes': 'set by another device',
        });
        final local = (await db_.getTripById('t1', userId: _owner))!;
        await db_.insertTrip(
          local.copyWith(
            title: 'Rome 2',
            updatedAt: _t0.add(const Duration(hours: 1)),
          ),
        );

        final stats = await _sync(engine);

        expect(stats.writes, 1);
        final remote = (await fs.collection('trips').doc('t1').get()).data()!;
        expect(
          remote['notes'],
          'set by another device',
          reason: 'an untouched field is not re-sent',
        );
        expect(remote['title'], 'Rome 2');
        expect(remote[SyncMerge.serverStamp], isA<Timestamp>());
      },
    );
  });

  group('3. DB v17 fields and settlements through Sync v2', () {
    test(
      'every v17 field survives a push and a fresh-device pull unchanged',
      () async {
        final trip = _trip(
          shared: true,
          collaborators: [_member],
          roles: {_member: 'viewer'},
        ).copyWith(inviteCode: 'PB-ABCD-EFGH');
        final expense = _expense().copyWith(
          paidByUid: _member,
          splitAmong: [_owner, _member],
          splitAmounts: {_owner: 10.0, _member: 30.0},
        );
        final doc = Document(
          id: 'd1',
          userId: _owner,
          title: 'Passport',
          category: 'ID',
          localImagePath: '',
          createdAt: _t0,
          updatedAt: _t0,
          expiryDate: DateTime(2030, 1, 1),
        );
        final settlement = Settlement(
          id: 's1',
          userId: _owner,
          tripId: 't1',
          fromUid: _member,
          toUid: _owner,
          amount: 30,
          currency: 'EUR',
          createdAt: _t0,
          updatedAt: _t0,
        );
        await db_.insertTrip(trip);
        await db_.insertExpense(expense);
        await db_.insertDocument(doc);
        await db_.upsertSettlement(settlement);

        await _sync(engineFor(_owner));

        final remoteTrip = (await fs.collection('trips').doc('t1').get())
            .data()!;
        expect(remoteTrip, containsPair('is_shared', 1));
        expect(remoteTrip, containsPair('invite_code', 'PB-ABCD-EFGH'));
        expect(remoteTrip['collaborators'], [_member]);
        expect(remoteTrip['memberRoles'], {_member: 'viewer'});
        expect(
          (await fs.collection('expenses').doc('e1').get()).data(),
          containsPair('paidByUid', _member),
        );
        expect(
          (await fs.collection('documents').doc('d1').get()).data(),
          containsPair(
            'expiry_date',
            DateTime(2030, 1, 1).millisecondsSinceEpoch,
          ),
        );
        expect(
          (await fs.collection('settlements').doc('s1').get()).exists,
          isTrue,
        );

        // A second device of the owner starts empty and pulls everything back.
        await db.close();
        db = await databaseFactoryFfiNoIsolate.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(
            singleInstance: false,
            onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
          ),
        );
        await db_.createSchemaForTesting(db);
        DatabaseHelper.setDatabaseForTesting(db);

        await _sync(engineFor(_owner));

        final pulledTrip = (await db_.getTripById('t1', userId: _owner))!;
        expect(
          [
            pulledTrip.isShared,
            pulledTrip.inviteCode,
            pulledTrip.collaborators,
            pulledTrip.memberRoles,
          ],
          [
            true,
            'PB-ABCD-EFGH',
            [_member],
            {_member: 'viewer'},
          ],
        );
        final pulledExpense = (await db_.getExpenseById('e1'))!;
        expect(
          [
            pulledExpense.paidByUid,
            pulledExpense.splitAmong,
            pulledExpense.splitAmounts,
          ],
          [
            _member,
            [_owner, _member],
            {_owner: 10.0, _member: 30.0},
          ],
        );
        expect(
          (await db_.getDocumentById('d1', userId: _owner))!.expiryDate,
          DateTime(2030, 1, 1),
        );
        expect((await db_.getSettlements()).map((s) => (s.id, s.amount)), [
          ('s1', 30.0),
        ]);
      },
    );

    test('a settlement undone on the server (is_deleted) is removed locally on sync', () async {
      await db_.insertTrip(_trip(shared: true, collaborators: [_member]));
      await db_.upsertSettlement(
        Settlement(
          id: 's1',
          userId: _owner,
          tripId: 't1',
          fromUid: _member,
          toUid: _owner,
          amount: 30,
          currency: 'EUR',
          createdAt: _t0,
          updatedAt: _t0,
        ),
      );
      final engine = engineFor(_owner);
      await _sync(engine);
      expect(await db_.getSyncBase('settlements', 's1'), isNotNull);

      await _remote(fs, 'settlements', 's1', {
        'is_deleted': 1,
        'isDeleted': true,
      });
      await _sync(engine);

      expect(await db_.getSettlements(), isEmpty);
    });
  });

  group('4. SyncMerge unit rules', () {
    test('without a base, membership is unioned and other fields go to the newer side', () {
      final r = SyncMerge.merge(
        local: {
          'title': 'L',
          'collaborators': ['a'],
          'updated_at': 2,
        },
        remote: {
          'title': 'R',
          'collaborators': ['b'],
          'updated_at': 1,
        },
      );
      expect(r.merged['title'], 'L');
      expect(r.merged['collaborators'], ['b', 'a']);
    });

    test('owner fields and device file paths are never sent as edits', () {
      final writes = SyncMerge.writes(
        {
          'id': 'd',
          'user_id': 'x',
          'userId': 'x',
          'local_image_path': '/mine',
          'title': 'New',
          'updated_at': 5,
        },
        {
          'id': 'd',
          'user_id': 'o',
          'userId': 'o',
          'local_image_path': '/theirs',
          'title': 'Old',
          'updated_at': 4,
        },
      );
      expect(writes.single.keys.toSet(), {
        'title',
        'updated_at',
        SyncMerge.serverStamp,
      });
    });

    test('adding and removing members at once becomes two ordered writes', () {
      final writes = SyncMerge.writes(
        {
          'collaborators': ['b', 'c'],
        },
        {
          'collaborators': ['a', 'b'],
        },
      );
      expect(writes, hasLength(2));
      expect(writes.first['collaborators'], isA<FieldValue>());
      expect(writes.last['collaborators'], isA<FieldValue>());
    });
  });

  group('5. Writers and rules stamp every change with the server time', () {
    test('rules only accept server_updated_at equal to the commit time and allow it in allow-lists', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(rules, contains('function stampIsServerTime()'));
      expect(
        rules,
        contains('request.resource.data.server_updated_at == request.time'),
      );
      expect(
        'stampIsServerTime()'.allMatches(rules).length,
        greaterThanOrEqualTo(13),
      );
      expect(
        rules,
        contains("'updated_at', 'updatedAt', 'server_updated_at']"),
      );
    });

    test('Cloud Function trip writes (invite join, account deletion) carry the stamp', () {
      expect(
        File('functions/src/trips/invites.ts').readAsStringSync(),
        contains('server_updated_at: FieldValue.serverTimestamp()'),
      );
    });
  });
}
