// ignore_for_file: subtype_of_sealed_class
// Faz 1 (P0) release blockers: marketing opt-in & consent gates, vault PIN re-auth,
// uid collaborators, hidden invite-code action, real buddy QR + scanner, Play offer selection.
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/push_notification_service.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/auth/auth_service.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/share_trip_sheet.dart';
import 'package:packbuddy/features/profile/domain/buddy_link.dart';
import 'package:packbuddy/features/profile/domain/friendship.dart';
import 'package:packbuddy/features/profile/domain/user_profile.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/profile/presentation/screens/buddy_qr_scanner_screen.dart';
import 'package:packbuddy/features/profile/presentation/screens/widgets/add_friend_sheet.dart';
import 'package:packbuddy/features/profile/presentation/screens/widgets/my_buddy_qr_sheet.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/vault/data/vault_pin_reset_verifier.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_pin_recovery_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/quick_actions_sheet.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

// ----------------------------------------------------------------------------
// Fakes
// ----------------------------------------------------------------------------

class _FakeMessaging extends Fake implements FirebaseMessaging {
  final subscribed = <String>[];
  final unsubscribed = <String>[];

  @override
  Future<void> subscribeToTopic(String topic) async => subscribed.add(topic);

  @override
  Future<void> unsubscribeFromTopic(String topic) async =>
      unsubscribed.add(topic);
}

/// Records `set` / `add` calls by document / collection path.
class _Writes {
  final sets = <String, List<Map<String, dynamic>>>{};
  final adds = <String, List<Map<String, dynamic>>>{};
}

class _RecFs extends Fake implements FirebaseFirestore {
  _RecFs(this.w);
  final _Writes w;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _RecColl(w, path);
}

class _RecColl extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _RecColl(this.w, this.path);
  final _Writes w;
  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      _RecDoc(w, '$path/$id');

  @override
  Future<DocumentReference<Map<String, dynamic>>> add(
    Map<String, dynamic> data,
  ) async {
    (w.adds[path] ??= []).add(data);
    return _RecDoc(w, '$path/auto');
  }
}

class _RecDoc extends Fake implements DocumentReference<Map<String, dynamic>> {
  _RecDoc(this.w, this.path);
  final _Writes w;
  @override
  final String path;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    (w.sets[path] ??= []).add(data);
  }

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) =>
      _RecColl(w, '$path/$collectionPath');
}

class _FakeVerifier implements VaultPinResetVerifier {
  _FakeVerifier({required this.requiresSecret});

  @override
  final bool requiresSecret;
  final calls = <String?>[];

  @override
  Future<void> verify({String? secret}) async {
    calls.add(secret);
    if (requiresSecret && secret != 'correct-password') {
      throw FirebaseAuthException(code: 'wrong-password');
    }
  }
}

class _FakeVault extends StateNotifier<VaultState> implements VaultController {
  _FakeVault() : super(const VaultState(isLocked: true, hasPin: true));
  String? pin;

  @override
  Future<void> setPin(String newPin) async {
    pin = newPin;
    state = state.copyWith(hasPin: true);
  }

