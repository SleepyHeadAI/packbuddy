import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/connectivity/domain/sync_log_entry.dart';
import 'package:packbuddy/features/connectivity/presentation/controllers/connectivity_controller.dart';
import 'package:packbuddy/features/connectivity/presentation/screens/sync_status_screen.dart';
import 'package:packbuddy/features/help/presentation/screens/help_screen.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/features/itinerary/presentation/controllers/itinerary_controller.dart';
import 'package:packbuddy/features/itinerary/presentation/screens/itinerary_screen.dart';
import 'package:packbuddy/features/itinerary/presentation/screens/widgets/day_timeline_card.dart';
import 'package:packbuddy/features/profile/domain/user_profile.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:packbuddy/features/profile/presentation/screens/widgets/profile_header_card.dart';
import 'package:packbuddy/features/profile/presentation/screens/widgets/travel_stats_card.dart';
import 'package:packbuddy/features/search/domain/search_result.dart';
import 'package:packbuddy/features/search/presentation/controllers/search_controller.dart';
import 'package:packbuddy/features/search/presentation/screens/global_search_screen.dart';
import 'package:packbuddy/features/search/presentation/screens/widgets/search_result_tile.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Test matrix
  final screenSizes = <String, Size>{
    'Compact (320x568)': const Size(320, 568),
    'Standard (390x844)': const Size(390, 844),
    'Tablet (768x1024)': const Size(768, 1024),
  };

  final themes = <String, ThemeData>{
    'Light': ThemeData(brightness: Brightness.light, useMaterial3: true),
    'Dark': ThemeData(brightness: Brightness.dark, useMaterial3: true),
  };

  final sampleTrip = Trip(
    id: 'trip_matrix_test',
    title: 'European Grand Tour Across Multiple Cities and Countries',
    destination: 'Berlin, Paris, Rome, Istanbul',
    startDate: DateTime(2026, 6, 1),
    endDate: DateTime(2026, 6, 10),
    countryCode: 'DE',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final sampleProfile = UserProfile(
    uid: 'user_matrix',
    displayName: 'Alexander von Humboldt & Wolfgang Amadeus',
    email: 'alexander.humboldt@packbuddy.travel',
    homeCountryCode: 'DE',
    homeCity: 'Frankfurt am Main',
    bio: 'Traveling across continents to discover cultural heritages and geography.',
    createdAt: DateTime(2025, 1, 1),
    isPro: true,
  );

  final sampleItineraryItem = ItineraryItem(
    id: 'itin_matrix_1',
    userId: 'user_matrix',
    tripId: 'trip_matrix_test',
    dayNumber: 1,
    date: '2026-06-01',
    time: '14:30',
    title: 'Brandenburger Tor and Museum Island Detailed Walking Tour',
    location: 'Pariser Platz, 10117 Berlin, Deutschland',
    description: 'Meeting point at northern gate next to the tourist information center.',
    category: 'sightseeing',
    cost: 25.50,
    currency: 'EUR',
    isCompleted: false,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final sampleSearchResult = SearchResult(
    id: 'search_matrix_1',
    title: 'International Flights & Train Booking Reservations',
    subtitle: 'Transit • 2 items ready • 2026-06-01',
    type: SearchResultType.packingItem,
    isPacked: true,
  );

  group('Multi-Screen, Multi-Theme, Multi-Locale Comprehensive Audit', () {
    for (final sizeEntry in screenSizes.entries) {
      final sizeName = sizeEntry.key;
      final size = sizeEntry.value;

      for (final themeEntry in themes.entries) {
        final themeName = themeEntry.key;
        final theme = themeEntry.value;

        testWidgets(
          '1. HelpScreen renders cleanly on $sizeName with $themeName theme',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            for (final locale in [
              const Locale('en'),
              const Locale('tr'),
              const Locale('ar'),
            ]) {
              await tester.pumpWidget(
                MaterialApp(
                  locale: locale,
                  theme: theme,
                  home: const HelpScreen(),
                ),
              );
              await tester.pumpAndSettle();
              expect(find.byType(HelpScreen), findsOneWidget);
              expect(find.byType(TextField), findsOneWidget);
              expect(tester.takeException(), isNull);
            }
          },
        );

        testWidgets(
          '2. SyncStatusScreen and ConnectivityBanner render on $sizeName ($themeName)',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  connectivityControllerProvider.overrideWith((ref) {
                    final controller = ConnectivityController(ref);
                    controller.state = ConnectivityControllerState(
                      syncStatus: SyncStatus.noInternet,
                      pendingChangesCount: 14,
                      pendingBreakdown: const {
                        'trips': 2,
                        'checklist': 8,
                        'expenses': 3,
                        'documents': 1,
                      },
                      syncHistory: [
                        SyncLogEntry(
                          id: 'log_1',
                          timestamp: DateTime.now(),
                          status: 'noInternet',
                          errorMessage: 'Network timeout',
                        ),
                      ],
                    );
                    return controller;
                  }),
                  syncEngineProvider.overrideWith(
                    (ref) => SyncEngineMock(
                      const SyncState(status: SyncStatus.noInternet),
                    ),
                  ),
                ],
                child: MaterialApp(
                  theme: theme,
                  home: const SyncStatusScreen(),
                ),
              ),
            );

            await tester.pumpAndSettle();
            expect(find.byType(SyncStatusScreen), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets(
          '3. ProfileScreen renders without overflow on $sizeName ($themeName)',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  authUserProvider.overrideWith((ref) => null),
                  profileControllerProvider.overrideWith((ref) {
                    final controller = ProfileController(ref);
                    controller.state = ProfileState(
                      profile: sampleProfile,
                      totalTrips: 18,
                      totalCountriesVisited: 32,
                      totalPackingItems: 142,
                      totalDocuments: 15,
                    );
                    return controller;
                  }),
                ],
                // WorldMapProfileCard resolves labels via AppLocalizations, so
                // register the same delegates as production (main.dart).
                child: MaterialApp(
                  theme: theme,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: const ProfileScreen(),
                ),
              ),
            );

            await tester.pumpAndSettle();
            expect(find.byType(ProfileScreen), findsOneWidget);
            expect(find.byType(ProfileHeaderCard), findsOneWidget);
            final travelStatsFinder = find.byType(TravelStatsCard);
            await tester.scrollUntilVisible(travelStatsFinder, 200);
            expect(travelStatsFinder, findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets(
          '4. GlobalSearchScreen renders without overflow on $sizeName ($themeName)',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  globalSearchControllerProvider.overrideWith((ref) {
                    final controller = GlobalSearchController(ref);
                    controller.state = SearchState(
                      query: 'Tour',
                      allResults: [sampleSearchResult],
                      filteredResults: [sampleSearchResult],
                      recentSearches: const [
                        'Berlin',
                        'Museum Ticket',
                        'Luggage Check',
                      ],
                    );
                    return controller;
                  }),
                ],
                child: MaterialApp(
                  theme: theme,
                  home: const GlobalSearchScreen(),
                ),
              ),
            );

            await tester.pumpAndSettle();
            expect(find.byType(GlobalSearchScreen), findsOneWidget);
            expect(find.byType(SearchResultTile), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets(
          '5. ItineraryScreen renders without overflow on $sizeName ($themeName)',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  tripControllerProvider.overrideWith((ref) {
                    final c = TripController(ref);
                    c.state = TripState(trips: [sampleTrip]);
                    return c;
                  }),
                  itineraryControllerFamily(sampleTrip.id).overrideWith((ref) {
                    final c = ItineraryController(ref, sampleTrip.id);
                    c.state = ItineraryState(
                      tripId: sampleTrip.id,
                      selectedDay: 1,
                      totalDays: 10,
                      items: [sampleItineraryItem],
                    );
                    return c;
                  }),
                ],
                child: MaterialApp(
                  theme: theme,
                  home: ItineraryScreen(trip: sampleTrip),
                ),
              ),
            );

            await tester.pumpAndSettle();
            expect(find.byType(ItineraryScreen), findsOneWidget);
            expect(find.byType(DayTimelineCard), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    test('6. All 20 Locales provide non-empty localized strings across all 5 features', () {
      final allLocales = [
        'en',
        'tr',
        'de',
        'es',
        'fr',
        'it',
        'pt',
        'ru',
        'zh',
        'ja',
        'ko',
        'hi',
        'ar',
        'nl',
        'el',
        'sv',
        'pl',
        'id',
        'th',
        'vi',
      ];

      for (final l in allLocales) {
        // Feature 1: Help & FAQ
        expect(appL10nFor(l).helpTitle, isNotEmpty);
        expect(appL10nFor(l).helpSubtitle, isNotEmpty);
        expect(appL10nFor(l).helpSearchHint, isNotEmpty);
        expect(appL10nFor(l).helpContactUs, isNotEmpty);
        expect(appL10nFor(l).helpContactUsSubtitle, isNotEmpty);
        expect(appL10nFor(l).helpReplayWalkthrough, isNotEmpty);
        expect(appL10nFor(l).helpNoResultsFound, isNotEmpty);
        expect(appL10nFor(l).helpCategoryName('packing'), isNotEmpty);

        // Feature 2: Connectivity & Sync Status
        expect(appL10nFor(l).connOfflineBanner, isNotEmpty);
        expect(appL10nFor(l).connSyncingBanner, isNotEmpty);
        expect(appL10nFor(l).connSyncFailedBanner, isNotEmpty);
        expect(appL10nFor(l).connSyncStatusTitle, isNotEmpty);
        expect(appL10nFor(l).connSyncNow, isNotEmpty);
        expect(appL10nFor(l).connRetry, isNotEmpty);
        expect(appL10nFor(l).connPendingChanges, isNotEmpty);
        expect(appL10nFor(l).connSyncHistory, isNotEmpty);

        // Feature 3: Profile
        expect(appL10nFor(l).profileTitle, isNotEmpty);
        expect(appL10nFor(l).profileEditProfile, isNotEmpty);
        expect(appL10nFor(l).profileDisplayName, isNotEmpty);
        expect(appL10nFor(l).profileHomeCountry, isNotEmpty);
        expect(appL10nFor(l).profileBio, isNotEmpty);
        expect(appL10nFor(l).profileTravelStats, isNotEmpty);
        expect(appL10nFor(l).profileTotalTrips, isNotEmpty);
        expect(appL10nFor(l).profileCountriesVisited, isNotEmpty);
        expect(appL10nFor(l).profilePackingItems, isNotEmpty);
        expect(appL10nFor(l).profileVaultDocuments, isNotEmpty);
        expect(appL10nFor(l).profileMemberSince, isNotEmpty);
        expect(appL10nFor(l).profileAccountSecurity, isNotEmpty);
        expect(appL10nFor(l).profileSave, isNotEmpty);
        expect(appL10nFor(l).profileProfileUpdated, isNotEmpty);

        // Feature 4: Global Search
        expect(appL10nFor(l).searchSearch, isNotEmpty);
        expect(appL10nFor(l).searchSearchHint, isNotEmpty);
        expect(appL10nFor(l).searchFilterAll, isNotEmpty);
        expect(appL10nFor(l).searchFilterTrips, isNotEmpty);
        expect(appL10nFor(l).searchFilterPacking, isNotEmpty);
        expect(appL10nFor(l).searchFilterDocuments, isNotEmpty);
        expect(appL10nFor(l).searchFilterExpenses, isNotEmpty);
        expect(appL10nFor(l).searchRecentSearches, isNotEmpty);
        expect(appL10nFor(l).searchClear, isNotEmpty);
        expect(appL10nFor(l).searchNoResults, isNotEmpty);
        expect(appL10nFor(l).searchNoResultsHint, isNotEmpty);
        expect(appL10nFor(l).searchStartTyping, isNotEmpty);

        // Feature 5: Itinerary
        expect(appL10nFor(l).itinItineraryTitle, isNotEmpty);
        expect(appL10nFor(l).itinDay(1), isNotEmpty);
        expect(appL10nFor(l).itinAddActivity, isNotEmpty);
        expect(appL10nFor(l).itinEditActivity, isNotEmpty);
        expect(appL10nFor(l).itinActivityTitle, isNotEmpty);
        expect(appL10nFor(l).itinTime, isNotEmpty);
        expect(appL10nFor(l).itinLocation, isNotEmpty);
        expect(appL10nFor(l).itinCategory, isNotEmpty);
        expect(appL10nFor(l).itinNotes, isNotEmpty);
        expect(appL10nFor(l).itinSave, isNotEmpty);
        expect(appL10nFor(l).itinDelete, isNotEmpty);
        expect(appL10nFor(l).itinNoActivities, isNotEmpty);
        expect(appL10nFor(l).itinNoActivitiesHint, isNotEmpty);
        expect(appL10nFor(l).itinCategoryLabel('food'), isNotEmpty);
        expect(appL10nFor(l).itinCategoryLabel('sightseeing'), isNotEmpty);
      }
    });

    testWidgets('7. HelpScreen RTL renders cleanly in Arabic', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(locale: Locale('ar'), home: HelpScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HelpScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('8. SyncStatusScreen RTL renders cleanly in Arabic', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityControllerProvider.overrideWith((ref) {
              final controller = ConnectivityController(ref);
              controller.state = ConnectivityControllerState(
                syncStatus: SyncStatus.noInternet,
                pendingChangesCount: 5,
                pendingBreakdown: const {'trips': 2, 'expenses': 3},
                syncHistory: [
                  SyncLogEntry(
                    id: 'rtl_log',
                    timestamp: DateTime.now(),
                    status: 'success',
                    itemsSynced: 5,
                  ),
                ],
              );
              return controller;
            }),
            syncEngineProvider.overrideWith(
              (ref) => SyncEngineMock(
                const SyncState(status: SyncStatus.noInternet),
              ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            home: SyncStatusScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SyncStatusScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('9. ProfileScreen RTL renders cleanly in Arabic', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWith((ref) => null),
            profileControllerProvider.overrideWith((ref) {
              final controller = ProfileController(ref);
              controller.state = ProfileState(
                profile: sampleProfile,
                totalTrips: 10,
                totalCountriesVisited: 5,
                totalPackingItems: 25,
                totalDocuments: 3,
              );
              return controller;
            }),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('10. GlobalSearchScreen RTL renders cleanly in Arabic', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            globalSearchControllerProvider.overrideWith((ref) {
              final controller = GlobalSearchController(ref);
              controller.state = SearchState(
                query: 'Tour',
                allResults: [sampleSearchResult],
                filteredResults: [sampleSearchResult],
                recentSearches: const ['Berlin', 'Museum Ticket'],
              );
              return controller;
            }),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            home: GlobalSearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GlobalSearchScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('11. ItineraryScreen RTL renders cleanly in Arabic', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tripControllerProvider.overrideWith((ref) {
              final c = TripController(ref);
              c.state = TripState(trips: [sampleTrip]);
              return c;
            }),
            itineraryControllerFamily(sampleTrip.id).overrideWith((ref) {
              final c = ItineraryController(ref, sampleTrip.id);
              c.state = ItineraryState(
                tripId: sampleTrip.id,
                selectedDay: 1,
                totalDays: 10,
                items: [sampleItineraryItem],
              );
              return c;
            }),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            home: ItineraryScreen(trip: sampleTrip),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ItineraryScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class SyncEngineMock extends StateNotifier<SyncState> implements SyncEngine {
  SyncEngineMock(super.state);

  @override
  bool get isSyncing => state.status == SyncStatus.syncing;

  @override
  Future<void> performSync() async {}

  @override
  Future<bool> hasInternetConnection() async => true;

  @override
  void listenToUserDoc(String uid) {}

  @override
  void cancelUserDocSubscription() {}

  @override
  void listenToSharedTrip(String tripId) {}

  @override
  void cancelSharedTripListener(String tripId) {}

  @override
  void cancelAllSharedTripListeners() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
