import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/shared/widgets/replay_privacy_guard.dart';

/// Set / change the vault PIN from Settings (stays on this device as a salted hash).
void showVaultPinDialog(BuildContext context, WidgetRef ref, bool hasPin) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final pinController = TextEditingController();
  showDialog(
    context: context,
    // Vault PIN entry: no session replay while the dialog is open.
    builder: (ctx) => ReplayPrivacyGuard(
      child: AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        backgroundColor: isDark
            ? AppColors.surfaceRaisedDark
            : AppColors.surfaceRaisedLight,
        title: Text(
          hasPin ? l10n.changeOrRemovePin : l10n.setVaultPin,
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasPin ? l10n.changePinDescription : l10n.setPinDescription,
              style: AppTypography.bodyMedium.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: pinController,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              autofocus: true,
              style: AppTypography.mono(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                tabularFigures: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.fourDigitPin,
                prefixIcon: const Icon(Icons.pin_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (hasPin)
            AppButton.destructive(
              size: AppButtonSize.medium,
              onPressed: () {
                ref.read(vaultControllerProvider.notifier).removePin();
                Navigator.of(ctx).pop();
              },
              label: l10n.removePin,
            ),
          AppButton.outline(
            size: AppButtonSize.medium,
            onPressed: () => Navigator.of(ctx).pop(),
            label: l10n.cancel,
          ),
          AppButton.primary(
            size: AppButtonSize.medium,
            onPressed: () {
              final pin = pinController.text.trim();
              if (pin.length == 4) {
                ref.read(vaultControllerProvider.notifier).setPin(pin);
                Navigator.of(ctx).pop();
              }
            },
            label: l10n.save,
          ),
        ],
      ),
    ),
  );
}
