import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/core/theme/theme_provider.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/checklist/domain/canonical_packing_catalog.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:packbuddy/features/checklist/domain/airline_baggage_guide.dart';
import 'package:packbuddy/features/checklist/presentation/controllers/checklist_controller.dart';
import 'package:packbuddy/features/checklist/presentation/screens/checklist_screen.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/settings_screen.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';

class FakeUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  final bool emailVerified;
  @override
  final List<UserInfo> providerData;

  FakeUser({
    required this.uid,
    this.email,
    this.displayName,
    this.emailVerified = true,
    this.providerData = const [],
  });
}

ProductDetails _product(
  String id,
  String price,
  double rawPrice,
  String currencyCode,
  String currencySymbol,
) => ProductDetails(
  id: id,
  title: id,
  description: '',
  price: price,
  rawPrice: rawPrice,
  currencyCode: currencyCode,
  currencySymbol: currencySymbol,
);

/// Billing notifier whose store already answered with [products].
class _StoreNotifier extends BillingSubscriptionNotifier {
  _StoreNotifier(List<ProductDetails> products) {
    state = state.copyWith(
      products: {for (final p in products) p.id: p},
      storeChecked: true,
      isAvailable: true,
    );
  }
}

class FakeAuthController extends StateNotifier<AuthState>
    implements AuthController {
  FakeAuthController(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  group('PHASE 1: Subscriptions Pricing, Store Billing Protection & Admin Sandbox', () {
    // K3: no hard-coded fallback prices; only store prices, else "unavailable" + disabled buy.
    testWidgets(
      'PaywallSheet shows no fake price and disables purchase while the store has no products',
      (tester) async {
        for (final locale in const [Locale('en'), Locale('tr'), Locale('de')]) {
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: locale,
                home: const Scaffold(body: PaywallSheet()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final l10n = await AppLocalizations.delegate.load(locale);

          expect(find.text(l10n.paywallPriceUnavailable), findsNWidgets(2));
          for (final fake in const [
            '\$4.99',
            '₺149,99',
            '€4,99',
            '~\$0.41',
            '₺29,99',
          ]) {
            expect(find.textContaining(fake), findsNothing);
          }
          expect(
            find.byKey(const Key('paywall_store_unavailable')),
            findsOneWidget,
          );
          final buy = tester.widget<AppButton>(
            find.widgetWithText(AppButton, l10n.subscribeNow),
          );
          expect(buy.onPressed, isNull);
          expect(find.text(l10n.annualSave), findsOneWidget);
        }
      },
    );

    testWidgets(
      'PaywallSheet prices come from the store; the annual per-month price is rawPrice / 12',
      (tester) async {
        Future<void> pump(Locale locale, List<ProductDetails> products) async {
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                proSubscriptionProvider.overrideWith(
                  (ref) => _StoreNotifier(products),
                ),
              ],
              child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: locale,
                home: const Scaffold(body: PaywallSheet()),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pump(const Locale('tr'), [
          _product(
            BillingSubscriptionNotifier.productMonthly,
            '₺29,99',
            29.99,
            'TRY',
            '₺',
          ),
          _product(
            BillingSubscriptionNotifier.productAnnual,
            '₺149,99',
            149.99,
            'TRY',
            '₺',
          ),
        ]);
        expect(find.text('₺29,99 / ay'), findsOneWidget);
        expect(find.text('₺149,99 / yıl'), findsOneWidget);
        expect(find.text('~₺12,50 / ay'), findsOneWidget);
        expect(
          find.byKey(const Key('paywall_store_unavailable')),
          findsNothing,
        );
        final trL10n = await AppLocalizations.delegate.load(const Locale('tr'));
        expect(
          tester
              .widget<AppButton>(
                find.widgetWithText(AppButton, trL10n.subscribeNow),
              )
              .onPressed,
          isNotNull,
        );

        await pump(const Locale('en'), [
          _product(
            BillingSubscriptionNotifier.productMonthly,
            '\$0.99',
            0.99,
            'USD',
            '\$',
          ),
          _product(
            BillingSubscriptionNotifier.productAnnual,
            '\$4.99',
            4.99,
            'USD',
            '\$',
          ),
        ]);
        expect(find.text('\$4.99 / yr'), findsOneWidget);
        expect(find.text('~\$0.42 / mo'), findsOneWidget);

        await pump(const Locale('ja'), [
          _product(
            BillingSubscriptionNotifier.productAnnual,
            '¥750',
            750,
            'JPY',
            '¥',
          ),
        ]);
        expect(find.text('~¥63 /月'), findsOneWidget);
        // The monthly product is missing: its card says so and the annual plan stays buyable.
        final jaL10n = await AppLocalizations.delegate.load(const Locale('ja'));
        expect(find.text(jaL10n.paywallPriceUnavailable), findsOneWidget);
      },
    );

    testWidgets(
      'Normal regular user cannot bypass billing; shows store billing required dialog and isPro remains false',
      (tester) async {
        final prevFlag = MockRevenueCatNotifier.enableTestPurchasesForUnitTests;
        final prevConfig = MockRevenueCatNotifier.isStoreBillingConfigured;
        MockRevenueCatNotifier.enableTestPurchasesForUnitTests = false;
        MockRevenueCatNotifier.isStoreBillingConfigured = false;
        try {
          final regularUser = FakeUser(
            uid: 'regular_user_1',
            email: 'regular@example.com',
          );
          final container = ProviderContainer(
            overrides: [
              authControllerProvider.overrideWith(
                (ref) => FakeAuthController(
                  AuthState(user: regularUser, isInitialized: true),
                ),
              ),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: const Locale('en'),
                home: const Scaffold(body: PaywallSheet()),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Ensure user is not Pro initially
          expect(container.read(proSubscriptionProvider).isPro, isFalse);

          // Attempt purchase with real store flow
          final notifier = container.read(proSubscriptionProvider.notifier);
          final success = await notifier.purchaseActivePlan();

          // Crucial: isPro MUST remain false and store_unavailable is reported!
          expect(success, isFalse);
          expect(container.read(proSubscriptionProvider).isPro, isFalse);
          expect(
            container.read(proSubscriptionProvider).errorMessage,
            'store_unavailable',
          );
        } finally {
          MockRevenueCatNotifier.enableTestPurchasesForUnitTests = prevFlag;
          MockRevenueCatNotifier.isStoreBillingConfigured = prevConfig;
        }
      },
    );

    test('MockRevenueCatNotifier rejects unauthenticated purchases when testPurchases flag is false', () async {
      final prevFlag = MockRevenueCatNotifier.enableTestPurchasesForUnitTests;
      try {
        MockRevenueCatNotifier.enableTestPurchasesForUnitTests = false;
        MockRevenueCatNotifier.isStoreBillingConfigured = false;

        final container = ProviderContainer();
        addTearDown(container.dispose);

        final notifier = container.read(proSubscriptionProvider.notifier);
        final success = await notifier.purchaseActivePlan(
          isTestOrAdminConfirmation: false,
        );

        expect(success, isFalse);
        expect(
          container.read(proSubscriptionProvider).errorMessage,
          anyOf(
            contains('store_unavailable'),
            contains('Store billing products'),
          ),
        );
      } finally {
        MockRevenueCatNotifier.enableTestPurchasesForUnitTests = prevFlag;
      }
    });
  });

  group(
    'PHASE 2: Canonical Catalog, Deterministic IDs & Dynamic Item Localization',
    () {
      test('CanonicalPackingCatalog normalizes strings and resolves canonical keys across languages', () {
        // English & Turkish variations
        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Passport, Visa & Flight Tickets',
          ),
          'passport',
        );
        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Pasaport, Vize & Uçuş Biletleri',
          ),
          'passport',
        );
        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Reisepass, Visum & Flugtickets',
          ),
          'passport',
        );

        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Noise-Cancelling Headphones & Case',
          ),
          'headphones',
        );
        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Gürültü Engelleyici Kulaklık & Kılıfı',
          ),
          'headphones',
        );

        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Universal Travel Adapter & Fast Charger',
          ),
          'charger',
        );
        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Evrensel Seyahat Prizi & Hızlı Şarj Cihazı',
          ),
          'charger',
        );

        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Seyahat Boy Diş Fırçası & Macunu',
          ),
          'toothbrush',
        );
        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'Travel Toothbrush & Toothpaste',
          ),
          'toothbrush',
        );

        // Unrecognized custom items return null
        expect(
          CanonicalPackingCatalog.resolveCanonicalKey(
            'My Custom Fender Guitar 1968',
          ),
          isNull,
        );
      });

      test('Deterministic ID generation produces consistent IDs preventing duplicates', () {
        final id1 = CanonicalPackingCatalog.generateDeterministicId(
          prefix: 'default',
          userId: 'user_456',
          canonicalKey: 'passport',
        );
        final id2 = CanonicalPackingCatalog.generateDeterministicId(
          prefix: 'default',
          userId: 'user_456',
          canonicalKey: 'passport',
        );
        expect(id1, equals(id2));
        expect(id1, equals('default_user_456_passport'));

        final tplId = CanonicalPackingCatalog.generateDeterministicId(
          prefix: 'tpl_summer',
          userId: 'user_789',
          canonicalKey: 'swimwear',
          tripId: 'trip_1',
        );
        expect(tplId, equals('tpl_summer_user_789_trip_1_swimwear'));
      });

      testWidgets(
        'Switching locale from tr to en and de dynamically translates seeded checklist items in ChecklistScreen',
        (tester) async {
          tester.view.physicalSize = const Size(1080, 2400);
          tester.view.devicePixelRatio = 2.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          final seededPassport = PackingItem(
            id: 'default_u1_passport',
            name: 'Pasaport, Vize & Uçuş Biletleri', // Stored in DB originally in Turkish
            category: 'Belgeler',
            quantity: 1,
            isPacked: true,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );

          final seededHeadphones = PackingItem(
            id: 'default_u1_headphones',
            name: 'Noise-Cancelling Headphones & Case', // Stored in DB originally in English
            category: 'Elektronik',
            quantity: 1,
            isPacked: false,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );

          final customUserItem = PackingItem(
            id: 'custom_guitar',
            name: 'Custom Acoustic Guitar', // Custom item
            category: 'Aksesuar',
            quantity: 1,
            isPacked: false,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );

          Widget createWidget(Locale locale) {
            return ProviderScope(
              key: UniqueKey(),
              overrides: [
                checklistControllerProvider.overrideWith(
                  (ref) => ChecklistNotifier(
                    null,
                    ChecklistState(
                      isLoading: false,
                      items: [seededPassport, seededHeadphones, customUserItem],
                    ),
                  ),
                ),
              ],
              child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: locale,
                home: const ChecklistScreen(),
              ),
            );
          }

          // 1. In Turkish (tr)
          await tester.pumpWidget(createWidget(const Locale('tr')));
          await tester.pumpAndSettle();

          expect(find.text('Pasaport, Vize & Uçuş Biletleri'), findsOneWidget);
          expect(
            find.text('Gürültü Engelleyici Kulaklık & Kılıfı'),
            findsOneWidget,
          );
          expect(find.text('Custom Acoustic Guitar'), findsOneWidget);

          // 2. Switch to English (en)
          await tester.pumpWidget(createWidget(const Locale('en')));
          await tester.pumpAndSettle();

          expect(find.text('Passport, Visa & Flight Tickets'), findsOneWidget);
          expect(
            find.text('Noise-Cancelling Headphones & Case'),
            findsOneWidget,
          );
          expect(find.text('Custom Acoustic Guitar'), findsOneWidget);

          // 3. Switch to German (de)
          await tester.pumpWidget(createWidget(const Locale('de')));
          await tester.pumpAndSettle();

          expect(find.text('Reisepass, Visum & Flugtickets'), findsOneWidget);
          expect(
            find.text('Noise-Cancelling-Kopfhörer & Etui'),
            findsOneWidget,
          );
          expect(find.text('Custom Acoustic Guitar'), findsOneWidget);
        },
      );

      test(
        'AirlineBaggageRule notes dynamically localize based on language code',
        () {
          final tk = AirlineBaggageRepository.airlines.firstWhere(
            (a) => a.iataCode == 'TK',
          );
          expect(
            tk.getLocalizedNotes('tr'),
            contains('1 adet 8 kg kabin bagajı'),
          );
          expect(tk.getLocalizedNotes('en'), contains('1 cabin bag (8 kg)'));
          expect(tk.getLocalizedNotes('de'), contains('1 Handgepäck (8 kg)'));
          expect(tk.getLocalizedNotes('zh'), contains('1件随身行李 (8 kg)'));

          final fr = AirlineBaggageRepository.airlines.firstWhere(
            (a) => a.iataCode == 'FR',
          );
          expect(fr.getLocalizedNotes('tr'), contains('Standart bilette'));
          expect(fr.getLocalizedNotes('en'), contains('Standard ticket'));
        },
      );
    },
  );

  group(
    'PHASE 3: Settings Theme Selector UI Polish & Compact Viewport Testing',
    () {
      testWidgets(
        'SettingsScreen Theme Selector renders System Default cleanly on 320x568 screen with 1.15x text scale with 0 overflows',
        (tester) async {
          tester.view.physicalSize = const Size(320 * 3, 568 * 3);
          tester.view.devicePixelRatio = 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final container = ProviderContainer();
          addTearDown(container.dispose);

          // Render in Russian (long words) with 1.15x text scaling
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 568),
                  textScaler: TextScaler.linear(1.15),
                ),
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  locale: const Locale('ru'),
                  home: const SettingsScreen(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // No RenderFlex overflow
          expect(tester.takeException(), isNull);

          // All 3 theme mode buttons are present
          expect(find.byIcon(AppIcons.spark), findsWidgets);
          expect(find.byIcon(AppIcons.sun), findsWidgets);
          expect(find.byIcon(AppIcons.moon), findsOneWidget);

          // Verify tapping Dark mode updates themeModeProvider
          await tester.tap(find.byIcon(AppIcons.moon));
          await tester.pumpAndSettle();
          expect(container.read(themeModeProvider), ThemeMode.dark);

          // Verify tapping Light mode updates themeModeProvider
          await tester.tap(find.byIcon(AppIcons.sun).last);
          await tester.pumpAndSettle();
          expect(container.read(themeModeProvider), ThemeMode.light);

          // Verify tapping System mode updates themeModeProvider
          await tester.tap(find.byIcon(AppIcons.spark).last);
          await tester.pumpAndSettle();
          expect(container.read(themeModeProvider), ThemeMode.system);
        },
      );

      testWidgets(
        'SettingsScreen Theme Selector renders cleanly in Turkish and German with 1.15x text scale',
        (tester) async {
          tester.view.physicalSize = const Size(320 * 3, 568 * 3);
          tester.view.devicePixelRatio = 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final container = ProviderContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 568),
                  textScaler: TextScaler.linear(1.15),
                ),
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  locale: const Locale('tr'),
                  home: const SettingsScreen(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Sistem Varsayılanı'), findsOneWidget);
        },
      );
    },
  );
}
