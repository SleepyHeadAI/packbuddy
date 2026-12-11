// O7 / O8: 1 active trip + unlimited archive, the annual free trial, the paywall cooldown and
// the Remote Config A/B arm.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/pro_entitlement_service.dart';
import 'package:packbuddy/core/services/remote_config_service.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

PricingPhaseWrapper _phase(
  String price,
  int micros,
  String period,
  RecurrenceMode mode,
) => PricingPhaseWrapper(
  billingCycleCount: mode == RecurrenceMode.infiniteRecurring ? 0 : 1,
  billingPeriod: period,
  formattedPrice: price,
  priceAmountMicros: micros,
  priceCurrencyCode: 'TRY',
  recurrenceMode: mode,
);

SubscriptionOfferDetailsWrapper _offer(
  String token,
  List<PricingPhaseWrapper> phases, {
  String? offerId,
}) => SubscriptionOfferDetailsWrapper(
  basePlanId: 'annual',
  offerId: offerId,
  offerTags: const [],
  offerIdToken: token,
  pricingPhases: phases,
);

final _annualBase = _offer('token-base', [
  _phase('₺149,99', 149990000, 'P1Y', RecurrenceMode.infiniteRecurring),
]);
final _annualTrial = _offer('token-trial', offerId: 'trial-7d', [
  _phase('Free', 0, 'P1W', RecurrenceMode.finiteRecurring),
  _phase('₺149,99', 149990000, 'P1Y', RecurrenceMode.infiniteRecurring),
]);
final _paidIntro = _offer('token-intro', offerId: 'intro', [
  _phase('₺49,99', 49990000, 'P1Y', RecurrenceMode.finiteRecurring),
  _phase('₺149,99', 149990000, 'P1Y', RecurrenceMode.infiniteRecurring),
]);

List<GooglePlayProductDetails> _entries(
  List<SubscriptionOfferDetailsWrapper> offers,
) => GooglePlayProductDetails.fromProductDetails(
  ProductDetailsWrapper(
    description: 'PackBuddy Pro',
    name: 'PackBuddy Pro',
    productId: BillingSubscriptionNotifier.productAnnual,
    productType: ProductType.subs,
    subscriptionOfferDetails: offers,
    title: 'PackBuddy Pro',
  ),
);

ProductDetails _plain(String id, String price, double raw) => ProductDetails(
  id: id,
  title: id,
  description: '',
  price: price,
  rawPrice: raw,
  currencyCode: 'TRY',
  currencySymbol: '₺',
);

class _StoreNotifier extends BillingSubscriptionNotifier {
  _StoreNotifier({TrialOffer? trial}) {
    state = state.copyWith(
      products: {
        BillingSubscriptionNotifier.productMonthly: _plain(
          BillingSubscriptionNotifier.productMonthly,
          '₺29,99',
          29.99,
        ),
        BillingSubscriptionNotifier.productAnnual: _plain(
          BillingSubscriptionNotifier.productAnnual,
          '₺149,99',
          149.99,
        ),
      },
      annualTrial: trial,
      storeChecked: true,
      isAvailable: true,
    );
  }
}

