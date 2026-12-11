import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show RouteSettings;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

/// Representation of an analytics event recorded in-memory for testing and debugging
class TelemetryEventRecord {
  final String name;
  final Map<String, Object>? properties;
  final DateTime timestamp;

  const TelemetryEventRecord({
    required this.name,
    this.properties,
    required this.timestamp,
  });

  @override
  String toString() => 'TelemetryEventRecord($name, $properties, $timestamp)';
}

/// Standard PostHog screen names. The web admin panel shows them in Turkish
/// (`admin-panel/src/lib/eventLabels.ts`), so add new keys there too.
abstract final class AppScreens {
  static const home = 'home';
  static const trips = 'trips';
  static const tripDetail = 'trip_detail';
  static const packingList = 'packing_list';
  static const budget = 'budget';
  static const vault = 'vault';
  static const map = 'map';
  static const travelBuddy = 'travel_buddy';
  static const emergencyGuide = 'emergency_guide';
  static const tripRecap = 'trip_recap';
  static const paywall = 'paywall';
  static const settings = 'settings';

  // Secondary screens.
  static const tripComparison = 'trip_comparison';
  static const itinerary = 'itinerary';
  static const documentViewer = 'document_viewer';
  static const globalSearch = 'global_search';
  static const syncStatus = 'sync_status';
  static const profile = 'profile';
  static const friendProfile = 'friend_profile';
  static const buddyQrScanner = 'buddy_qr_scanner';
  static const help = 'help';
  static const legalConsent = 'legal_consent';
  static const onboardingReplay = 'onboarding_replay';

  /// Bottom navigation tabs of `MainShellScaffold`, in index order.
  static const tabs = [home, map, packingList, vault, settings];
}

/// Centralized, resilient Telemetry & Analytics Service wrapping PostHog (EU Cloud).
///
/// Wraps all native platform calls in try/catch guards so unit/widget tests and
/// offline mode never encounter unhandled PlatformExceptions or crashes.
class TelemetryService {
  TelemetryService._();
  static final TelemetryService instance = TelemetryService._();

  static const String posthogApiKey = String.fromEnvironment(
    'POSTHOG_API_KEY',
    defaultValue: '',
  );
  static const int posthogProjectId = int.fromEnvironment(
    'POSTHOG_PROJECT_ID',
    defaultValue: 0,
  );
  static const String posthogHost = String.fromEnvironment(
    'POSTHOG_HOST',
    defaultValue: 'https://eu.i.posthog.com',
  );

  /// In-memory history of events for verification in unit/widget test environments
  final List<TelemetryEventRecord> testHistory = [];
  bool recordHistory = true;

  /// Clears in-memory test history
  void clearTestHistory() => testHistory.clear();

  /// Initializes PostHog SDK programmatically with EU Cloud, Session Replay & PII text masking
  Future<void> init() async {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    final effectiveApiKey = posthogApiKey.isNotEmpty
        ? posthogApiKey
        : 'phc_zJWTksx4JFN95rKAsfPxR9fUeQLFyM9ArCb9ZUkVjLeK';

    if (effectiveApiKey.isEmpty) {
      debugPrint(
        '[TelemetryService] POSTHOG_API_KEY is not configured. Running in secure offline mode.',
      );
      return;
    }
    try {
      final config = PostHogConfig(effectiveApiKey);
      config.host = posthogHost;
      config.captureApplicationLifecycleEvents = true;
      // F3: nothing is sent until the user explicitly grants analytics consent; session
      // replay then runs only with consent and outside sensitive screens (see _syncReplay).
      // All text and images stay masked, touches are not captured.
      config.sessionReplay = true;
      config.sessionReplayConfig.maskAllTexts = true;
      config.sessionReplayConfig.maskAllImages = true;
      config.sessionReplayConfig.captureTouches = false;
      config.optOut = true;
      await Posthog().setup(config);
    } catch (e) {
      debugPrint('[TelemetryService] Initialization notice: $e');
    }
  }

  /// Whether the user has explicitly granted analytics consent in this session.
  bool _consentGranted = false;
  bool get isConsentGranted => _consentGranted;

