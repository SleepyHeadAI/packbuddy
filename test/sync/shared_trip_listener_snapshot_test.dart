import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/data/local_db/database_helper.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _owner = 'owner-1';
final _t0 = DateTime(2026, 11, 1, 10);

class _User extends Fake implements User {
  @override
  String get uid => _owner;
  @override
  String? get email => null;
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _User();
}

PackingItem _item(String id, {DateTime? updatedAt, bool deleted = false}) =>
    PackingItem(
      id: id,
      userId: _owner,
      tripId: 't1',
      name: 'Item $id',
      category: 'Clothing',
      createdAt: _t0,
      updatedAt: updatedAt ?? _t0,
      isDeleted: deleted,
    );

Expense _expense(String id, {DateTime? updatedAt}) => Expense(
  id: id,
  userId: _owner,
  tripId: 't1',
  title: 'Expense $id',
  amount: 10,
  currency: 'EUR',
  category: 'Food',
  date: _t0,
  createdAt: _t0,
  updatedAt: updatedAt ?? _t0,
);

/// Waits until [read] returns [expected] (snapshot listeners apply changes asynchronously).
Future<void> _until(Future<int> Function() read, int expected) async {
  for (var i = 0; i < 200 && await read() != expected; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(await read(), expected);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late FakeFirebaseFirestore fs;
  late SyncEngine engine;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await PreferencesService.init();
    db = await databaseFactoryFfiNoIsolate.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await DatabaseHelper.instance.createSchemaForTesting(db);
    DatabaseHelper.setDatabaseForTesting(db);
    fs = FakeFirebaseFirestore();
    engine = SyncEngine(
      dbHelper: DatabaseHelper.instance,
      firestore: fs,
      auth: _Auth(),
    );
  });

  tearDown(() async {
    engine.cancelAllSharedTripListeners();
    engine.dispose();
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
  });

  Future<int> liveRows(String table) async =>
      (await db.query(table, where: 'is_deleted = 0')).length;

  test(
    'a large first snapshot is applied in full, and local deletes still win',
    () async {
      // Deleted here after the remote copy was written: must not come back.
      await DatabaseHelper.instance.insertChecklistItem(
        _item(
          'gone',
          updatedAt: _t0.add(const Duration(hours: 1)),
          deleted: true,
        ),
      );
      await DatabaseHelper.instance.insertExpense(
        _expense(
          'gone',
          updatedAt: _t0.add(const Duration(hours: 1)),
        ).copyWith(isDeleted: true),
      );
      for (var i = 0; i < 40; i++) {
        await fs
            .collection('checklist_items')
            .doc('c$i')
            .set(_item('c$i').toJson());
        await fs
            .collection('expenses')
            .doc('e$i')
            .set(_expense('e$i').toJson());
      }
      await fs
          .collection('checklist_items')
          .doc('gone')
          .set(_item('gone').toJson());
      await fs
          .collection('expenses')
          .doc('gone')
          .set(_expense('gone').toJson());

      engine.listenToSharedTrip('t1');

      await _until(() => liveRows(AppConstants.tableChecklistItems), 40);
      await _until(() => liveRows(AppConstants.tableExpenses), 40);
      // Let the listeners finish the snapshot, then check nothing was resurrected.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(await liveRows(AppConstants.tableChecklistItems), 40);
      expect(await liveRows(AppConstants.tableExpenses), 40);
      final gone = await db.query(
        AppConstants.tableChecklistItems,
        where: 'id = ?',
        whereArgs: ['gone'],
      );
      expect(gone.single['is_deleted'], 1);
    },
  );
}
