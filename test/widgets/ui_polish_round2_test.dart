import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/l10n/l10n_formatters.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/emergency_guide_sheet.dart';
import 'package:packbuddy/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/features/travel_map/presentation/screens/travel_map_screen.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/features/vault/presentation/screens/document_viewer_screen.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';
import 'package:packbuddy/shared/widgets/app_sheet_handle.dart';
import 'package:packbuddy/shared/widgets/app_snackbars.dart';

class _FreeProNotifier extends StateNotifier<ProSubscriptionState>
    implements MockRevenueCatNotifier {
  _FreeProNotifier() : super(const ProSubscriptionState(isPro: false));

  @override
  void selectPlan(SubscriptionPlan plan) =>
      state = state.copyWith(activePlan: plan);

  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value(false);
}

/// WCAG 2.1 contrast ratio.
double _contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) =>
        v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final hi = max(lum(a), lum(b)), lo = min(lum(a), lum(b));
  return (hi + 0.05) / (lo + 0.05);
}

Widget _app({
  required Widget home,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  ThemeData? theme,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

/// Pumps [build] for every supported language on a 320dp-wide screen (568 tall unless [height]
/// is given, e.g. to lay out every row of a lazy list) and fails on the first RenderFlex
/// overflow or any other build/layout exception.
Future<void> _expectNoOverflowIn20Languages(
  WidgetTester tester,
  String screenName,
  Widget Function(Locale locale) build, {
  double height = 568,
}) async {
  tester.view.physicalSize = Size(320, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  for (final locale in AppLocalizations.supportedLocales) {
    await tester.pumpWidget(build(locale));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.takeException(),
      isNull,
      reason: '$screenName overflowed in ${locale.languageCode} @1.3x/320dp',
    );
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  group('Dark theme card separation', () {
    test('app card tokens lift cards off the obsidian scaffold', () {
      final oldSurface = _contrast(
        AppColors.surfaceBaseDark,
        AppColors.scaffoldDark,
      );
      expect(oldSurface, lessThan(1.1), reason: 'the blending case we fix');
      expect(
        _contrast(AppColors.cardSurfaceDark, AppColors.scaffoldDark),
        greaterThan(oldSurface),
      );
      // Non-decorative boundary: the hairline must read on the scaffold and on the card.
      expect(
        _contrast(AppColors.cardHairlineDark, AppColors.scaffoldDark),
        greaterThanOrEqualTo(1.5),
      );
      expect(
        _contrast(AppColors.cardHairlineDark, AppColors.cardSurfaceDark),
        greaterThanOrEqualTo(1.3),
      );
    });

    test('home widget preview tokens are untouched', () {
      expect(AppColors.surfaceBaseDark, const Color(0xFF191817));
      expect(AppColors.borderSubtleDark, const Color(0xFF2B2926));
      expect(AppColors.borderSubtle(true), const Color(0xFF2B2926));
      expect(AppColors.surfaceDark, const Color(0xFF191817));
    });

    testWidgets('AppCard and CardTheme use the app card tokens in dark mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: AppCard(child: Text('card'))),
        ),
      );
      final box = tester.widget<Container>(
        find
            .ancestor(of: find.text('card'), matching: find.byType(Container))
            .first,
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, AppColors.cardSurfaceDark);
      expect(
        (decoration.border! as Border).top.color,
        AppColors.cardHairlineDark,
      );

      final cardShape =
          AppTheme.darkTheme.cardTheme.shape! as RoundedRectangleBorder;
      expect(AppTheme.darkTheme.cardTheme.color, AppColors.cardSurfaceDark);
      expect(cardShape.side.color, AppColors.cardHairlineDark);
    });

    testWidgets('AppCard keeps the light hairline in light mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          home: const Scaffold(body: AppCard(child: Text('card'))),
        ),
      );
      final box = tester.widget<Container>(
        find
            .ancestor(of: find.text('card'), matching: find.byType(Container))
            .first,
      );
      expect(
        ((box.decoration! as BoxDecoration).border! as Border).top.color,
        AppColors.borderSubtleLight,
      );
    });
  });

  group('Shared sheet handle & error snackbar', () {
    testWidgets('AppSheetHandle is a 40x4 decorative pill', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          home: const Scaffold(body: Center(child: AppSheetHandle())),
        ),
      );
      expect(
        tester.getSize(find.byType(AppSheetHandle)),
        const Size(AppSheetHandle.width, AppSheetHandle.height),
      );
      expect(
        find.descendant(
          of: find.byType(AppSheetHandle),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('error snackbar offers a one-tap retry', (tester) async {
      var retried = 0;
      await tester.pumpWidget(
        _app(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAppErrorSnackBar(
                  context,
                  'Could not load',
                  onRetry: () => retried++,
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, 1);
    });

    test('vault error codes are localized instead of shown raw', () {
      final en = lookupAppLocalizations(const Locale('en'));
      expect(
        localizeUserError(en, 'file_too_large_10mb'),
        en.errorFileTooLarge,
      );
      expect(
        localizeUserError(en, 'pro_vault_limit_reached'),
        en.proVaultLimitSubtitle,
      );
      expect(
        localizeUserError(en, 'restricted_vault_upload'),
        en.adminFeatureRestrictedNotice,
      );
      expect(
        localizeUserError(en, 'Exception: SocketException'),
        en.errorGenericRetry,
      );
    });
  });

  group('Vault fullscreen viewer memory hygiene', () {
    testWidgets('decrypted bytes are zeroed when the viewer is disposed', (
      tester,
    ) async {
      // 1x1 transparent PNG.
      final png = Uint8List.fromList(const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0x00,
        0x01,
        0x00,
        0x00,
        0x05,
        0x00,
        0x01,
        0x0D,
        0x0A,
        0x2D,
        0xB4,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ]);
      final dir = Directory.systemTemp.createTempSync('pb_viewer_wipe');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/doc.png')..writeAsBytesSync(png);

      final doc = Document(
        id: 'wipe-doc',
        userId: 'user-1',
        title: 'Passport scan',
        category: 'Passport',
        localImagePath: file.path,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      await tester.runAsync(() async {
        await tester.pumpWidget(
          _app(home: DocumentViewerScreen(document: doc)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();

      final image = tester
          .widgetList<Image>(find.byType(Image))
          .firstWhere((i) => i.image is MemoryImage);
      final shown = (image.image as MemoryImage).bytes;
      expect(shown, isNotEmpty);
      expect(shown.any((b) => b != 0), isTrue);

      await tester.pumpWidget(const SizedBox());
      expect(shown.every((b) => b == 0), isTrue);
    });
  });

  group('Paywall', () {
    Widget paywall(Locale locale, {double textScale = 1.3}) => _app(
      locale: locale,
      textScale: textScale,
      overrides: [
        proSubscriptionProvider.overrideWith((ref) => _FreeProNotifier()),
        authUserProvider.overrideWith((ref) => null),
      ],
      home: const Scaffold(body: PaywallSheet(highlightFeature: 'vault_limit')),
    );

    testWidgets('fits 320dp at 1.3x text in all 20 languages', (tester) async {
      await _expectNoOverflowIn20Languages(tester, 'PaywallSheet', paywall);
    });

    testWidgets('has a visible close button and 48dp legal links', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(paywall(const Locale('en'), textScale: 1.0));
      await tester.pumpAndSettle();
      final close = find.widgetWithIcon(IconButton, Icons.close_rounded);
      expect(close, findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
      for (final key in const ['paywall_terms_link', 'paywall_privacy_link']) {
        expect(
          tester.getSize(find.byKey(Key(key))).height,
          greaterThanOrEqualTo(48),
          reason: '$key tap target',
        );
      }
      // Feature icons share one column whether the row is highlighted (vault) or not.
      final lefts = <double>{
        for (final icon in const [
          Icons.luggage_outlined,
          Icons.cloud_sync_outlined,
          Icons.auto_awesome_rounded,
          Icons.widgets_outlined,
          Icons.calendar_today_outlined,
          Icons.file_download_outlined,
        ])
          tester.getTopLeft(find.byIcon(icon)).dx,
      };
      expect(lefts, hasLength(1));
    });
  });

  group('Emergency guide', () {
    final trip = Trip(
      id: 'sos-multi',
      title: 'Grand tour',
      destination: '🇹🇷 Türkiye ➔ 🇩🇪 Almanya ➔ 🇯🇵 Japonya',
      startDate: DateTime(2026, 6, 1),
      endDate: DateTime(2026, 6, 20),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

    testWidgets('fits 320dp at 1.3x text in all 20 languages', (tester) async {
      await _expectNoOverflowIn20Languages(
        tester,
        'EmergencyGuideSheet',
        (locale) => _app(
          locale: locale,
          textScale: 1.3,
          home: Scaffold(body: EmergencyGuideSheet(trip: trip)),
        ),
        // Tall enough that the lazy ListView builds the destinations section too.
        height: 3000,
      );
    });

    testWidgets('number tiles give ink feedback and copy on tap', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          home: Scaffold(body: EmergencyGuideSheet(trip: trip)),
        ),
      );
      await tester.pumpAndSettle();
      final tile = find.widgetWithText(InkWell, '112').first;
      // The tint is the colour of the tile's own Material, so the ripple paints above it
      // (a tinted Container inside the InkWell would hide the splash).
      final material = tester.widget<Material>(
        find.ancestor(of: tile, matching: find.byType(Material)).first,
      );
      expect(material.color, isNotNull);
      expect(material.color!.a, inExclusiveRange(0, 1));

      await tester.tap(tile);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      await tester.pumpAndSettle();
    });
  });

  group('Onboarding', () {
    testWidgets('fits 320dp at 1.3x text in all 20 languages', (tester) async {
      await _expectNoOverflowIn20Languages(
        tester,
        'OnboardingScreen',
        (locale) => _app(
          locale: locale,
          textScale: 1.3,
          home: const OnboardingScreen(isReplay: true),
        ),
      );
    });

    testWidgets(
      'skip and language controls are 48dp; inactive dots are visible',
      (tester) async {
        await tester.pumpWidget(
          _app(home: const OnboardingScreen(isReplay: true)),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.widgetWithText(TextButton, 'Skip')).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester
              .getSize(find.byKey(const Key('onboarding_language_pill')))
              .height,
          greaterThanOrEqualTo(48),
        );

        final dots = tester
            .widgetList<AnimatedContainer>(
              find.byWidgetPredicate(
                (w) =>
                    w is AnimatedContainer &&
                    '${w.key}'.contains('onboarding_page_dot'),
              ),
            )
            .toList();
        expect(dots, hasLength(4));
        final inactive = (dots[1].decoration! as BoxDecoration).color!;
        final onScaffold = Color.alphaBlend(inactive, AppColors.scaffoldLight);
        expect(
          _contrast(onScaffold, AppColors.scaffoldLight),
          greaterThanOrEqualTo(1.5),
        );
      },
    );
  });

  group('Travel map', () {
    test(
      'world percentage follows the locale (sign position, decimal mark)',
      () {
        expect(
          lookupAppLocalizations(const Locale('en')).formatPercent(12.5),
          '12.5%',
        );
        expect(
          lookupAppLocalizations(const Locale('tr')).formatPercent(12.5),
          '%12,5',
        );
        expect(
          lookupAppLocalizations(const Locale('en'))
              .formatPercent(40, decimals: 0),
          '40%',
        );
      },
    );

    testWidgets('fits 320dp at 1.3x text in all 20 languages', (tester) async {
      await _expectNoOverflowIn20Languages(
        tester,
        'TravelMapScreen',
        (locale) =>
            _app(locale: locale, textScale: 1.3, home: const TravelMapScreen()),
        // Lay out the summary card and continent carousel below the map as well.
        height: 2400,
      );
    });
  });
}
