import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/l10n/l10n.dart';
import 'package:packbuddy/core/l10n/locale_provider.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/auth/auth_screen.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

class _FakeAuthController extends StateNotifier<AuthState>
    implements AuthController {
  _FakeAuthController() : super(const AuthState());

  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value();
}

/// Only flips the locale: no prefs, home-widget sync, telemetry or Firestore.
class _FakeLocaleNotifier extends StateNotifier<Locale>
    implements LocaleNotifier {
  _FakeLocaleNotifier(super.state);

  @override
  void setLocale(Locale locale) => state = locale;

  @override
  void toggleLocale() {}
}

/// MaterialApp follows [localeProvider] exactly like `main.dart` does.
Widget _app({required Locale locale, ThemeData? theme}) {
  return ProviderScope(
    overrides: [
      authControllerProvider.overrideWith((ref) => _FakeAuthController()),
      localeProvider.overrideWith((ref) => _FakeLocaleNotifier(locale)),
    ],
    child: Consumer(
      builder: (context, ref, _) => MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        locale: ref.watch(localeProvider),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AuthScreen(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'language chip opens the 20-language sheet and switches texts instantly',
    (tester) async {
      // Tall surface so the whole 20-row list is built at once.
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final tr = lookupAppLocalizations(const Locale('tr'));
      final de = lookupAppLocalizations(const Locale('de'));

      await tester.pumpWidget(_app(locale: const Locale('tr')));
      await tester.pumpAndSettle();
      expect(find.text(tr.authHeadlineSignIn), findsOneWidget);
      expect(find.text('TR'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('auth_language_chip')));
      await tester.pumpAndSettle();

      expect(find.byType(ListTile), findsNWidgets(20));
      for (final locale in L10n.all) {
        expect(
          find.text(L10n.getLanguageDisplayName(locale.languageCode, 'tr')),
          findsOneWidget,
          reason: 'missing ${locale.languageCode} in the sheet',
        );
      }
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.tap(find.text(L10n.getLanguageDisplayName('de', 'tr')));
      await tester.pumpAndSettle();

      expect(
        find.byType(ListTile),
        findsNothing,
        reason: 'sheet should close after picking',
      );
      expect(find.text('DE'), findsOneWidget);
      expect(find.text(de.authHeadlineSignIn), findsOneWidget);
      expect(find.text(de.authSubtitleSignIn), findsOneWidget);
      expect(find.text(de.authContinueWithGoogle), findsOneWidget);
      expect(find.text(tr.authHeadlineSignIn), findsNothing);
    },
  );

  for (final dark in [false, true]) {
    for (final mode in AuthMode.values) {
      final label = '${dark ? 'dark' : 'light'} / ${mode.name}';

      testWidgets(
        'renders on 320x568 without overflow, keyboard open too ($label)',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final l10n = lookupAppLocalizations(const Locale('tr'));
          await tester.pumpWidget(
            _app(
              locale: const Locale('tr'),
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            ),
          );
          await tester.pumpAndSettle();

          if (mode == AuthMode.signUp) {
            await tester.tap(find.text(l10n.authSignUp).first);
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
          expect(
            find.text(
              mode == AuthMode.signIn
                  ? l10n.authHeadlineSignIn
                  : l10n.authHeadlineSignUp,
            ),
            findsOneWidget,
          );
          expect(
            Theme.of(tester.element(find.byType(AuthScreen))).brightness,
            dark ? Brightness.dark : Brightness.light,
          );

          // Soft keyboard shrinks the body; the scroll view must absorb it.
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
