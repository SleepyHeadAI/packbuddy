import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/features/budget/domain/city_names.dart';
import 'package:packbuddy/features/budget/domain/country.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/screens/trip_detail_screen.dart';
import 'package:packbuddy/features/budget/presentation/screens/trips_screen.dart';
import 'package:packbuddy/features/profile/presentation/screens/widgets/collaborator_avatar_stack.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';

/// Elegant empty state hero card displayed when the user has no trips planned yet.
class EmptyTripHeroCard extends StatelessWidget {
  final VoidCallback onAddTrip;

  const EmptyTripHeroCard({super.key, required this.onAddTrip});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                AppIcons.flight,
                size: 24,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.noTripsYet,
            style: AppTypography.titleMedium.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.noTripsSubtitle,
            style: AppTypography.bodySmall.copyWith(
              color: isDark
                  ? AppColors.textMutedDark
                  : AppColors.textMutedLight,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          AppButton.primary(
            label: l10n.addTrip,
            leadingIcon: AppIcons.add,
            onPressed: () {
              AppHaptics.light();
              onAddTrip();
            },
          ),
        ],
      ),
    );
  }
}

/// Highlight Card for the Next/Active Trip with Boarding Pass Aesthetic
class UpcomingTripHighlightCard extends StatelessWidget {
  final dynamic trip;
  final String badgeText;
  final DateFormat dateFormat;
  final List<Trip> allTrips;
  final VoidCallback onTap;

  const UpcomingTripHighlightCard({
    super.key,
    required this.trip,
    required this.badgeText,
    required this.dateFormat,
    required this.allTrips,
    required this.onTap,
  });

