// O6: packing item assignee on shared trips (model, DB v19, badge, picker, "mine" filter) and
// the "who owes whom" text export. O5: offline Arrival Guide facts and card.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/data/local_db/database_helper.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/budget/domain/emergency_guide.dart';
import 'package:packbuddy/features/budget/domain/settle_up.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/arrival_guide_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/settle_up_card.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:packbuddy/features/checklist/presentation/controllers/checklist_controller.dart';
import 'package:packbuddy/features/checklist/presentation/screens/checklist_screen.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _t0 = DateTime(2026, 7, 1);
final _en = lookupAppLocalizations(const Locale('en'));

Trip _trip({
  String destination = 'Rome, Italy',
  List<String> crew = const ['ali', 'mia@example.com'],
  DateTime? start,
}) => Trip(
  id: 't1',
  userId: 'me',
  title: 'Roma',
  destination: destination,
  startDate: start ?? DateTime.now().add(const Duration(days: 10)),
  endDate: (start ?? DateTime.now()).add(const Duration(days: 15)),
  defaultCurrency: 'EUR',
  createdAt: _t0,
  updatedAt: _t0,
  isShared: crew.isNotEmpty,
  collaborators: crew,
);

PackingItem _item(String id, {String? assignee}) => PackingItem(
  id: id,
  userId: 'me',
  tripId: 't1',
  name: 'Item $id',
  category: 'Diğer',
  createdAt: _t0,
  updatedAt: _t0,
  assignedToUid: assignee,
);

class _User extends Fake implements User {
  @override
  final String uid = 'me';
  @override
  final String? email = 'me@example.com';
  @override
  final String? displayName = 'Deniz';
}

class _Trips extends StateNotifier<TripState> implements TripController {
  _Trips(Trip trip) : super(TripState(trips: [trip]));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value();
}

class _Friends extends StateNotifier<FriendsState>
    implements FriendsController {
  _Friends() : super(const FriendsState());
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value();
}

class _Checklist extends ChecklistNotifier {
  final assigned = <(String, String?)>[];
  _Checklist(List<PackingItem> items)
    : super(null, ChecklistState(items: items, activeTripId: 't1'));

  @override
  Future<void> loadItems({String? tripId, String? userId}) async {}

  @override
  Future<void> assignMember(String id, String? memberId) async {
    assigned.add((id, memberId));
    state = state.copyWith(
      items: [
        for (final i in state.items)
          i.id == id
              ? i.copyWith(
                  assignedToUid: memberId,
                  clearAssignee: memberId == null,
                )
              : i,
      ],
    );
  }
}

