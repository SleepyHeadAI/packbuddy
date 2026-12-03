import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/core/services/server_functions.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/auth/auth_service.dart';

/// Proves that the account owner is the one resetting the vault PIN.
///
/// The check never happens on the client alone: no code is generated or shown on the device.
/// [EmailCodePinResetVerifier] (Phase 3, Cloud Functions) or account re-authentication; the reset
/// sheet works with either.
abstract class VaultPinResetVerifier {
  /// Whether [verify] needs a typed secret (account password or the e-mailed code).
  bool get requiresSecret;

  /// Throws (e.g. `FirebaseAuthException`) when the owner could not be confirmed.
  Future<void> verify({String? secret});
}

/// Re-authenticates the signed-in account: password accounts type their password,
/// Google accounts go through the Google sign-in flow again.
class AccountReauthPinResetVerifier implements VaultPinResetVerifier {
  AccountReauthPinResetVerifier(this._auth, {required this.requiresSecret});

  final AuthService _auth;

  @override
  final bool requiresSecret;

  @override
  Future<void> verify({String? secret}) =>
      _auth.reauthenticate(password: secret);
}

/// A 6-digit, single-use code e-mailed to the account's verified address by the
/// `requestVaultPinResetCode` Cloud Function and checked by `verifyVaultPinResetCode`
/// (stored hashed, 10-minute TTL, 5 attempts, rate limited). Throws `FirebaseFunctionsException`.
class EmailCodePinResetVerifier implements VaultPinResetVerifier {
  @override
  bool get requiresSecret => true;

  /// E-mails a new code (replacing any earlier one) and returns the masked address.
  Future<String> sendCode() async {
    final res = await ServerFunctions.call('requestVaultPinResetCode');
    return res['sentTo'] as String? ?? '';
  }

  @override
  Future<void> verify({String? secret}) => ServerFunctions.call(
    'verifyVaultPinResetCode',
    {'code': secret?.trim() ?? ''},
  );
}

/// Re-authentication; also the fallback when the e-mail code backend can't be used.
final accountReauthPinResetVerifierProvider = Provider<VaultPinResetVerifier>((
  ref,
) {
  return AccountReauthPinResetVerifier(
    ref.watch(authServiceProvider),
    requiresSecret: ref.watch(authControllerProvider).isPasswordProvider,
  );
});

final vaultPinResetVerifierProvider = Provider<VaultPinResetVerifier>((ref) {
  if (AppConstants.kServerFunctionsEnabled) return EmailCodePinResetVerifier();
  return ref.watch(accountReauthPinResetVerifierProvider);
});