  /// Opts PostHog in only after explicit analytics consent; opts out otherwise.
  /// The consent flag is applied immediately; the native SDK call runs in the background
  /// so UI flows (e.g. the consent screen) never block on the platform channel.
  Future<void> applyConsent(bool granted) async {
    _consentGranted = granted;
    _record(granted ? '\$opt_in' : '\$opt_out', null);
    unawaited(_applyNativeConsent(granted));
  }

  Future<void> _applyNativeConsent(bool granted) async {
    try {
      if (granted) {
        await Posthog().optIn();
      } else {
        await Posthog().optOut();
      }
    } catch (e) {
      debugPrint('[TelemetryService] applyConsent notice: $e');
    }
    // optIn may restart replay by itself (even on a vault screen): re-assert our state.
    _syncReplay(force: true);
  }

  /// Number of mounted sensitive screens (vault, documents, PIN entry).
  int _sensitiveScreens = 0;
  bool _replayRunning = false;

  /// Whether session replay should be recording right now.
  bool get isReplayAllowed => _consentGranted && _sensitiveScreens == 0;

  /// Stops session replay while a sensitive screen is visible (see ReplayPrivacyGuard).
  void pauseReplay() {
    _sensitiveScreens++;
    _syncReplay();
  }

  /// Resumes session replay once the last sensitive screen is gone.
  void resumeReplay() {
    if (_sensitiveScreens > 0) _sensitiveScreens--;
    _syncReplay();
  }

  /// Fire-and-forget platform call: never awaited on the UI path.
  void _syncReplay({bool force = false}) {
    final allowed = isReplayAllowed;
    if (!force && allowed == _replayRunning) return;
    _replayRunning = allowed;
    unawaited(
      (allowed
              ? Posthog().startSessionRecording()
              : Posthog().stopSessionRecording())
          .catchError(
            (Object e) => debugPrint('[TelemetryService] replay: $e'),
          ),
    );
  }

  /// Tab open in the bottom navigation; reported for the root route ('/') so PostHog
  /// no longer lumps every tab under "root ('/')". Null while the shell is not mounted.
  String? currentTab;
  String? _lastScreen;

  /// [PosthogObserver] name extractor: the root route reports the open tab. Returns
  /// null (nothing is sent) without analytics consent or when the screen is unchanged.
  String? routeScreenName(RouteSettings settings) {
    final name = settings.name == '/' ? currentTab : settings.name;
    return _claimScreen(name) ? name : null;
  }

  /// Reports a bottom-tab switch; re-selecting the open tab sends nothing.
  void logTab(String tab) {
    currentTab = tab;
    if (_claimScreen(tab)) unawaited(logScreen(tab));
  }

  bool _claimScreen(String? name) {
    if (!_consentGranted || name == null || name == _lastScreen) return false;
    _lastScreen = name;
    return true;
  }

  void _record(String name, Map<String, Object>? properties) {
    if (recordHistory) {
      testHistory.add(
        TelemetryEventRecord(
          name: name,
          properties: properties != null ? Map.unmodifiable(properties) : null,
          timestamp: DateTime.now(),
        ),
      );
      if (testHistory.length > 200) {
        testHistory.removeAt(0);
      }
    }
  }

  /// Identifies the user in PostHog by uid only. No PII (e-mail, name) is ever sent (F3).
  Future<void> identifyUser({
    required String uid,
    required bool isPro,
    int? totalStorageBytes,
    String? locale,
  }) async {
    final userProps = <String, Object>{
      'is_pro': isPro,
      'project_id': posthogProjectId,
      'total_storage_bytes': totalStorageBytes ?? 0,
      if (locale != null && locale.isNotEmpty) 'locale': locale,
    };

    _record('\$identify', {'user_id': uid, ...userProps});

    try {
      await Posthog().identify(userId: uid, userProperties: userProps);
    } catch (e) {
      debugPrint('[TelemetryService] identifyUser error: $e');
    }
  }

  /// Resets user identity on logout to ensure sessions and events are isolated
  Future<void> resetUser() async {
    _record('\$reset', null);
    try {
      await Posthog().reset();
    } catch (e) {
      debugPrint('[TelemetryService] resetUser error: $e');
    }
  }

  /// Logs a manual screen view event
  Future<void> logScreen(
    String screenName, {
    Map<String, Object>? properties,
  }) async {
    _record('\$screen', {'screen_name': screenName, ...?properties});
    try {
      await Posthog().screen(screenName: screenName, properties: properties);
    } catch (e) {
      debugPrint('[TelemetryService] logScreen error: $e');
    }
  }

