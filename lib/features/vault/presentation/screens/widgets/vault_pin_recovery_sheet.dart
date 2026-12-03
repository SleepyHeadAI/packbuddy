import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:packbuddy/core/services/server_functions.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/features/vault/data/vault_pin_reset_verifier.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

/// Vault PIN reset: the account owner proves identity (e-mailed code from the server, or
/// password / Google re-authentication), then sets a new PIN. No code is generated or displayed
/// on the device (see [VaultPinResetVerifier]). If the e-mail code backend can't be used, the
/// sheet falls back to re-authentication.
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
  ConsumerState<VaultPinRecoverySheet> createState() =>
      _VaultPinRecoverySheetState();
}

class _VaultPinRecoverySheetState extends ConsumerState<VaultPinRecoverySheet> {
  int _currentStep = 0; // 0: confirm identity, 1: new PIN

  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _newPinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();

  String? _errorMessage;
  bool _isVerifying = false;

  /// E-mail code flow state; [_useReauth] switches to the re-authentication fallback.
  bool _useReauth = false;
  bool _sendingCode = false;
  String? _codeSentTo;

  VaultPinResetVerifier _watchVerifier() => _useReauth
      ? ref.watch(accountReauthPinResetVerifierProvider)
      : ref.watch(vaultPinResetVerifierProvider);

  VaultPinResetVerifier _readVerifier() => _useReauth
      ? ref.read(accountReauthPinResetVerifierProvider)
      : ref.read(vaultPinResetVerifierProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _readVerifier() is EmailCodePinResetVerifier) _sendCode();
    });
  }

  Future<void> _sendCode() async {
    final verifier = _readVerifier();
    if (verifier is! EmailCodePinResetVerifier) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _sendingCode = true;
      _errorMessage = null;
    });
    try {
      final sentTo = await verifier.sendCode();
      if (!mounted) return;
      setState(() {
        _sendingCode = false;
        _codeSentTo = sentTo;
      });
    } catch (e) {
      if (!mounted) return;
      final reason = ServerFunctions.reasonOf(e);
      setState(() {
        _sendingCode = false;
        if (reason == 'rate_limited') {
          _errorMessage = l10n.authErrorTooManyRequests;
        } else if (_codeSentTo == null &&
            (ServerFunctions.isUnavailable(e) ||
                reason == 'email_not_verified')) {
          _useReauth = true; // backend not live or no verified e-mail: re-authenticate instead
        } else {
          _errorMessage = l10n.authErrorNetworkFailed;
        }
      });
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _verifyIdentity() async {
    final l10n = AppLocalizations.of(context)!;
    final verifier = _readVerifier();
    final secret = _passwordController.text;

    if (verifier.requiresSecret && secret.isEmpty) {
      setState(
        () => _errorMessage = verifier is EmailCodePinResetVerifier
            ? l10n.vaultPinResetCodeLabel
            : l10n.authPasswordHint,
      );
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
        _errorMessage = _verificationErrorMessage(
          e,
          l10n,
          verifier.requiresSecret,
        );
      });
    }
  }

  static String _verificationErrorMessage(
    Object error,
    AppLocalizations l10n,
    bool usesPassword,
  ) {
    if (error is FirebaseFunctionsException) {
      switch (ServerFunctions.reasonOf(error)) {
        case 'code_invalid':
        case 'invalid_code':
          return l10n.vaultPinResetCodeInvalid;
        case 'code_expired':
          return l10n.vaultPinResetCodeExpired;
        case 'rate_limited':
          return l10n.authErrorTooManyRequests;
        default:
          return ServerFunctions.isUnavailable(error)
              ? l10n.authErrorNetworkFailed
              : l10n.authErrorGeneric;
      }
    }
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
        return usesPassword
            ? l10n.authErrorGeneric
            : l10n.authErrorGoogleFailed;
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
              const Icon(
                Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 20,
              ),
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
        bottom:
            MediaQuery.viewInsetsOf(context).bottom +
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
                    _currentStep == 0
                        ? Icons.verified_user_rounded
                        : Icons.lock_reset_rounded,
                    color: theme.colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _currentStep == 1
                        ? l10n.setNewVaultPin
                        : l10n.resetVaultPinTitle,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.errorPastel.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.errorPastel.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.errorPastel,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.errorPastel,
                          fontWeight: FontWeight.w600,
                        ),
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
    final verifier = _watchVerifier();
    if (verifier is EmailCodePinResetVerifier) {
      return _buildEmailCodeStep(l10n, theme);
    }
    final requiresSecret = verifier.requiresSecret;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          requiresSecret
              ? l10n.vaultPinResetPasswordDesc
              : l10n.vaultPinResetGoogleDesc,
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
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
        FilledButton.icon(
          key: const Key('verify_identity_button'),
          onPressed: _isVerifying ? null : _verifyIdentity,
          icon: _isVerifying
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Icon(
                  requiresSecret
                      ? Icons.verified_user_rounded
                      : Icons.account_circle_rounded,
                ),
          label: Text(
            requiresSecret
                ? l10n.verifyAndContinue
                : l10n.authContinueWithGoogle,
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmailCodeStep(AppLocalizations l10n, ThemeData theme) {
    final busy = _isVerifying || _sendingCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_codeSentTo == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(),
            ),
          )
        else
          Text(
            l10n.vaultPinResetEmailDesc(_codeSentTo!),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('recovery_code_field'),
          controller: _passwordController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          onSubmitted: (_) {
            if (!busy) _verifyIdentity();
          },
          decoration: InputDecoration(
            labelText: l10n.vaultPinResetCodeLabel,
            prefixIcon: const Icon(Icons.mark_email_read_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('verify_identity_button'),
          onPressed: busy || _codeSentTo == null ? null : _verifyIdentity,
          icon: _isVerifying
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.verified_user_rounded),
          label: Text(l10n.verifyAndContinue),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        TextButton(
          key: const Key('resend_code_button'),
          onPressed: busy ? null : _sendCode,
          child: Text(l10n.vaultPinResetResendCode),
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(l10n.saveNewPinAndUnlock),
        ),
      ],
    );
  }
}