  @override
  bool unlockVault(String value) {
    final ok = value == pin;
    if (ok) state = state.copyWith(isLocked: false);
    return ok;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingAuthService extends Fake implements AuthService {
  String? lastPassword;
  int calls = 0;

  @override
  Future<void> reauthenticate({String? password}) async {
    calls++;
    lastPassword = password;
  }
}

class _FakeTripController extends StateNotifier<TripState>
    implements TripController {
  _FakeTripController(Trip trip) : super(TripState(trips: [trip]));
  final added = <String>[];
  final removed = <String>[];

  @override
  Future<bool> addCollaborator(String tripId, String collaborator) async {
    added.add(collaborator);
    final t = state.trips.single;
    state = TripState(
      trips: [
        t.copyWith(collaborators: [...t.collaborators, collaborator]),
      ],
    );
    return true;
  }

  @override
  Future<bool> removeCollaborator(String tripId, String collaborator) async {
    removed.add(collaborator);
    final t = state.trips.single;
    state = TripState(
      trips: [
        t.copyWith(
          collaborators: t.collaborators
              .where((c) => c != collaborator)
              .toList(),
        ),
      ],
    );
    return true;
  }

  @override
  Future<void> migrateLegacyCollaboratorHandles(
    String tripId,
    List<FriendUserSummary> friends,
  ) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFriendsController extends StateNotifier<FriendsState>
    implements FriendsController {
  _FakeFriendsController(super.state, {this.directory = const {}});
  final Map<String, FriendUserSummary> directory;
  final searches = <String>[];
  final requests = <String>[];

  @override
  Future<void> searchByUsername(String query) async {
    searches.add(query);
    state = state.copyWith(
      searchResult: directory[query.toLowerCase().replaceAll('@', '')],
    );
  }

  @override
  void clearSearch() {}

  @override
  Future<bool> sendRequest(String targetUid) async {
    requests.add(targetUid);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ----------------------------------------------------------------------------
// Helpers
// ----------------------------------------------------------------------------

const _alice = FriendUserSummary(
  uid: 'uidAlice00000000000000000000',
  displayName: 'Alice',
  username: 'alice',
);

class _OwnerUser extends Fake implements User {
  @override
  String get uid => 'owner-uid';
  @override
  String? get email => 'owner@example.com';
}

final _trip = Trip(
  id: 'trip-1',
  userId: 'owner-uid',
  title: 'Rome',
  destination: 'Rome',
  startDate: DateTime(2027, 5, 1),
  endDate: DateTime(2027, 5, 7),
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

Widget _app(
  Widget home, {
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: home,
    ),
  );
}

GooglePlayProductDetails _offerEntry(
  ProductDetailsWrapper wrapper,
  String token,
) =>
    GooglePlayProductDetails.fromProductDetails(wrapper)
        .firstWhere((d) => d.offerToken == token);

PricingPhaseWrapper _phase(String price, int micros, RecurrenceMode mode) =>
    PricingPhaseWrapper(
      billingCycleCount: mode == RecurrenceMode.infiniteRecurring ? 0 : 1,
      billingPeriod: 'P1M',
      formattedPrice: price,
      priceAmountMicros: micros,
      priceCurrencyCode: 'TRY',
      recurrenceMode: mode,
    );

ProductDetailsWrapper _subscription(
  String id,
  List<SubscriptionOfferDetailsWrapper> offers,
) => ProductDetailsWrapper(
  description: 'PackBuddy Pro',
  name: 'PackBuddy Pro',
  productId: id,
  productType: ProductType.subs,
  subscriptionOfferDetails: offers,
  title: 'PackBuddy Pro',
);

final _trialOffer = SubscriptionOfferDetailsWrapper(
  basePlanId: 'monthly',
  offerId: 'free-trial',
  offerTags: const ['trial'],
  offerIdToken: 'token-trial',
  pricingPhases: [
    _phase('Free', 0, RecurrenceMode.finiteRecurring),
    _phase('₺29,99', 29990000, RecurrenceMode.infiniteRecurring),
  ],
);

final _basePlan = SubscriptionOfferDetailsWrapper(
  basePlanId: 'monthly',
  offerTags: const [],
  offerIdToken: 'token-base',
  pricingPhases: [_phase('₺29,99', 29990000, RecurrenceMode.infiniteRecurring)],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  // --------------------------------------------------------------------------
  group('1. Marketing opt-in, FCM token refresh & analytics consent gate', () {
    late _FakeMessaging messaging;
    late _Writes writes;
    final push = PushNotificationService.instance;

    setUp(() {
      messaging = _FakeMessaging();
      writes = _Writes();
      push.messagingOverride = messaging;
      push.firestoreOverride = _RecFs(writes);
      push.currentUidOverride = () => 'u1';
    });

    tearDown(() {
      push.messagingOverride = null;
      push.firestoreOverride = null;
      push.currentUidOverride = null;
    });

    test('without opt-in the device never joins "promotions" and leaves it if joined before', () async {
      expect(
        PreferencesService.instance.isMarketingNotificationsOptIn(),
        isFalse,
      );
      await push.syncTopicSubscriptions();
      expect(messaging.subscribed, containsAll(['all_users', 'announcements']));
      expect(
        messaging.subscribed,
        isNot(contains(PushNotificationService.marketingTopic)),
      );
      expect(
        messaging.unsubscribed,
        contains(PushNotificationService.marketingTopic),
      );
    });

    test(
      'opting in subscribes and records consent; opting out unsubscribes',
      () async {
        await push.setMarketingOptIn(true);
        expect(
          PreferencesService.instance.isMarketingNotificationsOptIn(),
          isTrue,
        );
        expect(messaging.subscribed, [PushNotificationService.marketingTopic]);
        expect(
          writes.sets['users/u1']!.last['marketingNotificationsOptIn'],
          isTrue,
        );
        expect(
          writes.sets['users/u1']!.last.containsKey(
            'marketingConsentUpdatedAt',
          ),
          isTrue,
        );

        await push.syncTopicSubscriptions();
        expect(
          messaging.subscribed
              .where((t) => t == PushNotificationService.marketingTopic)
              .length,
          2,
        );

        await push.setMarketingOptIn(false);
        expect(
          PreferencesService.instance.isMarketingNotificationsOptIn(),
          isFalse,
        );
        expect(
          messaging.unsubscribed,
          contains(PushNotificationService.marketingTopic),
        );
        expect(
          writes.sets['users/u1']!.last['marketingNotificationsOptIn'],
          isFalse,
        );
      },
    );

    test(
      'a refreshed FCM token is written to the signed-in user profile',
      () async {
        await push.onTokenRefreshed('fresh-token');
        expect(push.fcmToken, 'fresh-token');
        expect(writes.sets['users/u1']!.single['fcmToken'], 'fresh-token');

        push.currentUidOverride = () => null;
        await push.onTokenRefreshed('another-token');
        expect(
          writes.sets['users/u1']!.length,
          1,
          reason: 'signed out: nothing to write',
        );
      },
    );

    test('initialize() no longer subscribes "promotions" unconditionally', () {
      final src = File('lib/core/services/push_notification_service.dart')
          .readAsStringSync();
      expect(src, isNot(contains("subscribeToTopic('promotions')")));
      expect(src, contains('onTokenRefreshed(newToken)'));
    });

    test('session duration reaches Firestore only with analytics consent (local stats always kept)', () async {
      final service = FirebaseAuthService(firestore: _RecFs(writes));

      await service.recordSessionDuration('u1', 30);
      expect(writes.sets, isEmpty);
      expect(writes.adds, isEmpty);
      expect(PreferencesService.instance.getTotalSessionSeconds(uid: 'u1'), 30);

      await PreferencesService.instance.setLegalConsentAccepted(
        true,
        uid: 'u1',
        analyticsConsent: true,
      );
      await service.recordSessionDuration('u1', 45);
      final profileWrite = writes.sets['users/u1']!.single;
      expect(profileWrite['lastSessionSeconds'], 45);
      expect(profileWrite['liveCity'], isNotNull);
      expect(writes.adds['users/u1/sessions']!.single['durationSeconds'], 45);
    });

    test(
      'last-active pings omit IP city/country without analytics consent',
      () async {
        final service = FirebaseAuthService(firestore: _RecFs(writes));

        await service.updateLastActive('u1');
        final withoutConsent = writes.sets['users/u1']!.single;
        expect(withoutConsent.containsKey('lastActiveAt'), isTrue);
        expect(withoutConsent.keys.where((k) => k.startsWith('live')), isEmpty);

        await PreferencesService.instance.setLegalConsentAccepted(
          true,
          uid: 'u1',
          analyticsConsent: true,
        );
        await service.updateLastActive('u1');
        expect(writes.sets['users/u1']!.last['liveCity'], isNotNull);
      },
    );

    test('IP geolocation uses HTTPS only (no plaintext ip-api fallback)', () {
      final src = File('lib/core/services/live_location_service.dart')
          .readAsStringSync();
      expect(src, isNot(contains('http://')));
      expect(src, isNot(contains('ip-api.com')));
    });
  });

  // --------------------------------------------------------------------------
  group('2. Vault transparency & PIN reset via account re-authentication', () {
    testWidgets(
      'password account: wrong password blocks, correct one unlocks the new-PIN step',
      (tester) async {
        final verifier = _FakeVerifier(requiresSecret: true);
        final vault = _FakeVault();
        await tester.pumpWidget(
          _app(
            const Scaffold(body: VaultPinRecoverySheet()),
            overrides: [
              vaultPinResetVerifierProvider.overrideWithValue(verifier),
              vaultControllerProvider.overrideWith((ref) => vault),
            ],
          ),
        );
        await tester.pump();
        final l10n = lookupAppLocalizations(const Locale('en'));

        // Identity step: password field, no e-mail/code fields and no code anywhere on screen.
        expect(
          find.byKey(const Key('recovery_password_field')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('recovery_email_field')), findsNothing);
        expect(
          find.byKey(const Key('recovery_verification_code_field')),
          findsNothing,
        );
        expect(find.text(l10n.vaultPinResetPasswordDesc), findsOneWidget);

        await tester.tap(find.byKey(const Key('verify_identity_button')));
        await tester.pump();
        expect(find.text(l10n.authPasswordHint), findsOneWidget);
        expect(verifier.calls, isEmpty);

        await tester.enterText(
          find.byKey(const Key('recovery_password_field')),
          'nope',
        );
        await tester.tap(find.byKey(const Key('verify_identity_button')));
        await tester.pump();
        expect(find.text(l10n.authErrorWrongPassword), findsOneWidget);
        expect(find.byKey(const Key('new_vault_pin_field')), findsNothing);

        await tester.enterText(
          find.byKey(const Key('recovery_password_field')),
          'correct-password',
        );
        await tester.tap(find.byKey(const Key('verify_identity_button')));
        await tester.pump();
        expect(verifier.calls, ['nope', 'correct-password']);
        expect(find.byKey(const Key('new_vault_pin_field')), findsOneWidget);

        // No secret/code ever leaks to the UI (no 6-digit code, no SnackBar).
        expect(find.textContaining(RegExp(r'\b\d{6}\b')), findsNothing);
        expect(find.byType(SnackBar), findsNothing);

        await tester.enterText(
          find.byKey(const Key('new_vault_pin_field')),
          '2468',
        );
        await tester.enterText(
          find.byKey(const Key('confirm_vault_pin_field')),
          '2468',
        );
        await tester.tap(find.byKey(const Key('save_new_vault_pin_button')));
        await tester.pump();
        expect(vault.pin, '2468');
        expect(vault.state.isLocked, isFalse);
      },
    );

    testWidgets('Google account: re-auth without a password field', (
      tester,
    ) async {
      final verifier = _FakeVerifier(requiresSecret: false);
      await tester.pumpWidget(
        _app(
          const Scaffold(body: VaultPinRecoverySheet()),
          overrides: [
            vaultPinResetVerifierProvider.overrideWithValue(verifier),
            vaultControllerProvider.overrideWith((ref) => _FakeVault()),
          ],
          locale: const Locale('tr'),
        ),
      );
      await tester.pump();
      final l10n = lookupAppLocalizations(const Locale('tr'));

      expect(find.byKey(const Key('recovery_password_field')), findsNothing);
      expect(find.text(l10n.vaultPinResetGoogleDesc), findsOneWidget);
      expect(find.text(l10n.authContinueWithGoogle), findsOneWidget);

      await tester.tap(find.byKey(const Key('verify_identity_button')));
      await tester.pump();
      expect(verifier.calls, [null]);
      expect(find.byKey(const Key('new_vault_pin_field')), findsOneWidget);
    });

    test(
      'the account verifier delegates to AuthService.reauthenticate',
      () async {
        final auth = _RecordingAuthService();
        await AccountReauthPinResetVerifier(
          auth,
          requiresSecret: true,
        ).verify(secret: 'pw');
        expect(auth.calls, 1);
        expect(auth.lastPassword, 'pw');
      },
    );

    test(
      'the client-side code generator and on-device code display are gone',
      () {
        final src = File(
          'lib/features/vault/presentation/screens/widgets/vault_pin_recovery_sheet.dart',
        ).readAsStringSync();
        for (final banned in [
          'Random(',
          'showInstantNotification',
          'EmailDispatchService',
          'testVerificationCode',
        ]) {
          expect(src, isNot(contains(banned)), reason: banned);
        }
      },
    );

    test('vault texts are truthful in all 20 languages', () {
      final en = lookupAppLocalizations(const Locale('en'));
      expect(en.noPrivatePhotosDesc.toLowerCase(), isNot(contains('extra')));
      expect(en.vaultCloudBackupNotice, contains('audit log'));
      expect(
        lookupAppLocalizations(const Locale('tr')).vaultCloudBackupNotice,
        contains('denetim kaydı'),
      );
      expect(
        lookupAppLocalizations(const Locale('tr')).noPrivatePhotosDesc,
        isNot(contains('ekstra')),
      );
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final text in [
          l.vaultCloudBackupNotice,
          l.noPrivatePhotosDesc,
          l.vaultPinResetPasswordDesc,
        ]) {
          expect(text.trim(), isNotEmpty, reason: locale.languageCode);
        }
        if (locale.languageCode != 'en') {
          expect(
            l.vaultCloudBackupNotice,
            isNot(en.vaultCloudBackupNotice),
            reason: locale.languageCode,
          );
          expect(
            l.buddyQrCameraDenied,
            isNot(en.buddyQrCameraDenied),
            reason: locale.languageCode,
          );
        }
      }
    });
  });

  // --------------------------------------------------------------------------
  group('3. Trip collaborators are stored as uid', () {
    test(
      'legacy @handles of friends map to uid; e-mails, names and uids stay',
      () {
        const bob = FriendUserSummary(
          uid: 'uidBob0000000000000000000000',
          displayName: 'Bob',
          username: 'bob',
        );
        final migrated = TripController.collaboratorsWithFriendUids(
          [
            '@Alice',
            'carol@example.com',
            'Bob',
            'uidOther000000000000000000000',
            _alice.uid,
          ],
          [_alice, bob],
        );
        expect(migrated, [
          _alice.uid,
          'carol@example.com',
          'Bob',
          'uidOther000000000000000000000',
        ]);
        expect(
          TripController.friendUidForHandle('Alice', [_alice]),
          isNull,
          reason: 'names are not unique',
        );
        expect(TripController.friendUidForHandle('@unknown', [_alice]), isNull);
      },
    );

    testWidgets(
      'picking a friend writes the uid while the UI still shows @username',
      (tester) async {
        final trips = _FakeTripController(_trip);
        await tester.pumpWidget(
          _app(
            Scaffold(body: ShareTripSheet(trip: _trip)),
            overrides: [
              // Phase 4: membership management in the share sheet is owner-only.
              authUserProvider.overrideWithValue(_OwnerUser()),
              tripControllerProvider.overrideWith((ref) => trips),
              friendsControllerProvider.overrideWith(
                (ref) => _FakeFriendsController(
                  const FriendsState(friends: [_alice]),
                ),
              ),
            ],
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Alice'));
        await tester.pump();
        expect(trips.added, [_alice.uid]);
        expect(trips.state.trips.single.collaborators, [_alice.uid]);
        expect(find.widgetWithText(Chip, '@alice'), findsOneWidget);
        expect(find.text(_alice.uid), findsNothing);
      },
    );

    testWidgets(
      'legacy @handle entries render without crashing and can be removed',
      (tester) async {
        final legacyTrip = _trip.copyWith(
          collaborators: ['@alice', 'someone@example.com'],
        );
        final trips = _FakeTripController(legacyTrip);
        await tester.pumpWidget(
          _app(
            Scaffold(body: ShareTripSheet(trip: legacyTrip)),
            overrides: [
              // Phase 4: membership management in the share sheet is owner-only.
              authUserProvider.overrideWithValue(_OwnerUser()),
              tripControllerProvider.overrideWith((ref) => trips),
              friendsControllerProvider.overrideWith(
                (ref) => _FakeFriendsController(
                  const FriendsState(friends: [_alice]),
                ),
              ),
            ],
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          find.widgetWithText(Chip, 'someone@example.com'),
          findsOneWidget,
        );

        await tester.tap(find.text('Alice'));
        await tester.pump();
        expect(trips.removed, ['@alice']);
      },
    );
  });

  // --------------------------------------------------------------------------
  group('4. Disabled invite-code join is not offered', () {
    testWidgets('trips quick actions hide "Join Shared Trip"', (tester) async {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => QuickActionsSheet.showForTrips(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.addTrip), findsWidgets);
      expect(find.text(l10n.joinSharedTrip), findsNothing);
    });
  });

  // --------------------------------------------------------------------------
  group('5. Real buddy QR, link parsing and in-app scanner', () {
    test(
      'both link formats parse; foreign or malformed codes are rejected',
      () {
        expect(
          BuddyLink.parseHandle(
            'https://packbuddy.sleepyheadai.co/buddy/@Alice_1',
          ),
          'alice_1',
        );
        expect(
          BuddyLink.parseHandle(
            'https://packbuddy.sleepyheadai.co/buddy/@alice/?utm=qr',
          ),
          'alice',
        );
        expect(BuddyLink.parseHandle('packbuddy://buddy/@alice'), 'alice');
        expect(BuddyLink.parseHandle('  PACKBUDDY://BUDDY/@alice  '), 'alice');
        for (final bad in [
          null,
          '',
          'hello world',
          'http://packbuddy.sleepyheadai.co/buddy/@alice', // plaintext
          'https://evil.example.com/buddy/@alice',
          'https://packbuddy.sleepyheadai.co/user/@alice',
          'https://packbuddy.sleepyheadai.co/buddy/alice', // no @
          'https://packbuddy.sleepyheadai.co/buddy/@a', // too short
          'https://packbuddy.sleepyheadai.co/buddy/@alice/extra',
          'packbuddy://widget/@alice',
          'packbuddy://buddy/@bad-handle!',
        ]) {
          expect(BuddyLink.parseHandle(bad), isNull, reason: '$bad');
        }
        expect(
          BuddyLink.parseHandle(BuddyLink.webUrlFor('Deniz_D')),
          'deniz_d',
        );
      },
    );

    testWidgets('my QR sheet shows a standard QR for the https buddy link', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final profile = UserProfile(
        uid: 'u1',
        displayName: 'Deniz',
        username: 'deniz_d',
        createdAt: DateTime(2026),
      );
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: MyBuddyQrSheet(profile: profile, languageCode: 'en'),
          ),
        ),
      );
      expect(find.byKey(const Key('buddy_qr_code')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // QR and "copy link" share the same payload.
      await tester.tap(find.text(appL10nFor('en').friendCopy));
      await tester.pump();
      const url = 'https://packbuddy.sleepyheadai.co/buddy/@deniz_d';
      expect(copied, url);
      expect(BuddyLink.parseHandle(copied), 'deniz_d');
      expect(
        QrValidator.validate(
          data: url,
          errorCorrectionLevel: QrErrorCorrectLevel.M,
        ).isValid,
        isTrue,
      );
    });

    testWidgets(
      'my QR sheet without a username explains instead of showing a dead QR',
      (tester) async {
        final profile = UserProfile(
          uid: 'u1',
          displayName: 'Deniz',
          createdAt: DateTime(2026),
        );
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: MyBuddyQrSheet(profile: profile, languageCode: 'en'),
            ),
          ),
        );
        expect(find.byType(QrImageView), findsNothing);
        expect(
          find.text(
            lookupAppLocalizations(const Locale('en')).buddyQrNoUsername,
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'scanner rejects foreign codes and returns the handle of a PackBuddy QR',
      (tester) async {
        String? result = 'not-set';
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => BuddyQrScannerScreen(
                          previewBuilder: (context, onRawValue, errorBuilder) =>
                              Column(
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        onRawValue('https://example.com/menu'),
                                    child: const Text('scan-foreign'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        onRawValue('packbuddy://buddy/@alice'),
                                    child: const Text('scan-buddy'),
                                  ),
                                ],
                              ),
                        ),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('scan-foreign'));
        await tester.pump();
        expect(
          find.text(lookupAppLocalizations(const Locale('en')).buddyQrInvalid),
          findsOneWidget,
        );
        expect(result, 'not-set');

        await tester.tap(find.text('scan-buddy'));
        await tester.pumpAndSettle();
        expect(result, 'alice');
      },
    );

    for (final entry in {
      MobileScannerErrorCode.permissionDenied: 'denied',
      MobileScannerErrorCode.genericError: 'unavailable',
    }.entries) {
      testWidgets(
        'scanner camera error "${entry.key.name}" shows a localized message in all 20 languages',
        (tester) async {
          for (final locale in AppLocalizations.supportedLocales) {
            await tester.pumpWidget(
              _app(
                BuddyQrScannerScreen(
                  previewBuilder: (context, onRawValue, errorBuilder) =>
                      errorBuilder(
                        context,
                        MobileScannerException(errorCode: entry.key),
                      ),
                ),
                locale: locale,
              ),
            );
            await tester.pump();
            final l = lookupAppLocalizations(locale);
            final expected = entry.value == 'denied'
                ? l.buddyQrCameraDenied
                : l.buddyQrCameraUnavailable;
            expect(
              find.text(expected),
              findsOneWidget,
              reason: locale.languageCode,
            );
            expect(tester.takeException(), isNull);
          }
        },
      );
    }

    testWidgets(
      'a scanned/deep-linked handle opens the add-friend flow and sends a request',
      (tester) async {
        final friends = _FakeFriendsController(
          const FriendsState(),
          directory: {'alice': _alice},
        );
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: AddFriendSheet(
                currentProfile: UserProfile(
                  uid: 'me',
                  createdAt: DateTime(2026),
                ),
                languageCode: 'en',
                initialHandle: 'alice',
              ),
            ),
            overrides: [
              authUserProvider.overrideWithValue(null),
              friendsControllerProvider.overrideWith((ref) => friends),
            ],
          ),
        );
        await tester.pump();
        expect(friends.searches, ['alice']);
        expect(find.text('@alice'), findsOneWidget);

        await tester.tap(find.text(appL10nFor('en').friendSendRequest));
        await tester.pump();
        expect(friends.requests, [_alice.uid]);
        expect(find.byKey(const Key('scan_buddy_qr_tile')), findsOneWidget);
      },
    );
  });

  // --------------------------------------------------------------------------
  group('6. Google Play offer selection', () {
    test('a trial offer listed after the base plan no longer overrides it', () {
      final wrapper = _subscription(
        BillingSubscriptionNotifier.productMonthly,
        [_basePlan, _trialOffer],
      );
      final selected = BillingSubscriptionNotifier.selectStoreProducts(
        GooglePlayProductDetails.fromProductDetails(wrapper),
      );
      final monthly =
          selected[BillingSubscriptionNotifier.productMonthly]!
              as GooglePlayProductDetails;
      expect(monthly.offerToken, 'token-base');
      expect(monthly.price, '₺29,99');
    });

    test('order does not matter and each product keeps its own base plan', () {
      final monthly = _subscription(
        BillingSubscriptionNotifier.productMonthly,
        [_trialOffer, _basePlan],
      );
      final prepaid = SubscriptionOfferDetailsWrapper(
        basePlanId: 'annual-prepaid',
        offerTags: const [],
        offerIdToken: 'token-prepaid',
        pricingPhases: [
          _phase('₺129,99', 129990000, RecurrenceMode.nonRecurring),
        ],
      );
      final autoRenew = SubscriptionOfferDetailsWrapper(
        basePlanId: 'annual',
        offerTags: const [],
        offerIdToken: 'token-annual',
        pricingPhases: [
          _phase('₺149,99', 149990000, RecurrenceMode.infiniteRecurring),
        ],
      );
      final annual = _subscription(BillingSubscriptionNotifier.productAnnual, [
        prepaid,
        autoRenew,
      ]);

      final selected = BillingSubscriptionNotifier.selectStoreProducts([
        _offerEntry(monthly, 'token-trial'),
        _offerEntry(annual, 'token-prepaid'),
        _offerEntry(monthly, 'token-base'),
        _offerEntry(annual, 'token-annual'),
      ]);
      expect(
        (selected[BillingSubscriptionNotifier.productMonthly]!
                as GooglePlayProductDetails)
            .offerToken,
        'token-base',
      );
      final annualPick =
          selected[BillingSubscriptionNotifier.productAnnual]!
              as GooglePlayProductDetails;
      expect(annualPick.offerToken, 'token-annual');
      expect(annualPick.price, '₺149,99');
    });

    test('non-Play products pass through unchanged', () {
      final plain = ProductDetails(
        id: BillingSubscriptionNotifier.productMonthly,
        title: 't',
        description: 'd',
        price: '\$0.99',
        rawPrice: 0.99,
        currencyCode: 'USD',
      );
      expect(
        BillingSubscriptionNotifier.selectStoreProducts([plain]).values.single,
        same(plain),
      );
    });
  });
}
