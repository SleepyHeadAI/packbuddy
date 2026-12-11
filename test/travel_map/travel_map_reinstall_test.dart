import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/core/services/live_location_service.dart';
import 'package:packbuddy/features/travel_map/data/travel_map_service.dart';
import 'package:packbuddy/features/travel_map/domain/travel_country.dart';
import 'package:packbuddy/features/travel_map/presentation/screens/travel_map_screen.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('World Travel Map Reinstall & UI Tests', () {
    test('AppConstants includes tableTravelMap and version 11', () {
      expect(AppConstants.tableTravelMap, equals('travel_map'));
      expect(AppConstants.databaseVersion, equals(19));
    });

    test('TravelMapService correctly stores and retrieves countries in local storage', () async {
      final service = TravelMapService.instance;
      const testUid = 'user_persistence_test_123';

      await service.setStatus(
        code: 'TR',
        status: CountryStatus.visited,
        uid: testUid,
        notes: 'Istanbul trip',
      );
      await service.setStatus(
        code: 'JP',
        status: CountryStatus.wishlist,
        uid: testUid,
        notes: 'Tokyo exploration',
      );

      final countries = await service.getCountries(uid: testUid);
      final tr = countries.firstWhere((c) => c.code == 'TR');
      final jp = countries.firstWhere((c) => c.code == 'JP');

      expect(tr.isVisited, isTrue);
      expect(jp.isWishlist, isTrue);
    });

    testWidgets(
      'TravelMapScreen does NOT contain the redundant sync_rounded icon button in AppBar',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: [Locale('en'), Locale('tr')],
              home: TravelMapScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Ensure sync_rounded icon is removed from AppBar
        expect(find.byIcon(Icons.sync_rounded), findsNothing);
        // Ensure share button is present in AppBar
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byIcon(AppIcons.share),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('Live location', () {
    test(
      'LiveLocationService resolves location in test environment gracefully',
      () async {
        final location = await LiveLocationService.instance
            .detectLiveLocation();
        expect(location.countryCode.isNotEmpty, isTrue);
        expect(location.countryName.isNotEmpty, isTrue);
      },
    );
  });
}
