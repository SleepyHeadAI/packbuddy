import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/features/profile/presentation/widgets/user_avatar.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';

/// 1 x 1 transparent PNG.
const _pngDataUri =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

void main() {
  group('Bottom sheets clip without an offscreen layer', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      test('${theme.brightness.name} theme', () {
        expect(theme.bottomSheetTheme.clipBehavior, Clip.antiAlias);
      });
    }
  });

  testWidgets(
    'A crossed checklist label fades through its colours, not an Opacity layer',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnimatedStrikethroughText(
              text: 'Passport',
              isCrossed: true,
              style: TextStyle(color: Color(0xFF000000)),
              crossedOpacity: 0.4,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AnimatedStrikethroughText),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      final text = tester.widget<Text>(find.text('Passport'));
      expect(text.style!.color!.a, closeTo(0.4, 0.01));
    },
  );

  testWidgets('A photo avatar is decoded once and reused across rebuilds', (
    tester,
  ) async {
    Future<Uint8List> avatarBytes(String photoUrl, double size) async {
      await tester.pumpWidget(
        MaterialApp(
          home: UserAvatar(
            photoUrl: photoUrl,
            size: size,
            fallbackToDeviceUserAvatar: false,
          ),
        ),
      );
      return (tester.widget<Image>(find.byType(Image)).image as MemoryImage)
          .bytes;
    }

    final first = await avatarBytes(_pngDataUri, 40);
    // An equal but distinct string, as a fresh profile load would produce.
    final second = await avatarBytes(
      String.fromCharCodes(_pngDataUri.codeUnits),
      48,
    );

    // Same bytes instance: no base64 decode per build, and the image cache key stays the same.
    expect(identical(first, second), isTrue);
  });
}
