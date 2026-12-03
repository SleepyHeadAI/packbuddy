import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/core/l10n/l10n.dart';
import 'package:packbuddy/core/l10n/locale_provider.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/theme_provider.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/core/services/notification_service.dart';
import 'package:packbuddy/core/services/travel_reminders.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/home_widget_preview_card.dart';
import 'package:packbuddy/core/services/biometric_service.dart';
import 'package:packbuddy/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:packbuddy/core/l10n/language_selector_sheet.dart';
import 'package:packbuddy/features/feedback/presentation/widgets/feedback_sheet.dart';
import 'package:packbuddy/shared/widgets/app_logo.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/features/auth/presentation/screens/legal_consent_screen.dart';
import 'package:packbuddy/features/help/presentation/screens/help_screen.dart';
import 'package:packbuddy/features/connectivity/presentation/screens/sync_status_screen.dart';
import 'package:packbuddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/features/profile/presentation/widgets/user_avatar.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/account_session_card.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/settings_tiles.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/vault_pin_dialog.dart';

/// Complete Settings screen organized into modern Inset-Grouped cards.
/// Replaces boxy balloon piles with cohesive Apple-grade grouped preference cards.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final currentLocale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    // Records of only the fields shown here: this tab stays mounted, and whole-state watches
    // rebuilt it on every vault document load, sync count or store product refresh.
    final syncState = ref.watch(
      syncEngineProvider.select(
        (s) => (status: s.status, lastSyncTime: s.lastSyncTime),
      ),
    );
    final proState = ref.watch(
      proSubscriptionProvider.select((s) => (isPro: s.isPro)),
    );
    final vaultState = ref.watch(
      vaultControllerProvider.select(
        (s) => (hasPin: s.hasPin, isBiometricEnabled: s.isBiometricEnabled),
      ),
    );
    final packingRemindersEnabled = ref.watch(packingRemindersProvider);
    final authUser = ref.watch(authUserProvider);
    final profileState = ref.watch(
      profileControllerProvider.select((s) => (profile: s.profile)),
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          titleSpacing: 16,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Hero(
                  tag: 'settings-hero-badge',
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    decoration: BoxDecoration(
                      color: AppColors.brandAccent.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      AppIcons.settings,
                      color: AppColors.brandAccent,
                      size: 18,
                    ),
                  ),
                ),
                Hero(
                  tag: 'settings-hero-title',
                  child: Material(
                    type: MaterialType.transparency,
                    child: Text(
                      l10n.settings,
                      style:
                          theme.appBarTheme.titleTextStyle ??
                          theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            math.max(120.0, MediaQuery.paddingOf(context).bottom + 100.0),
          ),
          children: [
            // 0. Group: Profile & Membership (Executive Hub)
            AppCard(
              borderRadius: AppRadius.card,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  // User Profile Tile
                  InkWell(
                    onTap: () {
                      AppHaptics.selectionClick();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(
                            name: AppScreens.profile,
                          ),
                          builder: (_) => const ProfileScreen(
                            avatarHeroTag: 'settings-profile-avatar',
                          ),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Hero(
                            tag: 'settings-profile-avatar',
                            child: UserAvatar(
                              photoUrl: profileState.profile?.photoUrl,
                              displayName: profileState.profile?.displayName,
                              email: authUser?.email,
                              size: 42,
                              isAnimated: true,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profileState
                                              .profile
                                              ?.displayName
                                              ?.isNotEmpty ==
                                          true
                                      ? profileState.profile!.displayName!
                                      : (authUser?.displayName?.isNotEmpty ==
                                                true
                                            ? authUser!.displayName!
                                            : appL10nFor(
                                                currentLocale.languageCode,
                                              ).profileTitle),
                                  style: AppTypography.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  authUser?.email ?? '',
                                  style: AppTypography.caption.copyWith(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            AppIcons.chevronRight,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),

                  _buildHairlineDivider(isDark),

                  // PackBuddy Pro Tile
                  SettingsTile(
                    icon: proState.isPro ? AppIcons.verified : AppIcons.crown,
                    iconColor: proState.isPro
                        ? AppColors.successPastel
                        : AppColors.brandAccent,
                    iconBgColor:
                        (proState.isPro
                                ? AppColors.successPastel
                                : AppColors.brandAccent)
                            .withValues(alpha: 0.12),
                    title: l10n.proTitle,
                    badge: proState.isPro ? l10n.activeStatus : l10n.proBadge,
                    badgeColor: proState.isPro
                        ? AppColors.successPastel
                        : AppColors.brandAccent,
                    subtitle: proState.isPro
                        ? l10n.purchaseSuccess
                        : l10n.upgradeToPro,
                    onTap: () => PaywallSheet.show(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 1. Group: Appearance & Preferences (Language, Theme, Notifications)
            SettingsSectionHeader(title: l10n.language),
            const SizedBox(height: 8),
            AppCard(
              borderRadius: AppRadius.card,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  // Language Selection Tile
                  InkWell(
                    onTap: () {
                      AppHaptics.selectionClick();
                      showLanguageSelectorSheet(context, ref, currentLocale);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white10
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              L10n.getLanguageFlag(currentLocale.languageCode),
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.language,
                                  style: AppTypography.titleSmall.copyWith(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${L10n.getLanguageName(currentLocale.languageCode)} (${currentLocale.languageCode.toUpperCase()}) • 20 ${l10n.language}',
                                  style: AppTypography.caption.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            AppIcons.chevronRight,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),

                  _buildHairlineDivider(isDark),

                  // Theme Segmented Control
                  ThemeModeSegmentedControl(
                    selectedMode: themeMode,
                    onModeChanged: (mode) {
                      ref.read(themeModeProvider.notifier).setThemeMode(mode);
                    },
                  ),

                  _buildHairlineDivider(isDark),

                  // Notifications & Packing Reminders
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: packingRemindersEnabled
                                ? AppColors.brandAccent.withValues(alpha: 0.12)
                                : (isDark
                                      ? Colors.white10
                                      : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            AppIcons.notification,
                            size: 17,
                            color: packingRemindersEnabled
                                ? AppColors.brandAccent
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.packingReminders,
                                style: AppTypography.titleSmall.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                l10n.packingRemindersSubtitle,
                                style: AppTypography.caption.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          key: const Key('packing_reminders_switch_tile'),
                          value: packingRemindersEnabled,
                          activeTrackColor: AppColors.brandAccent,
                          onChanged: (value) {
                            ref
                                .read(packingRemindersProvider.notifier)
                                .toggle(value);
                          },
                        ),
                      ],
                    ),
                  ),

                  for (final (kind, icon, title, subtitle) in [
                    (
                      ReminderKind.documentExpiry,
                      Icons.event_busy_outlined,
                      l10n.reminderSettingsDocumentExpiry,
                      l10n.reminderSettingsDocumentExpirySubtitle,
                    ),
                    (
                      ReminderKind.activity,
                      Icons.alarm_rounded,
                      l10n.reminderSettingsActivity,
                      l10n.reminderSettingsActivitySubtitle,
                    ),
                    (
                      ReminderKind.budget,
                      Icons.savings_outlined,
                      l10n.reminderSettingsBudget,
                      l10n.reminderSettingsBudgetSubtitle,
                    ),
                  ]) ...[
                    _buildHairlineDivider(isDark),
                    ReminderKindRow(
                      kind: kind,
                      icon: icon,
                      title: title,
                      subtitle: subtitle,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Group: Two-Way Cloud Synchronization
            SettingsSectionHeader(title: l10n.syncReady),
            const SizedBox(height: 8),
            AppCard(
              borderRadius: AppRadius.card,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _getSyncIconBg(syncState.status, theme),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          _getSyncIcon(syncState.status),
                          color: _getSyncIconColor(syncState.status, theme),
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _getSyncTitle(syncState.status, l10n),
                              style: AppTypography.titleSmall.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              syncState.lastSyncTime != null
                                  ? '${l10n.lastSync}: ${AppDateFormatter.formatDateTime(syncState.lastSyncTime!)}'
                                  : '${l10n.lastSync}: --',
                              style: AppTypography.caption.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AppButton.outline(
                    onPressed: syncState.status == SyncStatus.syncing
                        ? null
                        : () {
                            ref.read(syncEngineProvider.notifier).performSync();
                          },
                    isLoading: syncState.status == SyncStatus.syncing,
                    leadingIcon: Icons.sync_rounded,
                    label: l10n.syncNow,
                    isExpanded: true,
                    size: AppButtonSize.medium,
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            settings: const RouteSettings(
                              name: AppScreens.syncStatus,
                            ),
                            builder: (_) => const SyncStatusScreen(),
                          ),
                        );
                      },
                      icon: const Icon(AppIcons.history, size: 15),
                      label: Text(
                        appL10nFor(Localizations.localeOf(context).languageCode)
                            .connSyncStatusTitle,
                        style: AppTypography.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 3. Group: Security & Vault Protection
            SettingsSectionHeader(title: l10n.security),
            const SizedBox(height: 8),
            AppCard(
              borderRadius: AppRadius.card,
              padding: EdgeInsets.zero,
              child: Material(
                color: Colors.transparent,
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: vaultState.hasPin
                              ? AppColors.successPastel.withValues(alpha: 0.12)
                              : (isDark
                                    ? Colors.white10
                                    : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          vaultState.hasPin ? AppIcons.lock : AppIcons.lockOpen,
                          color: vaultState.hasPin
                              ? AppColors.successPastel
                              : theme.colorScheme.onSurfaceVariant,
                          size: 17,
                        ),
                      ),
                      title: Text(
                        l10n.vaultPinProtection,
                        style: AppTypography.titleSmall.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        vaultState.hasPin
                            ? l10n.pinProtectionActive
                            : l10n.unprotectedSetPin,
                        style: AppTypography.caption.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () =>
                            showVaultPinDialog(context, ref, vaultState.hasPin),
                        child: Text(
                          vaultState.hasPin ? l10n.change : l10n.setup,
                          style: const TextStyle(
                            color: AppColors.brandAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    _buildHairlineDivider(isDark),
                    SwitchListTile.adaptive(
                      key: const Key('biometric_unlock_switch_tile'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      activeTrackColor: AppColors.brandAccent,
                      secondary: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color:
                              (vaultState.isBiometricEnabled &&
                                  vaultState.hasPin)
                              ? AppColors.brandAccent.withValues(alpha: 0.12)
                              : (isDark
                                    ? Colors.white10
                                    : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          AppIcons.fingerprint,
                          color:
                              (vaultState.isBiometricEnabled &&
                                  vaultState.hasPin)
                              ? AppColors.brandAccent
                              : theme.colorScheme.onSurfaceVariant,
                          size: 18,
                        ),
                      ),
                      title: Text(
                        l10n.biometricUnlock,
                        style: AppTypography.titleSmall.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        !vaultState.hasPin
                            ? l10n.setPinFirstToEnableBiometrics
                            : l10n.biometricUnlockSubtitle,
                        style: AppTypography.caption.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                      value: vaultState.isBiometricEnabled && vaultState.hasPin,
                      onChanged: (enabled) async {
                        if (!vaultState.hasPin) {
                          showVaultPinDialog(context, ref, false);
                          return;
                        }
                        if (enabled) {
                          final available = await BiometricService.instance
                              .isBiometricsAvailable();
                          if (!available && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(l10n.biometricsFailed),
                                backgroundColor: AppColors.errorPastel,
                              ),
                            );
                            return;
                          }
                          final authSuccess = await BiometricService.instance
                              .authenticate(
                                localizedReason: l10n.vaultBiometricReason,
                              );
                          if (authSuccess) {
                            await ref
                                .read(vaultControllerProvider.notifier)
                                .setBiometricEnabled(true);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(l10n.biometricUnlock),
                                  backgroundColor: AppColors.successPastel,
                                ),
                              );
                            }
                          }
                        } else {
                          await ref
                              .read(vaultControllerProvider.notifier)
                              .setBiometricEnabled(false);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 4. Home Screen Widget Preview & Customization (Feature F-9)
            SettingsSectionHeader(title: l10n.widgetSettings),
            const SizedBox(height: 8),
            HomeWidgetPreviewCard(key: ValueKey(currentLocale.languageCode)),
            const SizedBox(height: 20),

            // 5. Group: Support, Feedback & Legal
            SettingsSectionHeader(
              title: appL10nFor(currentLocale.languageCode).legalTitle,
            ),
            const SizedBox(height: 8),
            AppCard(
              borderRadius: AppRadius.card,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  // Replay Tour Tile
                  SettingsTile(
                    icon: AppIcons.tour,
                    iconColor: const Color(0xFF8B5CF6),
                    iconBgColor: const Color(0xFF8B5CF6)
                        .withValues(alpha: 0.12),
                    title: l10n.replayTour,
                    subtitle: l10n.onboardingTitle1,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(
                            name: AppScreens.onboardingReplay,
                          ),
                          builder: (_) =>
                              const OnboardingScreen(isReplay: true),
                        ),
                      );
                    },
                  ),
                  _buildHairlineDivider(isDark),

                  // Feedback Tile
                  SettingsTile(
                    icon: AppIcons.bulb,
                    iconColor: AppColors.brandAccent,
                    iconBgColor: AppColors.brandAccent.withValues(alpha: 0.12),
                    title: appL10nFor(
                      Localizations.localeOf(context).languageCode,
                    ).feedbackTitle,
                    subtitle: appL10nFor(
                      Localizations.localeOf(context).languageCode,
                    ).feedbackSubtitle,
                    onTap: () => FeedbackSheet.show(context),
                  ),
                  _buildHairlineDivider(isDark),

                  // Help & FAQ Tile
                  SettingsTile(
                    icon: AppIcons.help,
                    iconColor: const Color(0xFF0F766E),
                    iconBgColor: const Color(0xFF0F766E)
                        .withValues(alpha: 0.12),
                    title: appL10nFor(
                      Localizations.localeOf(context).languageCode,
                    ).helpTitle,
                    subtitle: appL10nFor(
                      Localizations.localeOf(context).languageCode,
                    ).helpSubtitle,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(name: AppScreens.help),
                          builder: (_) => const HelpScreen(),
                        ),
                      );
                    },
                  ),
                  _buildHairlineDivider(isDark),

                  // Legal Consent Tile
                  SettingsTile(
                    icon: AppIcons.legal,
                    iconColor: const Color(0xFF64748B),
                    iconBgColor: const Color(0xFF64748B)
                        .withValues(alpha: 0.12),
                    title: appL10nFor(currentLocale.languageCode).legalTitle,
                    subtitle: appL10nFor(currentLocale.languageCode)
                        .legalAcceptedStatus(
                          PreferencesService.instance.getLegalConsentVersion(),
                        ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(
                            name: AppScreens.legalConsent,
                          ),
                          builder: (_) => const LegalConsentScreen(
                            isMandatoryGate: false,
                            isReviewMode: true,
                          ),
                        ),
                      );
                    },
                  ),
                  _buildHairlineDivider(isDark),
                  const MarketingNotificationsTile(),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 6. Group: Account & Authentication Session
            SettingsSectionHeader(title: l10n.accountAndSession),
            const SizedBox(height: 8),
            AccountSessionCard(isDark: isDark),
            const SizedBox(height: 28),

            // 7. Clean App Version Footer with Logo
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(size: 44),
                  const SizedBox(height: 8),
                  Text(
                    'PackBuddy v1.0.0',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      tabularFigures: true,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  static Widget _buildHairlineDivider(bool isDark) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 58, end: 14),
      child: Divider(
        height: 0.5,
        thickness: 0.5,
        color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
      ),
    );
  }

  IconData _getSyncIcon(SyncStatus status) {
    switch (status) {
      case SyncStatus.syncing:
        return AppIcons.cloudSync;
      case SyncStatus.upToDate:
        return AppIcons.cloudDone;
      case SyncStatus.failed:
      case SyncStatus.noInternet:
      case SyncStatus.idle:
        return AppIcons.cloudOff;
    }
  }

  Color _getSyncIconBg(SyncStatus status, ThemeData theme) {
    switch (status) {
      case SyncStatus.syncing:
        return AppColors.brandAccent.withValues(alpha: 0.15);
      case SyncStatus.upToDate:
        return AppColors.successPastel.withValues(alpha: 0.15);
      case SyncStatus.failed:
        return AppColors.errorPastel.withValues(alpha: 0.15);
      case SyncStatus.noInternet:
      case SyncStatus.idle:
        return theme.brightness == Brightness.dark
            ? Colors.white10
            : const Color(0xFFF1F5F9);
    }
  }

  Color _getSyncIconColor(SyncStatus status, ThemeData theme) {
    switch (status) {
      case SyncStatus.syncing:
        return AppColors.brandAccent;
      case SyncStatus.upToDate:
        return AppColors.successPastel;
      case SyncStatus.failed:
        return AppColors.errorPastel;
      case SyncStatus.noInternet:
      case SyncStatus.idle:
        return theme.colorScheme.onSurfaceVariant;
    }
  }

  String _getSyncTitle(SyncStatus status, AppLocalizations l10n) {
    switch (status) {
      case SyncStatus.syncing:
        return l10n.syncInProgress;
      case SyncStatus.upToDate:
        return l10n.syncUpToDate;
      case SyncStatus.failed:
        return l10n.syncFailed;
      case SyncStatus.noInternet:
        return l10n.offlineReady;
      case SyncStatus.idle:
        return l10n.syncReady;
    }
  }
}
