import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/app_info.dart';
import '../../core/services/server_functions.dart';
import '../../core/services/preferences_service.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/services/currency_service.dart';
import '../../core/services/live_location_service.dart';
import '../../core/services/security_service.dart';
import '../../data/local_db/database_helper.dart';
import '../profile/domain/user_profile.dart';
import '../travel_map/data/travel_map_service.dart';

/// Thrown when the account data purge did not complete; the Auth user is kept so the
/// deletion can be retried without leaving orphaned data.
class AccountDeletionException implements Exception {
  final String code;
  final List<String> failures;
  AccountDeletionException(this.code, [this.failures = const []]);
  @override
  String toString() =>
      'AccountDeletionException($code): ${failures.join('; ')}';
}

/// Contract defining authentication operations for PackBuddy
abstract class AuthService {
  /// Stream emitting user authentication changes (sign in, sign out, token refresh)
  Stream<User?> get authStateChanges;

  /// Currently signed in user or null
  User? get currentUser;

  /// Authenticate with email & password
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  });

  /// Create new user account with email & password and trigger verification email
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  });

  /// Authenticate using Google OAuth
  Future<UserCredential?> signInWithGoogle();

  /// Sign out current user from all providers
  Future<void> signOut();

  /// Send or resend email verification to current user
  Future<void> sendEmailVerification();

  /// Reload current user profile from Firebase to refresh claims and emailVerified status
  Future<User?> reloadUser();

  /// Upsert user profile document in Firestore at `users/{uid}` for admin dashboard & reporting
  /// Returns the effective `isPremium` status.
  Future<bool> syncUserProfile(User user);

  /// Callback invoked when an account with pending deletion is recovered upon login
  void Function(String uid)? get onAccountRestoredFromDeletion;
  set onAccountRestoredFromDeletion(void Function(String uid)? callback);

  /// Legacy 15-day scheduled deletion. Not used in v1.0: without a server-side (Cloud Function)
  /// purge it never deletes anything. Use [deleteAccountPermanently] instead.
  @Deprecated('v1.0 uses immediate deletion via deleteAccountPermanently')
  Future<void> requestAccountDeletion(String uid);

  /// Immediately and permanently deletes account, user collections, vault files, and archives anonymous telemetry.
  Future<void> deleteAccountPermanently(String uid, {String? password});

  /// Updates lastActiveAt timestamp for current user in Firestore
  Future<void> updateLastActive(String uid);

  /// Records active session duration (in seconds) for a user in Firestore
  Future<void> recordSessionDuration(String uid, int seconds);

  /// Send password reset link to user's email address
  Future<void> sendPasswordResetEmail({required String email});

  /// Records legally binding user consent in Firestore for audit & compliance
  Future<void> recordLegalConsent({
    required String uid,
    required String version,
    required bool analyticsConsent,
  });

  /// Proves a recent login of the signed-in account (password, or Google provider flow).
  /// Throws [FirebaseAuthException] when there is no user or the check fails.
  Future<void> reauthenticate({String? password});
}

/// Firebase implementation of [AuthService]
class FirebaseAuthService implements AuthService {
  FirebaseAuth? _auth;
  final GoogleSignIn _googleSignIn;
  final FirebaseFirestore? _firestore;

  @override
  void Function(String uid)? onAccountRestoredFromDeletion;

  static const String _defaultServerClientId =
      '719651073535-34t98obhv0kcpifa6f29tme61s04o2jm.apps.googleusercontent.com';

  FirebaseAuthService({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    FirebaseFirestore? firestore,
  }) : _auth = firebaseAuth,
       _googleSignIn =
           googleSignIn ?? GoogleSignIn(serverClientId: _defaultServerClientId),
       // ignore: prefer_initializing_formals
       _firestore = firestore;

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  FirebaseAuth get _firebaseAuth {
    try {
      return _auth ??= FirebaseAuth.instance;
    } catch (e) {
      debugPrint(
        '[FirebaseAuthService] FirebaseAuth instance resolution error: $e',
      );
      rethrow;
    }
  }

  @override
  Stream<User?> get authStateChanges {
    try {
      return _firebaseAuth.authStateChanges();
    } catch (e) {
      debugPrint('[FirebaseAuthService] authStateChanges stream error: $e');
      return const Stream.empty();
    }
  }

  @override
  User? get currentUser {
    try {
      return _firebaseAuth.currentUser;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (credential.user != null) {
        unawaited(syncUserProfile(credential.user!));
      }
      return credential;
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      throw FirebaseAuthException(code: 'unknown', message: e.toString());
    }
  }

  @override
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      // Automatically dispatch email verification with localized language code
      try {
        final activeLocale = PreferencesService.instance.getLocale();
        final langCode = activeLocale?.languageCode ?? 'en';
        try {
          await _firebaseAuth.setLanguageCode(langCode);
        } catch (_) {}
        await credential.user?.sendEmailVerification();
      } catch (verificationError) {
        debugPrint(
          '[FirebaseAuthService] sendEmailVerification warning: $verificationError',
        );
      }

