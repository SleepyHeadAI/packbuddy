import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/data/local_db/database_helper.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';

import '../support/unwrapped_source.dart';

Trip _trip({
  required String owner,
  List<String> collaborators = const [],
  bool shared = false,
}) => Trip(
  id: 'trip-$owner',
  userId: owner,
  title: 'Rome',
  destination: 'Rome',
  startDate: DateTime(2026, 5, 1),
  endDate: DateTime(2026, 5, 7),
  budgetLimit: 1000,
  defaultCurrency: 'EUR',
  isShared: shared,
  collaborators: collaborators,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sync = readUnwrappedSource('lib/data/sync_engine/sync_engine.dart');
  final db = File('lib/data/local_db/database_helper.dart').readAsStringSync();

  group('#1 Firebase billing: delta sync, indexes, heartbeat', () {
    test('collection reads page on the server stamp after the first full sync (Sync v2)', () {
      expect(
        sync,
        contains(
          '.where(SyncMerge.serverStamp, isGreaterThan: Timestamp.fromMicrosecondsSinceEpoch(since))',
        ),
      );
      // Full read stays for the first sync / missing index
      expect(sync, contains('snap = await query.get();'));
      expect('await pull('.allMatches(sync).length, greaterThanOrEqualTo(6));
    });

    test('composite indexes exist for every delta query (incl. itinerary_items and settlements)', () {
      final idx = jsonDecode(
        File('firestore.indexes.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final keys = (idx['indexes'] as List).map((i) {
        final fields = (i['fields'] as List)
            .map((f) => f['fieldPath'])
            .join(',');
        return '${i['collectionGroup']}|$fields';
      }).toSet();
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
      expect(keys, contains('expenses|trip_id,server_updated_at'));
      expect(keys, contains('itinerary_items|trip_id,server_updated_at'));
    });

    test('heartbeat is 30 minutes and foreground-only', () {
      expect(SyncEngine.heartbeatInterval, const Duration(minutes: 30));
      expect(sync, contains('with WidgetsBindingObserver'));
      expect(sync, contains('void didChangeAppLifecycleState('));
      expect(sync, contains('lifecycle == AppLifecycleState.resumed'));
      expect(sync, isNot(contains('Duration(minutes: 5)')));
    });
  });

  group('#2 #3 #4 shared trips and users/{uid} traffic', () {
    test(
      'shared trip children are fetched with whereIn chunks of 30 (no N+1)',
      () {
        expect(SyncEngine.whereInChunkSize, 30);
        // One chunked reader serves expenses, itinerary items and (Phase 4) settlements.
        expect("where('trip_id', whereIn: chunk)".allMatches(sync).length, 1);
        for (final c in ['expenses', 'itinerary_items', 'settlements']) {
          expect(sync, contains("pullShared('$c'"));
        }
        expect(sync, isNot(contains("where('trip_id', isEqualTo: t.id)")));
      },
    );

    test(
      'lastActiveAt is throttled and storage metering only writes on change',
      () {
        expect(SyncEngine.lastActiveWriteInterval, const Duration(hours: 1));
        expect(
          sync,
          contains(
            'nowForActive.difference(_lastActiveWrittenAt!) >= lastActiveWriteInterval',
          ),
        );
        expect(sync, contains('if (knownValue != totalStorage)'));
      },
    );

    test(
      'sync reuses the live users/{uid} snapshot instead of an extra get()',
      () {
        expect(
          sync,
          contains('_latestUserDocData = Map<String, dynamic>.from(data);'),
        );
        expect(
          sync,
          contains(
            '(_userDocSubscription != null && _latestUserDocUid == uid) ? _latestUserDocData : null',
          ),
        );
      },
    );
  });

  group('#5 admin read protection (web admin panel, admin-panel/)', () {
    final reads = File('admin-panel/src/lib/reads.ts').readAsStringSync();

    test(
      'lists are 25-row cursor pages and numbers are server-side aggregations',
      () {
        expect(reads, contains('export const PAGE_SIZE = 25;'));
        expect(reads, contains('query(q, startAfter(after), limit(n))'));
        expect(reads, contains('getCountFromServer(q)'));
        expect(reads, contains('getAggregateFromServer(q, spec)'));
      },
    );

    test('no live listeners; Firestore is read only through reads.ts (ESLint-enforced)', () {
      expect(
        File('admin-panel/eslint.config.js').readAsStringSync(),
        contains("'onSnapshot', 'getDocs', 'getDoc'"),
      );
      final sources = Directory('admin-panel/src')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.ts') || f.path.endsWith('.tsx'));
      for (final f in sources) {
        expect(
          f.readAsStringSync(),
          isNot(contains('onSnapshot(')),
          reason: f.path,
        );
      }
    });

    test('the mobile app ships no admin code', () {
      expect(Directory('lib/features/admin').existsSync(), isFalse);
    });
  });

  group('#16 local SQLite account isolation', () {
    test('own trip is visible', () {
      expect(DatabaseHelper.isTripVisibleTo(_trip(owner: 'me'), 'me'), isTrue);
    });

    test(
      'another account\'s shared trip is hidden unless it lists the user',
      () {
        final foreignShared = _trip(
          owner: 'other',
          shared: true,
          collaborators: ['someone@x.com'],
        );
        expect(
          DatabaseHelper.isTripVisibleTo(
            foreignShared,
            'me',
            email: 'me@x.com',
          ),
          isFalse,
        );
      },
    );

    test(
      'collaborator by uid or (case-insensitive) e-mail sees the shared trip',
      () {
        expect(
          DatabaseHelper.isTripVisibleTo(
            _trip(owner: 'other', shared: true, collaborators: ['me']),
            'me',
          ),
          isTrue,
        );
        expect(
          DatabaseHelper.isTripVisibleTo(
            _trip(owner: 'other', shared: true, collaborators: ['Me@X.com']),
            'me',
            email: 'me@x.com',
          ),
          isTrue,
        );
      },
    );

    test(
      'guest rows (empty user_id) are not returned to a signed-in account',
      () {
        expect(DatabaseHelper.isTripVisibleTo(_trip(owner: ''), 'me'), isFalse);
        final getTrips = db.substring(
          db.indexOf('Future<List<Trip>> getTrips('),
          db.indexOf('/// Retrieves a single trip by ID'),
        );
        expect(getTrips, isNot(contains("user_id = ''")));
        expect(getTrips, isNot(contains("LIKE '%isShared%true%'")));
        expect(
          getTrips,
          contains('isTripVisibleTo(t, effectiveUserId, email: email)'),
        );
      },
    );
  });

  group('#17 widget receiver lockdown', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final provider = File(
      'android/app/src/main/kotlin/com/sleepyhead/packbuddy/PackBuddyWidgetProvider.kt',
    ).readAsStringSync();
    final receiver = File(
      'android/app/src/main/kotlin/com/sleepyhead/packbuddy/PackBuddyWidgetActionReceiver.kt',
    ).readAsStringSync();

    test('custom widget actions are not exposed by exported providers', () {
      expect(
        manifest,
        isNot(
          contains('com.sleepyhead.packbuddy.action.QUICK_EXPENSE_INCREMENT'),
        ),
      );
      expect(manifest, isNot(contains('com.sleepyhead.packbuddy.action.')));
      expect(
        RegExp(
          r'android:name="\.PackBuddyWidgetActionReceiver"\s*android:exported="false"',
        ).hasMatch(manifest),
        isTrue,
      );
    });

    test('widget buttons target the non-exported receiver; provider ignores direct custom actions', () {
      expect(
        provider,
        contains('Intent(context, PackBuddyWidgetActionReceiver::class.java)'),
      );
      final onReceive = provider.substring(
        provider.indexOf('override fun onReceive('),
        provider.indexOf('fun handleWidgetAction('),
      );
      expect(onReceive, isNot(contains('ACTION_QUICK_EXPENSE_INCREMENT')));
      expect(
        receiver,
        contains('provider.handleWidgetAction(context, intent)'),
      );
      expect(
        receiver,
        contains('info.provider.packageName != context.packageName'),
      );
    });
  });

  group('#20 Firebase App Check', () {
    test('activated at startup: Play Integrity in release, debug provider otherwise, never crashes', () {
      // Whitespace-insensitive: main.dart is `dart format`ted (line breaks may move).
      final main = File('lib/main.dart')
          .readAsStringSync()
          .replaceAll(RegExp(r'\s+'), ' ');
      expect(main, contains('FirebaseAppCheck.instance.activate('));
      expect(
        main,
        contains(
          'kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug',
        ),
      );
      expect(
        main,
        contains("debugPrint('[AppCheck] Activation notice: \$e');"),
      );
    });
  });

  group('#14 quota flag stays intact across copyWith', () {
    test('SyncState keeps quota flag', () {
      const s = SyncState(isCloudQuotaExceeded: true, quotaSkippedFiles: 1);
      expect(
        s.copyWith(status: SyncStatus.upToDate).isCloudQuotaExceeded,
        isTrue,
      );
    });
  });
}
