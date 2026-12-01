import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/features/vault/domain/document.dart';

// =============================================================================
// TEST DOUBLES
// =============================================================================

class FakeUser extends Fake implements User {
  @override
  final String uid = 'test-telemetry-admin-uid';
  @override
  final String? email = 'sleepyheadaitr@gmail.com';
  @override
  final String? displayName = 'Telemetry Admin';
  @override
  final bool emailVerified = true;
  @override
  final List<UserInfo> providerData = const [];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('tr', null);
    await initializeDateFormatting('de', null);
    await initializeDateFormatting('ru', null);
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 2 & 4: TelemetryService & Test-Safety', () {
    late TelemetryService telemetry;

    setUp(() {
      telemetry = TelemetryService.instance;
      telemetry.clearTestHistory();
    });

    test('TelemetryService singleton and provider access', () {
      expect(telemetry, isNotNull);
      final container = ProviderContainer();
      final fromProvider = container.read(telemetryServiceProvider);
      expect(identical(telemetry, fromProvider), isTrue);
      container.dispose();
    });

    test(
      'TelemetryService wraps PostHog calls safely without platform crashes',
      () async {
        // In headless unit test environment, native platform channels do not exist.
        // Every TelemetryService call must succeed gracefully and record to testHistory.
        await telemetry.identifyUser(
          uid: 'user-telemetry-123',
          isPro: true,
          totalStorageBytes: 1048576,
          locale: 'tr',
        );

        expect(telemetry.testHistory.length, 1);
        final identifyEvent = telemetry.testHistory.first;
        expect(identifyEvent.name, r'$identify');
        final props = identifyEvent.properties!;
        expect(props['user_id'], 'user-telemetry-123');
        // F3: no PII is sent to PostHog
        expect(props.containsKey('email'), isFalse);
        expect(props.containsKey('name'), isFalse);
        expect(props['is_pro'], true);
        expect(props['project_id'], anyOf(equals(0), equals(305038)));
        expect(props['total_storage_bytes'], 1048576);
        expect(props['locale'], 'tr');

        await telemetry.resetUser();
        expect(telemetry.testHistory.length, 2);
        expect(telemetry.testHistory.last.name, r'$reset');
      },
    );

    test('TelemetryService captures all 8 feature & funnel events', () {
      telemetry.logScreen('TripsOverviewScreen', properties: {'tab': 'active'});
      telemetry.logTripCreated(
        destination: 'Tokyo, Japan',
        transportMode: 'flight',
        budget: 2500.0,
        currency: 'USD',
      );
      telemetry.logExpenseLogged(
        category: 'Food',
        amount: 45.5,
        currency: 'USD',
      );
      telemetry.logChecklistAction(
        action: 'pack',
        category: 'Clothing',
        itemCount: 3,
      );
      telemetry.logDocumentUploaded(
        category: 'Passport',
        fileSizeBytes: 204800,
        fileExtension: 'pdf',
      );
      telemetry.logPaywallViewed(triggerSource: 'vault_limit');
      telemetry.logProStatusChanged(isPro: true, source: 'annual_purchase');
      telemetry.logPreferenceChanged(setting: 'theme_mode', value: 'dark');

      expect(telemetry.testHistory.length, 8);

      final eventNames = telemetry.testHistory.map((e) => e.name).toList();
      expect(eventNames, [
        r'$screen',
        'trip_created',
        'expense_logged',
        'checklist_action',
        'document_uploaded',
        'paywall_viewed',
        'pro_status_changed',
        'preference_changed',
      ]);

      // Verify payloads
      final tripEvt = telemetry.testHistory[1].properties!;
      expect(tripEvt['destination'], 'Tokyo, Japan');
      expect(tripEvt['transport_mode'], 'flight');
      expect(tripEvt['budget'], 2500.0);
      expect(tripEvt['currency'], 'USD');

      final docEvt = telemetry.testHistory[4].properties!;
      expect(docEvt['category'], 'Passport');
      expect(docEvt['file_size_bytes'], 204800);
      expect(docEvt['file_extension'], 'pdf');
    });
  });

  group('Phase 3 & 4: Vault Storage Metering', () {
    test('VaultDocument fileSizeBytes serialization and copyWith', () {
      final docDefault = VaultDocument(
        id: 'doc-1',
        title: 'Passport Copy',
        category: 'Passports',
        localImagePath: '/storage/passport.png',
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
      );
      expect(docDefault.fileSizeBytes, 0);

      final docWithBytes = docDefault.copyWith(fileSizeBytes: 450000);
      expect(docWithBytes.fileSizeBytes, 450000);

      // toMap & fromMap (SQLite)
      final map = docWithBytes.toMap();
      expect(map['file_size_bytes'], 450000);
      final fromDb = VaultDocument.fromMap(map);
      expect(fromDb.fileSizeBytes, 450000);

      // toJson & fromJson (Firestore/Cloud)
      final json = docWithBytes.toJson();
      expect(json['fileSizeBytes'], 450000);
      final fromCloud = VaultDocument.fromJson(json);
      expect(fromCloud.fileSizeBytes, 450000);
    });
  });
}