      if (credential.user != null) {
        unawaited(syncUserProfile(credential.user!));
      }

      return credential;
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      throw FirebaseAuthException(code: 'unknown', message: e.toString());
    }
  }

  @override
  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        // User cancelled the interactive sign-in flow
        return null;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _firebaseAuth.signInWithCredential(
        credential,
      );
      if (userCredential.user != null) {
        unawaited(syncUserProfile(userCredential.user!));
      }
      return userCredential;
    } on FirebaseAuthException catch (e) {
      debugPrint(
        '[FirebaseAuthService] Firebase Auth error during Google Sign-In: [${e.code}] ${e.message}',
      );
      rethrow;
    } catch (e, stackTrace) {
      debugPrint(
        '[FirebaseAuthService] Google Sign-In exception: $e\n$stackTrace',
      );
      throw FirebaseAuthException(
        code: 'google-sign-in-failed',
        message: e.toString(),
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await Future.wait([_firebaseAuth.signOut(), _googleSignIn.signOut()]);
    } catch (e) {
      debugPrint('[FirebaseAuthService] Error during signOut: $e');
      try {
        await _firebaseAuth.signOut();
      } catch (_) {}
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user != null && !user.emailVerified) {
        final activeLocale = PreferencesService.instance.getLocale();
        final langCode = activeLocale?.languageCode ?? 'en';
        try {
          await _firebaseAuth.setLanguageCode(langCode);
        } catch (_) {}
        await user.sendEmailVerification();
      }
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      throw FirebaseAuthException(
        code: 'email-verification-failed',
        message: e.toString(),
      );
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      final activeLocale = PreferencesService.instance.getLocale();
      final langCode = activeLocale?.languageCode ?? 'en';
      try {
        await _firebaseAuth.setLanguageCode(langCode);
      } catch (_) {}
      await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      throw FirebaseAuthException(
        code: 'reset-password-failed',
        message: e.toString(),
      );
    }
  }

  @override
  Future<User?> reloadUser() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user != null) {
        await user.reload();
        final refreshed = _firebaseAuth.currentUser;
        if (refreshed != null) {
          unawaited(syncUserProfile(refreshed));
        }
        return refreshed;
      }
      return _firebaseAuth.currentUser;
    } catch (e) {
      debugPrint('[FirebaseAuthService] reloadUser notice: $e');
      return _firebaseAuth.currentUser;
    }
  }

  @override
  Future<bool> syncUserProfile(User user) async {
    try {
      if (!_isFirebaseReady && _firestore == null) {
        return PreferencesService.instance.isProUser(uid: user.uid);
      }
      final firestore = _firestore ?? FirebaseFirestore.instance;

      String provider = 'password';
      try {
        if (user.providerData.isNotEmpty) {
          provider = user.providerData.first.providerId;
        }
      } catch (_) {}

      final now = DateTime.now().toIso8601String();
      String createdAt = now;
      try {
        if (user.metadata.creationTime != null) {
          createdAt = user.metadata.creationTime!.toIso8601String();
        }
      } catch (_) {}

      String? email;
      try {
        email = user.email;
      } catch (_) {}

      String? displayName;
      try {
        displayName = user.displayName;
      } catch (_) {}

      String? photoUrl;
      try {
        photoUrl = user.photoURL;
      } catch (_) {}

      bool emailVerified = false;
      try {
        emailVerified = user.emailVerified;
      } catch (_) {}

      // 1. Fetch remote user document to prevent overwriting admin-granted Pro status
      final userDocRef = firestore.collection('users').doc(user.uid);
      DocumentSnapshot<Map<String, dynamic>>? existingDoc;
      try {
        existingDoc = await userDocRef.get();
      } catch (e) {
        debugPrint('[FirebaseAuthService] fetch existing user doc notice: $e');
      }

      final bool remoteExists = existingDoc?.exists ?? false;
      final remoteData = existingDoc?.data();

      // PRO ENTITLEMENT PERSISTENCE & CONTAGION PREVENTION:
      // If remote user document exists and specifies Pro (checking isPremium, is_premium, isPro, pro), it is the authoritative source of truth.
      // Super admin accounts automatically retain Pro entitlement.
      // If it's a new registration or converting guest, inherit local device pro status.
      final bool remoteHasIsPremium =
          remoteExists &&
          remoteData != null &&
          (remoteData.containsKey('isPremium') ||
              remoteData.containsKey('is_premium') ||
              remoteData.containsKey('isPro') ||
              remoteData.containsKey('pro'));
      final bool remoteIsPremium =
          remoteHasIsPremium &&
          ((remoteData['isPremium'] == true) ||
              (remoteData['is_premium'] == true) ||
              (remoteData['isPro'] == true) ||
              (remoteData['pro'] == true));
      // Pro is resolved strictly per uid. A device-level flag from another account
      // must never transfer Pro to this account (A2).
      final bool localScopedPro = PreferencesService.instance.isProUser(
        uid: user.uid,
      );

      final bool effectiveIsPremium = remoteIsPremium || localScopedPro;

      await PreferencesService.instance.setProUser(
        effectiveIsPremium,
        uid: user.uid,
      );

      // CHECKLIST SEEDING & CLEARING CLOUD SYNCHRONIZATION:
      final remoteHasSeededChecklist =
          remoteData?['hasSeededChecklist'] as bool?;
      final remoteHasClearedChecklist =
          remoteData?['hasClearedChecklist'] as bool?;
      if (remoteHasSeededChecklist != null) {
        await PreferencesService.instance.setSeededChecklist(
          remoteHasSeededChecklist,
          uid: user.uid,
        );
      }
      if (remoteHasClearedChecklist != null) {
        await PreferencesService.instance.setClearedChecklist(
          remoteHasClearedChecklist,
          uid: user.uid,
        );
      }
      if (remoteHasClearedChecklist == true) {
        try {
          await DatabaseHelper.instance.deleteDefaultSeedItems(user.uid);
        } catch (_) {}
      }

      // ADOPT GUEST DATA:
      // Automatically migrate offline/guest trips, expenses, and documents to the logged-in user
      try {
        await DatabaseHelper.instance.migrateGuestDataToUser(user.uid);
      } catch (e) {
        debugPrint('[FirebaseAuthService] migrateGuestDataToUser notice: $e');
      }

      // AUTO-DETECT COUNTRY & DEFAULT CURRENCY (Phase 2):
      final remoteCountryCode = remoteData?['countryCode'] as String?;
      final remoteCountryName = remoteData?['countryName'] as String?;
      final remoteCurrencyCode = remoteData?['currencyCode'] as String?;
      final hasManualCurrency = PreferencesService.instance
          .hasUserSelectedCurrency(uid: user.uid);

      String countryCode = remoteCountryCode ?? '';
      String countryName = remoteCountryName ?? '';
      String currencyCode = remoteCurrencyCode ?? '';

      if (hasManualCurrency) {
        currencyCode =
            PreferencesService.instance.getDefaultCurrency(uid: user.uid) ??
            (currencyCode.isNotEmpty ? currencyCode : 'USD');
      } else if (currencyCode.isEmpty) {
        final detected = CountryDetector.detectCountry();
        countryCode = detected.code;
        countryName = detected.name;
        currencyCode = detected.defaultCurrency;
        await PreferencesService.instance.setDefaultCurrency(
          currencyCode,
          uid: user.uid,
        );
        await PreferencesService.instance.setCountryCode(
          countryCode,
          uid: user.uid,
        );
        await PreferencesService.instance.setCountryName(
          countryName,
          uid: user.uid,
        );
      } else {
        await PreferencesService.instance.setDefaultCurrency(
          currencyCode,
          uid: user.uid,
        );
        if (countryCode.isNotEmpty) {
          await PreferencesService.instance.setCountryCode(
            countryCode,
            uid: user.uid,
          );
        }
        if (countryName.isNotEmpty) {
          await PreferencesService.instance.setCountryName(
            countryName,
            uid: user.uid,
          );
        }
      }

      if (countryCode.isEmpty) {
        final detected = CountryDetector.detectCountry();
        countryCode = detected.code;
        countryName = detected.name;
      }

      // 15-DAY GRACE PERIOD DELETION & AUTO-RECOVERY CHECK
      final remoteDeletionStatus =
          remoteData?['deletionStatus'] as String? ?? 'none';
      final remoteScheduledDeletion =
          remoteData?['scheduledPermanentDeletionAt'] as String?;
      if (remoteDeletionStatus == 'pending_deletion') {
        DateTime? scheduledAt;
        if (remoteScheduledDeletion != null) {
          scheduledAt = DateTime.tryParse(remoteScheduledDeletion);
        }
        final nowUtc = DateTime.now().toUtc();
        if (scheduledAt != null && nowUtc.isAfter(scheduledAt)) {
          // 15 Days Expired: Permanently purge all user collections in Firestore
          try {
            final collections = [
              'trips',
              'expenses',
              'checklist_items',
              'documents',
            ];
            for (final coll in collections) {
              final snap = await firestore
                  .collection(coll)
                  .where('user_id', isEqualTo: user.uid)
                  .get();
              for (final doc in snap.docs) {
                await doc.reference.delete();
              }
            }
          } catch (e) {
            debugPrint(
              '[FirebaseAuthService] Error purging expired user data: $e',
            );
          }
          await userDocRef.set({
            'deletionStatus': 'none',
            'deletionRequestedAt': null,
            'scheduledPermanentDeletionAt': null,
            'isPremium': false,
            'totalVaultStorageBytes': 0,
            'updatedAt': nowUtc.toIso8601String(),
          }, SetOptions(merge: true));
        } else {
          // Within 15 Days: Auto-recovery
          await userDocRef.set({
            'deletionStatus': 'none',
            'deletionRequestedAt': null,
            'scheduledPermanentDeletionAt': null,
            'updatedAt': nowUtc.toIso8601String(),
          }, SetOptions(merge: true));
          onAccountRestoredFromDeletion?.call(user.uid);
        }
      }

      // MODERATION & BAN STATUS (Phase 3):
      final banStatus = (remoteData?['banStatus'] as String?) ?? 'none';
      final banExpiresAt = remoteData?['banExpiresAt'] as String?;
      final banReason = remoteData?['banReason'] as String?;
      final restrictedFeatures =
          (remoteData?['restrictedFeatures'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];

      await PreferencesService.instance.setBanStatus(banStatus, uid: user.uid);
      await PreferencesService.instance.setBanExpiresAt(
        banExpiresAt,
        uid: user.uid,
      );
      await PreferencesService.instance.setBanReason(banReason, uid: user.uid);
      await PreferencesService.instance.setRestrictedFeatures(
        restrictedFeatures,
        uid: user.uid,
      );

      // VAULT SECURITY: the vault PIN is device-local only (salted hash in secure storage, C3).
      // It is never read from Firestore; legacy plaintext copies are deleted from the profile.
      final remoteVaultBiometric =
          remoteData?['vaultBiometricEnabled'] as bool?;
      if (remoteData != null &&
          (remoteData.containsKey('vaultPin') ||
              remoteData.containsKey('vaultPinUpdatedAt'))) {
        try {
          await userDocRef.update({
            'vaultPin': FieldValue.delete(),
            'vaultPinUpdatedAt': FieldValue.delete(),
          });
        } catch (e) {
          debugPrint(
            '[FirebaseAuthService] legacy vaultPin cleanup notice: $e',
          );
        }
      }

      if (remoteVaultBiometric != null) {
        await PreferencesService.instance.setVaultBiometricEnabled(
          remoteVaultBiometric,
          uid: user.uid,
        );
      } else {
        final localBio =
            PreferencesService.instance.isVaultBiometricEnabled(
              uid: user.uid,
            ) ||
            PreferencesService.instance.isVaultBiometricEnabled();
        if (localBio) {
          await PreferencesService.instance.setVaultBiometricEnabled(
            true,
            uid: user.uid,
          );
          await userDocRef.set({
            'vaultBiometricEnabled': true,
            'vaultBiometricUpdatedAt': now,
          }, SetOptions(merge: true));
        }
      }

      // WORLD TRAVEL MAP PERSISTENCE & RESTORE:
      // Perform bidirectional cloud sync and merge between local storage and Firestore users/{uid}
      try {
        await TravelMapService.instance.syncWithCloud(uid: user.uid);
      } catch (e) {
        debugPrint(
          '[FirebaseAuthService] Travel map sync in syncUserProfile notice: $e',
        );
      }

      // LEGAL CONSENT & DATA PRIVACY AGREEMENT RESTORATION:
      if (remoteExists &&
          remoteData != null &&
          remoteData['legalConsentAccepted'] == true) {
        final remoteVersion =
            remoteData['legalConsentVersion'] as String? ??
            PreferencesService.currentLegalConsentVersion;
        final remoteAnalytics =
            remoteData['legalAnalyticsConsent'] as bool? ?? false;
        await PreferencesService.instance.setLegalConsentAccepted(
          true,
          uid: user.uid,
          version: remoteVersion,
          analyticsConsent: remoteAnalytics,
        );
      }

      // MARKETING PUSH CONSENT (survives reinstall / device change): the profile record wins;
      // an opt-in ticked while signed out (sign-up consent screen) is recorded now. Skipped when
      // the fetch failed, so an offline launch never overwrites the record.
      final remoteMarketing = remoteData?['marketingNotificationsOptIn'];
      final localMarketing = PreferencesService.instance
          .isMarketingNotificationsOptIn();
      final recordLocalMarketingOptIn =
          remoteMarketing is! bool && existingDoc != null && localMarketing;
      if (remoteMarketing is bool && remoteMarketing != localMarketing) {
        await PreferencesService.instance.setMarketingNotificationsOptIn(
          remoteMarketing,
        );
        unawaited(PushNotificationService.instance.syncTopicSubscriptions());
      }

      final remoteCreatedAt = remoteExists && remoteData != null
          ? remoteData['createdAt']
          : null;
      final effectiveCreatedAt =
          (remoteCreatedAt is String && remoteCreatedAt.isNotEmpty)
          ? remoteCreatedAt
          : createdAt;

      // KVKK/GDPR: IP-derived location is written to the profile only with analytics consent
      // (restored above for returning users).
      final hasAnalyticsConsent = PreferencesService.instance
          .isAnalyticsConsentGiven(uid: user.uid);
      LiveLocationResult? liveLoc;
      if (hasAnalyticsConsent) {
        try {
          liveLoc = await LiveLocationService.instance.detectLiveLocation();
        } catch (_) {
          liveLoc = LiveLocationResult(
            countryCode: countryCode.isNotEmpty ? countryCode : 'US',
            countryName: countryName.isNotEmpty ? countryName : 'United States',
            source: 'system_locale',
          );
        }
      }

      // AVATAR & PHOTO URL RESOLUTION & SELF-HEALING PRESERVATION:
      // Remote Firestore document (if exists) is authoritative for custom in-app avatars (e.g. animal avatars or custom photos).
      // If Firestore doesn't have it, check local offline profile cache or dedicated user avatar preference.
      // Fall back to Firebase Auth / Google photoURL only for brand new profiles without any existing avatar.
      // Under NO circumstance should user.photoURL (which is null or default Google photo) overwrite an existing chosen avatar!
      final remotePhotoUrl =
          (remoteData?['photoUrl'] ?? remoteData?['photoURL']) as String?;
      String? resolvedPhotoUrl;

      if (remotePhotoUrl != null && remotePhotoUrl.trim().isNotEmpty) {
        resolvedPhotoUrl = remotePhotoUrl.trim();
      } else {
        // Check local cache if cloud was missing it or if offline selection occurred
        final cachedJson = PreferencesService.instance.getCachedUserProfile(
          user.uid,
        );
        if (cachedJson != null && cachedJson.isNotEmpty) {
          try {
            final cachedProfile = UserProfile.fromJson(
              cachedJson,
              fallbackUid: user.uid,
            );
            if (cachedProfile.photoUrl != null &&
                cachedProfile.photoUrl!.trim().isNotEmpty) {
              resolvedPhotoUrl = cachedProfile.photoUrl!.trim();
            }
          } catch (_) {}
        }
        // Also check dedicated avatar preference backup
        if (resolvedPhotoUrl == null || resolvedPhotoUrl.isEmpty) {
          final dedicatedAvatar = PreferencesService.instance.getUserAvatar(
            uid: user.uid,
          );
          if (dedicatedAvatar != null && dedicatedAvatar.trim().isNotEmpty) {
            resolvedPhotoUrl = dedicatedAvatar.trim();
          }
        }
        // Fall back to Auth photoURL only if no prior avatar exists and this is a brand new user
        if ((resolvedPhotoUrl == null || resolvedPhotoUrl.isEmpty) &&
            !remoteExists) {
          resolvedPhotoUrl = photoUrl;
        }
      }

      // If we resolved a valid photoUrl, ensure it is mirrored to dedicated storage for instant offline access
      if (resolvedPhotoUrl != null && resolvedPhotoUrl.isNotEmpty) {
        unawaited(
          PreferencesService.instance.setUserAvatar(
            resolvedPhotoUrl,
            uid: user.uid,
          ),
        );
      }

      // DISPLAY NAME RESOLUTION:
      // Preserve existing custom display name from Firestore if Auth user.displayName is null/empty
      final remoteDisplayName =
          (remoteData?['displayName'] ?? remoteData?['name']) as String?;
      final effectiveDisplayName =
          (remoteDisplayName != null && remoteDisplayName.trim().isNotEmpty)
          ? remoteDisplayName.trim()
          : (displayName != null && displayName.trim().isNotEmpty
                ? displayName.trim()
                : null);

      final activeTheme = PreferencesService.instance.getThemeMode().name;
      final activeLocale =
          PreferencesService.instance.getLocale()?.languageCode ?? 'tr';

      final updateFields = <String, dynamic>{
        'uid': user.uid,
        'email': email,
        'displayName': effectiveDisplayName,
        if (resolvedPhotoUrl != null && resolvedPhotoUrl.isNotEmpty)
          'photoUrl': resolvedPhotoUrl,
        'provider': provider,
        'emailVerified': emailVerified,
        'createdAt': effectiveCreatedAt,
        'lastLoginAt': now,
        'lastActiveAt': now,
        'lastInactivityWarningAt': null,
        'inactivityWarningCount': 0,
        'countryCode':
            (countryCode.isNotEmpty && countryCode != 'US') || liveLoc == null
            ? countryCode
            : (liveLoc.countryCode.isNotEmpty
                  ? liveLoc.countryCode
                  : countryCode),
        'countryName':
            (countryName.isNotEmpty && countryName != 'United States') ||
                liveLoc == null
            ? countryName
            : (liveLoc.countryName.isNotEmpty
                  ? liveLoc.countryName
                  : countryName),
        'currencyCode': currencyCode,
        if (liveLoc != null) ...{
          'liveCountryCode': liveLoc.countryCode,
          'liveCountryName': liveLoc.countryName,
          'liveCity': liveLoc.city,
          'liveLocationUpdatedAt': now,
        },
        'appThemeMode': activeTheme,
        'appLanguage': activeLocale,
        'banStatus': banStatus,
        'banExpiresAt': banExpiresAt,
        'banReason': banReason,
        'restrictedFeatures': restrictedFeatures,
        if (recordLocalMarketingOptIn) ...{
          'marketingNotificationsOptIn': true,
          'marketingConsentUpdatedAt': FieldValue.serverTimestamp(),
        },
        ...await appInfoFields(),
      };

      // Only update Pro fields on initial creation or when not elevating Pro status.
      // This protects against Firestore security rules self-upgrade rejection for normal users.
      if (!effectiveIsPremium || !remoteExists) {
        updateFields['isPremium'] = effectiveIsPremium;
        updateFields['is_premium'] = effectiveIsPremium;
        updateFields['isPro'] = effectiveIsPremium;
        updateFields['pro'] = effectiveIsPremium;
      }

      await userDocRef.set(updateFields, SetOptions(merge: true));

      // Ensure Vault AES-256 Key Escrow and multi-device key synchronization
      unawaited(
        SecurityService.instance.getOrCreateUserVaultKey(userId: user.uid),
      );

      return effectiveIsPremium;
    } catch (e) {
      debugPrint('[FirebaseAuthService] syncUserProfile notice: $e');
      return PreferencesService.instance.isProUser(uid: user.uid);
    }
  }

  @override
  Future<void> requestAccountDeletion(String uid) async {
    try {
      final firestore =
          _firestore ?? (_isFirebaseReady ? FirebaseFirestore.instance : null);
      if (firestore != null) {
        final nowUtc = DateTime.now().toUtc();
        final scheduledAt = nowUtc.add(const Duration(days: 15));
        await firestore.collection('users').doc(uid).set({
          'deletionStatus': 'pending_deletion',
          'deletionRequestedAt': nowUtc.toIso8601String(),
          'scheduledPermanentDeletionAt': scheduledAt.toIso8601String(),
          'updatedAt': nowUtc.toIso8601String(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[FirebaseAuthService] requestAccountDeletion error: $e');
      rethrow;
    }
  }

  /// Collections whose documents carry an owner field (`user_id` and/or `userId`).
  static const List<String> ownedCollections = [
    'trips',
    'expenses',
    'documents',
    'checklist_items',
    'itinerary_items',
    'travel_map',
    'settlements',
  ];

  /// Immediate, complete account deletion (v1.0, no Cloud Functions).
  ///
  /// Order matters (E2):
  /// 1. Re-authenticate (password or Google provider). Nothing is deleted if this fails.
  /// 2. Archive anonymous metrics, then delete every owned record: owned collections
  ///    (queried by both `user_id` and `userId`, incl. `documents/{id}/chunks`), vault keys,
  ///    usernames, friendships, notifications, sessions, feedback and Storage vault files.
  /// 3. Delete `users/{uid}`.
  /// 4. Delete the Firebase Auth user last.
  ///
  /// If any data deletion fails, the Auth user is NOT deleted and an
  /// [AccountDeletionException] is thrown so the user can retry (no orphaned data).
  /// Phase 3: deletion runs in the `deleteAccount` Cloud Function
  /// ([AppConstants.kServerFunctionsEnabled]); off = the client-side flow below (Spark).
  @visibleForTesting
  static bool serverDeletionEnabled = AppConstants.kServerFunctionsEnabled;

  @override
  Future<void> deleteAccountPermanently(String uid, {String? password}) async {
    if (serverDeletionEnabled) {
      return _deleteAccountOnServer(uid, password: password);
    }
    final firestore =
        _firestore ?? (_isFirebaseReady ? FirebaseFirestore.instance : null);
    final user = _auth?.currentUser;

    // 1. Re-authentication FIRST
    if (user != null) {
      await _reauthenticateForDeletion(user, password: password);
    }

    // 2a. Collect anonymized usage metrics before wiping
    int tripCount = 0;
    int countryCount = 0;
    int itemCount = 0;
    int expenseCount = 0;
    int accountAgeDays = 0;
    final bool isPro = PreferencesService.instance.isProUser(uid: uid);
    final locale =
        PreferencesService.instance.getLocale()?.languageCode ?? 'tr';

    try {
      final localTrips = await DatabaseHelper.instance.getTrips(userId: uid);
      tripCount = localTrips.length;
      final visitedCountries = <String>{};
      for (final t in localTrips) {
        if (t.countryCode != null && t.countryCode!.isNotEmpty) {
          visitedCountries.add(t.countryCode!);
        }
      }
      countryCount = visitedCountries.length;
      final localItems = await DatabaseHelper.instance.getChecklistItems(
        userId: uid,
      );
      itemCount = localItems.length;
      final localExpenses = await DatabaseHelper.instance.getExpenses(
        userId: uid,
      );
      expenseCount = localExpenses.length;
    } catch (_) {}

    try {
      if (user?.metadata.creationTime != null) {
        accountAgeDays = DateTime.now()
            .difference(user!.metadata.creationTime!)
            .inDays;
      }
    } catch (_) {}

    final failures = <String>[];

    if (firestore != null) {
      // 2b. Archive strictly anonymized metrics (best effort; never blocks deletion)
      try {
        await firestore.collection('deleted_accounts_archive').add({
          'tripCount': tripCount,
          'countryCount': countryCount,
          'itemCount': itemCount,
          'expenseCount': expenseCount,
          'isPro': isPro,
          'locale': locale,
          'accountAgeDays': accountAgeDays,
          'deletedAt': FieldValue.serverTimestamp(),
          'platform': Platform.operatingSystem,
        });
      } catch (e) {
        debugPrint(
          '[FirebaseAuthService] Failed to archive deleted account metrics: $e',
        );
      }

      // 2c. Purge all user-owned Firestore data
      await purgeUserFirestoreData(firestore, uid, failures);
    }

    // 2d. Purge Firebase Storage vault files (recursively)
    if (_isFirebaseReady) {
      try {
        await _deleteStorageFolder(FirebaseStorage.instance.ref('users/$uid'));
      } catch (e) {
        failures.add('storage: $e');
      }
    }

    // Local key material (Keystore) for this account
    try {
      await SecurityService.instance.deleteUserEscrowKey(uid);
    } catch (e) {
      debugPrint(
        '[FirebaseAuthService] Error deleting local/escrow vault key: $e',
      );
    }

    if (failures.isNotEmpty) {
      debugPrint(
        '[FirebaseAuthService] Account deletion incomplete: $failures',
      );
      throw AccountDeletionException('data_purge_incomplete', failures);
    }

    // 3. Profile document after all owned data is gone
    if (firestore != null) {
      try {
        await firestore.collection('users').doc(uid).delete();
      } catch (e) {
        throw AccountDeletionException('data_purge_incomplete', [
          'users/$uid: $e',
        ]);
      }
    }

    // 4. Firebase Auth user LAST
    if (user != null) {
      await user.delete();
    }
  }

  /// Server-side deletion: re-authenticate first (the function demands a fresh sign-in), then
  /// one call removes all Firestore/Storage data, shared-trip references and finally the Auth
  /// user. If the server could not finish, the Auth user still exists and the user can retry.
  Future<void> _deleteAccountOnServer(String uid, {String? password}) async {
    final user = currentUser;
    if (user != null) {
      await _reauthenticateForDeletion(user, password: password);
      await user.getIdToken(true); // carry the new auth_time
    }
    try {
      await ServerFunctions.call('deleteAccount', {
        'platform': Platform.operatingSystem,
      });
    } catch (e) {
      throw AccountDeletionException('data_purge_incomplete', [
        'server: ${ServerFunctions.reasonOf(e)}',
      ]);
    }
    try {
      await SecurityService.instance.deleteUserEscrowKey(uid);
    } catch (e) {
      debugPrint('[FirebaseAuthService] Error deleting local vault key: $e');
    }
  }

  @override
  Future<void> reauthenticate({String? password}) async {
    User? user;
    try {
      user = _firebaseAuth.currentUser;
    } catch (_) {}
    if (user == null) throw FirebaseAuthException(code: 'reauth-no-user');
    await _reauthenticateForDeletion(user, password: password);
  }

  /// Re-authenticates the current user before destructive operations.
  /// Email/password accounts need [password]; Google accounts use the provider flow.
  Future<void> _reauthenticateForDeletion(User user, {String? password}) async {
    final providers = user.providerData.map((p) => p.providerId).toSet();
    if (providers.contains('password')) {
      final email = user.email;
      if (password == null || password.isEmpty || email == null) {
        throw FirebaseAuthException(code: 'reauth-password-required');
      }
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
      return;
    }
    if (providers.contains('google.com')) {
      await user.reauthenticateWithProvider(GoogleAuthProvider());
      return;
    }
    // Unknown/anonymous provider: cannot prove recent login on the client.
    throw FirebaseAuthException(code: 'reauth-unsupported-provider');
  }

  /// Deletes every Firestore record owned by [uid]. Failures are collected in [failures].
  @visibleForTesting
  static Future<void> purgeUserFirestoreData(
    FirebaseFirestore firestore,
    String uid,
    List<String> failures,
  ) async {
    Future<void> guard(String label, Future<void> Function() action) async {
      try {
        await action();
      } catch (e) {
        failures.add('$label: $e');
      }
    }

    // Owned collections, queried by BOTH owner fields
    for (final coll in ownedCollections) {
      await guard(coll, () async {
        final refs = <String, DocumentReference<Map<String, dynamic>>>{};
        for (final field in const ['user_id', 'userId']) {
          final snap = await firestore
              .collection(coll)
              .where(field, isEqualTo: uid)
              .get();
          for (final d in snap.docs) {
            refs[d.id] = d.reference;
          }
        }
        for (final ref in refs.values) {
          if (coll == 'documents') {
            // Legacy plaintext chunk subcollection must go before its parent
            // (the chunks rule reads the parent's owner field).
            await _deleteQueryInBatches(firestore, ref.collection('chunks'));
          }
          await ref.delete();
        }
      });
    }

    await guard(
      'vault_keys',
      () => firestore.collection('vault_keys').doc(uid).delete(),
    );

    await guard(
      'usernames',
      () => _deleteQueryInBatches(
        firestore,
        firestore.collection('usernames').where('uid', isEqualTo: uid),
      ),
    );

    await guard(
      'friendships',
      () => _deleteQueryInBatches(
        firestore,
        firestore.collection('friendships').where('users', arrayContains: uid),
      ),
    );

    await guard(
      'notifications',
      () => _deleteQueryInBatches(
        firestore,
        firestore.collection('users').doc(uid).collection('notifications'),
      ),
    );

    await guard(
      'sessions',
      () => _deleteQueryInBatches(
        firestore,
        firestore.collection('users').doc(uid).collection('sessions'),
      ),
    );

    await guard(
      'user_feedback',
      () => _deleteQueryInBatches(
        firestore,
        firestore.collection('user_feedback').where('user_id', isEqualTo: uid),
      ),
    );
  }

  static Future<void> _deleteQueryInBatches(
    FirebaseFirestore firestore,
    Query<Map<String, dynamic>> query,
  ) async {
    final snap = await query.get();
    if (snap.docs.isEmpty) return;
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = firestore.batch();
      for (final d in snap.docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }

  static Future<void> _deleteStorageFolder(Reference folder) async {
    final listing = await folder.listAll();
    for (final item in listing.items) {
      await item.delete();
    }
    for (final prefix in listing.prefixes) {
      await _deleteStorageFolder(prefix);
    }
  }

  @override
  Future<void> updateLastActive(String uid) async {
    try {
      if (!_isFirebaseReady && _firestore == null) return;
      final firestore = _firestore ?? FirebaseFirestore.instance;
      final now = DateTime.now().toIso8601String();
      final updateData = <String, dynamic>{
        'lastActiveAt': now,
        'lastInactivityWarningAt': null,
        'inactivityWarningCount': 0,
        ...await appInfoFields(),
      };

      // KVKK/GDPR: IP-derived city/country only with the user's analytics consent.
      if (PreferencesService.instance.isAnalyticsConsentGiven(uid: uid)) {
        try {
          final liveLoc = await LiveLocationService.instance
              .detectLiveLocation();
          if (liveLoc.countryCode.isNotEmpty) {
            updateData['liveCountryCode'] = liveLoc.countryCode;
            updateData['liveCountryName'] = liveLoc.countryName;
            updateData['liveCity'] = liveLoc.city;
            updateData['liveLocationUpdatedAt'] = now;
          }
        } catch (_) {}
      }

      await firestore
          .collection('users')
          .doc(uid)
          .set(updateData, SetOptions(merge: true));
    } catch (_) {}
  }

  @override
  Future<void> recordSessionDuration(String uid, int seconds) async {
    try {
      await PreferencesService.instance.recordSession(seconds, uid: uid);
      if (!_isFirebaseReady && _firestore == null) return;
      // KVKK/GDPR: session telemetry and IP location reach Firestore only with analytics consent.
      if (!PreferencesService.instance.isAnalyticsConsentGiven(uid: uid)) {
        return;
      }
      final firestore = _firestore ?? FirebaseFirestore.instance;
      final now = DateTime.now().toIso8601String();
      final updateData = <String, dynamic>{
        'totalSessionSeconds': FieldValue.increment(seconds),
        'sessionCount': FieldValue.increment(1),
        'lastSessionSeconds': seconds,
        'lastActiveAt': now,
        'lastInactivityWarningAt': null,
        'inactivityWarningCount': 0,
      };

      try {
        final liveLoc = await LiveLocationService.instance.detectLiveLocation();
        if (liveLoc.countryCode.isNotEmpty) {
          updateData['liveCountryCode'] = liveLoc.countryCode;
          updateData['liveCountryName'] = liveLoc.countryName;
          updateData['liveCity'] = liveLoc.city;
          updateData['liveLocationUpdatedAt'] = now;
        }
      } catch (_) {}

      await firestore
          .collection('users')
          .doc(uid)
          .set(updateData, SetOptions(merge: true));
      try {
        await firestore.collection('users').doc(uid).collection('sessions').add(
          {
            'durationSeconds': seconds,
            'timestamp': FieldValue.serverTimestamp(),
            'createdAt': now,
          },
        );
      } catch (_) {}
    } catch (_) {}
  }

  @override
  Future<void> recordLegalConsent({
    required String uid,
    required String version,
    required bool analyticsConsent,
  }) async {
    try {
      if (!_isFirebaseReady && _firestore == null) return;
      final firestore = _firestore ?? FirebaseFirestore.instance;
      await firestore.collection('users').doc(uid).set({
        'legalConsentAccepted': true,
        'legalConsentVersion': version,
        'legalConsentDate': FieldValue.serverTimestamp(),
        'legalAnalyticsConsent': analyticsConsent,
        'legalConsentUpdatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FirebaseAuthService] recordLegalConsent notice: $e');
    }
  }
}

/// Global provider for [AuthService]
final authServiceProvider = Provider<AuthService>((ref) {
  return FirebaseAuthService();
});