  /// Captures when a user creates a new trip
  Future<void> logTripCreated({
    required String destination,
    required String transportMode,
    required double budget,
    required String currency,
  }) async {
    final props = <String, Object>{
      'destination': destination,
      'transport_mode': transportMode,
      'budget': budget,
      'currency': currency,
    };
    _record('trip_created', props);

    try {
      await Posthog().capture(eventName: 'trip_created', properties: props);
    } catch (e) {
      debugPrint('[TelemetryService] logTripCreated error: $e');
    }
  }

  /// Captures when a user records a trip expense
  Future<void> logExpenseLogged({
    required String category,
    required double amount,
    required String currency,
  }) async {
    final props = <String, Object>{
      'category': category,
      'amount': amount,
      'currency': currency,
    };
    _record('expense_logged', props);

    try {
      await Posthog().capture(eventName: 'expense_logged', properties: props);
    } catch (e) {
      debugPrint('[TelemetryService] logExpenseLogged error: $e');
    }
  }

  /// Captures packing checklist actions (add, toggle, bulk pack, template import)
  Future<void> logChecklistAction({
    required String action,
    String? category,
    int? itemCount,
  }) async {
    final props = <String, Object>{
      'action': action,
      if (category != null && category.isNotEmpty) 'category': category,
      if (itemCount != null && itemCount >= 0) 'item_count': itemCount,
    };
    _record('checklist_action', props);

    try {
      await Posthog().capture(eventName: 'checklist_action', properties: props);
    } catch (e) {
      debugPrint('[TelemetryService] logChecklistAction error: $e');
    }
  }

  /// Captures document uploads to the Vault with metering properties
  Future<void> logDocumentUploaded({
    required String category,
    required int fileSizeBytes,
    required String fileExtension,
  }) async {
    final props = <String, Object>{
      'category': category,
      'file_size_bytes': fileSizeBytes,
      'file_extension': fileExtension,
    };
    _record('document_uploaded', props);

    try {
      await Posthog().capture(
        eventName: 'document_uploaded',
        properties: props,
      );
    } catch (e) {
      debugPrint('[TelemetryService] logDocumentUploaded error: $e');
    }
  }

  /// Entry point of the paywall opened last (`trigger_source`, `feature_key`). Attached to the
  /// purchase events it leads to, so the admin funnel can be split per entry point (K8).
  Map<String, Object> _paywallContext = const {
    'trigger_source': 'unknown',
    'feature_key': 'none',
    'paywall_variant': 'annual_default',
  };

  /// Captures paywall impression events with optional contextual highlight
  Future<void> logPaywallViewed({
    required String triggerSource,
    String? highlightFeature,
    String variant = 'annual_default',
  }) async {
    // `paywall_variant` (Remote Config A/B arm) rides on every later paywall / purchase event.
    _paywallContext = {
      'trigger_source': triggerSource,
      'feature_key': highlightFeature ?? 'none',
      'paywall_variant': variant,
    };
    final props = <String, Object>{
      ..._paywallContext,
      'highlight_feature': ?highlightFeature,
    };
    _record('paywall_viewed', props);

    try {
      await Posthog().capture(eventName: 'paywall_viewed', properties: props);
    } catch (e) {
      debugPrint('[TelemetryService] logPaywallViewed error: $e');
    }
  }

  /// Captures when a user hits a Pro feature limit or locked capability
  Future<void> logProGateHit({
    required String featureKey,
    String? context,
  }) async {
    final props = <String, Object>{
      'feature_key': featureKey,
      'context': ?context,
    };
    _record('pro_gate_hit', props);

    try {
      await Posthog().capture(eventName: 'pro_gate_hit', properties: props);
    } catch (e) {
      debugPrint('[TelemetryService] logProGateHit error: $e');
    }
  }

  /// Captures when user starts checkout / purchase flow
  Future<void> logPurchaseStarted({
    required String productId,
    required String plan,
    bool trial = false,
  }) async {
    final props = <String, Object>{
      ..._paywallContext,
      'product_id': productId,
      'plan': plan,
      'trial': trial,
    };
    _record('purchase_started', props);

    try {
      await Posthog().capture(eventName: 'purchase_started', properties: props);
    } catch (e) {
      debugPrint('[TelemetryService] logPurchaseStarted error: $e');
    }
  }

