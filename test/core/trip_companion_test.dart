// U5-B: live trip progress notification + Wear OS summary.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/services/notification_service.dart';
import 'package:packbuddy/core/services/trip_companion_service.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/live_trip_toggle_card.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _now = DateTime(2026, 12, 1);

Trip _trip({String title = 'Rome'}) => Trip(
  id: 't1',
  title: title,
  destination: 'Rome',
  startDate: DateTime(2026, 12, 20),
  endDate: DateTime(2026, 12, 24),
  createdAt: _now,
  updatedAt: _now,
);

PackingItem _item(
  String id, {
  String? tripId = 't1',
  bool packed = false,
  bool deleted = false,
}) => PackingItem(
  id: id,
  tripId: tripId,
  name: id,
  category: 'Clothes',
  isPacked: packed,
  isDeleted: deleted,
  createdAt: _now,
  updatedAt: _now,
);

Document _doc(
  String id, {
  String category = 'Biletler',
  String title = 'TK 1857',
  String? notes = 'PNR: TK7890, Seat: 12A',
}) => Document(
  id: id,
  title: title,
  category: category,
  localImagePath: '/data/user/0/vault/$id.enc',
  storagePath: 'vault/u1/$id.enc',
  cloudDataBase64: 'c2VjcmV0',
  notes: notes,
  tripId: 't1',
  createdAt: _now,
  updatedAt: _now,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('packing share follows the home widget rule (trip + general items, deleted ignored)', () {
    final trip = _trip();
    final items = [
      _item('a', packed: true),
      _item('b'),
      _item('c', tripId: null, packed: true),
      _item('d', tripId: 'other', packed: true),
      _item('e', packed: true, deleted: true),
    ];
    expect(
      TripCompanionService.packingPercent(trip, items),
      66,
    ); // 2 of 3, floored
    expect(TripCompanionService.packingPercent(trip, const []), 0);
  });

  test('watch tickets are text only: private and non-ticket documents never go out', () {
    final lines = TripCompanionService.ticketLines([
      _doc('1'),
      _doc(
        '2',
        category: 'Kimlik & Pasaport',
        title: 'Passport',
        notes: 'U1234567',
      ),
      _doc('3', category: 'Özel Resimler', title: 'Private'),
      _doc('4', category: 'Boarding Pass', notes: 'x' * 400),
      _doc('5', category: 'ticket', notes: null, title: 'Train'),
      _doc('6', category: 'ticket', title: 'Fourth ticket'),
    ]);
    expect(lines, hasLength(TripCompanionService.maxTickets));
    expect(lines.first, 'TK 1857 · PNR: TK7890, Seat: 12A');
    expect(lines[1].runes.length, TripCompanionService.maxTicketLength);
    expect(lines[1], endsWith('…'));
    expect(lines[2], 'Train');
    final joined = lines.join('\n');
    for (final leak in ['U1234567', 'Private', '.enc', 'vault/', 'c2VjcmV0']) {
      expect(joined, isNot(contains(leak)));
    }
  });

  test(
    'payloads carry localized text and the {n} token, never paths or the PIN',
    () async {
      final tr = await AppLocalizations.delegate.load(const Locale('tr'));
      final trip = _trip();
      final live = TripCompanionService.livePayload(trip, 60, tr);
      expect(live['tripId'], 't1');
      expect(live['packedText'], '%60 hazır');
      expect(live['daysLeft'], 'Kalan gün: {n}');
      expect(live['turnOff'], 'Kapat');
      expect(
        live['endEpochDay'] as int,
        greaterThan(live['startEpochDay'] as int),
      );

      final wear = TripCompanionService.wearSummary(
        trip: trip,
        percent: 60,
        tickets: TripCompanionService.ticketLines([_doc('1')]),
        l10n: tr,
      );
      expect(wear['hasTrip'], isTrue);
      expect(wear['tickets'], ['TK 1857 · PNR: TK7890, Seat: 12A']);
      final flat = '$live $wear'.toLowerCase();
      for (final banned in ['pin', 'image', 'storage', 'base64', '.enc']) {
        expect(flat, isNot(contains(banned)), reason: banned);
      }

      final none = TripCompanionService.wearSummary(
        trip: null,
        percent: 0,
        tickets: const [],
        l10n: tr,
      );
      expect(none, {'hasTrip': false, 'noTrip': 'Yaklaşan seyahat yok'});
    },
  );

  test('every language keeps the {n} day token and the percent', () async {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await AppLocalizations.delegate.load(locale);
      expect(
        l10n.liveTripDaysLeft(TripCompanionService.daysToken),
        contains('{n}'),
        reason: '$locale',
      );
      expect(l10n.liveTripPacked(42), contains('42'), reason: '$locale');
    }
  });

  group('toggle card', () {
    const channel = MethodChannel('com.sleepyhead.packbuddy/trip_companion');
    final calls = <String>[];
    String? liveId;

    setUp(() {
      calls.clear();
      liveId = 't1';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            if (call.method == 'liveTripId') return liveId;
            if (call.method == 'cancelLive') liveId = null;
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    Future<void> pump(WidgetTester tester, Locale locale) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationServiceProvider.overrideWithValue(
              FakeNotificationService(),
            ),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: LiveTripToggleCard(trip: _trip())),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('reads the native state and turns the notification off', (
      tester,
    ) async {
      await pump(tester, const Locale('tr'));
      expect(find.text('Canlı ilerleme bildirimi'), findsOneWidget);
      SwitchListTile tile() => tester.widget<SwitchListTile>(
        find.byKey(const Key('live_trip_switch')),
      );
      expect(tile().value, isTrue);

      await tester.tap(find.byKey(const Key('live_trip_switch')));
      await tester.pumpAndSettle();
      expect(calls, contains('cancelLive'));
      expect(tile().value, isFalse);
    });

    testWidgets('20 languages, narrow screen, large text: no overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final locale in AppLocalizations.supportedLocales) {
        await pump(tester, locale);
        expect(tester.takeException(), isNull, reason: '$locale');
      }
    });
  });

  test('native side: ProgressStyle on Android 16+, standard progress below, text-only watch', () {
    final kt = File(
      'android/app/src/main/kotlin/com/sleepyhead/packbuddy/TripCompanion.kt',
    ).readAsStringSync();
    expect(
      kt,
      contains('Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA'),
    );
    expect(kt, contains('Notification.ProgressStyle()'));
    expect(kt, contains('builder.setProgress(100, percent, false)'));
    expect(kt, contains('CapabilityClient.FILTER_ALL'));

    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      manifest,
      contains(
        '<receiver android:exported="false" android:name=".LiveTripReceiver">',
      ),
    );
    expect(
      File('android/settings.gradle.kts').readAsStringSync(),
      contains('include(":wear")'),
    );

    final wear = Directory('android/wear/src/main/kotlin')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.readAsStringSync())
        .join('\n');
    for (final banned in [
      'Bitmap',
      'Asset',
      'localImagePath',
      'storagePath',
      'vault_pin',
    ]) {
      expect(wear, isNot(contains(banned)), reason: banned);
    }
    final wearGradle = File('android/wear/build.gradle.kts').readAsStringSync();
    expect(wearGradle, contains('applicationId = "com.sleepyhead.packbuddy"'));
  });
}