void main() {
  group('O6: model and storage', () {
    test(
      'assignee survives SQLite and Firestore maps; clearAssignee unassigns',
      () {
        final item = _item('a', assignee: 'ali');
        expect(PackingItem.fromMap(item.toMap()).assignedToUid, 'ali');
        expect(item.toJson()['assigned_to_uid'], 'ali');
        expect(item.toJson()['assignedToUid'], 'ali');
        expect(PackingItem.fromJson(item.toJson()), item);
        expect(item.copyWith(name: 'x').assignedToUid, 'ali');
        expect(item.copyWith(clearAssignee: true).assignedToUid, isNull);
        expect(
          PackingItem.fromMap({...item.toMap(), 'assigned_to_uid': ''})
              .assignedToUid,
          isNull,
        );
      },
    );

    test('DB v19 adds assigned_to_uid to existing checklist rows', () async {
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await db.execute(
        'CREATE TABLE ${AppConstants.tableChecklistItems} (id TEXT PRIMARY KEY, name TEXT)',
      );
      await db.insert(AppConstants.tableChecklistItems, {
        'id': 'a',
        'name': 'x',
      });
      await DatabaseHelper.instance.upgradeSchemaForTesting(db, 18, 19);
      await DatabaseHelper.instance.upgradeSchemaForTesting(db, 18, 19);
      final cols = await db.rawQuery(
        'PRAGMA table_info(${AppConstants.tableChecklistItems})',
      );
      expect(cols.where((c) => c['name'] == 'assigned_to_uid'), hasLength(1));
      final row = (await db.query(AppConstants.tableChecklistItems)).single;
      expect(row['name'], 'x');
      expect(row['assigned_to_uid'], isNull);
      expect(AppConstants.databaseVersion, 19);
      await db.close();
    });
  });

  group('O6: shared packing list UI', () {
    Future<_Checklist> pump(
      WidgetTester tester, {
      required Trip trip,
      List<PackingItem>? items,
      Locale locale = const Locale('en'),
      Size size = const Size(390, 844),
    }) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final checklist = _Checklist(
        items ??
            [
              _item('a', assignee: 'ali'),
              _item('b', assignee: 'me'),
              _item('c'),
            ],
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWithValue(_User()),
            tripControllerProvider.overrideWith((ref) => _Trips(trip)),
            friendsControllerProvider.overrideWith((ref) => _Friends()),
            checklistControllerProvider.overrideWith((ref) => checklist),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ChecklistScreen(tripId: 't1', tripTitle: 'Roma'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      return checklist;
    }

    testWidgets('badges show assignees; the picker assigns and unassigns', (
      tester,
    ) async {
      final checklist = await pump(tester, trip: _trip());
      expect(find.text('@${_en.collabYou}'), findsOneWidget);
      expect(find.text(_en.packingAssign), findsOneWidget);

      await tester.tap(find.byKey(const Key('packing_assign_c')));
      await tester.pumpAndSettle();
      expect(find.text(_en.packingAssignTitle), findsOneWidget);
      expect(find.text('mia@example.com'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('packing_assignee_mia@example.com')),
      );
      await tester.pumpAndSettle();
      expect(checklist.assigned.last, ('c', 'mia@example.com'));
      expect(find.text('@mia@example.com'), findsOneWidget);

      await tester.tap(find.byKey(const Key('packing_assign_c')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('packing_assignee_none')));
      await tester.pumpAndSettle();
      expect(checklist.assigned.last, ('c', null));
    });

    testWidgets('"Assigned to me" keeps only my items', (tester) async {
      await pump(tester, trip: _trip());
      expect(find.text('Item a'), findsOneWidget);
      await tester.tap(find.byKey(const Key('packing_filter_mine')));
      await tester.pumpAndSettle();
      expect(find.text('Item b'), findsOneWidget);
      expect(find.text('Item a'), findsNothing);
      expect(find.text('Item c'), findsNothing);
    });

    testWidgets('a personal trip has no badges and no filter', (tester) async {
      await pump(tester, trip: _trip(crew: const []));
      expect(find.byKey(const Key('packing_filter_mine')), findsNothing);
      expect(find.text(_en.packingAssign), findsNothing);
    });

    testWidgets('20 languages at 320x568 without overflow', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await pump(
          tester,
          trip: _trip(),
          locale: locale,
          size: const Size(320, 568),
        );
        expect(tester.takeException(), isNull, reason: '$locale');
      }
    });
  });

  test(
    'O6: "who owes whom" text names every transfer in the trip currency',
    () {
      final text = SettleUpCard.shareText(
        l10n: _en,
        tripTitle: 'Roma',
        transfers: const [DebtTransfer('ali', 'me', 1250)],
        labelOf: (id) => id == 'me' ? 'Deniz' : 'Ali',
        currency: 'EUR',
      );
      expect(text, startsWith('${_en.settleUpTitle} · Roma'));
      expect(
        text,
        contains(_en.settleUpTransferSemantics('Ali', 'Deniz', '€12.50')),
      );
      expect(text, endsWith(_en.shareFooterShort));
    },
  );

  group('O5: Arrival Guide', () {
    test('power from the guide, tip, driving side and transit card', () {
      final jp = ArrivalFacts.of(EmergencyGuide.forCountry('JP'));
      expect(jp.voltage, '100V · 50/60Hz');
      expect(jp.plugTypes, 'A / B');
      expect(jp.drivesOnLeft, isTrue);
      expect(jp.tipping, '0%');
      expect(jp.transitCard, 'Suica / PASMO');

      final de = ArrivalFacts.of(EmergencyGuide.forCountry('DE'));
      expect(de.voltage, '230V · 50Hz');
      expect(de.drivesOnLeft, isFalse);

      // Regional fallback: power and driving side only.
      final pt = ArrivalFacts.of(EmergencyGuide.forCountry('PT'));
      expect(pt.voltage, '230V · 50Hz');
      expect(pt.tipping, isNull);
      expect(pt.transitCard, isNull);
      expect(
        ArrivalFacts.of(EmergencyGuide.forCountry('IE')).drivesOnLeft,
        isTrue,
      );
    });

    Widget card(Trip trip, Locale locale) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ArrivalGuideCard(trip: trip),
        ),
      ),
    );

    testWidgets('card: four tiles for a known country, nothing without one', (
      tester,
    ) async {
      await tester.pumpWidget(
        card(_trip(destination: 'Tokyo, Japan'), const Locale('en')),
      );
      expect(find.text('100V · 50/60Hz'), findsOneWidget);
      expect(find.text(_en.arrivalPlug('A / B')), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text(_en.arrivalDriveLeft), findsOneWidget);
      expect(find.text('Suica / PASMO'), findsOneWidget);

      await tester.pumpWidget(
        card(_trip(destination: 'Somewhere'), const Locale('en')),
      );
      expect(find.byKey(const Key('arrival_guide_card')), findsNothing);
    });

    testWidgets('card: 20 languages at 320 dp and 1.3x text without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568) * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final locale in AppLocalizations.supportedLocales) {
        await tester.pumpWidget(
          card(_trip(destination: 'Toronto, Canada'), locale),
        );
        expect(tester.takeException(), isNull, reason: '$locale');
      }
    });
  });
}
