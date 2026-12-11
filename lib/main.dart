import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'core/l10n/locale_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_typography.dart';
import 'core/theme/theme_provider.dart';
import 'core/services/currency_service.dart';
import 'core/services/preferences_service.dart';
import 'core/services/vault_pin_service.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_screen.dart';

import 'package:home_widget/home_widget.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import 'core/services/app_widget_service.dart';
import 'core/services/telemetry_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/push_notification_service.dart';
import 'features/auth/presentation/screens/email_verification_screen.dart';
import 'features/auth/presentation/screens/banned_screen.dart';
import 'features/auth/presentation/screens/legal_consent_screen.dart';
import 'features/auth/legal_consent_provider.dart';
import 'features/budget/domain/invite_link.dart';
import 'features/budget/presentation/controllers/trip_controller.dart';
import 'features/profile/domain/buddy_link.dart';
import 'features/profile/presentation/controllers/friends_controller.dart';
import 'features/auth/user_moderation_provider.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/dashboard/presentation/main_shell_scaffold.dart';
import 'features/onboarding/presentation/screens/onboarding_screen.dart';
import 'core/services/app_update_service.dart';
import 'core/constants/app_constants.dart';
import 'core/services/remote_config_service.dart';
import 'core/services/remote_content_service.dart';
import 'core/widgets/app_update_gate.dart';
import 'data/sync_engine/sync_engine.dart';
import 'features/vault/data/vault_preview_files.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppTypography.configureOfflineFonts();

  // Initialize Firebase with current platform options (must execute before preferences/currency services)
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('[Firebase] Initialization notice: $e');
  }

  // Crashlytics: collection off in debug, on in profile/release. Zero-PII: no setUserIdentifier or
  // logs; caught errors go through CrashReporter (error type + code, technical custom keys only).
  try {
    if (!kIsWeb && Firebase.apps.isNotEmpty) {
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
      FlutterError.onError = crashlytics.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };
    }
  } catch (e) {
    debugPrint('[Crashlytics] Setup notice: $e');
  }

  // #20 Firebase App Check: Play Integrity in release, debug provider otherwise.
  // Never blocks startup; failures are only logged. (Enforcement is switched on in the console.)
  try {
    if (Firebase.apps.isNotEmpty) {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kReleaseMode
            ? AndroidProvider.playIntegrity
            : AndroidProvider.debug,
      );
    }
  } catch (e) {
    debugPrint('[AppCheck] Activation notice: $e');
  }

  // Independent startup work runs concurrently so cold start waits for the slowest step only.
  // Remote Config: cached free-plan limits / update thresholds apply at once (built-in defaults
  // offline); a fresh fetch runs in the background and never delays startup.
  // PostHog starts opted out (EU Cloud, masked session replay); consent is applied below.
  // Exchange rates: cached values load now, a non-blocking refresh follows when online.
  await Future.wait([
    RemoteConfigService.instance.init(),
    _guarded(TelemetryService.instance.init),
    _guarded(initializeDateFormatting),
    _guarded(PreferencesService.init),
    _guarded(() async {
      await CurrencyService.init();
      unawaited(CurrencyService.syncRates());
    }),
    // U4-A: last verified airline / arrival content (bundled data otherwise); daily manifest check.
    _guarded(() async {
      await RemoteContentService.instance.loadCached();
      unawaited(RemoteContentService.instance.refreshIfDue());
    }),
  ]);

  try {
    // Load the signed-in user's hashed vault PIN (and migrate legacy plaintext) before UI starts.
    await VaultPinService.instance.ensureLoaded();
  } catch (_) {}
  try {
    // F3: PostHog starts opted out; opt in only if this user explicitly granted analytics consent.
    await TelemetryService.instance.applyConsent(
      PreferencesService.instance.isAnalyticsConsentGiven(),
    );
  } catch (_) {}

  // 120 FPS performance optimizations: boost image cache for smooth fling scrolling
  PaintingBinding.instance.imageCache.maximumSize = 1000;
  PaintingBinding.instance.imageCache.maximumSizeBytes =
      100 * 1024 * 1024; // 100 MB

  runApp(const ProviderScope(child: PackBuddyApp()));
}

