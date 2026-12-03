// Phase 3 (Cloud Functions) client integration. The backend is off by default (Spark), so every
// server path is exercised here through ServerFunctions.invoke stubs.
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/pro_entitlement_service.dart';
import 'package:packbuddy/core/services/server_functions.dart';
import 'package:packbuddy/features/auth/auth_service.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/vault/data/vault_pin_reset_verifier.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_pin_recovery_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/unwrapped_source.dart';

final _calls = <(String, Map<String, dynamic>)>[];

/// Routes callable names to canned answers; a thrown value is rethrown.
void _stubServer(Map<String, Object Function(Map<String, dynamic>)> routes) {
  ServerFunctions.invoke = (name, data) async {
    _calls.add((name, data));
    final result = routes[name]!(data);
    if (result is Exception) throw result;
    return result as Map<String, dynamic>;
  };
}

FirebaseFunctionsException _err(String code, [String? reason]) =>
    FirebaseFunctionsException(
      code: code,
      message: code,
      details: reason == null ? null : {'reason': reason},
    );

PurchaseDetails _purchase(PurchaseStatus status) => PurchaseDetails(
  productID: BillingSubscriptionNotifier.productMonthly,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: 'play-token-1',
    source: 'google_play',
  ),
  transactionDate: null,
  status: status,
);

class _FakeVault extends StateNotifier<VaultState> implements VaultController {
  _FakeVault() : super(const VaultState(isLocked: true, hasPin: true));
  String? pin;

  @override
  Future<void> setPin(String newPin) async => pin = newPin;

