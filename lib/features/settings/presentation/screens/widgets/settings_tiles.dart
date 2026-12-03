import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/services/notification_service.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/push_notification_service.dart';
import 'package:packbuddy/core/services/travel_reminders.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

/// Opt-in switch for marketing pushes (FCM `promotions` topic). Off until the user turns it on.
class MarketingNotificationsTile extends StatefulWidget {
  const MarketingNotificationsTile({super.key});

  @override
  State<MarketingNotificationsTile> createState() =>
      _MarketingNotificationsTileState();
}

class _MarketingNotificationsTileState
    extends State<MarketingNotificationsTile> {
  bool _optIn = PreferencesService.instance.isMarketingNotificationsOptIn();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    // Own Material: the surrounding AppCard paints a background that would hide ink splashes.
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile.adaptive(
        key: const Key('marketing_notifications_switch_tile'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        activeTrackColor: AppColors.brandAccent,
        secondary: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _optIn
                ? AppColors.brandAccent.withValues(alpha: 0.12)
                : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.campaign_outlined,
            color: _optIn
                ? AppColors.brandAccent
                : theme.colorScheme.onSurfaceVariant,
            size: 18,
          ),
        ),
        title: Text(
          l10n.marketingNotificationsTitle,
          style: AppTypography.titleSmall.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          l10n.marketingNotificationsSubtitle,
          style: AppTypography.caption.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 11.5,
          ),
        ),
        value: _optIn,
        onChanged: (value) {
          setState(() => _optIn = value);
          PushNotificationService.instance.setMarketingOptIn(value);
        },
      ),
    );
  }
}

/// On/off switch of one offline reminder kind (document expiry, activity start, budget).
class ReminderKindRow extends ConsumerWidget {
  final ReminderKind kind;
  final IconData icon;
  final String title;
  final String subtitle;

  const ReminderKindRow({
    super.key,
    required this.kind,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final enabled = ref.watch(reminderToggleProvider(kind));
    // Own Material: the surrounding AppCard paints a background that would hide ink splashes.
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile.adaptive(
        key: Key('reminder_switch_${kind.name}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        activeTrackColor: AppColors.brandAccent,
        secondary: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: enabled
                ? AppColors.brandAccent.withValues(alpha: 0.12)
                : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: enabled
                ? AppColors.brandAccent
                : theme.colorScheme.onSurfaceVariant,
            size: 18,
          ),
        ),
        title: Text(
          title,
          style: AppTypography.titleSmall.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: AppTypography.caption.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 11.5,
          ),
        ),
        value: enabled,
        onChanged: (value) =>
            ref.read(reminderToggleProvider(kind).notifier).toggle(value),
      ),
    );
  }
}

class SettingsSectionHeader extends StatelessWidget {
  final String title;

  const SettingsSectionHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, bottom: 2),
      child: Text(
        title,
        style: AppTypography.titleSmall.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: isDark ? AppColors.onSurfaceDark : AppColors.onSurfaceLight,
        ),
      ),
    );
  }
}

/// Reusable Inset-Grouped Settings Tile
class SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String title;
  final String? subtitle;
  final String? badge;
  final Color? badgeColor;
  final VoidCallback onTap;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.title,
    this.subtitle,
    this.badge,
    this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: () {
        AppHaptics.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 17, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Wrap: a long title at large text pushes the badge to its own line instead of overflowing.
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: AppTypography.titleSmall.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (badge != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6.5,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: (badgeColor ?? iconColor).withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: (badgeColor ?? iconColor).withValues(
                                alpha: 0.25,
                              ),
                              width: 0.6,
                            ),
                          ),
                          child: Text(
                            badge!,
                            style: AppTypography.caption.copyWith(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: badgeColor ?? iconColor,
                              letterSpacing: 0.3,
                              height: 1.15,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppTypography.caption.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              AppIcons.chevronRight,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Modern Segmented Control for System / Light / Dark theme selection.
/// Replaces clunky mustard-bordered boxes with sleek, responsive Apple-grade tabs.
class ThemeModeSegmentedControl extends StatelessWidget {
  final ThemeMode selectedMode;
  final ValueChanged<ThemeMode> onModeChanged;

  const ThemeModeSegmentedControl({
    super.key,
    required this.selectedMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.brandAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  AppIcons.sun,
                  size: 17,
                  color: AppColors.brandAccent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.theme,
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isDark ? Colors.black26 : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
                width: 0.5,
              ),
            ),
            child: Row(
              children: [
                _buildOption(
                  mode: ThemeMode.system,
                  label: l10n.themeSystem,
                  icon: AppIcons.spark,
                  isSelected: selectedMode == ThemeMode.system,
                  isDark: isDark,
                  flex: math.max(10, l10n.themeSystem.length + 6),
                ),
                _buildOption(
                  mode: ThemeMode.light,
                  label: l10n.themeLight,
                  icon: AppIcons.sun,
                  isSelected: selectedMode == ThemeMode.light,
                  isDark: isDark,
                  flex: math.max(10, l10n.themeLight.length + 6),
                ),
                _buildOption(
                  mode: ThemeMode.dark,
                  label: l10n.themeDark,
                  icon: AppIcons.moon,
                  isSelected: selectedMode == ThemeMode.dark,
                  isDark: isDark,
                  flex: math.max(10, l10n.themeDark.length + 6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOption({
    required ThemeMode mode,
    required String label,
    required IconData icon,
    required bool isSelected,
    required bool isDark,
    int flex = 1,
  }) {
    return Expanded(
      flex: flex,
      child: InkWell(
        onTap: () {
          AppHaptics.selectionClick();
          onModeChanged(mode);
        },
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? AppColors.surfaceRaisedDark : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isSelected
                ? Border.all(
                    color: AppColors.brandAccent.withValues(alpha: 0.4),
                    width: 0.8,
                  )
                : null,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.25 : 0.08,
                      ),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: isSelected
                    ? AppColors.brandAccent
                    : (isDark ? Colors.white60 : const Color(0xFF64748B)),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? (isDark ? Colors.white : const Color(0xFF0F172A))
                          : (isDark ? Colors.white70 : const Color(0xFF64748B)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
