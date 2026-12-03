import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/features/checklist/domain/airline_baggage_guide.dart';
import 'package:packbuddy/features/checklist/presentation/controllers/checklist_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';

/// The checklist figures the home tab shows. A record compares by value, so `select` rebuilds
/// the dashboard only when one of these changes.
typedef ChecklistSummary = ({
  int totalCount,
  int packedCount,
  double completionRatio,
  AirlineBaggageRule? selectedAirline,
});

ChecklistSummary checklistSummary(ChecklistState s) => (
  totalCount: s.totalCount,
  packedCount: s.packedCount,
  completionRatio: s.completionRatio,
  selectedAirline: s.selectedAirline,
);

/// Luggage and Packing Checklist Status Card
class LuggageChecklistCard extends StatelessWidget {
  final ChecklistSummary checklistState;
  final double checklistCompletionRatio;
  final Color checklistStatusColor;
  final bool isDark;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  const LuggageChecklistCard({
    super.key,
    required this.checklistState,
    required this.checklistCompletionRatio,
    required this.checklistStatusColor,
    required this.isDark,
    required this.l10n,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Hero(
                  tag: 'checklist-hero-badge',
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: checklistStatusColor.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      AppIcons.luggage,
                      color: checklistStatusColor,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Hero(
                        tag: 'checklist-hero-title',
                        child: Material(
                          type: MaterialType.transparency,
                          child: Text(
                            l10n.baggageAndChecklist,
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      if (checklistState.totalCount == 0)
                        Text(
                          l10n.noItemsYet,
                          style: AppTypography.caption.copyWith(
                            color: isDark
                                ? AppColors.textMutedDark
                                : AppColors.textMutedLight,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      else
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text:
                                    '${checklistState.packedCount}/${checklistState.totalCount}',
                                style: AppTypography.mono(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.textPrimaryDark
                                      : AppColors.textPrimaryLight,
                                  tabularFigures: true,
                                ),
                              ),
                              TextSpan(
                                text: ' ${l10n.itemsReady} • ',
                                style: AppTypography.caption.copyWith(
                                  color: isDark
                                      ? AppColors.textMutedDark
                                      : AppColors.textMutedLight,
                                ),
                              ),
                              TextSpan(
                                text:
                                    Localizations.localeOf(context).languageCode
                                        .toLowerCase()
                                        .startsWith('tr')
                                    ? '%${(checklistCompletionRatio * 100).toInt()}'
                                    : '${(checklistCompletionRatio * 100).toInt()}%',
                                style: AppTypography.mono(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: checklistStatusColor,
                                  tabularFigures: true,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                // Status Badge (capped like the trip countdown pill)
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.36,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7.5,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: checklistStatusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: checklistStatusColor.withValues(alpha: 0.35),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    checklistState.totalCount == 0
                        ? l10n.listEmpty.toUpperCase()
                        : (checklistCompletionRatio >= 1.0
                              ? l10n.completed.toUpperCase()
                              : l10n.preparing.toUpperCase()),
                    style: AppTypography.caption.copyWith(
                      color: checklistStatusColor,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      height: 1.15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  AppIcons.chevronRight,
                  size: 14,
                  color: isDark
                      ? AppColors.textMutedDark
                      : AppColors.textMutedLight,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Animated Progress Bar
            AppAnimatedProgressBar(
              progress: checklistCompletionRatio,
              height: 5.0,
              backgroundColor: isDark
                  ? theme.colorScheme.outlineVariant.withValues(alpha: 0.25)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
              foregroundColor: checklistStatusColor,
              duration: const Duration(milliseconds: 450),
            ),
            const SizedBox(height: 10),

            // Airline Baggage Limit / Responsibility Note
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceRaisedDark
                    : AppColors.surfaceRaisedLight,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: isDark
                      ? AppColors.borderSubtleDark
                      : AppColors.borderSubtleLight,
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    AppIcons.flightTakeoff,
                    size: 14,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      checklistState.selectedAirline != null
                          ? '${checklistState.selectedAirline!.countryFlag} ${checklistState.selectedAirline!.airlineName} • ${l10n.cabinBaggage} ${checklistState.selectedAirline!.cabinLimitKg.toInt()} kg'
                          : l10n.standardBaggageLimitNote,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
