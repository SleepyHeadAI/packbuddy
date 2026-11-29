import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/auth/auth_service.dart';

/// Proves that the account owner is the one resetting the vault PIN.
///
/// The check never happens on the client alone: no code is generated or shown on the device.
/// Phase 3 can plug in an e-mailed one-time code (Cloud Functions) by implementing this
/// contract and overriding [vaultPinResetVerifierProvider]; the reset sheet stays unchanged.
abstract class VaultPinResetVerifier {
  /// Whether [verify] needs a typed secret (account password today, an e-mailed code later).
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
  Future<void> verify({String? secret}) => _auth.reauthenticate(password: secret);
}

final vaultPinResetVerifierProvider = Provider<VaultPinResetVerifier>((ref) {
  return AccountReauthPinResetVerifier(
    ref.watch(authServiceProvider),
    requiresSecret: ref.watch(authControllerProvider).isPasswordProvider,
  );
});