/// Startup steps are best effort: a failing one must never block the others or the first frame.
Future<void> _guarded(Future<void> Function() step) async {
  try {
    await step();
  } catch (_) {}
}

class PackBuddyApp extends ConsumerStatefulWidget {
  const PackBuddyApp({super.key});

  @override
  ConsumerState<PackBuddyApp> createState() => _PackBuddyAppState();
}

class _PackBuddyAppState extends ConsumerState<PackBuddyApp>
    with WidgetsBindingObserver {
  DateTime? _sessionStartTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(VaultPreviewFiles.purge()); // leftovers of a killed process
    _sessionStartTime = DateTime.now();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Play in-app update (fail-open: never blocks offline or without Google Play).
      ref.read(appUpdateControllerProvider.notifier).check();
      try {
        final notifService = ref.read(notificationServiceProvider);
        notifService.initialize();
        notifService.requestPermissions();
        PushNotificationService.instance.initialize();
      } catch (e) {
        debugPrint('[PackBuddyApp] notification service warmup notice: $e');
      }

      // Check for cold-start launch via home screen widget tap
      try {
        HomeWidget.initiallyLaunchedFromHomeWidget().then((Uri? uri) {
          if (uri != null) {
            AppWidgetService.handleWidgetUri(uri, ref);
          }
        });
        // Listen for warm clicks from home screen widget while app is alive
        HomeWidget.widgetClicked.listen((Uri? uri) {
          if (uri != null) {
            AppWidgetService.handleWidgetUri(uri, ref);
          }
        });
      } catch (e) {
        debugPrint('[PackBuddyApp] HomeWidget deep link listener notice: $e');
      }

      // Cold start from a buddy / invite link: the engine passes the full URI as the initial route.
      _queueDeepLink(
        WidgetsBinding.instance.platformDispatcher.defaultRouteName,
      );
    });
  }

  /// Hands a buddy link's username or a trip invite code (U8-A) to the signed-in shell;
  /// false when [link] is neither.
  bool _queueDeepLink(String link) {
    final handle = BuddyLink.parseHandle(link);
    if (handle != null) {
      ref.read(pendingBuddyHandleProvider.notifier).state = handle;
      return true;
    }
    final code = InviteLink.parseCode(link);
    if (code == null) return false;
    // Joining needs the invite backend; before its rollout the link is consumed and ignored.
    if (AppConstants.kInviteCodeJoinEnabled) {
      ref.read(pendingInviteCodeProvider.notifier).state = code;
    }
    return true;
  }

  /// Warm start: consume deep links before the Navigator tries to push them as named routes.
  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    return _queueDeepLink(routeInformation.uri.toString());
  }

  @override
  void dispose() {
    _recordActiveSession();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _recordActiveSession() {
    if (!mounted) return;
    if (_sessionStartTime != null) {
      final elapsed = DateTime.now().difference(_sessionStartTime!).inSeconds;
      _sessionStartTime = null;
      if (elapsed >= 2) {
        try {
          final user = ref.read(authUserProvider);
          if (user != null) {
            ref
                .read(authServiceProvider)
                .recordSessionDuration(user.uid, elapsed)
                .catchError((_) {});
          }
        } catch (_) {}
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Back from any external viewer: no decrypted preview stays on disk.
      unawaited(VaultPreviewFiles.purge());
      _sessionStartTime = DateTime.now();
      final user = ref.read(authUserProvider);
      final isVerified = ref.read(isEmailVerifiedProvider);
      final isPassword = ref.read(authControllerProvider).isPasswordProvider;
      if (user != null) {
        ref
            .read(authServiceProvider)
            .updateLastActive(user.uid)
            .catchError((_) {});
        PushNotificationService.instance
            .syncUserFcmToken(user.uid)
            .catchError((_) {});
        if (isVerified || !isPassword) {
          ref
              .read(syncEngineProvider.notifier)
              .performSync()
              .catchError((_) {});
        }
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      if (state != AppLifecycleState.inactive) {
        unawaited(VaultPreviewFiles.purge(keepOpened: true));
      }
      _recordActiveSession();
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeLocale = ref.watch(localeProvider);
    final activeThemeMode = ref.watch(themeModeProvider);

    // Session replay root; it records only while TelemetryService allows it.
    return PostHogWidget(
      child: MaterialApp(
        navigatorKey: AppWidgetService.navigatorKey,
        title: 'PackBuddy',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: activeThemeMode,
        locale: activeLocale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [
          PosthogObserver(
            nameExtractor: TelemetryService.instance.routeScreenName,
            // Named sheets (paywall, emergency guide, budget) count as screens too.
            routeFilter: (route) =>
                route is PageRoute || route?.settings.name != null,
          ),
        ],
        // App-wide system bar styling: status bar icons + Android navigation bar
        // follow the active theme. Screens with an AppBar still override the
        // status bar region via AppBarTheme.systemOverlayStyle (same values).
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.systemOverlayStyleFor(Theme.of(context).brightness),
          child: AppUpdateGate(child: child ?? const SizedBox.shrink()),
        ),
        home: const AuthWallGate(),
      ),
    );
  }
}

/// Notifier managing onboarding tour completion state
class OnboardingCompletedNotifier extends StateNotifier<bool> {
  OnboardingCompletedNotifier()
    : super(PreferencesService.instance.isOnboardingCompleted());

  Future<void> complete() async {
    await PreferencesService.instance.setOnboardingCompleted(true);
    state = true;
  }
}

/// Provider exposing whether user has completed or skipped the first-time onboarding tour
final onboardingCompletedProvider =
    StateNotifierProvider<OnboardingCompletedNotifier, bool>((ref) {
      return OnboardingCompletedNotifier();
    });

/// Authentication Wall Gate (Zorunlu Giriş & E-posta Doğrulama Duvarı)
/// - If first install & unauthenticated: [OnboardingScreen] interactive tour
/// - If unauthenticated: strictly [AuthScreen]
/// - If user is banned: strictly [BannedScreen]
/// - If user != null BUT emailVerified == false (password provider): strictly [EmailVerificationScreen]
/// - If user != null AND emailVerified == true: [DashboardScreen]
class AuthWallGate extends ConsumerWidget {
  const AuthWallGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider);
    final moderation = ref.watch(userModerationProvider);
    final onboardingCompleted = ref.watch(onboardingCompletedProvider);
    final hasAcceptedLegalConsent = ref.watch(legalConsentProvider);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: _buildGatedScreen(
        user,
        moderation,
        onboardingCompleted,
        hasAcceptedLegalConsent,
        ref,
      ),
    );
  }

  Widget _buildGatedScreen(
    User? user,
    UserModerationState moderation,
    bool onboardingCompleted,
    bool hasAcceptedLegalConsent,
    WidgetRef ref,
  ) {
    // 1. First-time app open: show interactive onboarding walkthrough before login
    if (!onboardingCompleted && user == null) {
      return OnboardingScreen(
        key: const ValueKey('first_time_onboarding_tour'),
        onCompleted: () {
          ref.read(onboardingCompletedProvider.notifier).complete();
        },
      );
    }

    // 2. Unauthenticated -> strictly AuthScreen
    if (user == null) {
      return const AuthScreen(key: ValueKey('unauthenticated_auth_wall'));
    }

    // 3. Real-Time Ban Enforcement -> strictly BannedScreen
    if (moderation.isCurrentlyBanned) {
      return BannedScreen(
        key: const ValueKey('banned_lock_screen'),
        moderation: moderation,
      );
    }

    // 4. Check provider (password vs social OAuth like Google)
    final isPasswordProvider =
        user.providerData.isEmpty ||
        user.providerData.any((p) => p.providerId == 'password');

    // 5. Unverified email for password accounts -> strictly EmailVerificationScreen
    if (!user.emailVerified && isPasswordProvider) {
      return const EmailVerificationScreen(
        key: ValueKey('email_verification_wall'),
      );
    }

    // 6. Mandatory Legal Consent & Data Protection Wall (Zorunlu Sözleşme ve Açık Rıza Duvarı)
    // Users cannot enter the dashboard or use any feature without accepting terms.
    if (!hasAcceptedLegalConsent) {
      return const LegalConsentScreen(
        key: ValueKey('mandatory_legal_consent_wall'),
        isMandatoryGate: true,
      );
    }

    // 7. Fully authenticated, verified, and legally consented -> Main Navigation Shell
    return const MainShellScaffold(key: ValueKey('authenticated_shell'));
  }
}
