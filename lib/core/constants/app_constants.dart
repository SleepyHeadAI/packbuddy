/// Application-wide constants for PackBuddy
class AppConstants {
  static const String appName = 'PackBuddy';

  /// Phase 3 Cloud Functions backend (functions/): server-verified Play purchases, invite-code
  /// join, e-mailed vault PIN codes and server-side account deletion. Off by default (Spark plan,
  /// nothing deployed): every flow keeps its offline/client path. After the Blaze rollout
  /// (docs/deployment/blaze-rollout-checklist.md) build with `--dart-define=PB_SERVER_FUNCTIONS=true`.
  static const bool kServerFunctionsEnabled = bool.fromEnvironment(
    'PB_SERVER_FUNCTIONS',
  );

  /// Joining a trip by invite code goes through the `joinTripByInvite` Cloud Function: Firestore
  /// rules (B1) only let the owner change `collaborators`. Hidden until the backend is live.
  static const bool kInviteCodeJoinEnabled = kServerFunctionsEnabled;

  /// U8-A: short app link printed in the share cards' watermark (Trip Recap, map stories).
  static const String shareShortLink = 'packbuddy.app';
  static const String appPackage = 'com.sleepyhead.packbuddy';
  static const String appVersion = '1.0.0';

  // Database Constants
  static const String databaseName = 'packbuddy.db';
  static const int databaseVersion = 19;

  // SQLite Table Names
  static const String tableTrips = 'trips';
  static const String tableExpenses = 'expenses';
  static const String tableDocuments = 'documents';
  static const String tableChecklistItems = 'checklist_items';
  static const String tableSyncMetadata = 'sync_metadata';
  static const String tableTravelMap = 'travel_map';
  static const String tableItineraryItems = 'itinerary_items';
  static const String tableSettlements = 'settlements';

  // Default Values
  static const String defaultCurrency = 'USD';
  static const String defaultLocale = 'tr';
}
