// Phase 4 (DB v17): collaboration columns out of trips.notes, payer / split ids, settlements,
// document expiry and indexes. Upgrades a realistic v16 database on a real in-memory SQLite.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/data/local_db/database_helper.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settlement.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/vault/domain/document.dart';

final _now = DateTime(2026, 11, 20, 12);
final _ms = _now.millisecondsSinceEpoch;

Future<Database> _openDb() => databaseFactoryFfiNoIsolate.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(
    singleInstance: false,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
  ),
);

/// The schema exactly as DB v16 created it.
Future<void> _createV16Schema(Database db) async {
  await db.execute('''CREATE TABLE trips (
    id TEXT PRIMARY KEY NOT NULL, user_id TEXT NOT NULL, title TEXT NOT NULL, destination TEXT NOT NULL,
    start_date TEXT NOT NULL, end_date TEXT NOT NULL, default_currency TEXT NOT NULL, budget_limit REAL,
    country_code TEXT, transport_mode TEXT, notes TEXT, created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0)''');
  await db.execute('''CREATE TABLE expenses (
    id TEXT PRIMARY KEY NOT NULL, user_id TEXT NOT NULL, trip_id TEXT NOT NULL, title TEXT NOT NULL,
    amount REAL NOT NULL, currency TEXT NOT NULL, category TEXT NOT NULL, date TEXT NOT NULL,
    payment_method TEXT, notes TEXT, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
    is_deleted INTEGER NOT NULL DEFAULT 0, created_by_name TEXT, order_index INTEGER NOT NULL DEFAULT 0,
    paid_by_name TEXT, exchange_rate_to_trip REAL, trip_currency_snapshot TEXT,
    FOREIGN KEY (trip_id) REFERENCES trips(id) ON DELETE CASCADE)''');
  await db.execute('''CREATE TABLE documents (
    id TEXT PRIMARY KEY NOT NULL, user_id TEXT NOT NULL, title TEXT NOT NULL, category TEXT NOT NULL,
    sub_category TEXT, local_image_path TEXT NOT NULL, trip_id TEXT, file_type TEXT, notes TEXT,
    file_size_bytes INTEGER NOT NULL DEFAULT 0, cloud_data_base64 TEXT, storage_path TEXT,
    file_extension TEXT, is_private INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0)''');
  await db.execute(
    '''CREATE TABLE checklist_items (
    id TEXT PRIMARY KEY NOT NULL, user_id TEXT NOT NULL, trip_id TEXT, name TEXT NOT NULL,
    category TEXT NOT NULL, quantity INTEGER NOT NULL DEFAULT 1, is_packed INTEGER NOT NULL DEFAULT 0,
    tag TEXT NOT NULL DEFAULT 'CARRY-ON', compartment TEXT NOT NULL DEFAULT 'Main Cabin',
    created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0,
    assigned_to TEXT, packed_by TEXT, FOREIGN KEY (trip_id) REFERENCES trips(id) ON DELETE SET NULL)''',
  );
  await db.execute(
    'CREATE TABLE sync_metadata (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL, last_synced_at INTEGER NOT NULL)',
  );
  await db.execute('''CREATE TABLE travel_map (code TEXT NOT NULL, user_id TEXT NOT NULL, status TEXT NOT NULL,
    visited_date INTEGER, notes TEXT, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (user_id, code))''');
  await db.execute('''CREATE TABLE itinerary_items (
    id TEXT PRIMARY KEY NOT NULL, user_id TEXT NOT NULL, trip_id TEXT NOT NULL, day_number INTEGER NOT NULL,
    date TEXT NOT NULL, time TEXT, end_time TEXT, title TEXT NOT NULL, description TEXT, location TEXT,
    category TEXT NOT NULL DEFAULT 'sightseeing', cost REAL, currency TEXT,
    is_completed INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
    is_deleted INTEGER NOT NULL DEFAULT 0, created_by_name TEXT, order_index INTEGER NOT NULL DEFAULT 0,
    FOREIGN KEY (trip_id) REFERENCES trips(id) ON DELETE CASCADE)''');
}

