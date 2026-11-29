import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/features/vault/data/vault_pin_reset_verifier.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

/// Vault PIN reset: the account owner re-authenticates (password or Google), then sets a new PIN.
/// No verification code is generated or displayed on the device (see [VaultPinResetVerifier]).
class VaultPinRecoverySheet extends ConsumerStatefulWidget {
  const VaultPinRecoverySheet({super.key});

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const VaultPinRecoverySheet(),
    );
  }

  @override
  ConsumerState<VaultPinRecoverySheet> createState() => _VaultPinRecoverySheetState();
}

class _VaultPinRecoverySheetState extends ConsumerState<VaultPinRecoverySheet> {
  int _currentStep = 0; // 0: confirm identity, 1: new PIN

  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _newPinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();

  String? _errorMessage;
  bool _isVerifying = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _verifyIdentity() async {
    final l10n = AppLocalizations.of(context)!;
    final verifier = ref.read(vaultPinResetVerifierProvider);
    final secret = _passwordController.text;

    if (verifier.requiresSecret && secret.isEmpty) {
      setState(() => _errorMessage = l10n.authPasswordHint);
      return;
    }

    setState(() {
      _errorMessage = null;
      _isVerifying = true;
    });

    try {
      await verifier.verify(secret: verifier.requiresSecret ? secret : null);
      if (!mounted) return;
      AppHaptics.medium();
      _passwordController.clear();
      setState(() {
        _isVerifying = false;
        _currentStep = 1;
      });
    } catch (e) {
      if (!mounted) return;
      AppHaptics.heavy();
      setState(() {
        _isVerifying = false;
        _errorMessage = _verificationErrorMessage(e, l10n, verifier.requiresSecret);
      });
    }
  }

  static String _verificationErrorMessage(Object error, AppLocalizations l10n, bool usesPassword) {
    final code = error is FirebaseAuthException ? error.code : '';
    switch (code) {
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return l10n.authErrorWrongPassword;
      case 'too-many-requests':
        return l10n.authErrorTooManyRequests;
      case 'network-request-failed':
        return l10n.authErrorNetworkFailed;
      case 'reauth-no-user':
      case 'reauth-unsupported-provider':
      case 'user-mismatch':
      case 'user-not-found':
        return l10n.vaultPinResetSignInRequired;
      default:
        return usesPassword ? l10n.authErrorGeneric : l10n.authErrorGoogleFailed;
    }
  }

  Future<void> _saveNewPin() async {
    final l10n = AppLocalizations.of(context)!;
    final newPin = _newPinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    if (newPin.length != 4 || !RegExp(r'^\d{4}$').hasMatch(newPin)) {
      setState(() => _errorMessage = l10n.fourDigitPin);
      return;
    }

    if (newPin != confirmPin) {
      setState(() => _errorMessage = l10n.pinsDoNotMatch);
      return;
    }

    setState(() => _errorMessage = null);

    // Persist new PIN and unlock vault
    await ref.read(vaultControllerProvider.notifier).setPin(newPin);
    ref.read(vaultControllerProvider.notifier).unlockVault(newPin);

    if (mounted) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.vaultPinResetSuccess)),
            ],
          ),
          backgroundColor: AppColors.successPastel,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;

    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        // Keyboard inset + system gesture/nav bar safe area (padding.bottom is
        // reported as 0 while the keyboard is open, so the two never double up).
        bottom: MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            28,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: AppRadius.sheetRadius,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header Row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _currentStep == 0 ? Icons.verified_user_rounded : Icons.lock_reset_rounded,
                    color: theme.colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _currentStep == 1 ? l10n.setNewVaultPin : l10n.resetVaultPinTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Error banner if any
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.errorPastel.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.errorPastel.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.errorPastel, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(fontSize: 12, color: AppColors.errorPastel, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Step Content
            if (_currentStep == 0) _buildIdentityStep(l10n, theme),
            if (_currentStep == 1) _buildNewPinStep(l10n, theme),
          ],
        ),
      ),
    );
  }

  Widget _buildIdentityStep(AppLocalizations l10n, ThemeData theme) {
    final requiresSecret = ref.watch(vaultPinResetVerifierProvider).requiresSecret;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          requiresSecret ? l10n.vaultPinResetPasswordDesc : l10n.vaultPinResetGoogleDesc,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        if (requiresSecret) ...[
          TextField(
            key: const Key('recovery_password_field'),
            controller: _passwordController,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) {
              if (!_isVerifying) _verifyIdentity();
            },
            decoration: InputDecoration(
              labelText: l10n.deleteAccountPasswordLabel,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 20),
        ],
        FilledButton.icon(
          key: const Key('verify_identity_button'),
          onPressed: _isVerifying ? null : _verifyIdentity,
          icon: _isVerifying
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Icon(requiresSecret ? Icons.verified_user_rounded : Icons.account_circle_rounded),
          label: Text(requiresSecret ? l10n.verifyAndContinue : l10n.authContinueWithGoogle),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }

  Widget _buildNewPinStep(AppLocalizations l10n, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.vaultPinRequiredDesc,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('new_vault_pin_field'),
          controller: _newPinController,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: InputDecoration(
            labelText: l10n.newPin,
            prefixIcon: const Icon(Icons.pin_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('confirm_vault_pin_field'),
          controller: _confirmPinController,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: InputDecoration(
            labelText: l10n.confirmNewPin,
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('save_new_vault_pin_button'),
          onPressed: _saveNewPin,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(l10n.saveNewPinAndUnlock),
        ),
      ],
    );
  }
}