  @override
  bool unlockVault(String value) => value == pin;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReauthVerifier implements VaultPinResetVerifier {
  @override
  bool get requiresSecret => false;
  int calls = 0;

  @override
  Future<void> verify({String? secret}) async => calls++;
}

Widget _sheet(List<Override> overrides) => ProviderScope(
  overrides: [
    vaultControllerProvider.overrideWith((ref) => _FakeVault()),
    ...overrides,
  ],
  child: const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: Locale('en'),
    home: Scaffold(body: VaultPinRecoverySheet()),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final defaultInvoke = ServerFunctions.invoke;

  setUp(() async {
    _calls.clear();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ProEntitlementService.instance.setMockStorage(null);
    await PreferencesService.init();
  });
  tearDown(() {
    ServerFunctions.invoke = defaultInvoke;
    BillingSubscriptionNotifier.serverVerificationEnabled =
        AppConstants.kServerFunctionsEnabled;
    BillingSubscriptionNotifier.currentUidOverride = null;
  });

  group('feature flag (Spark-safe defaults)', () {
    test(
      'server functions are off unless built with PB_SERVER_FUNCTIONS=true',
      () {
        expect(AppConstants.kServerFunctionsEnabled, isFalse);
        expect(
          AppConstants.kInviteCodeJoinEnabled,
          AppConstants.kServerFunctionsEnabled,
        );
        expect(BillingSubscriptionNotifier.serverVerificationEnabled, isFalse);
        expect(FirebaseAuthService.serverDeletionEnabled, isFalse);
      },
    );

    test('callables target europe-west1 (same region as functions/src/core/app.ts)', () {
      expect(ServerFunctions.region, 'europe-west1');
      final server = File('functions/src/core/app.ts').readAsStringSync();
      expect(server, contains("REGION = 'europe-west1'"));
    });

    test('errors: a server reason is a deliberate rejection; no reason / Play outage = unavailable', () {
      expect(
        ServerFunctions.isUnavailable(_err('not-found')),
        isTrue,
        reason: 'function not deployed',
      );
      expect(ServerFunctions.isUnavailable(_err('unavailable')), isTrue);
      expect(ServerFunctions.isUnavailable(Exception('socket')), isTrue);
      expect(
        ServerFunctions.isUnavailable(_err('unavailable', 'play_unavailable')),
        isTrue,
      );
      expect(
        ServerFunctions.isUnavailable(_err('not-found', 'invite_invalid')),
        isFalse,
      );
      expect(
        ServerFunctions.reasonOf(_err('invalid-argument', 'code_invalid')),
        'code_invalid',
      );
    });
  });

  group('server-verified Pro entitlement (playSubscription)', () {
    final future = Timestamp.fromDate(
      DateTime.now().add(const Duration(days: 20)),
    );
    final past = Timestamp.fromDate(
      DateTime.now().subtract(const Duration(days: 1)),
    );

    test('an active, unexpired playSubscription is a remote Pro grant with grace on the expiry', () {
      final data = {
        'playSubscription': {'active': true, 'expiresAt': future},
        'isPro': false,
      };
      expect(ProEntitlementService.hasRemoteProKey(data), isTrue);
      expect(ProEntitlementService.remoteProValue(data), isTrue);
      expect(
        ProEntitlementService.remoteExpiresAt(data),
        future.toDate().add(ProEntitlementService.renewalGrace),
      );
    });

    test('inactive or expired subscriptions are not Pro', () {
      expect(
        ProEntitlementService.remoteProValue({
          'playSubscription': {'active': false, 'expiresAt': future},
        }),
        isFalse,
      );
      expect(
        ProEntitlementService.remoteProValue({
          'playSubscription': {'active': true, 'expiresAt': past},
        }),
        isFalse,
      );
    });

    test('server revocation (RTDN refund/expiry) also revokes a server-verified local grant', () async {
      final service = ProEntitlementService.instance;
      await service.setProEntitlement(
        isPro: true,
        source: ProEntitlementService.serverVerifiedSource,
        uid: 'u1',
      );
      expect(
        ProEntitlementService.isStoreSource(
          ProEntitlementService.serverVerifiedSource,
        ),
        isFalse,
      );
      final revoked = {
        'playSubscription': {'active': false, 'expiresAt': past},
      };
      final effective = await service.applyRemoteEntitlement(
        remoteIsPro: ProEntitlementService.remoteProValue(revoked),
        source: 'firestore_live_sync',
        uid: 'u1',
      );
      expect(effective, isFalse);
    });
  });

  group('verifyPurchase on store purchase events', () {
    setUp(() {
      BillingSubscriptionNotifier.serverVerificationEnabled = true;
      BillingSubscriptionNotifier.currentUidOverride = () => 'buyer';
    });

    test('verified: Pro with the server expiry and a server source', () async {
      final expiry = DateTime.now().add(const Duration(days: 30));
      _stubServer({
        'verifyPurchase': (_) => {
          'active': true,
          'expiresAtMillis': expiry.millisecondsSinceEpoch,
        },
      });
      final notifier = BillingSubscriptionNotifier();
      addTearDown(notifier.dispose);

      await notifier.handlePurchaseUpdates([
        _purchase(PurchaseStatus.purchased),
      ]);

      expect(_calls.single.$1, 'verifyPurchase');
      expect(_calls.single.$2, {
        'productId': 'packbuddy_pro_monthly',
        'purchaseToken': 'play-token-1',
      });
      expect(notifier.state.isPro, isTrue);
      expect(
        await ProEntitlementService.instance.currentSource(uid: 'buyer'),
        ProEntitlementService.serverVerifiedSource,
      );
    });

    test('server unreachable: the offline store grant still applies', () async {
      _stubServer({'verifyPurchase': (_) => _err('unavailable')});
      final notifier = BillingSubscriptionNotifier();
      addTearDown(notifier.dispose);

      await notifier.handlePurchaseUpdates([
        _purchase(PurchaseStatus.restored),
      ]);

      expect(notifier.state.isPro, isTrue);
      expect(
        await ProEntitlementService.instance.currentSource(uid: 'buyer'),
        'google_play_packbuddy_pro_monthly',
      );
    });

    test(
      'server rejection (other account / refunded) does not unlock Pro',
      () async {
        _stubServer({
          'verifyPurchase': (_) =>
              _err('permission-denied', 'purchase_owned_by_other_account'),
        });
        final notifier = BillingSubscriptionNotifier();
        addTearDown(notifier.dispose);

        await notifier.handlePurchaseUpdates([
          _purchase(PurchaseStatus.purchased),
        ]);

        expect(notifier.state.isPro, isFalse);
        expect(notifier.state.errorMessage, 'purchase_failed');
        expect(
          await ProEntitlementService.instance.resolveEffectivePro(
            uid: 'buyer',
          ),
          isFalse,
        );
      },
    );

    test('flag off (Spark): no server call, unchanged local grant', () async {
      BillingSubscriptionNotifier.serverVerificationEnabled = false;
      _stubServer({});
      final notifier = BillingSubscriptionNotifier();
      addTearDown(notifier.dispose);

      await notifier.handlePurchaseUpdates([
        _purchase(PurchaseStatus.purchased),
      ]);

      expect(_calls, isEmpty);
      expect(notifier.state.isPro, isTrue);
    });
  });

  group('vault PIN reset with an e-mailed code', () {
    testWidgets('sends the code, rejects a wrong one, accepts the right one', (
      tester,
    ) async {
      _stubServer({
        'requestVaultPinResetCode': (_) => {
          'sentTo': 'pi****@example.com',
          'expiresInSeconds': 600,
        },
        'verifyVaultPinResetCode': (d) => d['code'] == '123456'
            ? {'verified': true}
            : _err('invalid-argument', 'code_invalid'),
      });
      await tester.pumpWidget(
        _sheet([
          vaultPinResetVerifierProvider.overrideWithValue(
            EmailCodePinResetVerifier(),
          ),
        ]),
      );
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(_calls.first.$1, 'requestVaultPinResetCode');
      expect(
        find.text(l10n.vaultPinResetEmailDesc('pi****@example.com')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('recovery_password_field')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('recovery_code_field')),
        '000000',
      );
      await tester.tap(find.byKey(const Key('verify_identity_button')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.vaultPinResetCodeInvalid), findsOneWidget);
      expect(find.byKey(const Key('new_vault_pin_field')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('recovery_code_field')),
        '123456',
      );
      await tester.tap(find.byKey(const Key('verify_identity_button')));
      await tester.pumpAndSettle();
      expect(_calls.last.$1, 'verifyVaultPinResetCode');
      expect(_calls.last.$2, {'code': '123456'});
      expect(find.byKey(const Key('new_vault_pin_field')), findsOneWidget);
    });

    testWidgets('expired code and resend', (tester) async {
      var sends = 0;
      _stubServer({
        'requestVaultPinResetCode': (_) => {
          'sentTo': 'pi****@example.com',
          'n': ++sends,
        },
        'verifyVaultPinResetCode': (_) =>
            _err('deadline-exceeded', 'code_expired'),
      });
      await tester.pumpWidget(
        _sheet([
          vaultPinResetVerifierProvider.overrideWithValue(
            EmailCodePinResetVerifier(),
          ),
        ]),
      );
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('en'));

      await tester.enterText(
        find.byKey(const Key('recovery_code_field')),
        '111111',
      );
      await tester.tap(find.byKey(const Key('verify_identity_button')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.vaultPinResetCodeExpired), findsOneWidget);

      await tester.tap(find.byKey(const Key('resend_code_button')));
      await tester.pumpAndSettle();
      expect(sends, 2);
    });

    testWidgets(
      'backend not deployed: falls back to account re-authentication',
      (tester) async {
        _stubServer({'requestVaultPinResetCode': (_) => _err('not-found')});
        final reauth = _ReauthVerifier();
        await tester.pumpWidget(
          _sheet([
            vaultPinResetVerifierProvider.overrideWithValue(
              EmailCodePinResetVerifier(),
            ),
            accountReauthPinResetVerifierProvider.overrideWithValue(reauth),
          ]),
        );
        await tester.pumpAndSettle();
        final l10n = lookupAppLocalizations(const Locale('en'));

        expect(find.byKey(const Key('recovery_code_field')), findsNothing);
        expect(find.text(l10n.vaultPinResetGoogleDesc), findsOneWidget);
        await tester.tap(find.byKey(const Key('verify_identity_button')));
        await tester.pumpAndSettle();
        expect(reauth.calls, 1);
        expect(find.byKey(const Key('new_vault_pin_field')), findsOneWidget);
      },
    );

    test('the new texts exist in all 20 languages', () {
      final en = lookupAppLocalizations(const Locale('en'));
      expect(AppLocalizations.supportedLocales, hasLength(20));
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        expect(
          l.vaultPinResetEmailDesc('a@b.c'),
          contains('a@b.c'),
          reason: locale.languageCode,
        );
        for (final text in [
          l.vaultPinResetCodeLabel,
          l.vaultPinResetResendCode,
          l.vaultPinResetCodeInvalid,
          l.vaultPinResetCodeExpired,
        ]) {
          expect(text.trim(), isNotEmpty, reason: locale.languageCode);
        }
        if (locale.languageCode != 'en') {
          expect(
            l.vaultPinResetCodeInvalid,
            isNot(en.vaultPinResetCodeInvalid),
            reason: locale.languageCode,
          );
        }
      }
    });
  });

  group('source guards', () {
    test('invite join no longer writes collaborators from the client', () {
      final src = File(
        'lib/features/budget/presentation/controllers/trip_controller.dart',
      ).readAsStringSync();
      final join = src.substring(
        src.indexOf('Future<Trip?> joinTripByInviteCode('),
        src.indexOf('Pull expenses for this shared trip'),
      );
      expect(join, contains("ServerFunctions.call('joinTripByInvite'"));
      expect(join, isNot(contains('.set(')));
      expect(join, isNot(contains("where('inviteCode'")));
    });

    test('in-app broadcast alerts follow the same marketing-consent rule as the push function', () {
      final engine = readUnwrappedSource(
        'lib/data/sync_engine/sync_engine.dart',
      );
      expect(
        engine,
        contains("data['type'] != 'announcement' || targetAction == 'paywall'"),
      );
      expect(
        engine,
        contains('isMarketingNotificationsOptIn()) { continue; }'),
      );
      final fn = File('functions/src/push/notifications.ts').readAsStringSync();
      expect(
        fn,
        contains(
          "data.type !== 'announcement' || data.targetAction === 'paywall'",
        ),
      );
    });

    test(
      'server account deletion re-authenticates before calling deleteAccount',
      () {
        final src = File('lib/features/auth/auth_service.dart')
            .readAsStringSync();
        final body = src.substring(
          src.indexOf('Future<void> _deleteAccountOnServer('),
        );
        expect(
          body.indexOf('_reauthenticateForDeletion(user'),
          lessThan(body.indexOf("ServerFunctions.call('deleteAccount'")),
        );
        expect(body, contains('getIdToken(true)'));
      },
    );
  });
}
