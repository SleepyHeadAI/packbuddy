// U4-A remote content (CDN manifest + SHA-256, bundled fallback) and U8-A invite App Links.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/core/services/remote_content_service.dart';
import 'package:packbuddy/features/budget/domain/emergency_guide.dart';
import 'package:packbuddy/features/budget/domain/invite_link.dart';
import 'package:packbuddy/features/checklist/domain/airline_baggage_guide.dart';
import 'package:packbuddy/features/travel_map/presentation/widgets/travel_map_story_card.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

Uint8List _bytes(Object json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

final _airlines = _bytes({
  'airlines': [
    {
      'iataCode': 'TK',
      'airlineName': 'Turkish Airlines',
      'countryFlag': '🇹🇷',
      'cabinLimitKg': 8,
      'cabinDimensions': '55 x 40 x 23 cm',
      'checkedLimitKg': 32,
      'notes': 'remote',
    },
    {
      'iataCode': 'ZZ',
      'airlineName': 'Zed Air',
      'countryFlag': '🏳️',
      'cabinLimitKg': 7,
      'cabinDimensions': '55 x 40 x 20 cm',
      'checkedLimitKg': 20,
      'notes': '',
    },
  ],
});

void main() {
  tearDown(() {
    AirlineBaggageRepository.applyRemote(const []);
    ArrivalFacts.applyRemote(const {});
  });

  group('U4-A remote content', () {
    late Directory dir;
    late Map<String, Uint8List> server;
    late List<Uri> requests;
    late RemoteContentService service;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('remote_content_');
      server = {};
      requests = [];
      service = RemoteContentService.instance
        ..directory = (() async => dir)
        ..fetch = (uri) async {
          requests.add(uri);
          return server[uri.path];
        };
    });
    tearDown(() => dir.delete(recursive: true));

    void publish(String name, int version, Uint8List body, {String? sha}) {
      server['/content/$name.v$version.json'] = body;
      server['/content/manifest.json'] = _bytes({
        'schema': 1,
        'files': {
          name: {
            'version': version,
            'path': '$name.v$version.json',
            'sha256': sha ?? sha256.convert(body).toString(),
            'bytes': body.length,
          },
        },
      });
    }

    test('bundled data stays until a verified download is applied at the next launch', () async {
      final bundledTk = AirlineBaggageRepository.findByQuery('TK')!;
      publish('airline_baggage', 1, _airlines);

      await service.refreshIfDue(now: DateTime(2026, 12, 1, 9));
      expect(
        AirlineBaggageRepository.findByQuery('TK'),
        bundledTk,
        reason: 'a download takes effect at the next launch',
      );

      await service.loadCached();
      final tk = AirlineBaggageRepository.findByQuery('TK')!;
      expect(tk.checkedLimitKg, 32);
      expect(AirlineBaggageRepository.airlines.first.iataCode, 'TK');
      expect(
        AirlineBaggageRepository.findByQuery('ZZ')?.airlineName,
        'Zed Air',
      );
      expect(
        AirlineBaggageRepository.airlines.length,
        AirlineBaggageRepository.bundledAirlines.length + 1,
        reason: 'overrides replace by IATA code, never remove bundled rules',
      );
    });

    test('the manifest is read at most once a day; unchanged versions are not downloaded', () async {
      publish('airline_baggage', 1, _airlines);
      await service.refreshIfDue(now: DateTime(2026, 12, 1, 9));
      expect(requests.map((u) => u.path), [
        '/content/manifest.json',
        '/content/airline_baggage.v1.json',
      ]);

      requests.clear();
      await service.refreshIfDue(now: DateTime(2026, 12, 1, 20));
      expect(requests, isEmpty);

      await service.refreshIfDue(now: DateTime(2026, 12, 2, 10));
      expect(requests.map((u) => u.path), ['/content/manifest.json']);
    });

    test(
      'a SHA-256 mismatch or a tampered cache falls back to bundled data',
      () async {
        publish('airline_baggage', 1, _airlines, sha: 'f' * 64);
        await service.refreshIfDue(now: DateTime(2026, 12, 1));
        expect(File('${dir.path}/airline_baggage.json').existsSync(), isFalse);

        publish('airline_baggage', 2, _airlines);
        await service.refreshIfDue(now: DateTime(2026, 12, 3));
        final cached = File('${dir.path}/airline_baggage.json');
        expect(cached.existsSync(), isTrue);

        cached.writeAsStringSync(utf8.decode(_airlines).replaceAll('32', '99'));
        await service.loadCached();
        expect(
          AirlineBaggageRepository.airlines.any((a) => a.iataCode == 'ZZ'),
          isFalse,
        );
        expect(
          AirlineBaggageRepository.findByQuery('TK')!.checkedLimitKg,
          isNot(99),
        );
      },
    );

    test('offline: nothing changes and the next launch tries again', () async {
      await service.refreshIfDue(now: DateTime(2026, 12, 1));
      publish(
        'arrival_guide',
        1,
        _bytes({
          'countries': {
            'TR': {'tip': '10%', 'transit': 'İstanbulkart'},
          },
        }),
      );
      await service.refreshIfDue(now: DateTime(2026, 12, 1, 1));
      await service.loadCached();
      final facts = ArrivalFacts.of(EmergencyGuide.forCountry('TR'));
      expect(facts.tipping, '10%');
      expect(facts.transitCard, 'İstanbulkart');
    });

    test('decode rejects payloads the app cannot use', () {
      expect(
        RemoteContentService.decode('airline_baggage', utf8.encode('{')),
        isNull,
      );
      expect(
        RemoteContentService.decode(
          'airline_baggage',
          _bytes({
            'airlines': [
              {'iataCode': '', 'airlineName': 'x'},
            ],
          }),
        ),
        isNull,
      );
      expect(RemoteContentService.decode('unknown', _airlines), isNull);
    });
  });

  group('U8-A invite App Links', () {
    test('parses the web and app-scheme forms of an invite link', () {
      const code = 'PB-ABCD-EF23';
      expect(
        InviteLink.webUrlFor('pb-abcd-ef23'),
        'https://packbuddy.sleepyheadai.co/invite/PB-ABCD-EF23',
      );
      expect(InviteLink.parseCode(InviteLink.webUrlFor(code)), code);
      expect(
        InviteLink.parseCode(
          'https://packbuddy.sleepyheadai.co/invite/pb-abcd-ef23/',
        ),
        code,
      );
      expect(InviteLink.parseCode('packbuddy://invite/PB-ABCD-EF23'), code);
      for (final bad in [
        'https://evil.example/invite/PB-ABCD-EF23',
        'https://packbuddy.sleepyheadai.co/invite/PB-ABCD-EF2O', // O is not in the alphabet
        'https://packbuddy.sleepyheadai.co/invite/PB-ABCD-EF23/x',
        'https://packbuddy.sleepyheadai.co/buddy/@ali',
        'packbuddy://buddy/@ali',
        null,
      ]) {
        expect(InviteLink.parseCode(bad), isNull, reason: '$bad');
      }
    });

    test(
      'the manifest declares verified App Links for buddy and invite paths',
      () {
        final manifest = File('android/app/src/main/AndroidManifest.xml')
            .readAsStringSync();
        expect(manifest, contains('<intent-filter android:autoVerify="true">'));
        expect(manifest, contains('android:pathPrefix="/invite/"'));
        final links = jsonDecode(
          File('hosting/public/.well-known/assetlinks.json').readAsStringSync(),
        ) as List<dynamic>;
        expect(
          (links.single as Map<String, dynamic>)['target']['package_name'],
          AppConstants.appPackage,
        );
      },
    );

    testWidgets(
      'every story layout carries the short app link below its content',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        for (final layout in StoryCardLayout.values) {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              // Setup of the existing layout test (latest_fixes_validation_test.dart): `journey`
              // in English / midnight overflowed before this change too.
              locale: const Locale('tr'),
              home: Scaffold(
                body: Center(
                  child: TravelMapStoryCard(
                    countries: const [],
                    totalVisited: 0,
                    totalLived: 0,
                    totalWishlist: 0,
                    worldPercentage: 0,
                    continentsCount: 0,
                    theme: StoryCardTheme.cyberpunk,
                    layout: layout,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$layout');
          final link = find.byKey(const Key('story_card_short_link'));
          expect(find.text(AppConstants.shareShortLink), findsOneWidget);
          final card = tester.getRect(find.byType(TravelMapStoryCard));
          final rect = tester.getRect(link);
          expect(
            rect.bottom,
            lessThanOrEqualTo(card.bottom),
            reason: '$layout',
          );
          expect(
            rect.top,
            greaterThan(card.bottom - 16),
            reason: '$layout: in the bottom padding',
          );
        }
      },
    );
  });
}