  /// Captures successful subscription completion
  Future<void> logPurchaseCompleted({
    required String productId,
    required String plan,
    String? purchaseId,
  }) async {
    final props = <String, Object>{
      ..._paywallContext,
      'product_id': productId,
      'plan': plan,
      'purchase_id': ?purchaseId,
    };
    _record('purchase_completed', props);

    try {
      await Posthog().capture(
        eventName: 'purchase_completed',
        properties: props,
      );
    } catch (e) {
      debugPrint('[TelemetryService] logPurchaseCompleted error: $e');
    }
  }

  /// The paywall was closed without a purchase or restore (K8).
  Future<void> logPaywallDismissed() => _logPaywallOutcome('paywall_dismissed');

  /// A started purchase failed; [reason] is a technical code (`store_error`, `billing_error` …).
  Future<void> logPurchaseFailed({required String reason}) =>
      _logPaywallOutcome('purchase_failed', {'reason': reason});

  /// The user backed out of the store's purchase dialog.
  Future<void> logPurchaseCancelled() =>
      _logPaywallOutcome('purchase_cancelled');

  /// Sent only with analytics consent, with the open paywall's entry point.
  Future<void> _logPaywallOutcome(
    String name, [
    Map<String, Object> extra = const {},
  ]) async {
    final props = <String, Object>{..._paywallContext, ...extra};
    _record(name, props);
    if (!_consentGranted) return;
    try {
      await Posthog().capture(eventName: name, properties: props);
    } catch (e) {
      debugPrint('[TelemetryService] $name error: $e');
    }
  }

  /// Captures restored subscription
  Future<void> logPurchaseRestored({required String source}) async {
    final props = <String, Object>{'source': source};
    _record('purchase_restored', props);

    try {
      await Posthog().capture(
        eventName: 'purchase_restored',
        properties: props,
      );
    } catch (e) {
      debugPrint('[TelemetryService] logPurchaseRestored error: $e');
    }
  }

  /// Captures Pro subscription status transitions
  Future<void> logProStatusChanged({
    required bool isPro,
    required String source,
  }) async {
    final props = <String, Object>{'is_pro': isPro, 'source': source};
    _record('pro_status_changed', props);

    try {
      await Posthog().capture(
        eventName: 'pro_status_changed',
        properties: props,
      );
    } catch (e) {
      debugPrint('[TelemetryService] logProStatusChanged error: $e');
    }
  }

  /// Captures when user starts the onboarding experience
  Future<void> logOnboardingStarted() async {
    _record('onboarding_started', null);
    try {
      await Posthog().capture(eventName: 'onboarding_started');
    } catch (e) {
      debugPrint('[TelemetryService] logOnboardingStarted error: $e');
    }
  }

  /// Captures each individual step viewed in the onboarding walkthrough
  Future<void> logOnboardingStepViewed({
    required int stepIndex,
    required String stepTitle,
  }) async {
    final props = <String, Object>{
      'step_index': stepIndex,
      'step_title': stepTitle,
    };
    _record('onboarding_step_viewed', props);
    try {
      await Posthog().capture(
        eventName: 'onboarding_step_viewed',
        properties: props,
      );
    } catch (e) {
      debugPrint('[TelemetryService] logOnboardingStepViewed error: $e');
    }
  }

  /// Captures when user completes the onboarding tour
  Future<void> logOnboardingCompleted() async {
    _record('onboarding_completed', null);
    try {
      await Posthog().capture(eventName: 'onboarding_completed');
    } catch (e) {
      debugPrint('[TelemetryService] logOnboardingCompleted error: $e');
    }
  }

  /// Captures user preference changes (theme, language, currency)
  Future<void> logPreferenceChanged({
    required String setting,
    required String value,
  }) async {
    final props = <String, Object>{'setting': setting, 'value': value};
    _record('preference_changed', props);

    try {
      await Posthog().capture(
        eventName: 'preference_changed',
        properties: props,
      );
    } catch (e) {
      debugPrint('[TelemetryService] logPreferenceChanged error: $e');
    }
  }
}

/// Riverpod Provider exposing the TelemetryService
final telemetryServiceProvider = Provider<TelemetryService>((ref) {
  return TelemetryService.instance;
});
