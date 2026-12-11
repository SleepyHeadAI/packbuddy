// ignore_for_file: subtype_of_sealed_class, must_be_immutable
// Optional "Offers & campaign notifications" opt-in on the legal consent screen and its
// users/{uid}.marketingNotificationsOptIn sync (reinstall restore, sign-up record).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/l10n/locale_provider.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/push_notification_service.dart';
import 'package:packbuddy/features/auth/auth_service.dart';
import 'package:packbuddy/features/auth/presentation/screens/legal_consent_screen.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/settings_tiles.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocaleNotifier extends LocaleNotifier {
  _LocaleNotifier(Locale initial) : super() {
    state = initial;
  }
}

class _FakeUser extends Fake implements User {
  @override
  final String uid = 'u1';
  @override
  String? get email => 'u1@example.com';
  @override
  String? get displayName => 'U1';
  @override
  String? get photoURL => null;
  @override
  bool get emailVerified => true;
  @override
  List<UserInfo> get providerData => const [];
}

class _FakeMessaging extends Fake implements FirebaseMessaging {
  final topics = <String>{};

  @override
  Future<void> subscribeToTopic(String topic) async => topics.add(topic);

  @override
  Future<void> unsubscribeFromTopic(String topic) async => topics.remove(topic);
}

class _FakeSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  _FakeSnapshot(this._data);
  final Map<String, dynamic>? _data;

  @override
  bool get exists => _data != null;

  @override
  Map<String, dynamic>? data() => _data;
}

class _FakeDoc extends Fake implements DocumentReference<Map<String, dynamic>> {
  Map<String, dynamic>? stored;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _FakeSnapshot(stored);

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async =>
      stored = {...?stored, ...data};
}

class _FakeCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  final docs = <String, _FakeDoc>{};

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      docs.putIfAbsent(path ?? 'default', _FakeDoc.new);
}

class _FakeFirestore extends Fake implements FirebaseFirestore {
  final users = _FakeCollection();

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => users;

  _FakeDoc get u1 => users.doc('u1') as _FakeDoc;
}

Widget _consentApp(String lang) => ProviderScope(
  key: ValueKey('scope_$lang'),
  overrides: [
    localeProvider.overrideWith((ref) => _LocaleNotifier(Locale(lang))),
  ],
  child: MaterialApp(
    locale: Locale(lang),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const LegalConsentScreen(isMandatoryGate: true),
  ),
);

Finder get _marketingBox => find.descendant(
  of: find.byKey(const Key('legal_marketing_checkbox')),
  matching: find.byType(Checkbox),
);

