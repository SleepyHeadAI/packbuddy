// Phase 6: every UI string lives in lib/l10n/app_*.arb — the hand-written *_localization.dart
// translation maps are gone and their callers use AppLocalizations.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/l10n/l10n_formatters.dart';
import 'package:packbuddy/core/services/legal_consent_content.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _languages = [
  for (final l in AppLocalizations.supportedLocales) l.languageCode,
];

void main() {
  group('1. No hand-written translation maps left', () {
    final dartFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => f.path.replaceAll('\\', '/'))
        .toList();

    test(
      'no *_localization.dart file outside the generated lib/l10n output',
      () {
        final legacy = dartFiles
            .where((p) => p.endsWith('_localization.dart'))
            .toList();
        expect(legacy, isEmpty);
      },
    );

    test('no code references a legacy localization class', () {
      final legacy = RegExp(
        r'\b(AppWidget|LegalConsent|StoryCard|Budget|Collaboration|Continent|Connectivity|Dashboard|'
        r'Help|Itinerary|Friend|Profile|Search|Vault|City|Country|Capital)Localization\b|\bFeedbackL10n\b|\bPresenceFormatter\b',
      );
      final hits = [
        for (final path in dartFiles)
          for (final line in File(path).readAsLinesSync())
            if (legacy.hasMatch(line)) '$path: ${line.trim()}',
      ];
      expect(hits, isEmpty);
    });

    test('geographic reference data stays as catalogs, not translations', () {
      for (final path in [
        'lib/features/budget/domain/city_names.dart',
        'lib/features/budget/domain/country_names.dart',
        'lib/features/travel_map/data/capital_names.dart',
      ]) {
        expect(File(path).existsSync(), isTrue, reason: path);
      }
    });
  });

  group('2. Migrated keys exist in all 20 ARB files', () {
    final en = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;

    test(
      'migrated feature prefixes are present and non-empty in every language',
      () {
        const prefixes = [
          'widget',
          'legal',
          'story',
          'budget',
          'collab',
          'continent',
          'conn',
          'dash',
          'feedback',
          'help',
          'itin',
          'friend',
          'presence',
          'profile',
          'search',
          'vault',
        ];
        for (final prefix in prefixes) {
          expect(
            en.keys.where((k) => k.startsWith(prefix)),
            isNotEmpty,
            reason: prefix,
          );
        }
        for (final lang in _languages) {
          final arb = jsonDecode(
            File('lib/l10n/app_$lang.arb').readAsStringSync(),
          ) as Map<String, dynamic>;
          final missing = en.keys.where(
            (k) =>
                !k.startsWith('@') &&
                (arb[k] as String?)?.trim().isNotEmpty != true,
          );
          expect(missing, isEmpty, reason: lang);
        }
      },
    );

    test(
      'global search badges are localized (no hard-coded Trip / Doc / Expense)',
      () {
        final tile = File(
          'lib/features/search/presentation/screens/widgets/search_result_tile.dart',
        ).readAsStringSync();
        expect(tile, isNot(contains("return 'Trip';")));
        final tr = appL10nFor('tr');
        expect(
          [
            tr.searchTypeTrip,
            tr.searchTypeItem,
            tr.searchTypeDoc,
            tr.searchTypeExpense,
          ],
          ['Seyahat', 'Eşya', 'Belge', 'Harcama'],
        );
        for (final lang in _languages) {
          final l = appL10nFor(lang);
          expect(
            [
              l.searchTypeTrip,
              l.searchTypeItem,
              l.searchTypeDoc,
              l.searchTypeExpense,
            ].every((s) => s.isNotEmpty),
            isTrue,
          );
        }
      },
    );
  });

  group('3. Plural / select / helper behaviour', () {
    test('plural and select messages pick the right form', () {
      final en = lookupAppLocalizations(const Locale('en'));
      expect(en.widgetVisitedTitle(0), 'World Map');
      expect(en.widgetVisitedTitle(1), '1 Country Visited');
      expect(en.widgetVisitedTitle(3), '3 Countries Visited');
      expect(en.continentContinentName('Asia'), 'Asia');
      expect(appL10nFor('tr').continentContinentName('Asia'), 'Asya');
      expect(
        en.continentContinentName('Atlantis'),
        'Atlantis',
        reason: 'unknown keys fall back to the raw value',
      );
    });

    test('helpers keep the legacy branching (days, greeting, presence, attribution)', () {
      final en = lookupAppLocalizations(const Locale('en'));
      expect(en.daysUntil(-1), en.widgetDaysUntilPast);
      expect(en.daysUntil(0), 'Today');
      expect(en.daysUntil(5), '5 days left');
      expect(
        [
          for (final h in [2, 8, 14, 20]) en.timeGreeting(h),
        ],
        ['Good night', 'Good morning', 'Good afternoon', 'Good evening'],
      );
      expect(en.presence(null), '⚪ Offline');
      expect(
        en.presence(DateTime.now().subtract(const Duration(minutes: 17))),
        '🟡 Active 17m ago',
      );
      expect(en.attribution('  Alex ', isMe: false), 'By Alex');
      expect(en.attribution('Alex', isMe: true), en.collabYou);
      expect(en.addedBy('  '), 'By ${en.collabCollaborator}');
      expect(timeOfDayIcon(8), '☀️');
    });

    test('legal consent content is complete in all 20 languages', () {
      for (final lang in _languages) {
        final l = appL10nFor(lang);
        final categories = LegalConsentContent.categories(l);
        final articles = LegalConsentContent.articles(l);
        expect(categories, hasLength(8), reason: lang);
        expect(
          articles.map((a) => a.number),
          List.generate(10, (i) => i + 1),
          reason: lang,
        );
        expect(
          categories.every(
            (c) =>
                c.title.isNotEmpty && c.bulletPoints.every((b) => b.isNotEmpty),
          ),
          isTrue,
          reason: lang,
        );
      }
    });
  });
}