Future<void> _pumpPaywall(WidgetTester tester, _StoreNotifier store) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [proSubscriptionProvider.overrideWith((ref) => store)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(body: PaywallSheet()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    RemoteConfigService.instance.setRemoteValuesForTesting({});
  });

  group('O7: 1 active trip + unlimited archive', () {
    test('finished trips never block a free user; an active one does', () {
      expect(ProFeatureGate.kFreeMaxTrips, 0);
      expect(
        ProFeatureGate.canCreateTrip(
          isPro: false,
          totalTrips: 40,
          activeTrips: 0,
        ),
        isTrue,
      );
      expect(
        ProFeatureGate.canCreateTrip(
          isPro: false,
          totalTrips: 1,
          activeTrips: 1,
        ),
        isFalse,
      );
    });

    test('a positive free_max_trips restores a total cap', () {
      RemoteConfigService.instance.setRemoteValuesForTesting({
        'free_max_trips': '2',
      });
      expect(
        ProFeatureGate.canCreateTrip(
          isPro: false,
          totalTrips: 2,
          activeTrips: 0,
        ),
        isFalse,
      );
    });
  });

  group('O8: annual free trial', () {
    test('ISO 8601 billing periods become days', () {
      expect(BillingSubscriptionNotifier.periodDays('P7D'), 7);
      expect(BillingSubscriptionNotifier.periodDays('P1W'), 7);
      expect(BillingSubscriptionNotifier.periodDays('P1M'), 30);
      expect(BillingSubscriptionNotifier.periodDays('garbage'), 0);
    });

    test(
      'the free-trial offer is found; the base plan still sets the shown price',
      () {
        final entries = _entries([_paidIntro, _annualTrial, _annualBase]);
        final trial = BillingSubscriptionNotifier.selectTrialOffer(
          entries,
          BillingSubscriptionNotifier.productAnnual,
        )!;
        expect(trial.days, 7);
        expect(
          (trial.details as GooglePlayProductDetails).offerToken,
          'token-trial',
        );
        final shown =
            BillingSubscriptionNotifier.selectStoreProducts(
                  entries,
                )[BillingSubscriptionNotifier.productAnnual]!
                as GooglePlayProductDetails;
        expect(shown.offerToken, 'token-base');
        expect(
          BillingSubscriptionNotifier.selectTrialOffer(
            _entries([_paidIntro, _annualBase]),
            BillingSubscriptionNotifier.productAnnual,
          ),
          isNull,
        );
      },
    );

    testWidgets(
      'paywall shows trial length, the price after it and a trial CTA',
      (tester) async {
        final trial = TrialOffer(
          _plain(BillingSubscriptionNotifier.productAnnual, 'Free', 0),
          7,
        );
        await _pumpPaywall(tester, _StoreNotifier(trial: trial));
        final l10n = lookupAppLocalizations(const Locale('en'));
        expect(find.text(l10n.paywallTrialBadge(7)), findsOneWidget);
        expect(find.text(l10n.paywallTrialCta), findsOneWidget);
        expect(
          find.text(l10n.paywallTrialDisclosure(7, '₺149,99')),
          findsOneWidget,
        );
        expect(find.textContaining('₺149,99'), findsWidgets);

        final monthly = find.byKey(const Key('paywall_plan_monthly'));
        await tester.ensureVisible(monthly);
        await tester.pumpAndSettle();
        await tester.tap(monthly);
        await tester.pumpAndSettle();
        expect(find.text(l10n.paywallTrialCta), findsNothing);
        expect(find.text(l10n.subscribeNow), findsOneWidget);
      },
    );

    testWidgets('without a trial offer nothing about a trial is shown', (
      tester,
    ) async {
      await _pumpPaywall(tester, _StoreNotifier());
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.annualSave), findsOneWidget);
      expect(find.byKey(const Key('paywall_trial_disclosure')), findsNothing);
    });
  });

  group('O8: cooldown and A/B arm', () {
    test(
      'gate paywalls rest for paywall_cooldown_hours after a dismissal',
      () async {
        final now = DateTime(2026, 12, 11, 12);
        expect(PaywallSheet.inCooldown('trip_limit', now: now), isFalse);
        await PreferencesService.instance.setPaywallDismissedAt(
          now.subtract(const Duration(hours: 2)),
        );
        expect(PaywallSheet.inCooldown('trip_limit', now: now), isTrue);
        expect(PaywallSheet.inCooldown('settings', now: now), isFalse);
        RemoteConfigService.instance.setRemoteValuesForTesting({
          'paywall_cooldown_hours': '1',
        });
        expect(PaywallSheet.inCooldown('trip_limit', now: now), isFalse);
        RemoteConfigService.instance.setRemoteValuesForTesting({
          'paywall_cooldown_hours': '0',
        });
        expect(PaywallSheet.inCooldown('trip_limit', now: now), isFalse);
      },
    );

    test('unknown variants fall back to the control arm', () {
      expect(PaywallSheet.variant, 'annual_default');
      RemoteConfigService.instance.setRemoteValuesForTesting({
        'paywall_variant': 'monthly_first',
      });
      expect(PaywallSheet.variant, 'monthly_first');
      expect(
        PaywallSheet.defaultPlanFor('monthly_first'),
        SubscriptionPlan.monthly,
      );
      expect(
        PaywallSheet.defaultPlanFor('annual_default'),
        SubscriptionPlan.annual,
      );
      RemoteConfigService.instance.setRemoteValuesForTesting({
        'paywall_variant': 'typo',
      });
      expect(PaywallSheet.variant, 'annual_default');
    });

    testWidgets('monthly_first arm puts the monthly card first', (
      tester,
    ) async {
      RemoteConfigService.instance.setRemoteValuesForTesting({
        'paywall_variant': 'monthly_first',
      });
      await _pumpPaywall(tester, _StoreNotifier());
      final monthly = tester.getTopLeft(
        find.byKey(const Key('paywall_plan_monthly')),
      );
      final annual = tester.getTopLeft(
        find.byKey(const Key('paywall_plan_annual')),
      );
      expect(monthly.dx, lessThan(annual.dx));
    });
  });
}