  /// Strips any leading emoji flags to prevent duplicate flag rendering
  static String stripLeadingFlags(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return trimmed;
    final runes = trimmed.runes.toList();
    int i = 0;
    while (i + 1 < runes.length &&
        runes[i] >= 0x1F1E6 &&
        runes[i] <= 0x1F1FF &&
        runes[i + 1] >= 0x1F1E6 &&
        runes[i + 1] <= 0x1F1FF) {
      i += 2;
      while (i < runes.length && (runes[i] == 0x20 || runes[i] == 0x00A0)) {
        i++;
      }
    }
    return String.fromCharCodes(runes.sublist(i)).trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isLight = !isDark;
    final country = Country.findByCode(trip.countryCode);
    final tripCountries = (trip is Trip)
        ? (trip as Trip).countries
        : <Country>[];
    final rawTransportIcon = TripsScreen.getTransportIcon(trip.transportMode);
    // Distinct Journey/Transport Identity: Route card must never duplicate luggage icon
    final transportIcon = (rawTransportIcon == AppIcons.luggage)
        ? AppIcons.flight
        : rawTransportIcon;
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    // Remaining Days calculation
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tripStart = DateTime(
      trip.startDate.year,
      trip.startDate.month,
      trip.startDate.day,
    );
    final tripEnd = DateTime(
      trip.endDate.year,
      trip.endDate.month,
      trip.endDate.day,
      23,
      59,
      59,
    );

    String countdownPill;
    if (now.isAfter(tripStart) && now.isBefore(tripEnd)) {
      countdownPill = l10n.ongoingTrip;
    } else {
      final diff = tripStart.difference(today).inDays;
      if (diff <= 0) {
        countdownPill = l10n.today;
      } else {
        countdownPill = l10n.daysRemaining(diff);
      }
    }

    final pillTextColor = isLight
        ? AppColors.brandAccentTextLight
        : AppColors.brandAccentTextDark;
    final pillBgColor = isLight
        ? AppColors.brandAccent.withValues(alpha: 0.12)
        : AppColors.brandAccent.withValues(alpha: 0.18);

    final rawDest = CityNames.localizeDestination(trip.destination, lang);
    final cleanDest = stripLeadingFlags(rawDest);

    return BouncyPressable(
      scaleFactor: 0.985,
      onTap: () {
        AppHaptics.light();
        onTap();
      },
      child: AppCard(
        padding: const EdgeInsets.all(16),
        gradient: LinearGradient(
          colors: isDark
              ? [
                  AppColors.surfaceBaseDark,
                  AppColors.brandAccent.withValues(alpha: 0.05),
                ]
              : [Colors.white, AppColors.brandAccent.withValues(alpha: 0.07)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Boarding Pass Header: Transport Badge + Route Status + Countdown Pill
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Hero(
                  tag: 'trip-transport-icon-${trip.id}',
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.22,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        transportIcon,
                        color: theme.colorScheme.onPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              badgeText,
                              style: AppTypography.labelSmall.copyWith(
                                color: theme.colorScheme.primary,
                                letterSpacing: 0.8,
                                fontSize: 9.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (tripCountries.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            Wrap(
                              spacing: 2,
                              children: tripCountries
                                  .map(
                                    (c) => Text(
                                      c.flag,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ] else if (country != null) ...[
                            const SizedBox(width: 5),
                            Text(
                              country.flag,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Hero(
                        tag: 'trip-title-${trip.id}',
                        child: Material(
                          type: MaterialType.transparency,
                          child: Text(
                            trip.title,
                            style: AppTypography.titleMedium.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Countdown Pill & View All Link (capped so long countdowns at large text never squeeze the title out)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.36,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: pillBgColor,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: pillTextColor.withValues(alpha: 0.25),
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          countdownPill,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: pillTextColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            height: 1.15,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      BouncyPressable(
                        scaleFactor: 0.95,
                        onTap: () {
                          AppHaptics.light();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              settings: const RouteSettings(
                                name: AppScreens.trips,
                              ),
                              builder: (_) => const TripsScreen(),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 1,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  l10n.viewAll,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                AppIcons.chevronRight,
                                size: 11,
                                color: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Perforated Ticket Divider (Boarding Pass Aesthetic)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const dashWidth = 4.0;
                  const dashSpace = 4.0;
                  final count = (constraints.maxWidth / (dashWidth + dashSpace))
                      .floor();
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(count, (_) {
                      return SizedBox(
                        width: dashWidth,
                        height: 0.8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.borderSubtleDark
                                : AppColors.borderSubtleLight,
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),

            // Destination & Date Strip (Clean metadata row with guaranteed NO flag duplication)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 3,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        AppIcons.location,
                        size: 13.5,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Hero(
                          tag: 'trip-destination-${trip.id}',
                          child: Material(
                            type: MaterialType.transparency,
                            child: Text(
                              cleanDest.isNotEmpty ? cleanDest : trip.title,
                              style: AppTypography.bodySmall.copyWith(
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimaryLight,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        AppIcons.calendar,
                        size: 12.5,
                        color: isDark
                            ? AppColors.textMutedDark
                            : AppColors.textMutedLight,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          AppDateFormatter.formatDateRange(
                            trip.startDate,
                            trip.endDate,
                            locale: lang,
                          ),
                          style: AppTypography.caption.copyWith(
                            color: isDark
                                ? AppColors.textMutedDark
                                : AppColors.textMutedLight,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (trip.collaborators.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    AppIcons.users,
                    size: 13,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      l10n.sharedTrip,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CollaboratorAvatarStack(
                    collaborators: trip.collaborators,
                    size: 20,
                  ),
                ],
              ),
            ],

            // Secondary Trips horizontal chips (with strict flag deduplication)
            if (allTrips.length > 1) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 30,
                child: ShaderMask(
                  shaderCallback: (Rect bounds) {
                    return const LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [Colors.black, Colors.black, Colors.transparent],
                      stops: [0.0, 0.88, 1.0],
                    ).createShader(
                      bounds,
                      textDirection: Directionality.of(context),
                    );
                  },
                  blendMode: BlendMode.dstIn,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsetsDirectional.only(end: 24),
                    itemCount: allTrips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final t = allTrips[index];
                      final isCurrent = t.id == trip.id;
                      final tCountry = Country.findByCode(t.countryCode);
                      final rawTDest = t.destination.isNotEmpty
                          ? CityNames.localizeDestination(t.destination, lang)
                          : t.title;
                      final cleanTDest = stripLeadingFlags(rawTDest);

                      return BouncyPressable(
                        scaleFactor: 0.95,
                        onTap: () {
                          AppHaptics.light();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              settings: const RouteSettings(
                                name: AppScreens.tripDetail,
                              ),
                              builder: (_) => TripDetailScreen(trip: t),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? theme.colorScheme.primary.withValues(
                                    alpha: 0.12,
                                  )
                                : (isDark
                                      ? AppColors.surfaceRaisedDark
                                      : AppColors.surfaceRaisedLight),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isCurrent
                                  ? theme.colorScheme.primary.withValues(
                                      alpha: 0.4,
                                    )
                                  : (isDark
                                        ? AppColors.borderSubtleDark
                                        : AppColors.borderSubtleLight),
                              width: 0.6,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (t.countries.isNotEmpty) ...[
                                Wrap(
                                  spacing: 2,
                                  children: t.countries
                                      .map(
                                        (c) => Text(
                                          c.flag,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      )
                                      .toList(),
                                ),
                                const SizedBox(width: 4),
                              ] else if (tCountry != null) ...[
                                Text(
                                  tCountry.flag,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                cleanTDest.isNotEmpty ? cleanTDest : t.title,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isCurrent
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isCurrent
                                      ? theme.colorScheme.primary
                                      : (isDark
                                            ? AppColors.textSecondaryDark
                                            : AppColors.textSecondaryLight),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
