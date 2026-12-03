import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';
import 'package:packbuddy/shared/widgets/app_divider.dart';

/// Account & Authentication Session Inset Card
class AccountSessionCard extends ConsumerWidget {
  final bool isDark;

  const AccountSessionCard({super.key, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider);
    final l10n = AppLocalizations.of(context)!;
    final email = user?.email ?? '';
    final initialLetter = email.isNotEmpty ? email[0].toUpperCase() : 'P';

    return AppCard(
      borderRadius: AppRadius.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [AppColors.brandAccent, Color(0xFF2D1810)]
                        : const [AppColors.brandAccent, Color(0xFF4A1E13)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.brandAccent.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    initialLetter,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      email.isNotEmpty ? email : l10n.signedInTraveler,
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.successPastel,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.cloudSessionActive,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.successPastel,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const AppDivider(),
          const SizedBox(height: 12),
          AppButton.outline(
            onPressed: () => _confirmSignOut(context, ref, l10n),
            leadingIcon: Icons.logout_rounded,
            label: l10n.signOutConfirmTitle,
            isExpanded: true,
            size: AppButtonSize.medium,
          ),
          const SizedBox(height: 8),
          AppButton.destructive(
            onPressed: () => _confirmAccountDeletion(context, ref, l10n),
            leadingIcon: Icons.delete_forever_rounded,
            label: l10n.deleteAccountTitle,
            isExpanded: true,
            size: AppButtonSize.medium,
          ),
        ],
      ),
    );
  }

  /// Immediate, permanent account deletion (v1.0). Re-authentication happens first:
  /// email/password users confirm with their password, Google users re-sign in with Google.
  void _confirmAccountDeletion(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.read(authUserProvider);
    final usesPassword =
        user?.providerData.any((p) => p.providerId == 'password') ?? false;
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          actionsPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          backgroundColor: isDark
              ? AppColors.surfaceRaisedDark
              : AppColors.surfaceRaisedLight,
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.errorPastel,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.deleteAccountNowTitle,
                  style: AppTypography.titleLarge.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.deleteAccountNowMessage,
                  style: AppTypography.bodyMedium.copyWith(
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                if (usesPassword)
                  TextField(
                    key: const Key('delete_account_password_field'),
                    controller: passwordController,
                    obscureText: true,
                    autofocus: true,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.deleteAccountPasswordLabel,
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                  )
                else
                  Text(
                    l10n.deleteAccountGoogleReauthHint,
                    style: AppTypography.bodySmall.copyWith(height: 1.4),
                  ),
              ],
            ),
          ),
          actionsOverflowDirection: VerticalDirection.down,
          actionsOverflowButtonSpacing: 8,
          actions: [
            AppButton.outline(
              size: AppButtonSize.medium,
              onPressed: () => Navigator.of(ctx).pop(),
              label: l10n.cancel,
            ),
            AppButton.destructive(
              key: const Key('delete_account_confirm_button'),
              size: AppButtonSize.medium,
              onPressed: (usesPassword && passwordController.text.isEmpty)
                  ? null
                  : () async {
                      final password = usesPassword
                          ? passwordController.text
                          : null;
                      Navigator.of(ctx).pop();
                      final success = await ref
                          .read(authControllerProvider.notifier)
                          .deleteAccountPermanently(password: password);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            success
                                ? l10n.deleteAccountDoneNotice
                                : l10n.deleteAccountFailedNotice,
                          ),
                          backgroundColor: AppColors.errorPastel,
                          duration: const Duration(seconds: 6),
                        ),
                      );
                      if (success && Navigator.of(context).canPop()) {
                        Navigator.of(context)
                            .popUntil((route) => route.isFirst);
                      }
                    },
              label: l10n.deleteAccountNowButton,
            ),
          ],
        ),
      ),
    ).whenComplete(passwordController.dispose);
  }

  void _confirmSignOut(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        backgroundColor: isDark
            ? AppColors.surfaceRaisedDark
            : AppColors.surfaceRaisedLight,
        title: Text(
          l10n.signOutConfirmTitle,
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w800),
        ),
        content: Text(
          l10n.signOutConfirmMessage,
          style: AppTypography.bodyMedium.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          AppButton.outline(
            size: AppButtonSize.medium,
            onPressed: () => Navigator.of(ctx).pop(),
            label: l10n.cancel,
          ),
          AppButton.destructive(
            size: AppButtonSize.medium,
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(authControllerProvider.notifier).signOut();
              if (context.mounted && Navigator.of(context).canPop()) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
            label: l10n.signOutConfirmTitle,
          ),
        ],
      ),
    );
  }
}
