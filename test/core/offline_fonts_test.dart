import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:packbuddy/core/theme/app_typography.dart';

const _weights = [
  'Regular',
  'Medium',
  'SemiBold',
  'Bold',
  'ExtraBold',
  'Black',
];

/// Codepoints a TrueType font maps to a real glyph (cmap format 4 / 12).
Set<int> _cmap(Uint8List bytes) {
  final d = ByteData.sublistView(bytes);
  var cmap = -1;
  for (var i = 0, n = d.getUint16(4); i < n; i++) {
    if (ascii.decode(bytes.sublist(12 + i * 16, 16 + i * 16)) == 'cmap') {
      cmap = d.getUint32(20 + i * 16);
    }
  }
  final out = <int>{};
  for (var i = 0, n = d.getUint16(cmap + 2); i < n; i++) {
    final sub = cmap + d.getUint32(cmap + 8 + i * 8);
    switch (d.getUint16(sub)) {
      case 12:
        for (var g = 0, ng = d.getUint32(sub + 12); g < ng; g++) {
          final p = sub + 16 + g * 12;
          for (var c = d.getUint32(p); c <= d.getUint32(p + 4); c++) {
            out.add(c);
          }
        }
      case 4:
        final seg = d.getUint16(sub + 6) ~/ 2;
        final ends = sub + 14,
            starts = ends + seg * 2 + 2,
            deltas = starts + seg * 2,
            ranges = deltas + seg * 2;
        for (var s = 0; s < seg; s++) {
          final rangeOffset = d.getUint16(ranges + s * 2);
          for (
            var c = d.getUint16(starts + s * 2);
            c <= d.getUint16(ends + s * 2) && c != 0xFFFF;
            c++
          ) {
            var glyph = c;
            if (rangeOffset != 0) {
              glyph = d.getUint16(
                ranges +
                    s * 2 +
                    rangeOffset +
                    (c - d.getUint16(starts + s * 2)) * 2,
              );
            }
            if (glyph != 0 &&
                (glyph + d.getInt16(deltas + s * 2)) & 0xFFFF != 0) {
              out.add(c);
            }
          }
        }
    }
  }
  return out;
}

/// Every letter/mark the UI shows in [lang] (all ARB values), minus emoji variation
/// selectors (U+FE00–FE0F), which the emoji font draws.
Set<int> _letters(String lang) {
  final arb = jsonDecode(
    File('lib/l10n/app_$lang.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final text = arb.entries
      .where((e) => !e.key.startsWith('@'))
      .map((e) => e.value)
      .join();
  return RegExp(r'[\p{L}\p{M}]', unicode: true)
      .allMatches(text)
      .map((m) => m[0]!.runes.single)
      .where((c) => c < 0xFE00 || c > 0xFE0F)
      .toSet();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('configureOfflineFonts turns runtime fetching off and registers the OFL licenses', () async {
    GoogleFonts.config.allowRuntimeFetching = true;
    AppTypography.configureOfflineFonts();
    expect(GoogleFonts.config.allowRuntimeFetching, isFalse);

    final packages = await LicenseRegistry.licenses
        .where((l) => l.packages.contains('google_fonts'))
        .expand((l) => l.packages)
        .toSet();
    expect(packages, containsAll(AppTypography.kBundledFontFamilies));
  });

  test('every bundled family/weight exists in assets/fonts and is declared in pubspec', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/fonts/'),
    );
    for (final family in AppTypography.kBundledFontFamilies) {
      for (final w in _weights) {
        if (family == 'JetBrainsMono' && w == 'Black') {
          continue; // Google ships 100–800; w900 resolves to ExtraBold
        }
        expect(
          File('assets/fonts/$family-$w.ttf').existsSync(),
          isTrue,
          reason: '$family-$w.ttf',
        );
      }
    }
  });

  test(
    'w400–w900 of all three families load from bundled assets with no network',
    () async {
      GoogleFonts.config.allowRuntimeFetching = false;
      for (final weight in [
        FontWeight.w400,
        FontWeight.w500,
        FontWeight.w600,
        FontWeight.w700,
        FontWeight.w800,
        FontWeight.w900,
      ]) {
        GoogleFonts.figtree(fontWeight: weight);
        GoogleFonts.notoSans(fontWeight: weight);
        GoogleFonts.jetBrainsMono(fontWeight: weight);
      }
      // A variant missing from assets/fonts throws here instead of being downloaded.
      await GoogleFonts.pendingFonts();
    },
  );

  group('20-language glyph coverage', () {
    final noto = _cmap(
      File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync(),
    );
    final figtree = _cmap(
      File('assets/fonts/Figtree-Bold.ttf').readAsBytesSync(),
    );

    // Latin (incl. tr/pl diacritics), Vietnamese, Cyrillic, Greek, Devanagari: bundled Noto Sans.
    for (final lang in [
      'de',
      'el',
      'en',
      'es',
      'fr',
      'hi',
      'id',
      'it',
      'nl',
      'pl',
      'pt',
      'ru',
      'sv',
      'tr',
      'vi',
    ]) {
      test('body font (Noto Sans) covers every $lang letter', () {
        final missing = _letters(lang)
            .difference(noto)
            .map(String.fromCharCode);
        expect(missing, isEmpty, reason: '$lang missing: ${missing.join()}');
      });
    }

    // Latin headlines render in bundled Figtree; other scripts fall back per glyph.
    for (final lang in [
      'de',
      'en',
      'es',
      'fr',
      'id',
      'it',
      'nl',
      'pl',
      'pt',
      'sv',
      'tr',
    ]) {
      test('headline font (Figtree) covers every $lang letter', () {
        final missing = _letters(lang)
            .difference(figtree)
            .map(String.fromCharCode);
        expect(missing, isEmpty, reason: '$lang missing: ${missing.join()}');
      });
    }

    // ar / ja / ko / zh / th are not bundled (CJK alone is 15+ MB): Android's Noto system
    // fonts cover them, and the theme lists them in the fallback chain.
    test('system fallback chain names a font for each non-bundled script', () {
      expect(
        AppTypography.kFontFallbacks,
        containsAll([
          'Noto Sans Arabic',
          'Noto Sans SC',
          'Noto Sans JP',
          'Noto Sans KR',
          'Noto Sans Thai',
        ]),
      );
    });
  });
}
