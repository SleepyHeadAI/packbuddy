import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_pin_recovery_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';

/// Secure PIN Verification Sheet specifically designed for Private Vault / Private Photos
/// Provides real-time failed attempt limit visibility (out of 5),
/// security lockout countdown, and email PIN recovery integration.
class PrivatePhotosPinSheet extends ConsumerStatefulWidget {
  final VoidCallback onSuccess;

  const PrivatePhotosPinSheet({super.key, required this.onSuccess});

  @override
  ConsumerState<PrivatePhotosPinSheet> createState() =>
      _PrivatePhotosPinSheetState();
}

class _PrivatePhotosPinSheetState extends ConsumerState<PrivatePhotosPinSheet> {
  String _entered = '';
  bool _isError = false;
  int _remainingAttempts = 5;
  int _lockoutSeconds = 0;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    _remainingAttempts = ref
        .read(vaultControllerProvider.notifier)
        .getRemainingPinAttempts();
    _checkLockout();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    super.dispose();
  }

  void _checkLockout() {
    final controller = ref.read(vaultControllerProvider.notifier);
    if (controller.isPinLockedOut()) {
      _lockoutSeconds = controller.getPinLockoutRemainingSeconds();
      _startLockoutCountdown();
    }
  }

  void _startLockoutCountdown() {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining = ref
          .read(vaultControllerProvider.notifier)
          .getPinLockoutRemainingSeconds();
      if (remaining <= 0) {
        timer.cancel();
        setState(() {
          _lockoutSeconds = 0;
          _isError = false;
        });
      } else {
        setState(() {
          _lockoutSeconds = remaining;
        });
      }
    });
  }

  String _formatLockoutTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void _onDigitPressed(String d) {
    if (_lockoutSeconds > 0) {
      AppHaptics.heavy();
      return;
    }
    if (_entered.length < 4) {
      AppHaptics.light();
      setState(() {
        _isError = false;
        _entered += d;
      });

      if (_entered.length == 4) {
        _verifyPin();
      }
    }
  }

  void _onBackspace() {
    if (_lockoutSeconds > 0) return;
    if (_entered.isNotEmpty) {
      AppHaptics.selectionClick();
      setState(() {
        _isError = false;
        _entered = _entered.substring(0, _entered.length - 1);
      });
    }
  }

  void _verifyPin() {
    final controller = ref.read(vaultControllerProvider.notifier);
    if (controller.isPinLockedOut()) {
      _checkLockout();
      return;
    }

    final success = controller.unlockVault(_entered);
    if (success) {
      _lockoutTimer?.cancel();
      Navigator.of(context).pop();
      widget.onSuccess();
    } else {
      AppHaptics.heavy();
      final remaining = controller.getRemainingPinAttempts();
      setState(() {
        _isError = true;
        _entered = '';
        _remainingAttempts = remaining;
      });

      final lang = Localizations.localeOf(context).languageCode;
      if (controller.isPinLockedOut()) {
        _checkLockout();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.lock_clock_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(appL10nFor(lang).dashVaultLockedSnackbar)),
              ],
            ),
            backgroundColor: AppColors.errorPastel,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      } else {
        final errorMsg = appL10nFor(lang)
            .dashVaultIncorrectPinBanner(remaining, 5);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    errorMsg,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.errorPastel,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  Widget _buildNumpadButton(String digit) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDisabled = _lockoutSeconds > 0;
    return Opacity(
      opacity: isDisabled ? 0.35 : 1.0,
      child: BouncyPressable(
        onTap: isDisabled ? null : () => _onDigitPressed(digit),
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark
                ? AppColors.surfaceRaisedDark
                : AppColors.surfaceRaisedLight,
            border: Border.all(
              color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            digit,
            style: AppTypography.mono(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isDisabled
                  ? Theme.of(context).disabledColor
                  : Theme.of(context).colorScheme.onSurface,
              tabularFigures: true,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final isDark = theme.brightness == Brightness.dark;
    final lang = Localizations.localeOf(context).languageCode;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.errorPastel.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_rounded,
                  color: AppColors.errorPastel,
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.privatePhotos,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.enterPinToUnlockVault,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),

              // Lockout Warning Container if locked out
              if (_lockoutSeconds > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: AppColors.errorPastel.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.errorPastel.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.timer_rounded,
                            color: AppColors.errorPastel,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            appL10nFor(lang).dashVaultLockedTitle(
                              _formatLockoutTime(_lockoutSeconds),
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.errorPastel,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        appL10nFor(lang).dashVaultLockedDesc,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // PIN Dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final isFilled = index < _entered.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isFilled
                          ? (_isError
                                ? AppColors.errorPastel
                                : AppColors.errorPastel)
                          : Colors.transparent,
                      border: Border.all(
                        color: _isError
                            ? AppColors.errorPastel
                            : AppColors.errorPastel,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),

              // Prominently Visible In-Place Warning Banner & Remaining Attempt Counter
              if (_lockoutSeconds <= 0 &&
                  (_isError || _remainingAttempts < 5)) ...[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorPastel.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.errorPastel.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.errorPastel,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        appL10nFor(lang)
                            .dashVaultIncorrectPinBanner(_remainingAttempts, 5),
                        style: const TextStyle(
                          color: AppColors.errorPastel,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                const SizedBox(height: 24),
              ],

              // Number Pad
              for (var row in [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: row.map((d) => _buildNumpadButton(d)).toList(),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const SizedBox(width: 64, height: 64),
                  _buildNumpadButton('0'),
                  InkWell(
                    onTap: _lockoutSeconds > 0 ? null : _onBackspace,
                    borderRadius: BorderRadius.circular(32),
                    child: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.backspace_outlined,
                        size: 22,
                        color: _lockoutSeconds > 0
                            ? theme.disabledColor
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  VaultPinRecoverySheet.show(context);
                },
                icon: const Icon(Icons.help_outline_rounded, size: 16),
                label: Text(
                  l10n.forgotPin,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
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
