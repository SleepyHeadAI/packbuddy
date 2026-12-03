import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/features/checklist/domain/airline_baggage_guide.dart';
import 'package:packbuddy/features/checklist/domain/packing_tag.dart';
import 'package:packbuddy/features/help/data/faq_data.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

void main() {
  const allLanguages = [
    'tr',
    'en',
    'es',
    'fr',
    'de',
    'it',
    'pt',
    'ru',
    'zh',
    'ja',
    'ko',
    'hi',
    'ar',
    'nl',
    'el',
    'sv',
    'pl',
    'id',
    'th',
    'vi',
  ];

  group('20-Language Localization Comprehensive Audit', () {
    test('Budget l10n covers all 20 languages without leaks', () {
      for (final lang in allLanguages) {
        expect(appL10nFor(lang).budgetTimelineDays(2), isNotEmpty);
        expect(appL10nFor(lang).budgetPeakLabel('R\$700'), isNotEmpty);
        expect(appL10nFor(lang).budgetDeepStatsCollapse, isNotEmpty);
        expect(appL10nFor(lang).budgetDeepStatsExplore, isNotEmpty);
        expect(appL10nFor(lang).budgetFormatRatioPercent(92, 8), isNotEmpty);
        expect(appL10nFor(lang).budgetCardVsCashSubtitle, isNotEmpty);
        expect(appL10nFor(lang).budgetFormatCategoryCount(2), isNotEmpty);
        expect(appL10nFor(lang).budgetFormatTopCategory('Food'), isNotEmpty);
        expect(appL10nFor(lang).budgetPerRemainingDay, isNotEmpty);
        expect(appL10nFor(lang).budgetDailyAverage, isNotEmpty);
        expect(appL10nFor(lang).budgetCountriesCovered(3), isNotEmpty);
        expect(appL10nFor(lang).budgetAllTripDestinations(3), isNotEmpty);

        if (lang == 'pt') {
          expect(appL10nFor(lang).budgetTimelineDays(2), equals('(2 dias)'));
          expect(
            appL10nFor(lang).budgetPeakLabel('R\$700'),
            equals('Pico: R\$700'),
          );
          expect(
            appL10nFor(lang).budgetFormatRatioPercent(92, 8),
            equals('92% / 8%'),
          );
          expect(
            appL10nFor(lang).budgetCardVsCashSubtitle,
            equals('Cartão / Dinheiro'),
          );
          expect(
            appL10nFor(lang).budgetFormatCategoryCount(2),
            equals('2 categorias'),
          );
          expect(
            appL10nFor(lang).budgetPerRemainingDay,
            equals('Por dia restante'),
          );
          expect(appL10nFor(lang).budgetDailyAverage, equals('Média diária'));
          expect(
            appL10nFor(lang).budgetCountriesCovered(2),
            equals('2 países cobertos'),
          );
          expect(
            appL10nFor(lang).budgetAllTripDestinations(2),
            equals('Todos os destinos da viagem (2)'),
          );
        }

        if (lang != 'tr') {
          // Verify no Turkish text leaks in other languages
          expect(
            appL10nFor(lang).budgetTimelineDays(2).contains('gün'),
            isFalse,
          );
          expect(
            appL10nFor(lang).budgetPeakLabel('100').startsWith('Zirve:'),
            isFalse,
          );
          expect(
            appL10nFor(lang).budgetCardVsCashSubtitle.contains('Nakit'),
            isFalse,
          );
          expect(
            appL10nFor(lang).budgetPerRemainingDay.contains('Kalan'),
            isFalse,
          );
          expect(
            appL10nFor(lang).budgetDailyAverage.contains('Günlük'),
            isFalse,
          );
        }
      }
    });

    test('Itinerary l10n covers all 20 languages without leaks', () {
      const categories = [
        'food',
        'transit',
        'activity',
        'lodging',
        'shopping',
        'sightseeing',
      ];
      for (final lang in allLanguages) {
        for (final cat in categories) {
          expect(appL10nFor(cat).itinCategoryLabel(lang), isNotEmpty);
        }
        expect(appL10nFor(lang).itinActivityTitleHint, isNotEmpty);
        expect(appL10nFor(lang).itinLocationHint, isNotEmpty);
        expect(appL10nFor(lang).itinCostHint, isNotEmpty);
        expect(appL10nFor(lang).itinNotesHint, isNotEmpty);
        expect(appL10nFor(lang).itinCompletedBadge(3, 5), isNotEmpty);
        expect(appL10nFor(lang).itinItinerarySubtitle(5, 3), isNotEmpty);

        if (lang == 'pt') {
          expect(
            appL10nFor(lang).itinCompletedBadge(3, 5),
            equals('3 / 5 concluídos'),
          );
          expect(
            appL10nFor(lang).itinItinerarySubtitle(5, 3),
            equals('5 atividades planejadas (3 concluídas)'),
          );
        }

        if (lang != 'tr') {
          expect(
            appL10nFor(lang).itinCompletedBadge(3, 5).contains('tamamlandı'),
            isFalse,
          );
          expect(
            appL10nFor(lang).itinItinerarySubtitle(5, 3).contains('planlandı'),
            isFalse,
          );
        }
      }
    });

    test('Connectivity l10n covers all 20 languages without leaks', () {
      for (final lang in allLanguages) {
        expect(appL10nFor(lang).connPendingChangesSummary(4), isNotEmpty);
        expect(appL10nFor(lang).connTripsCountLabel(2), isNotEmpty);
        expect(appL10nFor(lang).connItemsCountLabel(5), isNotEmpty);
        expect(appL10nFor(lang).connExpensesCountLabel(3), isNotEmpty);
        expect(appL10nFor(lang).connDocumentsCountLabel(1), isNotEmpty);
        expect(appL10nFor(lang).connItemsSyncedSuccess(3), isNotEmpty);
        expect(appL10nFor(lang).connNeverSynced, isNotEmpty);

        for (final status in [
          'synced',
          'syncing',
          'offline',
          'error',
          'pending',
        ]) {
          expect(
            appL10nFor(lang).connSyncStatusTitleForStatus(status),
            isNotEmpty,
          );
        }

        if (lang == 'pt') {
          expect(
            appL10nFor(lang).connNeverSynced,
            equals('Nunca sincronizado'),
          );
          expect(
            appL10nFor(lang).connSyncStatusTitleForStatus('upToDate'),
            equals('Sincronização bem-sucedida'),
          );
        }

        if (lang != 'tr') {
          expect(
            appL10nFor(lang).connNeverSynced.contains('Henüz yapılmadı'),
            isFalse,
          );
        }
      }
    });

    test('Help l10n FAQ covers all 20 languages without leaks', () {
      for (final lang in allLanguages) {
        expect(FaqData.allItems.length, equals(14));
        for (final item in FaqData.allItems) {
          final q = appL10nFor(lang).helpQuestion(item.id);
          final a = appL10nFor(lang).helpAnswer(item.id);
          expect(q, isNotEmpty);
          expect(a, isNotEmpty);
          if (lang != 'tr') {
            // Verify no Turkish words leak in FAQ questions for foreign languages
            expect(
              q.contains('Nasıl'),
              isFalse,
              reason: 'Failed for lang: $lang, id: ${item.id}',
            );
            expect(
              q.contains('Nedir'),
              isFalse,
              reason: 'Failed for lang: $lang, id: ${item.id}',
            );
            expect(
              q.contains('mıyım'),
              isFalse,
              reason: 'Failed for lang: $lang, id: ${item.id}',
            );
          }
        }
      }
    });

    test('AirlineFarePackage & AirlineBaggageRule covers all 20 languages', () {
      const pkg = AirlineFarePackage(
        id: 'test_pkg',
        name: 'Saver',
        cabinLimitKg: 8,
        cabinDimensions: '55x40x23 cm',
        personalItemLimitKg: 4,
        personalItemDimensions: '40x30x15 cm',
        checkedLimitKg: 20,
        description: 'Standart ekonomi paketi',
      );

      for (final lang in allLanguages) {
        final desc = pkg.getLocalizedDescription(lang);
        expect(desc, isNotEmpty);
        if (lang == 'pt') {
          expect(desc.contains('Pessoal'), isTrue);
          expect(desc.contains('Cabine'), isTrue);
          expect(desc.contains('Porão'), isTrue);
        } else if (lang == 'es') {
          expect(desc.contains('Personal'), isTrue);
          expect(desc.contains('Cabina'), isTrue);
          expect(desc.contains('Facturado'), isTrue);
        } else if (lang == 'de') {
          expect(desc.contains('Handgepäck'), isTrue);
          expect(desc.contains('Aufgabegepäck'), isTrue);
        } else if (lang == 'fr') {
          expect(desc.contains('Cabine'), isTrue);
          expect(desc.contains('En soute'), isTrue);
        }
      }
    });

    test(
      'Dashboard l10n covers notification badges across all 20 languages',
      () {
        for (final lang in allLanguages) {
          expect(appL10nFor(lang).dashAdminBadge, isNotEmpty);
          expect(appL10nFor(lang).dashDiscountBadge(20), isNotEmpty);
          expect(appL10nFor(lang).dashDealBadge, isNotEmpty);
          expect(appL10nFor(lang).dashNoticeBadge, isNotEmpty);
          expect(appL10nFor(lang).dashViewOffer, isNotEmpty);

          if (lang == 'pt') {
            expect(appL10nFor(lang).dashAdminBadge, equals('Admin'));
            expect(
              appL10nFor(lang).dashDiscountBadge(20),
              equals('20% DESCONTO'),
            );
            expect(appL10nFor(lang).dashDealBadge, equals('Oferta'));
            expect(appL10nFor(lang).dashNoticeBadge, equals('Aviso'));
            expect(appL10nFor(lang).dashViewOffer, equals('Ver oferta →'));
          }

          if (lang != 'tr') {
            expect(
              appL10nFor(lang).dashViewOffer.contains('Fırsatı İncele'),
              isFalse,
            );
            expect(
              appL10nFor(lang).dashNoticeBadge.contains('Duyuru'),
              isFalse,
            );
          }
        }
      },
    );

    test('Vault l10n covers all 20 languages without leaks', () {
      for (final lang in allLanguages) {
        expect(appL10nFor(lang).vaultReloadFromCloud, isNotEmpty);
        expect(appL10nFor(lang).vaultImageLoadFailed, isNotEmpty);
        expect(appL10nFor(lang).vaultReloadCloud, isNotEmpty);

        if (lang == 'pt') {
          expect(
            appL10nFor(lang).vaultReloadFromCloud,
            equals('Recarregar da nuvem'),
          );
          expect(
            appL10nFor(lang).vaultImageLoadFailed,
            equals('Não foi possível carregar a imagem'),
          );
          expect(appL10nFor(lang).vaultReloadCloud, equals('Baixar da nuvem'));
        }

        if (lang != 'tr') {
          expect(
            appL10nFor(lang).vaultReloadFromCloud.contains('Buluttan'),
            isFalse,
          );
          expect(
            appL10nFor(lang).vaultImageLoadFailed.contains('yüklenemedi'),
            isFalse,
          );
        }
      }
    });

    test('LegalConsent l10n covers all 20 languages', () {
      for (final lang in allLanguages) {
        expect(appL10nFor(lang).legalAcceptedStatus('1.4'), isNotEmpty);
        expect(appL10nFor(lang).legalCloseButton, isNotEmpty);

        if (lang == 'pt') {
          expect(
            appL10nFor(lang).legalAcceptedStatus('1.4'),
            equals('Termo aceito: Versão 1.4'),
          );
          expect(appL10nFor(lang).legalCloseButton, equals('Fechar'));
        }

        if (lang != 'tr') {
          expect(
            appL10nFor(lang)
                .legalAcceptedStatus('1.4')
                .contains('Sözleşme Onaylandı'),
            isFalse,
          );
        }
      }
    });

    test('AppDateFormatter.formatRelativeTime covers all 20 languages', () {
      final now = DateTime.now();
      for (final lang in allLanguages) {
        expect(
          AppDateFormatter.formatRelativeTime(
            now.subtract(const Duration(minutes: 5)),
            locale: lang,
          ),
          isNotEmpty,
        );
        expect(
          AppDateFormatter.formatRelativeTime(
            now.subtract(const Duration(hours: 3)),
            locale: lang,
          ),
          isNotEmpty,
        );
        expect(
          AppDateFormatter.formatRelativeTime(
            now.subtract(const Duration(days: 4)),
            locale: lang,
          ),
          isNotEmpty,
        );

        if (lang != 'tr' && lang != 'en') {
          final res = AppDateFormatter.formatRelativeTime(
            now.subtract(const Duration(minutes: 5)),
            locale: lang,
          );
          expect(res.contains('önce'), isFalse);
        }
      }
    });

    test('PackingTagHelper covers all 20 languages', () {
      for (final lang in allLanguages) {
        expect(PackingTagHelper.getLocalizedTag('CARRY_ON', lang), isNotEmpty);
        expect(PackingTagHelper.getLocalizedTag('CHECK_IN', lang), isNotEmpty);
        expect(PackingTagHelper.getLocalizedTag('ESSENTIAL', lang), isNotEmpty);

        if (lang == 'pt') {
          expect(
            PackingTagHelper.getLocalizedTag('CARRY_ON', lang),
            equals('Bagagem de Mão'),
          );
          expect(
            PackingTagHelper.getLocalizedTag('CHECK_IN', lang),
            equals('Bagagem de Porão'),
          );
          expect(
            PackingTagHelper.getLocalizedTag('ESSENTIAL', lang),
            equals('Essencial / Sempre comigo'),
          );
        }

        if (lang != 'tr') {
          expect(
            PackingTagHelper.getLocalizedTag(
              'CARRY_ON',
              lang,
            ).contains('Kabin Bagajı'),
            isFalse,
          );
          expect(
            PackingTagHelper.getLocalizedTag(
              'CHECK_IN',
              lang,
            ).contains('Uçak Altı'),
            isFalse,
          );
        }
      }
    });

    test('AppWidget l10n covers all 20 languages', () {
      for (final lang in allLanguages) {
        expect(appL10nFor(lang).widgetDefaultTripTitle, isNotEmpty);
        expect(appL10nFor(lang).widgetAddAction, isNotEmpty);

        if (lang == 'pt') {
          expect(
            appL10nFor(lang).widgetDefaultTripTitle,
            equals('Viagem a Roma'),
          );
          expect(appL10nFor(lang).widgetAddAction, equals('+ Adicionar'));
        }

        if (lang != 'tr') {
          expect(
            appL10nFor(lang).widgetDefaultTripTitle.contains('Roma Tatili'),
            isFalse,
          );
          expect(appL10nFor(lang).widgetAddAction.contains('Ekle'), isFalse);
        }
      }
    });
  });
}
