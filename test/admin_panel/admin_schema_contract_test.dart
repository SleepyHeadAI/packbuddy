// Mobile ↔ web admin panel schema contract: every field in admin-panel/schema-contract.json that
// the panel / stats rollup reads must still be written by the app, with the expected type.
import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:packbuddy/core/services/app_info.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/features/auth/auth_service.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:packbuddy/features/feedback/domain/user_feedback.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:shared_preferences/shared_preferences.dart';

final contract = jsonDecode(
  File('admin-panel/schema-contract.json').readAsStringSync(),
) as Map<String, dynamic>;
List<String> fieldsOf(String collection) =>
    (contract[collection] as List).cast<String>();

void expectFields(String collection, Map<String, dynamic> written) {
  final missing = fieldsOf(collection)
      .where((f) => !written.containsKey(f))
      .toList();
  expect(missing, isEmpty, reason: '$collection no longer writes: $missing');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t = DateTime(2026, 6, 1, 10);

  group(
    'records the app syncs to Firestore carry every field the panel reads',
    () {
      test('trips (Trip.toJson, pushed by SyncEngine)', () {
        final trip = Trip(
          id: 't1',
          userId: 'u1',
          title: 'Tokyo',
          destination: 'Tokyo, Japan',
          countryCode: 'JP',
          startDate: t,
          endDate: t,
          createdAt: t,
          updatedAt: t,
          isShared: true,
          collaborators: const ['u2'],
        );
        final json = trip.toJson();
        expectFields('trips', json);
        expect(
          json['createdAt'],
          isA<String>(),
          reason: 'panel filters createdAt as an ISO string',
        );
        expect(json['isShared'], isA<bool>());
        expect(json['is_deleted'], 0);
      });

      test('expenses / checklist_items / itinerary_items / documents', () {
        expectFields(
          'expenses',
          Expense(
            id: 'e1',
            tripId: 't1',
            title: 'Sushi',
            amount: 12,
            currency: 'JPY',
            category: 'Food',
            date: t,
            createdAt: t,
            updatedAt: t,
            userId: 'u1',
          ).toJson(),
        );
        final packing = PackingItem(
          id: 'p1',
          name: 'Passport',
          category: 'docs',
          createdAt: t,
          updatedAt: t,
          userId: 'u1',
          isPacked: true,
        ).toJson();
        expectFields('checklist_items', packing);
        expect(
          packing['isPacked'],
          isTrue,
          reason: 'packed KPI counts isPacked == true',
        );
        expectFields(
          'itinerary_items',
          ItineraryItem(
            id: 'i1',
            userId: 'u1',
            tripId: 't1',
            dayNumber: 1,
            date: '2026-06-01',
            title: 'Museum',
            createdAt: t,
            updatedAt: t,
          ).toMap(),
        );
        expectFields(
          'documents',
          Document(
            id: 'd1',
            title: 'Passport',
            category: 'passport',
            localImagePath: '',
            createdAt: t,
            updatedAt: t,
            userId: 'u1',
            fileType: 'pdf',
            storagePath: 'users/u1/vault/d1.bin',
          ).toJson(),
        );
      });

      test('user_feedback (FeedbackService)', () {
        final f = UserFeedback(
          id: 'f1',
          userId: 'u1',
          userEmail: 'a@b.c',
          message: 'hi',
          createdAt: t,
        ).toMap();
        expectFields('user_feedback', f);
        expect(f['status'], 'new');
      });
    },
  );

  group('users/{uid} writes', () {
    late FakeFirebaseFirestore firestore;
    late FirebaseAuthService auth;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await PreferencesService.init();
      PackageInfo.setMockInitialValues(
        appName: 'PackBuddy',
        packageName: 'com.sleepyhead.packbuddy',
        version: '1.4.0',
        buildNumber: '15',
        buildSignature: '',
      );
      firestore = FakeFirebaseFirestore();
      auth = FirebaseAuthService(firestore: firestore);
    });

    test(
      'platform / version fields on every activity update (no consent gate)',
      () async {
        expect(await appInfoFields(), {
          'appPlatform': Platform.operatingSystem,
          'appVersion': '1.4.0',
          'appBuild': 15,
        });
        await auth.updateLastActive('u1');
        final user = (await firestore.collection('users').doc('u1').get())
            .data()!;
        expect(
          user['appBuild'],
          15,
          reason: 'compared numerically with update_min_build',
        );
        expect(user['appVersion'], '1.4.0');
        expect(user['appPlatform'], Platform.operatingSystem);
        expect(
          DateTime.tryParse(user['lastActiveAt'] as String),
          isNotNull,
          reason: 'DAU/WAU/MAU filter ISO strings',
        );
        expect(
          user.containsKey('liveCity'),
          isFalse,
          reason: 'no IP location without analytics consent',
        );
      },
    );

    test('consent record and consent-gated session telemetry', () async {
      await auth.recordLegalConsent(
        uid: 'u1',
        version: '2026-11',
        analyticsConsent: true,
      );
      await PreferencesService.instance.setLegalConsentAccepted(
        true,
        uid: 'u1',
        version: '2026-11',
        analyticsConsent: true,
      );
      await auth.recordSessionDuration('u1', 120);
      final user = (await firestore.collection('users').doc('u1').get())
          .data()!;
      expect(user['legalAnalyticsConsent'], isTrue);
      expect(user['legalConsentVersion'], '2026-11');
      expect(user['sessionCount'], 1);
      expect(user['totalSessionSeconds'], 120);
      final sessions = await firestore
          .collection('users')
          .doc('u1')
          .collection('sessions')
          .get();
      expect(
        sessions.docs.single.data().keys,
        containsAll(fieldsOf('users/sessions')),
      );
    });

    test('every other users field the panel reads is still written somewhere in lib/', () {
      final source = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) =>
                f.path.endsWith('.dart') &&
                !f.path.replaceAll('\\', '/').startsWith('lib/l10n/'),
          )
          .map((f) => f.readAsStringSync())
          .join('\n');
      final missing = fieldsOf('users')
          .where((f) => !source.contains("'$f'"))
          .toList();
      expect(
        missing,
        isEmpty,
        reason: 'users fields no longer written by the app: $missing',
      );
    });
  });

  test('the mobile app contains no admin UI or admin services', () {
    expect(Directory('lib/features/admin').existsSync(), isFalse);
    final settings = File(
      'lib/features/settings/presentation/screens/settings_screen.dart',
    ).readAsStringSync();
    expect(settings, isNot(contains('AdminDashboard')));
  });
}