Future<void> _acceptMandatory(WidgetTester tester) async {
  final boxes = find.byType(Checkbox);
  await tester.tap(boxes.at(0));
  await tester.tap(boxes.at(1));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final push = PushNotificationService.instance;
  late _FakeFirestore firestore;
  late _FakeMessaging messaging;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    firestore = _FakeFirestore();
    messaging = _FakeMessaging();
    push.messagingOverride = messaging;
    push.firestoreOverride = firestore;
    push.currentUidOverride = () => 'u1';
  });

  tearDown(() {
    push.messagingOverride = null;
    push.firestoreOverride = null;
    push.currentUidOverride = null;
  });

  void phone(WidgetTester tester, {double width = 390, double height = 844}) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('1. marketing box starts unchecked and is not required', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(_consentApp('tr'));
    await tester.pumpAndSettle();

    expect(tester.widget<Checkbox>(_marketingBox).value, isFalse);

    await _acceptMandatory(tester);
    await tester.tap(find.text(appL10nFor('tr').legalAcceptButton));
    await tester.pumpAndSettle();

    expect(PreferencesService.instance.hasAcceptedLegalConsent(), isTrue);
    expect(
      PreferencesService.instance.isMarketingNotificationsOptIn(),
      isFalse,
    );
    expect(firestore.u1.stored, isNull);
    expect(
      messaging.topics,
      isNot(contains(PushNotificationService.marketingTopic)),
    );
  });

  testWidgets(
    '2. ticking it saves the opt-in (device + users/{uid}) and Settings shows it on',
    (tester) async {
      phone(tester);
      await tester.pumpWidget(_consentApp('tr'));
      await tester.pumpAndSettle();

      await _acceptMandatory(tester);
      await tester.tap(find.byKey(const Key('legal_marketing_checkbox')));
      await tester.pump();
      expect(tester.widget<Checkbox>(_marketingBox).value, isTrue);

      await tester.tap(find.text(appL10nFor('tr').legalAcceptButton));
      await tester.pumpAndSettle();

      expect(
        PreferencesService.instance.isMarketingNotificationsOptIn(),
        isTrue,
      );
      expect(firestore.u1.stored?['marketingNotificationsOptIn'], isTrue);
      expect(
        firestore.u1.stored?['marketingConsentUpdatedAt'],
        isA<FieldValue>(),
      );
      expect(
        messaging.topics,
        contains(PushNotificationService.marketingTopic),
      );

      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: MarketingNotificationsTile()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const Key('marketing_notifications_switch_tile')),
            )
            .value,
        isTrue,
      );
    },
  );

  group('3. users/{uid} sync in syncUserProfile', () {
    test(
      'reinstall: wiped device restores the opt-in from Firestore',
      () async {
        firestore.u1.stored = {
          'uid': 'u1',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'marketingNotificationsOptIn': true,
        };
        expect(
          PreferencesService.instance.isMarketingNotificationsOptIn(),
          isFalse,
        );

        await FirebaseAuthService(firestore: firestore)
            .syncUserProfile(_FakeUser());
        await Future<void>.delayed(Duration.zero);

        expect(
          PreferencesService.instance.isMarketingNotificationsOptIn(),
          isTrue,
        );
        expect(
          messaging.topics,
          contains(PushNotificationService.marketingTopic),
        );
        expect(firestore.u1.stored?['marketingNotificationsOptIn'], isTrue);
      },
    );

    test('a recorded opt-out wins over a stale device opt-in', () async {
      await PreferencesService.instance.setMarketingNotificationsOptIn(true);
      firestore.u1.stored = {
        'uid': 'u1',
        'createdAt': '2026-01-01T00:00:00.000Z',
        'marketingNotificationsOptIn': false,
      };

      await FirebaseAuthService(firestore: firestore)
          .syncUserProfile(_FakeUser());

      expect(
        PreferencesService.instance.isMarketingNotificationsOptIn(),
        isFalse,
      );
      expect(firestore.u1.stored?['marketingNotificationsOptIn'], isFalse);
    });

    test(
      'opt-in ticked before sign-up is recorded on the new profile',
      () async {
        await PreferencesService.instance.setMarketingNotificationsOptIn(true);

        await FirebaseAuthService(firestore: firestore)
            .syncUserProfile(_FakeUser());

        expect(firestore.u1.stored?['marketingNotificationsOptIn'], isTrue);
        expect(
          firestore.u1.stored?['marketingConsentUpdatedAt'],
          isA<FieldValue>(),
        );
      },
    );

    test('no choice anywhere writes nothing', () async {
      await FirebaseAuthService(firestore: firestore)
          .syncUserProfile(_FakeUser());

      expect(
        firestore.u1.stored?.containsKey('marketingNotificationsOptIn'),
        isFalse,
      );
    });
  });

  testWidgets(
    '4. marketing row: no overflow and >= 48dp in 20 languages at 320dp, 1.3x text',
    (tester) async {
      phone(tester, width: 320, height: 568);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      expect(AppLocalizations.supportedLocales.length, 20);
      for (final locale in AppLocalizations.supportedLocales) {
        final lang = locale.languageCode;
        await tester.pumpWidget(_consentApp(lang));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'overflow in $lang');
        final row = find.byKey(const Key('legal_marketing_checkbox'));
        expect(row, findsOneWidget, reason: lang);
        expect(
          tester.getSize(row).height,
          greaterThanOrEqualTo(48),
          reason: 'touch target in $lang',
        );
        expect(
          find.text(
            '${appL10nFor(lang).marketingNotificationsTitle}\n'
            '${appL10nFor(lang).marketingNotificationsSubtitle}',
          ),
          findsOneWidget,
          reason: lang,
        );
      }
    },
  );
}
