// Phase 5 quick wins: activity search, "Open in Maps", document expiry, activity reminders and
// budget 80 % / 100 % alerts. Widgets run in all 20 languages, light + dark, at 320x568 and RTL (ar).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:packbuddy/core/services/map_launcher.dart';
import 'package:packbuddy/core/services/notification_service.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/travel_reminders.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/core/utils/currency_formatter.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/data/local_db/database_helper.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settlement.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/features/itinerary/presentation/controllers/itinerary_controller.dart';
import 'package:packbuddy/features/itinerary/presentation/screens/itinerary_screen.dart';
import 'package:packbuddy/features/itinerary/presentation/screens/widgets/day_timeline_card.dart';
import 'package:packbuddy/features/profile/domain/user_profile.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/features/search/domain/search_result.dart';
import 'package:packbuddy/features/search/presentation/controllers/search_controller.dart';
import 'package:packbuddy/features/search/presentation/screens/global_search_screen.dart';
import 'package:packbuddy/features/search/presentation/screens/widgets/search_filter_bar.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/settings_screen.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/document_expiry_widgets.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _now = DateTime(2026, 12, 1, 10);
final _en = lookupAppLocalizations(const Locale('en'));

Trip _trip(
  String id, {
  String owner = 'me',
  double? budget,
  DateTime? end,
  bool shared = false,
  List<String> crew = const [],
  bool deleted = false,
}) => Trip(
  id: id,
  userId: owner,
  title: 'Roma $id',
  destination: 'Roma',
  startDate: DateTime(2026, 11, 28),
  endDate: end ?? DateTime(2026, 12, 6),
  defaultCurrency: 'EUR',
  budgetLimit: budget,
  createdAt: _now,
  updatedAt: _now,
  isShared: shared,
  collaborators: crew,
  isDeleted: deleted,
);

ItineraryItem _activity(
  String id, {
  String tripId = 't1',
  String title = 'Colosseum tour',
  String? time = '09:30',
  String? location = 'Colosseum, Rome',
  String? description,
  bool done = false,
  bool deleted = false,
  int day = 3,
}) => ItineraryItem(
  id: id,
  userId: 'me',
  tripId: tripId,
  dayNumber: day,
  date: '2026-12-03',
  time: time,
  title: title,
  location: location,
  description: description,
  isCompleted: done,
  isDeleted: deleted,
  createdAt: _now,
  updatedAt: _now,
);

Document _doc(String id, DateTime? expiry, {bool deleted = false}) => Document(
  id: id,
  userId: 'me',
  title: 'Passport',
  category: 'Passport',
  localImagePath: '',
  createdAt: _now,
  updatedAt: _now,
  isDeleted: deleted,
  expiryDate: expiry,
);

