import 'package:flutter/material.dart';

import 'package:packbuddy/features/budget/domain/country.dart';
import 'package:packbuddy/features/budget/domain/emergency_guide.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';

/// O5: offline Arrival Guide of the trip's first country: mains power and plug, customary tip,
/// driving side and the local transit card, as numbers, icons and short labels. Brings its own
/// bottom gap; nothing at all when the trip has no resolved country.
class ArrivalGuideCard extends StatelessWidget {
  final Trip trip;

  const ArrivalGuideCard({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    final guide = EmergencyGuide.forTrip(trip).first;
    final country = Country.findByCode(guide.countryCode);
    // No resolved country: the international fallback has nothing local to show.
    if (country == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final facts = ArrivalFacts.of(guide);
    final tiles = [
      if (facts.voltage != null)
        (
          Icons.power_rounded,
          facts.voltage!,
          facts.plugTypes == null
              ? l10n.arrivalPower
              : l10n.arrivalPlug(facts.plugTypes!),
        ),
      if (facts.tipping != null)
        (Icons.payments_outlined, facts.tipping!, l10n.arrivalTipping),
      (
        Icons.directions_car_rounded,
        facts.drivesOnLeft ? l10n.arrivalDriveLeft : l10n.arrivalDriveRight,
        l10n.arrivalDriving,
      ),
      if (facts.transitCard != null)
        (
          Icons.credit_card_rounded,
          facts.transitCard!,
          l10n.arrivalTransitCard,
        ),
    ];

    Widget tile((IconData, String, String) t) => MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.5,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(t.$1, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.$2,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    t.$3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        key: const Key('arrival_guide_card'),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Text(
                    country.flag,
                    style: const TextStyle(fontSize: 20),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${l10n.arrivalGuideTitle} · ${country.getLocalizedName(lang)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < tiles.length; i += 2)
              Padding(
                padding: EdgeInsets.only(bottom: i + 2 < tiles.length ? 8 : 0),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: tile(tiles[i])),
                      const SizedBox(width: 8),
                      Expanded(
                        child: i + 1 < tiles.length
                            ? tile(tiles[i + 1])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
