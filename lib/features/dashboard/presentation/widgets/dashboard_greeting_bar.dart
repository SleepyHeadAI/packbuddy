import 'package:flutter/material.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/l10n/l10n_formatters.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/features/profile/presentation/widgets/user_avatar.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';
import 'package:packbuddy/shared/widgets/status_badge.dart';

/// Horizontal Greeting and Live Sync Header Bar placed permanently at the top
class DashboardGreetingBar extends StatelessWidget {
  final String greeting;
  final String? userName;
  final String? photoUrl;
  final String subtitle;
  final String syncLabel;
  final IconData syncIcon;
  final Color syncBgColor;
  final Color syncTextColor;
  final bool isSyncing;
  final VoidCallback onSyncTap;
  final VoidCallback onCustomizeTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onSearchTap;

  const DashboardGreetingBar({
    super.key,
    required this.greeting,
    this.userName,
    this.photoUrl,
    required this.subtitle,
    required this.syncLabel,
    required this.syncIcon,
    required this.syncBgColor,
    required this.syncTextColor,
    this.isSyncing = false,
    required this.onSyncTap,
    required this.onCustomizeTap,
    this.onProfileTap,
    this.onSearchTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lang = Localizations.localeOf(context).languageCode;
    final hour = DateTime.now().hour;
    final isDayTime = hour >= 5 && hour < 18;
    final cleanGreeting = appL10nFor(lang).timeGreeting(hour);
    final travelerTitle = appL10nFor(lang).dashTravelerTitle;

    final displayName = (userName != null && userName!.trim().isNotEmpty)
        ? userName!.trim()
        : travelerTitle;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Time Greeting with Vector Icon (Left) & Sync Status + Search + Customize (Right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isDayTime ? AppIcons.sun : AppIcons.moon,
                      size: 13.5,
                      color: isDayTime
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFF818CF8),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        cleanGreeting,
                        style: AppTypography.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight,
                          letterSpacing: 0.15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Cloud Sync Status Pill (Anchored cleanly to the right cluster)
              InkWell(
                onTap: () {
                  AppHaptics.selectionClick();
                  onSyncTap();
                },
                borderRadius: BorderRadius.circular(14),
                child: StatusBadge(
                  label: syncLabel,
                  icon: syncIcon,
                  backgroundColor: syncBgColor,
                  textColor: syncTextColor,
                  isSpinning: isSyncing,
                  maxWidth: 96,
                  useMono: false,
                ),
              ),
              const SizedBox(width: 6),

              // Global Search Button
              if (onSearchTap != null) ...[
                BouncyPressable(
                  scaleFactor: 0.92,
                  onTap: () {
                    AppHaptics.light();
                    onSearchTap!();
                  },
                  child: Container(
                    padding: const EdgeInsets.all(6),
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
                    child: Icon(
                      AppIcons.search,
                      size: 15,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],

              // Customize Home Layout Button
              BouncyPressable(
                scaleFactor: 0.92,
                onTap: () {
                  AppHaptics.light();
                  onCustomizeTap();
                },
                child: Container(
                  padding: const EdgeInsets.all(6),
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
                  child: Icon(
                    AppIcons.tune,
                    size: 15,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Row 2: User Avatar + User Name (start) + Formatted Date Pill (end).
          // The pill is a non-flex child capped at 48% of the row width, so the
          // name side's Expanded absorbs all remaining space and the pill sits
          // flush with the trailing edge (right in LTR, left in RTL). Long
          // localized dates (de/ru/el) still ellipsize inside the cap.
          LayoutBuilder(
            builder: (context, constraints) => Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: BouncyPressable(
                    scaleFactor: 0.98,
                    onTap: onProfileTap != null
                        ? () {
                            AppHaptics.light();
                            onProfileTap!();
                          }
                        : null,
                    child: Row(
                      children: [
                        Hero(
                          tag: 'dashboard-profile-avatar',
                          child: UserAvatar(
                            photoUrl: photoUrl,
                            displayName: displayName,
                            size: 28,
                            isAnimated: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  displayName,
                                  style: AppTypography.titleMedium.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    fontSize: 16,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                AppIcons.chevronRight,
                                size: 16,
                                color: isDark
                                    ? AppColors.textMutedDark
                                    : AppColors.textMutedLight,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.48,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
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
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          AppIcons.calendar,
                          size: 11,
                          color: isDark
                              ? AppColors.textMutedDark
                              : AppColors.textMutedLight,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            subtitle,
                            style: AppTypography.caption.copyWith(
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                              fontWeight: FontWeight.w600,
                              fontSize: 10.5,
                              height: 1.15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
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
    );
  }
}
