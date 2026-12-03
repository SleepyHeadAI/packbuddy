import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/shared/widgets/app_empty_state.dart';

Widget _host(Widget child, {Size size = const Size(320, 568)}) => MediaQuery(
  data: MediaQueryData(size: size, textScaler: const TextScaler.linear(1.3)),
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: child,
        ),
      ),
    ),
  ),
);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('AppEmptyState', () {
    testWidgets('long title, message and two actions fit 320 dp at 1.3x text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          AppEmptyState(
            icon: Icons.luggage,
            title: 'Noch keine Gegenstände in deiner Packliste vorhanden',
            message: 'Füge deinen ersten Gegenstand hinzu oder starte mit einer fertigen Vorlage für deine Reise.',
            actions: [
              AppButton.primary(label: 'Fertige Vorlagen', onPressed: () {}),
              AppButton.outline(
                label: 'Gegenstand hinzufügen',
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(AppFloatingIllustration), findsOneWidget);
      // Each call to action keeps the Android 48 dp minimum.
      for (final button in tester.widgetList(find.byType(AppButton))) {
        final size = tester.getSize(find.byWidget(button));
        expect(size.height, greaterThanOrEqualTo(44));
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });

    testWidgets('compact state is static and skips an empty message', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const AppEmptyState(
            compact: true,
            icon: Icons.search_off_rounded,
            title: 'No matching items found',
            message: '',
          ),
        ),
      );
      expect(find.byType(AppFloatingIllustration), findsNothing);
      expect(find.byType(Text), findsOneWidget);
    });
  });

  test('muted / tertiary text reaches 4.5:1 on every light surface', () {
    for (final fg in [AppColors.textTertiaryLight, AppColors.textMutedLight]) {
      for (final bg in [
        AppColors.backgroundLight,
        AppColors.surfaceLight,
        AppColors.surfaceVariantLight,
        AppColors.surfaceRaisedLight,
      ]) {
        expect(
          _contrast(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$fg on $bg',
        );
      }
    }
  });
}