String _collab(Map<String, dynamic> meta) =>
    '<!--PB_COLLAB:${jsonEncode(meta)}-->';

Map<String, Object?> _tripRow(
  String id,
  String? notes, {
  String userId = 'owner-uid',
}) => {
  'id': id,
  'user_id': userId,
  'title': 'Trip $id',
  'destination': 'Roma, İtalya',
  'start_date': _now.toIso8601String(),
  'end_date': _now.add(const Duration(days: 3)).toIso8601String(),
  'default_currency': 'TRY',
  'budget_limit': 5000.0,
  'notes': notes,
  'created_at': _ms,
  'updated_at':
      _ms + id.hashCode.abs() % 1000, // distinct, must survive untouched
};

/// Realistic v16 data: collab blocks with / without user notes, plain notes, a broken block,
/// legacy payer names, a vault document, packing and itinerary rows.
Future<void> _seedV16(Database db) async {
  await db.insert(
    'trips',
    _tripRow(
      'shared',
      'Otel: Hilton, oda 412\nKahvaltı dahil.\n${_collab({
        'isShared': true,
        'inviteCode': 'PB-ABCD-EFGH',
        'collaborators': ['friend-uid', 'ayse@example.com'],
        'sharedRole': 'owner',
      })}',
    ),
  );
  await db.insert(
    'trips',
    _tripRow(
      'collab-only',
      _collab({
        'isShared': true,
        'inviteCode': null,
        'collaborators': ['owner-uid'],
        'sharedRole': 'editor',
      }),
      userId: 'someone-else',
    ),
  );
  await db.insert(
    'trips',
    _tripRow('plain', 'Vize randevusu 14:00 <!-- kişisel hatırlatma -->'),
  );
  await db.insert(
    'trips',
    _tripRow('broken', 'Notum\n<!--PB_COLLAB:{"isShared": tru'),
  );
  await db.insert('trips', _tripRow('no-notes', null));

  Map<String, Object?> expense(
    String id, {
    String? paidBy,
    String creator = 'Ayşe',
  }) => {
    'id': id,
    'user_id': 'owner-uid',
    'trip_id': 'shared',
    'title': 'Pizza $id',
    'amount': 42.5,
    'currency': 'EUR',
    'category': 'Food',
    'date': _now.toIso8601String(),
    'payment_method': 'Cash',
    'created_at': _ms,
    'updated_at': _ms,
    'created_by_name': creator,
    'paid_by_name': paidBy,
    'exchange_rate_to_trip': 38.25,
    'trip_currency_snapshot': 'TRY',
  };
  await db.insert('expenses', expense('e-legacy-payer', paidBy: 'Ahmet'));
  await db.insert('expenses', expense('e-creator-paid'));
  await db.insert('documents', {
    'id': 'passport',
    'user_id': 'owner-uid',
    'title': 'Pasaport',
    'category': 'Passport',
    'local_image_path': '/vault/passport.enc',
    'trip_id': 'shared',
    'file_type': 'image',
    'file_size_bytes': 2048,
    'created_at': _ms,
    'updated_at': _ms,
  });
  await db.insert('checklist_items', {
    'id': 'item-1',
    'user_id': 'owner-uid',
    'trip_id': 'shared',
    'name': 'Adaptör',
    'category': 'Electronics',
    'created_at': _ms,
    'updated_at': _ms,
  });
  await db.insert('itinerary_items', {
    'id': 'itin-1',
    'user_id': 'owner-uid',
    'trip_id': 'shared',
    'day_number': 1,
    'date': '2026-11-20',
    'title': 'Kolezyum',
    'created_at': _ms,
    'updated_at': _ms,
  });
  await db.insert('travel_map', {
    'code': 'IT',
    'user_id': 'owner-uid',
    'status': 'visited',
    'updated_at': _ms,
  });
  await db.insert('sync_metadata', {
    'key': 'sync_engine_last_synced_at',
    'value': 'x',
    'last_synced_at': _ms,
  });
}