Future<void> _phone(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(320, 568));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Widget _app(
  Widget home, {
  Locale locale = const Locale('en'),
  bool dark = false,
  List<Override> overrides = const [],
}) => ProviderScope(
  key: UniqueKey(),
  overrides: overrides,
  child: MaterialApp(
    locale: locale,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

class _FakeTrips extends StateNotifier<TripState> implements TripController {
  _FakeTrips(List<Trip> trips) : super(TripState(trips: trips));
  int activitySyncs = 0;

  @override
  Future<void> syncActivityReminders() async => activitySyncs++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeVault extends StateNotifier<VaultState> implements VaultController {
  _FakeVault() : super(const VaultState());
  int expirySyncs = 0;

  @override
  Future<void> syncExpiryReminders() async => expirySyncs++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeItinerary extends StateNotifier<ItineraryState>
    implements ItineraryController {
  _FakeItinerary() : super(const ItineraryState(tripId: 't1', totalDays: 4));

  @override
  void selectDay(int day) => state = state.copyWith(selectedDay: day);

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeSync extends StateNotifier<SyncState> implements SyncEngine {
  _FakeSync() : super(const SyncState(status: SyncStatus.upToDate));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePro extends StateNotifier<ProSubscriptionState>
    implements MockRevenueCatNotifier {
  _FakePro() : super(const ProSubscriptionState());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfile extends StateNotifier<ProfileState>
    implements ProfileController {
  _FakeProfile()
    : super(
        ProfileState(
          profile: UserProfile(
            uid: 'me',
            displayName: 'Ece',
            email: 'ece@example.com',
            createdAt: DateTime(2026),
          ),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePacking extends StateNotifier<bool>
    implements PackingRemindersNotifier {
  _FakePacking() : super(true);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeNotificationService notifications;
  late TravelReminders reminders;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    notifications = FakeNotificationService();
    reminders = TravelReminders(notifications, clock: () => _now);
  });

  // -------------------------------------------------------------------- 1. search
  group('1. Global search over itinerary activities', () {
    late Database db;

    setUp(() async {
      db = await databaseFactoryFfiNoIsolate.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createSchemaForTesting(db);
      DatabaseHelper.setDatabaseForTesting(db);
    });

    tearDown(() async {
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
    });

    test('maps an activity row to a result that knows its trip and day', () {
      final r = SearchResult.fromMap({
        ..._activity('a1').toMap(),
        'search_type': 'itinerary',
        'updated_at': _now.millisecondsSinceEpoch,
      });
      expect(r.type, SearchResultType.itinerary);
      expect(r.tripId, 't1');
      expect(r.dayNumber, 3);
      expect(r.subtitle, 'Colosseum, Rome • 2026-12-03 09:30');
      expect(r.icon, Icons.event_note_rounded);
    });

    test('finds activities of owned and shared trips by title, place or note; never hidden or deleted ones', () async {
      final h = DatabaseHelper.instance;
      await h.insertTrip(_trip('t1'));
      await h.insertTrip(
        _trip('t2', owner: 'other', shared: true, crew: ['me']),
      );
      await h.insertTrip(_trip('t3', owner: 'other')); // not shared with me
      await h.insertTrip(_trip('t4', deleted: true));
      await h.insertItineraryItem(_activity('a1').toMap());
      await h.insertItineraryItem(
        _activity(
          'a2',
          tripId: 't2',
          title: 'Vatican',
          location: 'Rome',
          description: 'next to the colosseum',
        ).toMap(),
      );
      await h.insertItineraryItem(
        _activity(
          'a3',
          tripId: 't1',
          title: 'Dinner',
          location: 'Colosseo Trattoria',
        ).toMap(),
      );
      await h.insertItineraryItem(_activity('a4', tripId: 't3').toMap());
      await h.insertItineraryItem(_activity('a5', tripId: 't4').toMap());
      await h.insertItineraryItem(_activity('a6').toMap());
      await h.deleteItineraryItem('a6');

      final rows = await h.globalSearch(query: 'colos', userId: 'me');
      final activities = rows
          .where((r) => r['search_type'] == 'itinerary')
          .map((r) => r['id'])
          .toSet();
      expect(activities, {'a1', 'a2', 'a3'});
    });

    test('the Activities filter keeps only activity results', () async {
      // Signed-out (guest) data: no Firebase user in tests.
      final container = ProviderContainer(
        overrides: [authUserProvider.overrideWithValue(null)],
      );
      addTearDown(container.dispose);
      await DatabaseHelper.instance.insertTrip(_trip('t1', owner: ''));
      await DatabaseHelper.instance.insertItineraryItem(
        _activity('a1', title: 'Roma walk').toMap(),
      );

      final search = container.read(globalSearchControllerProvider.notifier);
      await search.executeSearch('Roma');
      expect(
        container
            .read(globalSearchControllerProvider)
            .allResults
            .map((r) => r.type)
            .toSet(),
        {SearchResultType.trip, SearchResultType.itinerary},
      );
      search.setFilter(SearchFilter.activities);
      expect(
        container
            .read(globalSearchControllerProvider)
            .filteredResults
            .map((r) => r.id),
        ['a1'],
      );
    });

    testWidgets(
      'the Activities chip is localized in all 20 languages, light/dark, 320 px and RTL',
      (tester) async {
        await _phone(tester);
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          for (final dark in [false, true]) {
            await tester.pumpWidget(
              _app(
                Scaffold(
                  body: SearchFilterBar(
                    selectedFilter: SearchFilter.activities,
                    onFilterSelected: (_) {},
                    languageCode: locale.languageCode,
                    counts: const {SearchFilter.activities: 2},
                  ),
                ),
                locale: locale,
                dark: dark,
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: '$locale dark=$dark',
            );
            expect(
              find.text('${l10n.searchFilterActivities} (2)'),
              findsOneWidget,
              reason: '$locale',
            );
          }
        }
        expect(
          Directionality.of(tester.element(find.byType(SearchFilterBar))),
          TextDirection.ltr,
        );
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: SearchFilterBar(
                selectedFilter: SearchFilter.all,
                onFilterSelected: (_) {},
                languageCode: 'ar',
              ),
            ),
            locale: const Locale('ar'),
          ),
        );
        expect(
          Directionality.of(tester.element(find.byType(SearchFilterBar))),
          TextDirection.rtl,
        );
      },
    );

    testWidgets(
      'tapping an activity opens its trip plan on that day; a missing trip says so',
      (tester) async {
        await _phone(tester);
        const hit = SearchResult(
          id: 'a1',
          title: 'Colosseum tour',
          subtitle: 'Colosseum, Rome',
          type: SearchResultType.itinerary,
          tripId: 't1',
          dayNumber: 3,
        );
        final itinerary = _FakeItinerary();
        Override searchWith(SearchResult r) =>
            globalSearchControllerProvider.overrideWith((ref) {
              final c = GlobalSearchController(ref);
              c.state = SearchState(
                query: 'colos',
                allResults: [r],
                filteredResults: [r],
              );
              return c;
            });

        await tester.pumpWidget(
          _app(
            const GlobalSearchScreen(),
            overrides: [
              searchWith(hit),
              tripControllerProvider.overrideWith(
                (ref) => _FakeTrips([_trip('t1')]),
              ),
              itineraryControllerFamily('t1').overrideWith((ref) => itinerary),
            ],
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Colosseum tour'));
        await tester.pumpAndSettle();
        expect(find.byType(ItineraryScreen), findsOneWidget);
        expect(
          tester
              .widget<ItineraryScreen>(find.byType(ItineraryScreen))
              .initialDay,
          3,
        );
        expect(itinerary.state.selectedDay, 3);

        await tester.pumpWidget(
          _app(
            const GlobalSearchScreen(),
            overrides: [
              searchWith(hit),
              tripControllerProvider.overrideWith(
                (ref) => _FakeTrips(const []),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Colosseum tour'));
        await tester.pump();
        expect(find.byType(ItineraryScreen), findsNothing);
        expect(find.text(_en.searchTripNotFound), findsOneWidget);
      },
    );
  });

  // ---------------------------------------------------------------------- 2. maps
  group('2. Open in Maps', () {
    final launched = <Uri>[];
    late Future<bool> Function(Uri) original;

    setUp(() {
      launched.clear();
      original = MapLauncher.launch;
    });
    tearDown(() => MapLauncher.launch = original);

    test('geo: intent first, then a fixed-host https search; the place stays an encoded value', () async {
      expect(
        MapLauncher.geoUri(' Colosseum, Rome ').toString(),
        'geo:0,0?q=Colosseum%2C%20Rome',
      );
      final web = MapLauncher.webUri('Café & Bar #1?x=evil');
      expect(web.scheme, 'https');
      expect(web.host, 'www.google.com');
      expect(web.queryParameters, {
        'api': '1',
        'query': 'Café & Bar #1?x=evil',
      });
      expect(web.fragment, isEmpty);

      MapLauncher.launch = (uri) async {
        launched.add(uri);
        return uri.scheme == 'https';
      };
      expect(await MapLauncher.open('Colosseum'), isTrue);
      expect(launched.map((u) => u.scheme), ['geo', 'https']);

      launched.clear();
      MapLauncher.launch = (uri) async => throw Exception('no activity');
      expect(await MapLauncher.open('Colosseum'), isFalse);

      MapLauncher.launch = (uri) async {
        launched.add(uri);
        return true;
      };
      launched.clear();
      expect(await MapLauncher.open('   '), isFalse);
      expect(launched, isEmpty);
    });

    testWidgets(
      'a viewer sees the map action whenever a place is set, in 20 languages, light/dark, 320 px',
      (tester) async {
        await _phone(tester);
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          for (final dark in [false, true]) {
            // Read-only card (no edit/delete/toggle callbacks) = viewer of a shared trip.
            await tester.pumpWidget(
              _app(
                Scaffold(
                  body: SingleChildScrollView(
                    child: DayTimelineCard(
                      item: _activity('a1'),
                      languageCode: locale.languageCode,
                    ),
                  ),
                ),
                locale: locale,
                dark: dark,
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: '$locale dark=$dark',
            );
            expect(
              find.byTooltip(l10n.itineraryOpenInMaps),
              findsOneWidget,
              reason: '$locale',
            );
            expect(find.byIcon(Icons.edit_outlined), findsNothing);
          }
        }
      },
    );

    testWidgets(
      'no place, no map action; RTL keeps it; a failed launch explains itself',
      (tester) async {
        await _phone(tester);
        for (final place in [null, '', '   ']) {
          await tester.pumpWidget(
            _app(
              Scaffold(
                body: DayTimelineCard(
                  item: _activity('a1', location: place),
                  languageCode: 'en',
                ),
              ),
            ),
          );
          expect(
            find.byKey(const ValueKey('open_in_maps_a1')),
            findsNothing,
            reason: '"$place"',
          );
        }

        final ar = lookupAppLocalizations(const Locale('ar'));
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: DayTimelineCard(item: _activity('a1'), languageCode: 'ar'),
            ),
            locale: const Locale('ar'),
            dark: true,
          ),
        );
        expect(
          Directionality.of(tester.element(find.byType(DayTimelineCard))),
          TextDirection.rtl,
        );
        expect(find.byTooltip(ar.itineraryOpenInMaps), findsOneWidget);

        MapLauncher.launch = (uri) async {
          launched.add(uri);
          return false;
        };
        await tester.tap(find.byKey(const ValueKey('open_in_maps_a1')));
        await tester.pump();
        expect(launched.first.toString(), startsWith('geo:0,0?q=Colosseum'));
        expect(find.text(ar.itineraryMapOpenFailed), findsOneWidget);

        launched.clear();
        MapLauncher.launch = (uri) async {
          launched.add(uri);
          return true;
        };
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: DayTimelineCard(item: _activity('a1'), languageCode: 'en'),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('open_in_maps_a1')));
        await tester.pump();
        expect(launched, hasLength(1));
        expect(find.text(_en.itineraryMapOpenFailed), findsNothing);
      },
    );
  });

  // ------------------------------------------------------------- 3. document expiry
  group('3. Document expiry date and reminders', () {
    test(
      'status: valid on the expiry day, soon within 30 days, expired after',
      () {
        expect(_doc('d', null).expiryStatus(_now), DocumentExpiryStatus.none);
        expect(
          _doc('d', DateTime(2026, 12, 1)).expiryStatus(_now),
          DocumentExpiryStatus.expiringSoon,
        );
        expect(_doc('d', DateTime(2026, 12, 1)).daysUntilExpiry(_now), 0);
        expect(
          _doc('d', DateTime(2026, 12, 31)).expiryStatus(_now),
          DocumentExpiryStatus.expiringSoon,
        );
        expect(
          _doc('d', DateTime(2027, 1, 1)).expiryStatus(_now),
          DocumentExpiryStatus.valid,
        );
        expect(
          _doc('d', DateTime(2026, 11, 30)).expiryStatus(_now),
          DocumentExpiryStatus.expired,
        );
        // DST change inside the window does not shorten the count.
        expect(
          _doc(
            'd',
            DateTime(2027, 4, 1),
          ).daysUntilExpiry(DateTime(2027, 3, 1, 23)),
          31,
        );
      },
    );

    test('schedule: 09:00, 30 and 7 days before; only future ones', () {
      final far = TravelReminders.documentSchedule(
        _doc('d', DateTime(2027, 1, 15)),
        _now,
      );
      expect(far.map((r) => r.when), [
        DateTime(2026, 12, 16, 9),
        DateTime(2027, 1, 8, 9),
      ]);
      expect(far.map((r) => r.daysLeft), [30, 7]);
      expect(
        far.every(
          (r) =>
              r.id >= ReminderIds.documentStart &&
              r.id < ReminderIds.documentEnd,
        ),
        isTrue,
      );

      expect(
        TravelReminders.documentSchedule(
          _doc('d', DateTime(2026, 12, 11)),
          _now,
        ).map((r) => r.daysLeft),
        [7],
      );
      expect(
        TravelReminders.documentSchedule(
          _doc('d', DateTime(2026, 12, 5)),
          _now,
        ),
        isEmpty,
      );
      expect(
        TravelReminders.documentSchedule(
          _doc('d', DateTime(2027, 1, 15), deleted: true),
          _now,
        ),
        isEmpty,
      );
    });

    test(
      'add, edit, clear and delete keep the scheduled reminders in step',
      () async {
        await reminders.syncDocument(_doc('d1', DateTime(2027, 1, 15)));
        expect(notifications.reminders.values.map((r) => r.when), [
          DateTime(2026, 12, 16, 9),
          DateTime(2027, 1, 8, 9),
        ]);
        final first = notifications.reminders.values.first;
        final date = AppDateFormatter.formatYMMMd(
          DateTime(2027, 1, 15),
          locale: 'en',
        );
        expect(first.title, _en.notificationDocumentExpiryTitle('Passport'));
        expect(first.body, _en.notificationDocumentExpiryBody(30, date));
        expect(first.payload, 'vault:d1');

        // Edit: a new date replaces the old reminders (same ids, new times).
        await reminders.syncDocument(_doc('d1', DateTime(2027, 2, 20)));
        expect(notifications.reminders.values.map((r) => r.when), [
          DateTime(2027, 1, 21, 9),
          DateTime(2027, 2, 13, 9),
        ]);

        // Clearing the date or deleting the document cancels them.
        await reminders.syncDocument(_doc('d1', null));
        expect(notifications.reminders, isEmpty);
        await reminders.syncDocument(_doc('d1', DateTime(2027, 2, 20)));
        await reminders.cancelDocument('d1');
        expect(notifications.reminders, isEmpty);

        // Switch off: nothing is scheduled.
        await PreferencesService.instance.setReminderEnabled(
          ReminderKind.documentExpiry.prefKey,
          false,
        );
        await reminders.syncDocument(_doc('d1', DateTime(2027, 2, 20)));
        expect(notifications.reminders, isEmpty);
      },
    );

    test('a full resync drops reminders of documents that are gone and leaves other kinds alone', () async {
      await reminders.syncDocument(_doc('gone', DateTime(2027, 1, 15)));
      await reminders.syncActivities([_activity('a1')]);
      await reminders.resyncDocuments([_doc('kept', DateTime(2027, 1, 15))]);
      expect(
        notifications.cancelledRanges,
        contains((ReminderIds.documentStart, ReminderIds.documentEnd)),
      );
      expect(
        notifications.reminders.keys,
        containsAll([
          ReminderIds.document('kept', 0),
          ReminderIds.activity('a1'),
        ]),
      );
      expect(
        notifications.reminders.keys,
        isNot(contains(ReminderIds.document('gone', 0))),
      );
    });

    testWidgets(
      'badge: expired / soon / valid in 20 languages, light/dark, 320 px and RTL',
      (tester) async {
        await _phone(tester);
        final today = DateTime.now();
        final docs = {
          'expired': _doc('x', today.subtract(const Duration(days: 3))),
          'expiringSoon': _doc('s', today.add(const Duration(days: 12))),
          'valid': _doc('v', today.add(const Duration(days: 400))),
        };
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          for (final dark in [false, true]) {
            await tester.pumpWidget(
              _app(
                Scaffold(
                  body: Column(
                    children: [
                      for (final d in docs.values)
                        DocumentExpiryBadge(document: d),
                      DocumentExpiryBadge(
                        document: docs['valid']!,
                        showValid: false,
                      ),
                      DocumentExpiryBadge(document: _doc('n', null)),
                    ],
                  ),
                ),
                locale: locale,
                dark: dark,
              ),
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '$locale dark=$dark',
            );
            expect(
              find.text(l10n.documentExpired),
              findsOneWidget,
              reason: '$locale',
            );
            expect(
              find.text(l10n.documentExpiresIn(12)),
              findsOneWidget,
              reason: '$locale',
            );
            expect(
              find.byKey(const ValueKey('document_expiry_badge_valid')),
              findsOneWidget,
              reason: 'grid hides valid',
            );
          }
        }
        await tester.pumpWidget(
          _app(
            Scaffold(body: DocumentExpiryBadge(document: docs['expired']!)),
            locale: const Locale('ar'),
          ),
        );
        expect(
          Directionality.of(tester.element(find.byType(DocumentExpiryBadge))),
          TextDirection.rtl,
        );
      },
    );

    testWidgets('field: optional date picker with a clear button', (
      tester,
    ) async {
      await _phone(tester);
      DateTime? value;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => DocumentExpiryField(
                value: value,
                onChanged: (d) => setState(() => value = d),
              ),
            ),
          ),
        ),
      );
      expect(find.text(_en.documentExpiryDateAdd), findsOneWidget);
      expect(find.byKey(const ValueKey('document_expiry_clear')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('document_expiry_field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(value?.day, 15);
      expect(
        find.text(AppDateFormatter.formatYMMMd(value!, locale: 'en')),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip(_en.documentExpiryDateClear));
      await tester.pump();
      expect(value, isNull);
      expect(find.text(_en.documentExpiryDateAdd), findsOneWidget);
    });
  });

  // ---------------------------------------------------------- 4. activity reminders
  group('4. Activity start reminders', () {
    test('start time parsing, including legacy "start - end" ranges', () {
      expect(
        TravelReminders.activityStart(_activity('a', time: '09:30')),
        DateTime(2026, 12, 3, 9, 30),
      );
      expect(
        TravelReminders.activityStart(_activity('a', time: ' 9:05 ')),
        DateTime(2026, 12, 3, 9, 5),
      );
      expect(
        TravelReminders.activityStart(_activity('a', time: '18:30 - 20:30')),
        DateTime(2026, 12, 3, 18, 30),
      );
      for (final bad in [null, '', 'abc', '25:00', '10:75']) {
        expect(
          TravelReminders.activityStart(_activity('a', time: bad)),
          isNull,
          reason: '$bad',
        );
      }
    });

    test('when to remind: lead time before start, never for done, off or past activities', () {
      final item = _activity('a');
      expect(
        TravelReminders.activityReminderTime(item, 30, _now),
        DateTime(2026, 12, 3, 9),
      );
      expect(TravelReminders.activityReminderTime(item, 0, _now), isNull);
      expect(
        TravelReminders.activityReminderTime(
          _activity('a', done: true),
          30,
          _now,
        ),
        isNull,
      );
      expect(
        TravelReminders.activityReminderTime(
          item,
          30,
          DateTime(2026, 12, 3, 9, 10),
        ),
        isNull,
      );
    });

    test('schedules with the place, follows lead-time changes, completion and resync', () async {
      await reminders.syncActivities([
        _activity('a1'),
        _activity('a2', location: null, time: '18:30 - 20:30'),
      ]);
      final a1 = notifications.reminders[ReminderIds.activity('a1')]!;
      expect(a1.when, DateTime(2026, 12, 3, 9));
      expect(a1.title, _en.notificationActivityTitle('Colosseum tour'));
      expect(
        a1.body,
        _en.notificationActivityBodyWithPlace('09:30', 'Colosseum, Rome'),
      );
      expect(a1.payload, 'trip:t1');
      expect(
        notifications.reminders[ReminderIds.activity('a2')]!.body,
        _en.notificationActivityBody('18:30'),
      );

      await PreferencesService.instance.setActivityReminderMinutes('a1', 60);
      await reminders.syncActivities([_activity('a1')]);
      expect(
        notifications.reminders[ReminderIds.activity('a1')]!.when,
        DateTime(2026, 12, 3, 8, 30),
      );

      await reminders.syncActivities([_activity('a1', done: true)]);
      expect(
        notifications.reminders.containsKey(ReminderIds.activity('a1')),
        isFalse,
      );

      await PreferencesService.instance.setActivityReminderMinutes('a2', 0);
      await reminders.syncActivities([_activity('a2', time: '18:30')]);
      expect(notifications.reminders, isEmpty);

      await reminders.syncActivities([_activity('a1')]);
      await reminders.resyncActivities(const []);
      expect(notifications.reminders, isEmpty);
      expect(notifications.cancelledRanges.last, (
        ReminderIds.activityStart,
        ReminderIds.activityEnd,
      ));
    });

    test('every reminder kind owns its own id range, stable across runs', () {
      for (final id in [
        'a',
        'trip-1',
        '9f1c2b7e-0000-4b1d-9c6e-1234567890ab',
      ]) {
        expect(
          ReminderIds.activity(id),
          inInclusiveRange(
            ReminderIds.activityStart,
            ReminderIds.activityEnd - 1,
          ),
        );
        for (final slot in [0, 1]) {
          expect(
            ReminderIds.document(id, slot),
            inInclusiveRange(
              ReminderIds.documentStart,
              ReminderIds.documentEnd - 1,
            ),
          );
          expect(
            ReminderIds.budget(id, slot),
            inInclusiveRange(
              ReminderIds.budgetStart,
              ReminderIds.budgetEnd - 1,
            ),
          );
        }
        expect(ReminderIds.document(id, 0), isNot(ReminderIds.document(id, 1)));
      }
      expect(ReminderIds.activity('a'), ReminderIds.activity('a'));
      expect(
        ReminderIds.tripEnd,
        ReminderIds.documentStart,
        reason: 'packing ids stay below every Phase 5 range',
      );
    });
  });

  // ----------------------------------------------------------------- 5. budget alerts
  group('5. Budget 80 % / 100 % alerts', () {
    test('thresholds', () {
      expect(TravelReminders.budgetLevel(79.99, 100), 0);
      expect(TravelReminders.budgetLevel(80, 100), 80);
      expect(TravelReminders.budgetLevel(99.99, 100), 80);
      expect(TravelReminders.budgetLevel(100, 100), 100);
      expect(TravelReminders.budgetLevel(500, 0), 0);
    });

    test(
      'each threshold once; dropping below or raising the limit re-arms it',
      () async {
        final trip = _trip('t1', budget: 100);
        Future<List<String>> spend(double v) async {
          final before = notifications.instantNotifications.length;
          await reminders.evaluateBudget(trip, v);
          return notifications.instantNotifications
              .skip(before)
              .map((n) => n.title)
              .toList();
        }

        expect(await spend(50), isEmpty);
        expect(await spend(85), [_en.notificationBudget80Title(trip.title)]);
        expect(await spend(90), isEmpty, reason: 'spam guard');
        expect(await spend(120), [
          _en.notificationBudgetExceededTitle(trip.title),
        ]);
        expect(await spend(130), isEmpty);
        expect(
          await spend(50),
          isEmpty,
          reason: 'expense deleted: quiet, but re-armed',
        );
        expect(await spend(85), [_en.notificationBudget80Title(trip.title)]);

        final alert = notifications.instantNotifications.first;
        expect(alert.id, ReminderIds.budget('t1', 0));
        expect(
          notifications.instantNotifications[1].id,
          ReminderIds.budget('t1', 1),
        );
        expect(
          alert.body,
          _en.notificationBudgetBody(
            CurrencyFormatter.format(85, currency: 'EUR', locale: 'en'),
            CurrencyFormatter.format(100, currency: 'EUR', locale: 'en'),
          ),
        );
        expect(alert.payload, 'trip:t1');
        expect(
          PreferencesService.instance.getNotificationHistory(),
          hasLength(3),
        );

        // Raising the limit re-arms: 170 of 200 is a fresh 80 %.
        await reminders.evaluateBudget(trip, 120);
        final raised = trip.copyWith(budgetLimit: 200);
        final before = notifications.instantNotifications.length;
        await reminders.evaluateBudget(raised, 170);
        expect(
          notifications.instantNotifications.skip(before).map((n) => n.title),
          [_en.notificationBudget80Title(trip.title)],
        );
      },
    );

    test('ended trips and the switched-off kind stay quiet but still record the level', () async {
      final ended = _trip('old', budget: 100, end: DateTime(2026, 11, 30));
      await reminders.evaluateBudget(ended, 150);
      expect(notifications.instantNotifications, isEmpty);
      expect(PreferencesService.instance.getBudgetAlertState('old').level, 100);

      await PreferencesService.instance.setReminderEnabled(
        ReminderKind.budget.prefKey,
        false,
      );
      await reminders.evaluateBudget(_trip('t1', budget: 100), 150);
      expect(notifications.instantNotifications, isEmpty);
      await PreferencesService.instance.setReminderEnabled(
        ReminderKind.budget.prefKey,
        true,
      );
      await reminders.evaluateBudget(_trip('t1', budget: 100), 160);
      expect(
        notifications.instantNotifications,
        isEmpty,
        reason: 'no late burst after switching back on',
      );
    });

    test('settle-up payments are not spending', () async {
      final db = await databaseFactoryFfiNoIsolate.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      addTearDown(() async {
        DatabaseHelper.setDatabaseForTesting(null);
        await db.close();
      });
      await DatabaseHelper.instance.createSchemaForTesting(db);
      DatabaseHelper.setDatabaseForTesting(db);
      // Guest data: there is no Firebase user in tests.
      final trip = _trip('t1', owner: '', budget: 100, end: DateTime(2099));
      await DatabaseHelper.instance.insertTrip(trip);
      await DatabaseHelper.instance.insertExpense(
        Expense(
          id: 'e1',
          userId: '',
          tripId: 't1',
          title: 'Dinner',
          amount: 85,
          currency: 'EUR',
          category: 'Food',
          date: _now,
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      await DatabaseHelper.instance.upsertSettlement(
        Settlement(
          id: 's1',
          userId: '',
          tripId: 't1',
          fromUid: 'friend',
          toUid: 'me',
          amount: 50,
          currency: 'EUR',
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          notificationServiceProvider.overrideWithValue(notifications),
        ],
      );
      addTearDown(container.dispose);
      container.read(expenseControllerProvider('t1').notifier);
      for (
        var i = 0;
        i < 100 && notifications.instantNotifications.isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(container.read(expenseControllerProvider('t1')).totalSpent, 85);
      expect(notifications.instantNotifications.map((n) => n.title), [
        _en.notificationBudget80Title(trip.title),
      ]);
    });
  });

  // ------------------------------------------------------------------- 6. settings
  group('6. Reminder switches in Settings', () {
    late _FakeVault vault;
    late _FakeTrips trips;

    List<Override> overrides() => [
      proSubscriptionProvider.overrideWith((ref) => _FakePro()),
      profileControllerProvider.overrideWith((ref) => _FakeProfile()),
      syncEngineProvider.overrideWith((ref) => _FakeSync()),
      vaultControllerProvider.overrideWith((ref) => vault = _FakeVault()),
      tripControllerProvider.overrideWith(
        (ref) => trips = _FakeTrips(const []),
      ),
      authUserProvider.overrideWith((ref) => null),
      packingRemindersProvider.overrideWith((ref) => _FakePacking()),
      notificationServiceProvider.overrideWithValue(notifications),
    ];

    setUp(() {
      vault = _FakeVault();
      trips = _FakeTrips(const []);
    });

    Future<void> toggle(WidgetTester tester, ReminderKind kind) async {
      final finder = find.byKey(Key('reminder_switch_${kind.name}'));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pump();
    }

    Future<void> showSwitches(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.byKey(const Key('reminder_switch_budget')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
    }

    testWidgets(
      'three switches render in 20 languages, light/dark, 320 px and RTL',
      (tester) async {
        await _phone(tester);
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          for (final dark in [false, true]) {
            await tester.pumpWidget(
              _app(
                const SettingsScreen(),
                locale: locale,
                dark: dark,
                overrides: overrides(),
              ),
            );
            await tester.pump(const Duration(milliseconds: 300));
            await showSwitches(tester);
            expect(
              tester.takeException(),
              isNull,
              reason: '$locale dark=$dark',
            );
            expect(
              find.text(l10n.reminderSettingsDocumentExpiry),
              findsOneWidget,
              reason: '$locale',
            );
            expect(
              find.text(l10n.reminderSettingsActivity),
              findsOneWidget,
              reason: '$locale',
            );
            expect(
              find.text(l10n.reminderSettingsBudget),
              findsOneWidget,
              reason: '$locale',
            );
            if (locale.languageCode == 'ar') {
              expect(
                Directionality.of(
                  tester.element(
                    find.byKey(const Key('reminder_switch_budget')),
                  ),
                ),
                TextDirection.rtl,
              );
            }
          }
        }
      },
    );

    testWidgets(
      'switching off cancels / skips that kind only; switching on resyncs it',
      (tester) async {
        await _phone(tester);
        await tester.pumpWidget(
          _app(const SettingsScreen(), overrides: overrides()),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await showSwitches(tester);

        await toggle(tester, ReminderKind.documentExpiry);
        expect(
          PreferencesService.instance.isReminderEnabled(
            ReminderKind.documentExpiry.prefKey,
          ),
          isFalse,
        );
        expect(vault.expirySyncs, 1);

        await toggle(tester, ReminderKind.activity);
        expect(
          PreferencesService.instance.isReminderEnabled(
            ReminderKind.activity.prefKey,
          ),
          isFalse,
        );
        expect(trips.activitySyncs, 1);

        await toggle(tester, ReminderKind.budget);
        expect(
          PreferencesService.instance.isReminderEnabled(
            ReminderKind.budget.prefKey,
          ),
          isFalse,
        );

        await toggle(tester, ReminderKind.documentExpiry);
        expect(
          PreferencesService.instance.isReminderEnabled(
            ReminderKind.documentExpiry.prefKey,
          ),
          isTrue,
        );
        expect(vault.expirySyncs, 2);
        expect(
          PreferencesService.instance.isPackingRemindersEnabled(),
          isTrue,
          reason: 'packing untouched',
        );
      },
    );
  });
}
