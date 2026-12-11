import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_radius.dart';
import '../../core/l10n/l10n.dart';
import '../../core/l10n/language_selector_sheet.dart';
import '../../core/l10n/locale_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/bouncy_pressable.dart';
import '../../shared/widgets/app_logo.dart';
import 'auth_controller.dart';
import 'legal_consent_provider.dart';
import 'presentation/screens/legal_consent_screen.dart';

import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';

/// Authentication Screen Mode (Sign In vs Sign Up)
enum AuthMode { signIn, signUp }

/// Editorial, card-less Authentication Wall screen with an instant
/// 20-language selector in the top bar.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.initialMode = AuthMode.signIn});

  /// Mode the screen opens in (sign-up is used by the overflow audits).
  final AuthMode initialMode;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late AuthMode _mode = widget.initialMode;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTermsCheckbox = false;
  bool _showConsentValidationError = false;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_onPasswordChanged);
  }

  void _onPasswordChanged() {
    if (_mode == AuthMode.signUp && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _switchMode(AuthMode mode) {
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      _showConsentValidationError = false;
      _formKey.currentState?.reset();
    });
    ref.read(authControllerProvider.notifier).clearError();
  }

  Future<void> _openLegalConsentScreen() async {
    final accepted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: AppScreens.legalConsent),
        builder: (_) => const LegalConsentScreen(isMandatoryGate: false),
      ),
    );
    if (accepted == true && mounted) {
      setState(() {
        _acceptedTermsCheckbox = true;
        _showConsentValidationError = false;
      });
    }
  }

  Future<void> _handleSubmit() async {
    ref.read(authControllerProvider.notifier).clearError();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_mode == AuthMode.signUp && !_acceptedTermsCheckbox) {
      setState(() {
        _showConsentValidationError = true;
      });
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final controller = ref.read(authControllerProvider.notifier);

    if (_mode == AuthMode.signIn) {
      await controller.signInWithEmail(email: email, password: password);
    } else {
      final success = await controller.signUpWithEmail(
        email: email,
        password: password,
      );
      if (success) {
        await ref.read(legalConsentProvider.notifier).acceptConsent();
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    ref.read(authControllerProvider.notifier).clearError();
    await ref.read(authControllerProvider.notifier).signInWithGoogle();
  }

  Future<void> _handleForgotPassword(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final emailCtrl = TextEditingController(text: _emailController.text);
    try {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(l10n.authResetPasswordTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.authResetPasswordDescription,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: l10n.authEmail,
                  prefixIcon: const Icon(Icons.alternate_email_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () async {
                final email = emailCtrl.text.trim();
                if (email.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      backgroundColor: AppColors.errorPastel,
                      content: Text(l10n.authErrorInvalidEmail),
                    ),
                  );
                  return;
                }
                Navigator.of(ctx).pop();
                final success = await ref
                    .read(authControllerProvider.notifier)
                    .sendPasswordResetEmail(email);
                if (context.mounted) {
                  if (success) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: AppColors.successPastel,
                        content: Text(l10n.authResetLinkSent),
                      ),
                    );
                  } else {
                    final err =
                        ref.read(authControllerProvider).errorMessage ??
                        l10n.authErrorUserNotFound;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: AppColors.errorPastel,
                        content: Text(err),
                      ),
                    );
                  }
                }
              },
              child: Text(l10n.authSendLink),
            ),
          ],
        ),
      );
    } finally {
      emailCtrl.dispose();
    }
  }

  String _getLocalizedAuthError(String code, AppLocalizations l10n) {
    switch (code) {
      case 'user-not-found':
        return l10n.authErrorUserNotFound;
      case 'wrong-password':
        return l10n.authErrorWrongPassword;
      case 'invalid-credential':
        return l10n.authErrorInvalidCredential;
      case 'email-already-in-use':
        return l10n.authErrorEmailInUse;
      case 'invalid-email':
        return l10n.authErrorInvalidEmail;
      case 'weak-password':
        return l10n.authErrorWeakPassword;
      case 'user-disabled':
        return l10n.authErrorUserDisabled;
      case 'too-many-requests':
        return l10n.authErrorTooManyRequests;
      case 'network-request-failed':
        return l10n.authErrorNetworkFailed;
      case 'google-sign-in-failed':
        return l10n.authErrorGoogleFailed;
      case 'email-verification-failed':
        return l10n.authErrorVerificationFailed;
      case 'apple-sign-in-unsupported':
      case 'apple-sign-in-failed':
        return l10n.authAppleSignInComingSoon;
      default:
        return l10n.authErrorGeneric;
    }
  }

  // --- Palette helpers (light / dark) ---
  Color _ink(bool isDark) =>
      isDark ? AppColors.onSurfaceDark : AppColors.onSurfaceLight;
  Color _muted(bool isDark) =>
      isDark ? AppColors.onSurfaceVariantDark : AppColors.onSurfaceVariantLight;
  Color _hairline(bool isDark) =>
      isDark ? AppColors.outlineDark : AppColors.outlineLight;
  Color _accent(bool isDark) =>
      isDark ? AppColors.primaryDark : AppColors.primaryLight;
  Color _fieldFill(bool isDark) =>
      isDark ? AppColors.surfaceDark : AppColors.surfaceLight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authState = ref.watch(authControllerProvider);
    final l10n = AppLocalizations.of(context)!;
    final locale = ref.watch(localeProvider);
    final lang = locale.languageCode;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : AppColors.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top bar: brand mark + instant language selector
            _buildTopBar(isDark, l10n, locale),

            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // 320px phones get a tighter gutter so long translations still fit.
                  final gutter = constraints.maxWidth < 360 ? 20.0 : 24.0;
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsetsDirectional.fromSTEB(
                      gutter,
                      24,
                      gutter,
                      24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 2. Headline + one-line description
                              _buildHeadline(isDark, l10n),
                              const SizedBox(height: 28),

                              // 3. Underline mode tabs (Sign In / Sign Up)
                              _buildModeTabs(isDark, l10n),
                              const SizedBox(height: 24),

                              // 4. Error Banner (if error exists)
                              if (authState.errorMessage != null) ...[
                                _buildErrorBanner(
                                  authState.errorMessage!,
                                  isDark,
                                  l10n,
                                ),
                                const SizedBox(height: 16),
                              ],

                              // 5. Card-less input fields
                              _buildFormFields(context, isDark, l10n),
                              const SizedBox(height: 20),

                              // 5.5 Mandatory Sign Up Consent Checkbox & Review Trigger
                              if (_mode == AuthMode.signUp) ...[
                                _buildSignUpConsentSection(isDark, lang),
                                const SizedBox(height: 20),
                              ],

                              // 6. Primary Submit Button
                              _buildSubmitButton(
                                authState.isLoading,
                                isDark,
                                l10n,
                              ),
                              const SizedBox(height: 20),

                              // 7. Divider
                              _buildDivider(isDark, l10n),
                              const SizedBox(height: 20),

                              // 8. Google Sign-In
                              _buildGoogleButton(
                                authState.isLoading,
                                isDark,
                                l10n,
                              ),
                              const SizedBox(height: 28),

                              // 9. Terms & Privacy Notice
                              _buildFooterTerms(isDark, l10n, lang),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Compact logo + brand name on the start side, language chip on the end side.
  Widget _buildTopBar(bool isDark, AppLocalizations l10n, Locale locale) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 16, 0),
      child: Row(
        children: [
          const AppLogo(size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.appName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: _ink(isDark),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _buildLanguageChip(isDark, l10n, locale),
        ],
      ),
    );
  }

  /// Minimal bordered chip that opens the shared 20-language sheet.
  Widget _buildLanguageChip(bool isDark, AppLocalizations l10n, Locale locale) {
    final code = locale.languageCode;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '${l10n.authChangeLanguage}: ${L10n.getCleanNativeName(code)}',
      child: InkWell(
        key: const ValueKey('auth_language_chip'),
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          AppHaptics.selection();
          showLanguageSelectorSheet(context, ref, locale);
        },
        child: Container(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 6, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _hairline(isDark)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.language_rounded, size: 18, color: _ink(isDark)),
              const SizedBox(width: 6),
              Text(
                code.toUpperCase(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: _ink(isDark),
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: _muted(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Start-aligned editorial headline that cross-fades between modes.
  Widget _buildHeadline(bool isDark, AppLocalizations l10n) {
    final isSignIn = _mode == AuthMode.signIn;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.topStart,
        children: [...previous, ?current],
      ),
      child: Column(
        key: ValueKey(_mode),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isSignIn ? l10n.authHeadlineSignIn : l10n.authHeadlineSignUp,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              height: 1.15,
              color: _ink(isDark),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isSignIn ? l10n.authSubtitleSignIn : l10n.authSubtitleSignUp,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              height: 1.45,
              color: _muted(isDark),
            ),
          ),
        ],
      ),
    );
  }

  /// Two underline tabs on a hairline baseline.
  Widget _buildModeTabs(bool isDark, AppLocalizations l10n) {
    Widget tab(AuthMode mode, String label) {
      final selected = _mode == mode;
      return Expanded(
        child: Semantics(
          selected: selected,
          child: InkWell(
            onTap: () {
              if (!selected) AppHaptics.selection();
              _switchMode(mode);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? _ink(isDark) : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? _ink(isDark) : _muted(isDark),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _hairline(isDark))),
      ),
      child: Row(
        children: [
          tab(AuthMode.signIn, l10n.authSignIn),
          tab(AuthMode.signUp, l10n.authSignUp),
        ],
      ),
    );
  }

  /// Refined Error Alert Banner
  Widget _buildErrorBanner(String message, bool isDark, AppLocalizations l10n) {
    // Google sign-in errors carry a diagnostic code: "google-sign-in-failed [10]".
    final split = message.indexOf(' [');
    final localizedMessage = split < 0
        ? _getLocalizedAuthError(message, l10n)
        : '${_getLocalizedAuthError(message.substring(0, split), l10n)}'
              '${message.substring(split)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.errorPastel.withValues(alpha: isDark ? 0.18 : 0.08),
        borderRadius: AppRadius.mdRadius,
        border: Border.all(
          color: AppColors.errorPastel.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.errorPastel,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              localizedMessage,
              textAlign: TextAlign.start,
              style: const TextStyle(
                color: AppColors.errorPastel,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => ref.read(authControllerProvider.notifier).clearError(),
            child: const Icon(
              Icons.close_rounded,
              color: AppColors.errorPastel,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }

  /// Field label row; [trailing] sits on the end side (e.g. "Forgot Password?").
  Widget _buildFieldLabel(String label, bool isDark, {Widget? trailing}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _ink(isDark),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            Flexible(child: trailing),
          ],
        ],
      ),
    );
  }

  Widget _buildVisibilityToggle(
    bool isDark,
    bool obscured,
    VoidCallback onPressed,
  ) {
    return IconButton(
      icon: Icon(
        obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 20,
        color: _muted(isDark),
      ),
      onPressed: onPressed,
    );
  }

  /// Card-less input fields sitting directly on the page background.
  Widget _buildFormFields(
    BuildContext context,
    bool isDark,
    AppLocalizations l10n,
  ) {
    final fieldStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: _ink(isDark),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Email Label & Field
        _buildFieldLabel(l10n.authEmail, isDark),
        const SizedBox(height: 4),
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          style: fieldStyle,
          decoration: _inputDecoration(
            isDark: isDark,
            hintText: l10n.authEmailHint,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n.authEmailRequired;
            }
            final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
            if (!emailRegex.hasMatch(value.trim())) {
              return l10n.authEmailInvalid;
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        // Password Label (+ Forgot Password) & Field
        _buildFieldLabel(
          l10n.authPassword,
          isDark,
          trailing: _mode == AuthMode.signIn
              ? TextButton(
                  onPressed: () => _handleForgotPassword(context),
                  style: TextButton.styleFrom(
                    foregroundColor: _accent(isDark),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    l10n.authForgotPassword,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 4),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: _mode == AuthMode.signUp
              ? TextInputAction.next
              : TextInputAction.done,
          onChanged: (_) {
            if (_mode == AuthMode.signUp) {
              setState(() {});
            }
          },
          onFieldSubmitted: (_) {
            if (_mode == AuthMode.signIn) _handleSubmit();
          },
          style: fieldStyle,
          decoration: _inputDecoration(
            isDark: isDark,
            hintText: l10n.authPasswordHint,
            suffixIcon: _buildVisibilityToggle(isDark, _obscurePassword, () {
              setState(() {
                _obscurePassword = !_obscurePassword;
              });
            }),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return l10n.authPasswordRequired;
            }
            if (_mode == AuthMode.signUp) {
              final strictRegex = RegExp(
                r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$',
              );
              if (!strictRegex.hasMatch(value)) {
                return l10n.authPasswordRulesInvalid;
              }
            } else {
              if (value.length < 6) {
                return l10n.authPasswordMinChars;
              }
            }
            return null;
          },
        ),

        // Password Requirements Checklist + Confirm Password (Sign Up mode)
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: AlignmentDirectional.topStart,
          child: _mode == AuthMode.signUp
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPasswordRules(isDark, l10n),
                    const SizedBox(height: 16),
                    _buildFieldLabel(l10n.authConfirmPassword, isDark),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _handleSubmit(),
                      style: fieldStyle,
                      decoration: _inputDecoration(
                        isDark: isDark,
                        hintText: l10n.authPasswordHint,
                        suffixIcon: _buildVisibilityToggle(
                          isDark,
                          _obscureConfirmPassword,
                          () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },
                        ),
                      ),
                      validator: (value) {
                        if (_mode == AuthMode.signUp) {
                          if (value == null || value.isEmpty) {
                            return l10n.authConfirmPasswordRequired;
                          }
                          if (value != _passwordController.text) {
                            return l10n.authPasswordsDoNotMatch;
                          }
                        }
                        return null;
                      },
                    ),
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  /// Modern 4-point Password Requirements Checklist
  Widget _buildPasswordRules(bool isDark, AppLocalizations l10n) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _passwordController,
      builder: (context, value, _) {
        final pwd = value.text;
        final hasMinLength = pwd.length >= 8;
        final hasUppercase = RegExp(r'[A-Z]').hasMatch(pwd);
        final hasLowercase = RegExp(r'[a-z]').hasMatch(pwd);
        final hasDigit = RegExp(r'[0-9]').hasMatch(pwd);

        final rules = [
          (l10n.authRuleMinChars, hasMinLength),
          (l10n.authRuleUppercase, hasUppercase),
          (l10n.authRuleLowercase, hasLowercase),
          (l10n.authRuleDigit, hasDigit),
        ];

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _fieldFill(isDark),
            borderRadius: AppRadius.mdRadius,
            border: Border.all(color: _hairline(isDark), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.authPasswordRulesTitle,
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _ink(isDark),
                ),
              ),
              const SizedBox(height: 8),
              ...rules.map((rule) {
                final isMet = rule.$2;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: isMet
                              ? const Color(0xFF10B981)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: isMet
                                ? const Color(0xFF10B981)
                                : (isDark
                                      ? Colors.white.withValues(alpha: 0.25)
                                      : Colors.black.withValues(alpha: 0.22)),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: isMet
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 13,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          rule.$1,
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isMet
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: isMet
                                ? (isDark
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFF059669))
                                : _muted(isDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  /// Flat field: soft fill, 1px hairline at rest, 1.5px accent on focus.
  InputDecoration _inputDecoration({
    required bool isDark,
    required String hintText,
    Widget? suffixIcon,
  }) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: AppRadius.mdRadius,
      borderSide: BorderSide(color: color, width: width),
    );

    return InputDecoration(
      errorMaxLines: 2,
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: _muted(isDark).withValues(alpha: 0.7),
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _fieldFill(isDark),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(_hairline(isDark), 1),
      enabledBorder: border(_hairline(isDark), 1),
      focusedBorder: border(
        isDark ? AppColors.primaryDark : AppColors.terracottaCedar,
        1.5,
      ),
      errorBorder: border(AppColors.errorPastel, 1),
      focusedErrorBorder: border(AppColors.errorPastel, 1.5),
    );
  }

  /// Solid, gradient-free primary CTA (obsidian on light, linen on dark).
  Widget _buildSubmitButton(
    bool isLoading,
    bool isDark,
    AppLocalizations l10n,
  ) {
    final background = isDark
        ? AppColors.alabasterLinen
        : AppColors.deepObsidian;
    final foreground = isDark
        ? AppColors.deepObsidian
        : AppColors.alabasterLinen;
    return BouncyPressable(
      onTap: isLoading
          ? null
          : () {
              AppHaptics.light();
              _handleSubmit();
            },
      borderRadius: AppRadius.mdRadius,
      child: Container(
        height: 54,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadius.mdRadius,
        ),
        child: isLoading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(foreground),
                ),
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _mode == AuthMode.signIn
                      ? l10n.authSignIn
                      : l10n.authCreateAccount,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: foreground,
                  ),
                ),
              ),
      ),
    );
  }

  /// Hairline divider with a centered "or"
  Widget _buildDivider(bool isDark, AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(child: Divider(color: _hairline(isDark), thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            l10n.authOr,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _muted(isDark),
            ),
          ),
        ),
        Expanded(child: Divider(color: _hairline(isDark), thickness: 1)),
      ],
    );
  }

  /// Continue with Google: flat surface, hairline border, 4-color "G" mark.
  Widget _buildGoogleButton(
    bool isLoading,
    bool isDark,
    AppLocalizations l10n,
  ) {
    return BouncyPressable(
      onTap: isLoading
          ? null
          : () {
              AppHaptics.light();
              _handleGoogleSignIn();
            },
      borderRadius: AppRadius.mdRadius,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: _fieldFill(isDark),
          borderRadius: AppRadius.mdRadius,
          border: Border.all(color: _hairline(isDark), width: 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 20,
              child: CustomPaint(painter: _GoogleGLogoPainter()),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.authContinueWithGoogle,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: _ink(isDark),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Sign-Up Mandatory Consent Agreement Checkbox and Review Section
  Widget _buildSignUpConsentSection(bool isDark, String lang) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _fieldFill(isDark),
        borderRadius: AppRadius.mdRadius,
        border: Border.all(
          color: _showConsentValidationError
              ? const Color(0xFFE11D48)
              : _hairline(isDark),
          width: _showConsentValidationError ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: _acceptedTermsCheckbox,
                  onChanged: (val) {
                    setState(() {
                      _acceptedTermsCheckbox = val ?? false;
                      if (_acceptedTermsCheckbox) {
                        _showConsentValidationError = false;
                      }
                    });
                  },
                  activeColor: isDark
                      ? AppColors.alabasterLinen
                      : AppColors.deepObsidian,
                  checkColor: isDark
                      ? AppColors.deepObsidian
                      : AppColors.alabasterLinen,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  side: BorderSide(
                    color: _showConsentValidationError
                        ? const Color(0xFFE11D48)
                        : _muted(isDark).withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _acceptedTermsCheckbox = !_acceptedTermsCheckbox;
                      if (_acceptedTermsCheckbox) {
                        _showConsentValidationError = false;
                      }
                    });
                  },
                  child: Text(
                    appL10nFor(lang).legalMandatoryTermsCheckbox,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                      color: _ink(isDark),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: _openLegalConsentScreen,
              style: TextButton.styleFrom(
                foregroundColor: _accent(isDark),
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.menu_book_rounded, size: 14),
              label: Text(
                appL10nFor(lang).legalReviewButtonLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (_showConsentValidationError) ...[
            const SizedBox(height: 6),
            Text(
              appL10nFor(lang).legalValidationMustAccept,
              textAlign: TextAlign.start,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFFE11D48),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Calm, start-aligned legal footer + mode switch shortcut.
  Widget _buildFooterTerms(bool isDark, AppLocalizations l10n, String lang) {
    final calm = _muted(isDark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.authTermsNotice,
          textAlign: TextAlign.start,
          style: TextStyle(fontSize: 12, height: 1.5, color: calm),
        ),
        TextButton(
          onPressed: _openLegalConsentScreen,
          style: TextButton.styleFrom(
            foregroundColor: _accent(isDark),
            minimumSize: const Size(0, 44),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            alignment: AlignmentDirectional.centerStart,
          ),
          child: Text(
            appL10nFor(lang).legalTitle,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.underline,
              decorationColor: _accent(isDark),
            ),
          ),
        ),
        Text(
          l10n.vaultCloudBackupNotice,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontSize: 11,
            height: 1.45,
            color: calm.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 20),
        GestureDetector(
          onTap: () => _switchMode(
            _mode == AuthMode.signIn ? AuthMode.signUp : AuthMode.signIn,
          ),
          // Text.rich inherits the bundled theme font (Plus Jakarta Sans was never shipped).
          child: Text.rich(
            textAlign: TextAlign.start,
            TextSpan(
              style: TextStyle(fontSize: 13, color: calm),
              children: [
                TextSpan(
                  text: _mode == AuthMode.signIn
                      ? l10n.authNoAccount
                      : l10n.authAlreadyHaveAccount,
                ),
                TextSpan(
                  text: _mode == AuthMode.signIn
                      ? l10n.authSignUp
                      : l10n.authSignIn,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _ink(isDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Official four-color Google "G" drawn as vector arcs (no font/asset needed).
class _GoogleGLogoPainter extends CustomPainter {
  const _GoogleGLogoPainter();

  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final stroke = side * 0.2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (side - stroke) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    // Degrees clockwise from 3 o'clock; the gap between -40° and 0° is the G's mouth.
    void arc(Color color, double startDeg, double sweepDeg) {
      canvas.drawArc(
        rect,
        startDeg * math.pi / 180,
        sweepDeg * math.pi / 180,
        false,
        paint..color = color,
      );
    }

    arc(_red, -140, 100);
    arc(_yellow, 150, 70);
    arc(_green, 40, 110);
    arc(_blue, 0, 40);

    // Horizontal crossbar of the G
    canvas.drawRect(
      Rect.fromLTRB(
        rect.center.dx,
        rect.center.dy - stroke / 2,
        rect.right + stroke / 2,
        rect.center.dy + stroke / 2,
      ),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(_GoogleGLogoPainter oldDelegate) => false;
}