Future<Map<String, List<Map<String, Object?>>>> _snapshot(Database db) async =>
    {
      for (final table in [
        'trips',
        'expenses',
        'documents',
        'checklist_items',
        'itinerary_items',
        'travel_map',
        'sync_metadata',
      ])
        table: await db.query(table, orderBy: 'rowid'),
    };

Future<Set<String>> _indexNames(Database db) async =>
    (await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'index'"))
        .map((r) => r['name'] as String)
        .toSet();

Future<Set<String>> _columns(Database db, String table) async =>
    (await db.rawQuery('PRAGMA table_info($table)'))
        .map((r) => r['name'] as String)
        .toSet();

const _expectedIndexes = {
  'idx_trips_user_deleted',
  'idx_expenses_trip_deleted',
  'idx_expenses_user_deleted',
  'idx_checklist_trip_deleted',
  'idx_checklist_user_deleted',
  'idx_itinerary_trip_deleted',
  'idx_itinerary_user_deleted',
  'idx_documents_user_deleted',
  'idx_documents_trip',
  'idx_settlements_trip_deleted',
};

void main() {
  sqfliteFfiInit();

  late Database db;
  setUp(() async {
    db = await _openDb();
    await _createV16Schema(db);
    await _seedV16(db);
  });
  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
  });

  group('v16 → v17 upgrade', () {
    test(
      'zero data loss: every row and every pre-existing value survives',
      () async {
        final before = await _snapshot(db);
        await DatabaseHelper.instance.upgradeSchemaForTesting(db, 16, 17);
        final after = await _snapshot(db);

        for (final table in before.keys) {
          expect(
            after[table]!.length,
            before[table]!.length,
            reason: '$table row count',
          );
          for (var i = 0; i < before[table]!.length; i++) {
            final old = before[table]![i];
            final now = after[table]![i];
            for (final column in old.keys) {
              if (table == 'trips' && column == 'notes') {
                continue; // checked below
              }
              expect(
                now[column],
                old[column],
                reason:
                    '$table.${old['id'] ?? old['code'] ?? old['key']}.$column',
              );
            }
          }
        }
      },
    );

    test(
      'collab blocks move into columns; user notes stay exactly as written',
      () async {
        await DatabaseHelper.instance.upgradeSchemaForTesting(db, 16, 17);
        Future<Map<String, Object?>> row(String id) async =>
            (await db.query('trips', where: 'id = ?', whereArgs: [id])).single;

        final shared = await row('shared');
        expect(shared['notes'], 'Otel: Hilton, oda 412\nKahvaltı dahil.');
        expect(shared['is_shared'], 1);
        expect(shared['invite_code'], 'PB-ABCD-EFGH');
        expect(jsonDecode(shared['collaborators'] as String), [
          'friend-uid',
          'ayse@example.com',
        ]);
        expect(
          shared['member_roles'],
          '{}',
        ); // pre-roles collaborators stay editors

        final collabOnly = await row('collab-only');
        expect(collabOnly['notes'], isNull);
        expect(jsonDecode(collabOnly['collaborators'] as String), [
          'owner-uid',
        ]);
        expect(collabOnly['shared_role'], 'editor');

        expect(
          (await row('plain'))['notes'],
          'Vize randevusu 14:00 <!-- kişisel hatırlatma -->',
        );
        expect((await row('plain'))['collaborators'], '[]');
        expect(
          (await row('broken'))['notes'],
          'Notum\n<!--PB_COLLAB:{"isShared": tru',
        ); // undecodable → untouched
        expect((await row('no-notes'))['notes'], isNull);

        final trip = Trip.fromMap(shared);
        expect(trip.notes, 'Otel: Hilton, oda 412\nKahvaltı dahil.');
        expect(trip.isShared, isTrue);
        expect(trip.collaborators, ['friend-uid', 'ayse@example.com']);
        expect(trip.roleOf('friend-uid'), TripRole.editor);
      },
    );

    test('migrated shared trips stay visible to their collaborators (new SQL pre-filter)', () async {
      await DatabaseHelper.instance.upgradeSchemaForTesting(db, 16, 17);
      DatabaseHelper.setDatabaseForTesting(db);
      final forFriend = await DatabaseHelper.instance.getTrips(
        userId: 'friend-uid',
      );
      expect(forFriend.map((t) => t.id), ['shared']);
      final forOwner = await DatabaseHelper.instance.getTrips(
        userId: 'owner-uid',
      );
      expect(forOwner.map((t) => t.id).toSet(), {
        'shared',
        'collab-only',
        'plain',
        'broken',
        'no-notes',
      });
    });

    test('new columns, settlements table and indexes exist; legacy rows read safely', () async {
      await DatabaseHelper.instance.upgradeSchemaForTesting(db, 16, 17);
      expect(
        await _columns(db, 'trips'),
        containsAll([
          'is_shared',
          'invite_code',
          'collaborators',
          'shared_role',
          'member_roles',
        ]),
      );
      expect(
        await _columns(db, 'expenses'),
        containsAll(['paid_by_uid', 'split_among', 'split_amounts']),
      );
      expect(await _columns(db, 'documents'), contains('expiry_date'));
      expect(
        await _columns(db, 'settlements'),
        containsAll(['from_uid', 'to_uid', 'amount', 'currency', 'trip_id']),
      );
      expect(await _indexNames(db), containsAll(_expectedIndexes));
      expect(DatabaseHelper.indexStatements.length, _expectedIndexes.length);

      final legacy = Expense.fromMap(
        (await db.query(
          'expenses',
          where: 'id = ?',
          whereArgs: ['e-legacy-payer'],
        )).single,
      );
      expect(legacy.paidByUid, isNull);
      expect(legacy.splitAmong, isNull);
      expect(legacy.splitAmounts, isNull);
      expect(legacy.effectivePayer, 'Ahmet');
      expect(legacy.amountIn('TRY'), closeTo(42.5 * 38.25, 1e-9));

      final doc = Document.fromMap((await db.query('documents')).single);
      expect(doc.expiryDate, isNull);
      expect(doc.title, 'Pasaport');
    });

    test('the per-trip expense query uses the new index', () async {
      await DatabaseHelper.instance.upgradeSchemaForTesting(db, 16, 17);
      final plan = await db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT * FROM expenses WHERE trip_id = ? AND is_deleted = 0',
        ['shared'],
      );
      expect(
        plan.map((r) => r['detail']).join(' '),
        contains('idx_expenses_trip_deleted'),
      );
    });

    test(
      're-running the upgrade is a no-op (idempotent, no duplicate errors)',
      () async {
        await DatabaseHelper.instance.upgradeSchemaForTesting(db, 16, 17);
        final once = await _snapshot(db);
        await DatabaseHelper.instance.upgradeSchemaForTesting(db, 16, 17);
        expect(await _snapshot(db), once);
      },
    );
  });

  group('fresh v17 install', () {
    late Database fresh;
    setUp(() async {
      fresh = await _openDb();
      await DatabaseHelper.instance.createSchemaForTesting(fresh);
      DatabaseHelper.setDatabaseForTesting(fresh);
    });
    tearDown(() => fresh.close());

    test(
      'databaseVersion is 17 and the schema has every v17 column and index',
      () async {
        expect(AppConstants.databaseVersion, greaterThanOrEqualTo(17));
        expect(
          await _columns(fresh, 'trips'),
          containsAll(['collaborators', 'member_roles']),
        );
        expect(
          await _columns(fresh, 'expenses'),
          containsAll(['paid_by_uid', 'split_among', 'split_amounts']),
        );
        expect(await _columns(fresh, 'documents'), contains('expiry_date'));
        expect(await _indexNames(fresh), containsAll(_expectedIndexes));
      },
    );

    test('Trip / Expense / Document / Settlement round-trip through SQLite and JSON', () async {
      final trip = Trip(
        id: 't1',
        userId: 'owner-uid',
        title: 'Roma',
        destination: 'Roma',
        startDate: _now,
        endDate: _now,
        defaultCurrency: 'TRY',
        notes: 'Kendi notum',
        createdAt: _now,
        updatedAt: _now,
        isShared: true,
        collaborators: const ['friend-uid', 'ayse@example.com'],
        memberRoles: const {'ayse@example.com': 'viewer'},
      );
      await DatabaseHelper.instance.insertTrip(trip);
      final row = (await fresh.query('trips')).single;
      expect(row['notes'], 'Kendi notum'); // no embedded metadata any more
      final stored = (await DatabaseHelper.instance.getTripById(
        't1',
        userId: 'owner-uid',
      ))!;
      expect(stored.memberRoles, {'ayse@example.com': 'viewer'});
      expect(Trip.fromJson(stored.toJson()).memberRoles, {
        'ayse@example.com': 'viewer',
      });

      final expense = Expense(
        id: 'e1',
        userId: 'owner-uid',
        tripId: 't1',
        title: 'Taksi',
        amount: 90,
        currency: 'TRY',
        category: 'Transport',
        date: _now,
        createdAt: _now,
        updatedAt: _now,
        paidByUid: 'friend-uid',
        splitAmong: const ['owner-uid', 'friend-uid'],
        splitAmounts: const {'owner-uid': 60, 'friend-uid': 30},
      );
      await DatabaseHelper.instance.insertExpense(expense);
      final readBack = (await DatabaseHelper.instance.getExpenseById('e1'))!;
      expect(readBack.paidByUid, 'friend-uid');
      expect(readBack.splitAmong, ['owner-uid', 'friend-uid']);
      expect(readBack.splitAmounts, {'owner-uid': 60.0, 'friend-uid': 30.0});
      final viaJson = Expense.fromJson(expense.toJson());
      expect(viaJson.splitAmounts, expense.splitAmounts);
      expect(viaJson.splitAmong, expense.splitAmong);
      // A malformed remote share never breaks parsing.
      expect(
        Expense.fromJson({
          ...expense.toJson(),
          'splitAmounts': {'x': 'NaN', 'y': -1, 'z': 5},
        }).splitAmounts,
        {'z': 5.0},
      );

      final expiry = DateTime(2031, 5, 1);
      final doc = Document(
        id: 'd1',
        title: 'Pasaport',
        category: 'Passport',
        localImagePath: '/p',
        createdAt: _now,
        updatedAt: _now,
        expiryDate: expiry,
      );
      expect(Document.fromMap(doc.toMap()).expiryDate, expiry);
      expect(Document.fromJson(doc.toJson()).expiryDate, expiry);
      expect(doc.copyWith(clearExpiryDate: true).expiryDate, isNull);

      final settlement = Settlement(
        id: 's1',
        userId: 'owner-uid',
        tripId: 't1',
        fromUid: 'friend-uid',
        toUid: 'owner-uid',
        amount: 30,
        currency: 'TRY',
        createdAt: _now,
        updatedAt: _now,
      );
      await DatabaseHelper.instance.upsertSettlement(settlement);
      expect(
        (await DatabaseHelper.instance.getSettlements(tripId: 't1'))
            .single
            .fromUid,
        'friend-uid',
      );
      expect(Settlement.fromMap(settlement.toJson()).amount, 30);

      // Settlements never leak into the expense list (and so never into totals or the CSV).
      expect(
        (await DatabaseHelper.instance.getExpenses(tripId: 't1'))
            .map((e) => e.id),
        ['e1'],
      );

      await DatabaseHelper.instance.softDeleteSettlement('s1');
      expect(
        await DatabaseHelper.instance.getSettlements(tripId: 't1'),
        isEmpty,
      );
      expect(
        (await DatabaseHelper.instance.getDeletedSettlements()).single.id,
        's1',
      );

      await DatabaseHelper.instance.upsertSettlement(settlement);
      await DatabaseHelper.instance.purgeLocalSharedTrip('t1');
      expect(await fresh.query('settlements'), isEmpty);
    });
  });
}
