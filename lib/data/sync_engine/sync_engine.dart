import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../local_db/database_helper.dart';
import 'sync_merge.dart';
import '../../core/constants/app_constants.dart';
import '../../features/budget/domain/trip.dart';
import '../../features/budget/domain/expense.dart';
import '../../features/budget/domain/settlement.dart';
import '../../features/itinerary/domain/itinerary_item.dart';
import '../../features/itinerary/presentation/controllers/itinerary_controller.dart';
import '../../features/vault/domain/document.dart';
import '../../features/checklist/domain/packing_item.dart';
import '../../features/checklist/domain/canonical_packing_catalog.dart';
import '../../core/l10n/app_l10n_lookup.dart';
import '../../core/services/admin_warning_delivery.dart';
import '../../core/services/crash_reporter.dart';
import '../../core/services/currency_service.dart';
import '../../core/services/preferences_service.dart';
import '../../core/services/broadcast_audience.dart';
import '../../core/services/security_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/pro_entitlement_service.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/settings/data/mock_revenuecat_service.dart';
import '../../features/vault/presentation/controllers/vault_controller.dart';
import '../../features/travel_map/data/travel_map_service.dart';
import '../../features/travel_map/presentation/controllers/travel_map_controller.dart';
import '../../features/budget/presentation/controllers/trip_controller.dart';
import '../../features/budget/presentation/controllers/expense_controller.dart';
import '../../features/checklist/presentation/controllers/checklist_controller.dart';
import '../../features/connectivity/domain/sync_log_entry.dart';

/// Sync Status enumeration for UI and State Management
enum SyncStatus { idle, syncing, upToDate, failed, noInternet }

/// State representation of the Sync Engine
class SyncState {
  final SyncStatus status;
  final DateTime? lastSyncTime;
  final String? errorMessage;
  final int syncedCount;

  /// #14: true when at least one vault file could not be uploaded because the cloud storage quota
  /// (Free 50 MB / Pro 5 GB) or the 10 MB single-file limit was reached. Document metadata is still
  /// synced; only the file upload is skipped. UI can surface an upgrade / free-space hint.
  final bool isCloudQuotaExceeded;

  /// Number of vault files whose upload was skipped for quota / size reasons in the last sync.
  final int quotaSkippedFiles;

  const SyncState({
    this.status = SyncStatus.idle,
    this.lastSyncTime,
    this.errorMessage,
    this.syncedCount = 0,
    this.isCloudQuotaExceeded = false,
    this.quotaSkippedFiles = 0,
  });

  SyncState copyWith({
    SyncStatus? status,
    DateTime? lastSyncTime,
    String? errorMessage,
    int? syncedCount,
    bool? isCloudQuotaExceeded,
    int? quotaSkippedFiles,
  }) {
    return SyncState(
      status: status ?? this.status,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      errorMessage: errorMessage,
      syncedCount: syncedCount ?? this.syncedCount,
      isCloudQuotaExceeded: isCloudQuotaExceeded ?? this.isCloudQuotaExceeded,
      quotaSkippedFiles: quotaSkippedFiles ?? this.quotaSkippedFiles,
    );
  }
}

/// Internal signal: a vault file upload was skipped for quota / size reasons (metadata still syncs).
/// Firestore traffic of the latest full sync (Sync v2: one owner query per collection, delta
/// reads past the last server stamp, field-level writes).
class SyncRunStats {
  int queries = 0;
  int docsRead = 0;
  int writes = 0;
  int conflicts = 0;
}

class _QuotaSkip implements Exception {
  const _QuotaSkip();
}

/// Two-Way Sync Engine implementing the offline-first synchronization algorithm with Delta Sync & Batching
class SyncEngine extends StateNotifier<SyncState> with WidgetsBindingObserver {
  /// Billing protection (#1): background heartbeat every 30 min, only while the app is in the foreground.
  static const Duration heartbeatInterval = Duration(minutes: 30);

  /// users/{uid}.lastActiveAt is written at most this often (#3).
  static const Duration lastActiveWriteInterval = Duration(hours: 1);

  /// Firestore `whereIn` accepts at most 30 values.
  static const int whereInChunkSize = 30;

  /// Latest users/{uid} snapshot from the live listener; reused by sync instead of an extra get() (#4).
  Map<String, dynamic>? _latestUserDocData;
  String? _latestUserDocUid;
  DateTime? _lastActiveWrittenAt;
  int? _lastReportedVaultBytes;
  bool _lifecycleObserverRegistered = false;

  final DatabaseHelper _dbHelper;
  final FirebaseFirestore? _firestoreInstance;
  final FirebaseAuth? _authInstance;
  final FirebaseStorage? _storageInstance;
  final Ref? ref;
  final void Function(bool isPro)? onProStatusSynced;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _userDocSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _broadcastSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  final Map<String, List<StreamSubscription>> _sharedTripSubscriptions = {};

  /// K2: most trips one write batch may touch (the task's upper bound was 15). A trip-scoped
  /// write costs two rule calls on its trip (exists() + get()), the ban check two on users/{uid},
  /// and a batch may make at most 20: 9 trips commit on the emulator, 10 are rejected. A rejected
  /// batch failed on every sync and retried forever (functions/test/sync_v2_rules.test.ts).
  static const maxTripsPerBatch = 9;

  /// K2: the open batch must commit before the next write (op cap or trip cap reached).
  @visibleForTesting
  static bool batchFull(int ops, int trips) =>
      ops >= 450 || trips >= maxTripsPerBatch;

  /// K7: shared trips that ended more than this long ago get no live listeners (5 per trip);
  /// the regular delta sync still updates them.
  static const liveListenWindow = Duration(days: 7);

  /// Trips open on screen (TripDetailScreen) stay live whatever their dates.
  final Set<String> _openTripIds = {};

  /// K7: ongoing, upcoming, or ended at most [liveListenWindow] before today (calendar days,
  /// so a DST switch does not move the boundary).
  @visibleForTesting
  static bool inLiveWindow(Trip trip, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final end = trip.endDate;
    return !DateTime(
      end.year,
      end.month,
      end.day,
    ).isBefore(DateTime(n.year, n.month, n.day - liveListenWindow.inDays));
  }

  /// Starts the live listeners of a shared [trip] inside the window (or open on screen) and
  /// stops them once it falls outside.
  void listenIfLive(Trip trip) {
    if (!trip.isCollaborative) return;
    if (_openTripIds.contains(trip.id) || inLiveWindow(trip)) {
      listenToSharedTrip(trip.id);
    } else {
      cancelSharedTripListener(trip.id);
    }
  }

  /// The user opened [trip]: keep it live while it is on screen.
  void openTrip(Trip trip) {
    _openTripIds.add(trip.id);
    listenIfLive(trip);
  }

  /// The user left [trip]: an old shared trip goes back to delta sync only.
  void closeTrip(Trip trip) {
    _openTripIds.remove(trip.id);
    listenIfLive(trip);
  }

  final Set<String> _leavingTripIds = {};
  Timer? _debounceTimer;
  Timer? _heartbeatTimer;
  Timer? _retryTimer;
  int _retryCount = 0;
  bool _wasOffline = false;

  SyncEngine({
    DatabaseHelper? dbHelper,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
    this.ref,
    this.onProStatusSynced,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _firestoreInstance = firestore,
       _authInstance = auth,
       _storageInstance = storage,
       super(const SyncState()) {
    _initConnectivityListener();
    _registerLifecycleObserver();
    _startPeriodicHeartbeat();
  }

  void _registerLifecycleObserver() {
    if (_isTestEnvironment) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _lifecycleObserverRegistered = true;
    } catch (_) {}
  }

  bool get _isAppInForeground {
    try {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      return lifecycle == null || lifecycle == AppLifecycleState.resumed;
    } catch (_) {
      return true;
    }
  }

  @override
  // ignore: avoid_renaming_method_parameters
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      _startPeriodicHeartbeat();
    } else {
      // Paused / hidden / detached: no background Firestore traffic.
      _heartbeatTimer?.cancel();
      _heartbeatTimer = null;
    }
  }

  bool get _isTestEnvironment {
    return Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains(
          'test',
        );
  }

  /// Automatically monitors device network connectivity and schedules sync ONLY on genuine offline-to-online reconnection
  void _initConnectivityListener() {
    if (_isTestEnvironment) return;
    try {
      _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
        (List<ConnectivityResult> results) {
          final isConnected = results.any((r) => r != ConnectivityResult.none);
          if (!isConnected) {
            _wasOffline = true;
            debugPrint(
              '[SyncEngine] Connectivity lost -> state set to noInternet',
            );
            if (mounted && state.status != SyncStatus.syncing) {
              state = state.copyWith(status: SyncStatus.noInternet);
            }
          } else {
            // Only trigger sync if we were previously offline (reconnection event)
            if (_wasOffline) {
              _wasOffline = false;
              debugPrint(
                '[SyncEngine] Connectivity restored from offline -> scheduling debounced auto-sync',
              );
              _scheduleDebouncedSync(delay: const Duration(milliseconds: 2000));
            }
          }
        },
        onError: (err) {
          debugPrint('[SyncEngine] Connectivity listener notice: $err');
        },
      );
    } catch (e) {
      debugPrint('[SyncEngine] Failed to initialize connectivity listener: $e');
    }
  }

  /// Debounces rapid network triggers or back-to-back writes
  void _scheduleDebouncedSync({
    Duration delay = const Duration(milliseconds: 1500),
  }) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(delay, () {
      if (mounted && !_isSyncing) {
        performSync();
      }
    });
  }

  /// Periodic silent heartbeat (every 30 minutes, foreground only) to pick up multi-device changes.
  void _startPeriodicHeartbeat() {
    if (_isTestEnvironment) return;
    _heartbeatTimer?.cancel();
    if (!_isAppInForeground) return;
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) {
      if (mounted &&
          _isAppInForeground &&
          !_isSyncing &&
          state.status != SyncStatus.syncing) {
        performSync();
      }
    });
  }

  /// Schedules exponential backoff retry upon sync errors (15s, 30s, 45s...)
  void _scheduleRetry() {
    if (_isTestEnvironment) return;
    _retryTimer?.cancel();
    if (_retryCount < 5) {
      _retryCount++;
      final delaySeconds = _retryCount * 15;
      debugPrint(
        '[SyncEngine] Scheduling automatic retry #$_retryCount in $delaySeconds seconds...',
      );
      _retryTimer = Timer(Duration(seconds: delaySeconds), () {
        if (mounted && !_isSyncing) {
          forceSync();
        }
      });
    }
  }

  /// Listens to real-time changes to the user's profile in Firestore (e.g., remote Admin Pro grants/revokes)
  void listenToUserDoc(String uid) {
    _userDocSubscription?.cancel();
    bool isFirebaseReady = false;
    try {
      isFirebaseReady = Firebase.apps.isNotEmpty;
    } catch (_) {}
    if (!isFirebaseReady && _firestoreInstance == null) return;
    final firestore = _firestoreInstance ?? FirebaseFirestore.instance;
    final sessionStart = DateTime.now();

    _userDocSubscription = firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(
          (snapshot) async {
            if (snapshot.exists && snapshot.data() != null) {
              final data = snapshot.data()!;
              _latestUserDocData = Map<String, dynamic>.from(data);
              _latestUserDocUid = uid;
              // A1: only react when a Pro entitlement field is actually present; a false remote
              // flag never revokes a store (Google Play) purchase.
              if (ProEntitlementService.hasRemoteProKey(data)) {
                final isPro = await ProEntitlementService.instance
                    .applyRemoteEntitlement(
                      remoteIsPro: ProEntitlementService.remoteProValue(data),
                      expiresAt: ProEntitlementService.remoteExpiresAt(data),
                      source: data['adminGrantedPro'] == true
                          ? 'admin_live_grant'
                          : 'firestore_live_sync',
                      uid: uid,
                    );
                onProStatusSynced?.call(isPro);
                final r = ref;
                if (r != null) {
                  r
                      .read(proSubscriptionProvider.notifier)
                      .setResolvedProStatus(isPro);
                }
              }
              if (data.containsKey('restrictedFeatures')) {
                final feats =
                    (data['restrictedFeatures'] as List<dynamic>?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    <String>[];
                PreferencesService.instance.setRestrictedFeatures(
                  feats,
                  uid: uid,
                );
              }
              if (data.containsKey('banStatus')) {
                PreferencesService.instance.setBanStatus(
                  (data['banStatus'] as String?) ?? 'none',
                  uid: uid,
                );
                PreferencesService.instance.setBanExpiresAt(
                  data['banExpiresAt'] as String?,
                  uid: uid,
                );
                PreferencesService.instance.setBanReason(
                  data['banReason'] as String?,
                  uid: uid,
                );
              }
              final warningMap = data['latestAdminWarning'];
              if (warningMap is Map) {
                await AdminWarningDelivery.handleLatest(
                  firestore: firestore,
                  uid: uid,
                  warning: warningMap,
                  cloudLastSeen:
                      (data['lastSeenAdminWarningAt'] as num?)?.toInt() ?? 0,
                  sessionStart: sessionStart,
                  notifications: () => ref?.read(notificationServiceProvider),
                );
              }
            }
          },
          onError: (err) {
            debugPrint('[SyncEngine] userDoc subscription error: $err');
          },
        );

    // Also start real-time listener for active broadcast announcements & marketing campaigns
    _listenToBroadcastAnnouncements(uid, firestore);
  }

  /// Start date of the user's next trip starting today or later (local DB), else null.
  Future<DateTime?> _nextTripStart(String uid) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final starts =
          (await _dbHelper.getTrips(userId: uid))
              .where((t) => !t.isDeleted)
              .map(
                (t) => DateTime(
                  t.startDate.year,
                  t.startDate.month,
                  t.startDate.day,
                ),
              )
              .where((d) => !d.isBefore(today))
              .toList()
            ..sort();
      return starts.firstOrNull;
    } catch (_) {
      return null;
    }
  }

  /// Listens to active broadcast campaigns & announcements with deduplication
  void _listenToBroadcastAnnouncements(
    String uid,
    FirebaseFirestore firestore,
  ) {
    _broadcastSubscription?.cancel();
    try {
      _broadcastSubscription = firestore
          .collection('broadcast_announcements')
          .where('active', isEqualTo: true)
          .snapshots()
          .listen(
            (snapshot) async {
              DateTime? nextTrip;
              var nextTripLoaded = false;
              for (final doc in snapshot.docs) {
                final data = doc.data();
                final bId = doc.id;
                final prefs = PreferencesService.instance;
                if (data['targetUpcomingTrip'] == true && !nextTripLoaded) {
                  nextTripLoaded = true;
                  nextTrip = await _nextTripStart(uid);
                }

                // Target audience segmentation filter (plan; O10 extended filters)
                if (!BroadcastAudience.matches(
                  data,
                  isPro: prefs.isProUser(uid: uid),
                  analyticsConsent: prefs.isAnalyticsConsentGiven(uid: uid),
                  language: appL10nFor().localeName.split('_').first,
                  now: DateTime.now(),
                  nextTripStart: nextTrip,
                  lastProGateAt: prefs.getProGateAt(),
                )) {
                  continue;
                }

                // Deduplication: Only alert if not already delivered to this device
                if (!PreferencesService.instance.hasDeliveredNotification(
                  bId,
                )) {
                  await PreferencesService.instance.markNotificationDelivered(
                    bId,
                  );

                  final title =
                      data['title']?.toString() ??
                      appL10nFor().broadcastDefaultTitle;
                  final body =
                      data['message']?.toString() ??
                      data['body']?.toString() ??
                      '';
                  final type = data['type']?.toString() ?? 'broadcast_discount';
                  final targetAction =
                      data['targetAction']?.toString() ?? 'paywall';
                  final discount = (data['discountPercent'] as num?)?.toInt();
                  final ts =
                      (data['timestamp'] as num?)?.toInt() ??
                      DateTime.now().millisecondsSinceEpoch;

                  final recordJson = jsonEncode({
                    'id': bId,
                    'title': title,
                    'body': body,
                    'timestamp': ts,
                    'type': type,
                    'targetAction': targetAction,
                    'discountPercent': ?discount,
                  });
                  await PreferencesService.instance.addNotificationHistoryItem(
                    recordJson,
                  );

                  // ETK/KVKK, same rule as the broadcastPush Cloud Function: only a plain announcement
                  // that doesn't open the paywall may alert without marketing consent.
                  final isMarketing =
                      data['type'] != 'announcement' ||
                      targetAction == 'paywall';
                  if (isMarketing &&
                      !PreferencesService.instance
                          .isMarketingNotificationsOptIn()) {
                    continue;
                  }

                  try {
                    final notifService = ref?.read(notificationServiceProvider);
                    await notifService?.showInstantNotification(
                      id: (bId.hashCode % 1000000000).abs(),
                      title: title,
                      body: body,
                      payload: 'broadcast:$targetAction:$bId',
                    );
                  } catch (e) {
                    debugPrint('[SyncEngine] Broadcast notification error: $e');
                  }
                }
              }
            },
            onError: (err) {
              debugPrint('[SyncEngine] Broadcast listener notice: $err');
            },
          );
    } catch (e) {
      debugPrint('[SyncEngine] Error attaching broadcast listener: $e');
    }
  }

  /// Cancels any active Firestore user profile and broadcast listener
  void cancelUserDocSubscription() {
    _userDocSubscription?.cancel();
    _userDocSubscription = null;
    _broadcastSubscription?.cancel();
    _broadcastSubscription = null;
    cancelAllSharedTripListeners();
  }

  /// Subscribes to real-time changes for a shared trip and its items & expenses (Phase 2)
  void listenToSharedTrip(String tripId) {
    if (_sharedTripSubscriptions.containsKey(tripId) ||
        _leavingTripIds.contains(tripId)) {
      return;
    }
    bool isFirebaseReady = false;
    try {
      isFirebaseReady = Firebase.apps.isNotEmpty;
    } catch (_) {}
    if (!isFirebaseReady && _firestoreInstance == null) return;
    final firestore = _firestoreInstance ?? FirebaseFirestore.instance;

    final subs = <StreamSubscription>[];

    // 1. Listen to shared trip document itself
    final tripSub = firestore
        .collection('trips')
        .doc(tripId)
        .snapshots()
        .listen(
          (snap) async {
            if (!snap.exists || snap.data() == null) return;
            try {
              final updatedTrip = Trip.fromJson(snap.data()!);
              final currentUid = _currentUid;
              if (updatedTrip.isDeleted) {
                await _dbHelper.hardDeleteTrip(tripId);
              } else {
                final localDeleted = await _dbHelper.getDeletedTrips();
                final isLocallyDeleted = localDeleted.any(
                  (d) =>
                      d.id == updatedTrip.id &&
                      !updatedTrip.updatedAt.isAfter(d.updatedAt),
                );
                if (!isLocallyDeleted) {
                  final local = await _dbHelper.getTripById(
                    tripId,
                    userId: currentUid,
                  );
                  await _dbHelper.insertTrip(
                    Trip.fromJson(
                      await _absorbRemote(
                        'trips',
                        updatedTrip.toJson(),
                        local?.toJson(),
                      ),
                    ),
                  );
                }
              }
              if (currentUid != null) {
                ref
                    ?.read(tripControllerProvider.notifier)
                    .loadTrips(userId: currentUid);
              }
            } catch (e) {
              debugPrint('[SyncEngine] Real-time trip update error: $e');
            }
          },
          onError: (e) {
            debugPrint('[SyncEngine] Trip snapshot error: $e');
            if (e is FirebaseException && e.code == 'permission-denied') {
              purgeIfRemovedFromSharedTrip(tripId);
            }
          },
        );
    subs.add(tripSub);

    // 2. Listen to checklist items for this trip
    final itemsSub = firestore
        .collection('checklist_items')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<PackingItem>? localDeleted;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                if (docChange.type == DocumentChangeType.removed) {
                  await _dbHelper.hardDeleteChecklistItem(docChange.doc.id);
                  changed = true;
                } else {
                  final item = PackingItem.fromJson(data);
                  if (item.isDeleted) {
                    await _dbHelper.hardDeleteChecklistItem(docChange.doc.id);
                  } else {
                    localDeleted ??= await _dbHelper.getDeletedChecklistItems();
                    final isLocallyDeleted = localDeleted.any(
                      (d) =>
                          d.id == item.id &&
                          !item.updatedAt.isAfter(d.updatedAt),
                    );
                    if (!isLocallyDeleted) {
                      final local = await _dbHelper.getChecklistItemById(
                        item.id,
                      );
                      await _dbHelper.insertChecklistItem(
                        PackingItem.fromJson(
                          await _absorbRemote(
                            'checklist_items',
                            item.toJson(),
                            local?.toJson(),
                          ),
                        ),
                      );
                    }
                  }
                  changed = true;
                }
              } catch (e) {
                debugPrint(
                  '[SyncEngine] Real-time checklist item sync error: $e',
                );
              }
            }
            if (changed) {
              final currentUid =
                  _authInstance?.currentUser?.uid ??
                  FirebaseAuth.instance.currentUser?.uid;
              if (currentUid != null) {
                ref
                    ?.read(checklistControllerProvider.notifier)
                    .loadItems(userId: currentUid);
              }
            }
          },
          onError: (e) =>
              debugPrint('[SyncEngine] Checklist snapshot error: $e'),
        );
    subs.add(itemsSub);

    // 3. Listen to expenses for this trip
    final expensesSub = firestore
        .collection('expenses')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<Expense>? localDeleted;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                if (docChange.type == DocumentChangeType.removed) {
                  await _dbHelper.hardDeleteExpense(docChange.doc.id);
                  changed = true;
                } else {
                  final exp = Expense.fromJson(data);
                  if (exp.isDeleted) {
                    await _dbHelper.hardDeleteExpense(docChange.doc.id);
                  } else {
                    localDeleted ??= await _dbHelper.getDeletedExpenses();
                    final isLocallyDeleted = localDeleted.any(
                      (d) =>
                          d.id == exp.id && !exp.updatedAt.isAfter(d.updatedAt),
                    );
                    if (!isLocallyDeleted) {
                      final local = await _dbHelper.getExpenseById(exp.id);
                      await _dbHelper.insertExpense(
                        Expense.fromJson(
                          await _absorbRemote(
                            'expenses',
                            exp.toJson(),
                            local?.toJson(),
                          ),
                        ),
                      );
                    }
                  }
                  changed = true;
                }
              } catch (e) {
                debugPrint('[SyncEngine] Real-time expense sync error: $e');
              }
            }
            if (changed) {
              try {
                ref
                    ?.read(expenseControllerProvider(tripId).notifier)
                    .loadExpenses();
              } catch (_) {}
            }
          },
          onError: (e) => debugPrint('[SyncEngine] Expense snapshot error: $e'),
        );
    subs.add(expensesSub);

    // 4. Listen to itinerary items for this shared trip
    final itinSub = firestore
        .collection('itinerary_items')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<Map<String, dynamic>>? localDeleted;
            List<Map<String, dynamic>>? localRows;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                if (docChange.type == DocumentChangeType.removed) {
                  await _dbHelper.hardDeleteItineraryItem(docChange.doc.id);
                  changed = true;
                } else {
                  data['id'] = docChange.doc.id;
                  final item = ItineraryItem.fromMap(data);
                  if (item.isDeleted) {
                    await _dbHelper.hardDeleteItineraryItem(docChange.doc.id);
                  } else {
                    localDeleted ??= await _dbHelper.getDeletedItineraryItems();
                    final isLocallyDeleted = localDeleted.any(
                      (d) =>
                          d['id'] == item.id &&
                          !item.updatedAt.isAfter(
                            DateTime.fromMillisecondsSinceEpoch(
                              (d['updated_at'] as num).toInt(),
                            ),
                          ),
                    );
                    if (!isLocallyDeleted) {
                      final local =
                          (localRows ??= await _dbHelper
                                  .getItineraryItemsByTrip(tripId))
                              .where((row) => row['id'] == item.id)
                              .map((row) => ItineraryItem.fromMap(row).toMap())
                              .firstOrNull;
                      await _dbHelper.insertItineraryItem(
                        await _absorbRemote(
                          'itinerary_items',
                          item.toMap(),
                          local,
                        ),
                      );
                    }
                  }
                  changed = true;
                }
              } catch (e) {
                debugPrint(
                  '[SyncEngine] Real-time itinerary item sync error: $e',
                );
              }
            }
            if (changed) {
              try {
                ref
                    ?.read(itineraryControllerFamily(tripId).notifier)
                    .loadItinerary();
              } catch (_) {}
            }
          },
          onError: (e) =>
              debugPrint('[SyncEngine] Itinerary snapshot error: $e'),
        );
    subs.add(itinSub);

    // 5. Listen to settlements ("mark as paid") for this shared trip (v17)
    final settlementSub = firestore
        .collection('settlements')
        .where('trip_id', isEqualTo: tripId)
        .snapshots()
        .listen(
          (snap) async {
            bool changed = false;
            // Local lookups are read once per snapshot, not once per change: a large initial
            // snapshot used to re-query the whole table for every document (O(n²) on open).
            List<Settlement>? localDeleted;
            for (final docChange in snap.docChanges) {
              try {
                final data = docChange.doc.data();
                if (data == null) continue;
                final settlement = Settlement.fromMap({
                  ...data,
                  'id': docChange.doc.id,
                });
                if (docChange.type == DocumentChangeType.removed ||
                    settlement.isDeleted) {
                  await _dbHelper.hardDeleteSettlement(settlement.id);
                } else if (!(localDeleted ??= await _dbHelper
                        .getDeletedSettlements())
                    .any((d) => d.id == settlement.id)) {
                  await _dbHelper.upsertSettlement(
                    settlement,
                  ); // a pending local undo wins
                }
                changed = true;
              } catch (e) {
                debugPrint('[SyncEngine] Real-time settlement sync error: $e');
              }
            }
            if (changed) {
              try {
                ref
                    ?.read(expenseControllerProvider(tripId).notifier)
                    .loadExpenses();
              } catch (_) {}
            }
          },
          onError: (e) =>
              debugPrint('[SyncEngine] Settlement snapshot error: $e'),
        );
    subs.add(settlementSub);

    _sharedTripSubscriptions[tripId] = subs;
    debugPrint(
      '[SyncEngine] Started real-time live stream for shared trip $tripId',
    );
  }

  /// Firestore when Firebase is configured (or a test instance was injected), otherwise null.
  FirebaseFirestore? get _firestoreOrNull {
    if (_firestoreInstance != null) return _firestoreInstance;
    try {
      return Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null;
    } catch (_) {
      return null;
    }
  }

  String? get _currentUid {
    try {
      return _authInstance?.currentUser?.uid ??
          FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  /// Sync v2 instant push: only the fields changed since the record's base are written
  /// (collaborators as arrayUnion/arrayRemove), so a concurrent edit of another field or a
  /// member joining on the server is never overwritten. A record without a base is sent whole.
  Future<void> _pushRecord(
    String collection,
    Map<String, dynamic> json, {
    Set<String> exclude = const {},
  }) async {
    final firestore = _firestoreOrNull;
    if (firestore == null) return;
    final id = json['id'] as String;
    final base = await _dbHelper.getSyncBase(collection, id);
    final ref = firestore.collection(collection).doc(id);
    for (final write in SyncMerge.writes(json, base, exclude: exclude)) {
      await ref.set(write, SetOptions(merge: true));
    }
    await _dbHelper.setSyncBase(collection, id, {
      ...json,
      for (final key in exclude)
        if (base != null && base.containsKey(key)) key: base[key],
    });
  }

  /// Applies a server snapshot of a shared record: a pending (not yet pushed) local edit is
  /// merged field by field instead of being overwritten; the snapshot becomes the new base.
  Future<Map<String, dynamic>> _absorbRemote(
    String collection,
    Map<String, dynamic> remote,
    Map<String, dynamic>? local,
  ) async {
    final id = remote['id'] as String;
    final base = await _dbHelper.getSyncBase(collection, id);
    await _dbHelper.setSyncBase(collection, id, remote);
    if (local == null || (base != null && !SyncMerge.differs(local, base))) {
      return remote;
    }
    return SyncMerge.merge(local: local, remote: remote, base: base).merged;
  }

  /// Immediately pushes a trip update to Cloud Firestore (for instant collaboration sync)
  Future<void> pushTrip(Trip trip) async {
    try {
      final uid = _currentUid;
      // Membership fields are owner-only in firestore.rules.
      await _pushRecord(
        'trips',
        trip.toJson(),
        exclude: uid == null || trip.isOwnedBy(uid)
            ? const {}
            : SyncMerge.ownerOnlyFields,
      );
    } catch (e) {
      debugPrint('[SyncEngine] pushTrip error: $e');
    }
  }

  /// Immediately pushes an expense update to Cloud Firestore (for instant collaboration sync)
  Future<void> pushExpense(Expense expense) async {
    try {
      await _pushRecord('expenses', expense.toJson());
    } catch (e) {
      debugPrint('[SyncEngine] pushExpense error: $e');
    }
  }

  /// Immediately pushes an itinerary item update to Cloud Firestore (for instant collaboration sync)
  Future<void> pushItineraryItem(ItineraryItem item) async {
    try {
      await _pushRecord('itinerary_items', item.toMap());
    } catch (e) {
      debugPrint('[SyncEngine] pushItineraryItem error: $e');
    }
  }

  /// Immediately marks an expense as deleted in Cloud Firestore
  Future<void> deleteRemoteExpense(String id) async {
    try {
      bool isFirebaseReady = false;
      try {
        isFirebaseReady = Firebase.apps.isNotEmpty;
      } catch (_) {}
      if (!isFirebaseReady && _firestoreInstance == null) return;
      final firestore = _firestoreInstance ?? FirebaseFirestore.instance;
      await firestore.collection('expenses').doc(id).set({
        'is_deleted': 1,
        'isDeleted': true,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
        SyncMerge.serverStamp: FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Immediately marks an itinerary item as deleted in Cloud Firestore
  Future<void> deleteRemoteItineraryItem(String id) async {
    try {
      bool isFirebaseReady = false;
      try {
        isFirebaseReady = Firebase.apps.isNotEmpty;
      } catch (_) {}
      if (!isFirebaseReady && _firestoreInstance == null) return;
      final firestore = _firestoreInstance ?? FirebaseFirestore.instance;
      await firestore.collection('itinerary_items').doc(id).set({
        'is_deleted': 1,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
        SyncMerge.serverStamp: FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Immediately writes a settlement to Cloud Firestore so every member sees it live.
  Future<void> pushSettlement(Settlement settlement) async {
    try {
      bool isFirebaseReady = false;
      try {
        isFirebaseReady = Firebase.apps.isNotEmpty;
      } catch (_) {}
      if (!isFirebaseReady && _firestoreInstance == null) return;
      final firestore = _firestoreInstance ?? FirebaseFirestore.instance;
      final json = settlement.toJson();
      await firestore.collection('settlements').doc(settlement.id).set({
        ...json,
        SyncMerge.serverStamp: FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await _dbHelper.setSyncBase('settlements', settlement.id, json);
    } catch (e) {
      debugPrint('[SyncEngine] pushSettlement notice: $e');
    }
  }

  /// Immediately marks a settlement as undone in Cloud Firestore (the next sync deletes it).
  /// Keys must stay within the rules' settlement update allow-list.
  Future<void> deleteRemoteSettlement(String id) async {
    try {
      bool isFirebaseReady = false;
      try {
        isFirebaseReady = Firebase.apps.isNotEmpty;
      } catch (_) {}
      if (!isFirebaseReady && _firestoreInstance == null) return;
      final firestore = _firestoreInstance ?? FirebaseFirestore.instance;
      await firestore.collection('settlements').doc(id).set({
        'is_deleted': 1,
        'isDeleted': true,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
        SyncMerge.serverStamp: FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Removes the caller from `trips/{tripId}.collaborators` (allowed by `isSelfLeave()` in
  /// firestore.rules), then hard-deletes the local copy. Returns false and keeps local data
  /// when offline or when the write is rejected.
  Future<bool> leaveSharedTrip(String tripId, List<String> identities) async {
    bool isFirebaseReady = false;
    try {
      isFirebaseReady = Firebase.apps.isNotEmpty;
    } catch (_) {}
    if ((!isFirebaseReady && _firestoreInstance == null) ||
        identities.isEmpty) {
      return false;
    }
    // Firestore queues offline writes and would apply the leave later; fail fast instead.
    if (!_isTestEnvironment && !await hasInternetConnection()) return false;
    final firestore = _firestoreInstance ?? FirebaseFirestore.instance;

    _leavingTripIds.add(tripId);
    try {
      // Stop the listener first so a snapshot cannot re-insert the trip during the purge.
      cancelSharedTripListener(tripId);
      final now = DateTime.now();
      try {
        // Keys must stay within isSelfLeave()'s affectedKeys().hasOnly([...]).
        await firestore
            .collection('trips')
            .doc(tripId)
            .update({
              'collaborators': FieldValue.arrayRemove(identities),
              // Own role entries go too (isSelfLeave allows removing only the caller's keys).
              for (final id in identities)
                FieldPath(['memberRoles', id]): FieldValue.delete(),
              'updated_at': now.millisecondsSinceEpoch,
              'updatedAt': now.toIso8601String(),
              SyncMerge.serverStamp: FieldValue.serverTimestamp(),
            })
            .timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('[SyncEngine] leaveSharedTrip failed: $e');
        _leavingTripIds.remove(tripId);
        listenToSharedTrip(tripId);
        return false;
      }
      await _dbHelper.purgeLocalSharedTrip(tripId);
      return true;
    } finally {
      _leavingTripIds.remove(tripId);
    }
  }

  /// Called when the live trip listener loses read access: if someone else owns the trip and a
  /// server read confirms the access loss, this user was removed, so the local copy is dropped.
  /// Never touches a trip the current user owns (a transient token / App Check failure must not
  /// wipe it), nor runs while signed out or while a leave is in progress.
  @visibleForTesting
  Future<void> purgeIfRemovedFromSharedTrip(String tripId) async {
    String? currentUid() {
      try {
        return _authInstance?.currentUser?.uid ??
            FirebaseAuth.instance.currentUser?.uid;
      } catch (_) {
        return null;
      }
    }

    final uid = currentUid();
    if (uid == null || _leavingTripIds.contains(tripId)) return;
    try {
      final trip = await _dbHelper.getTripById(tripId, userId: uid);
      if (trip == null || trip.isOwnedBy(uid)) return;

      final firestore = _firestoreInstance ?? FirebaseFirestore.instance;
      try {
        final snap = await firestore
            .collection('trips')
            .doc(tripId)
            .get(const GetOptions(source: Source.server));
        if (snap.exists) {
          return; // still readable → transient error, keep local data
        }
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') return;
      }
      if (currentUid() != uid || _leavingTripIds.contains(tripId)) return;

      cancelSharedTripListener(tripId);
      await _dbHelper.purgeLocalSharedTrip(tripId);
      debugPrint(
        '[SyncEngine] Removed from shared trip $tripId; local copy purged',
      );
      ref?.read(tripControllerProvider.notifier).loadTrips(userId: uid);
    } catch (e) {
      debugPrint('[SyncEngine] purgeIfRemovedFromSharedTrip error: $e');
    }
  }

  /// Cancels live listeners for a specific shared trip
  void cancelSharedTripListener(String tripId) {
    final subs = _sharedTripSubscriptions.remove(tripId);
    if (subs != null) {
      for (final s in subs) {
        s.cancel();
      }
    }
  }

  /// Cancels all active shared trip listeners to prevent memory leaks
  void cancelAllSharedTripListeners() {
    for (final subs in _sharedTripSubscriptions.values) {
      for (final s in subs) {
        s.cancel();
      }
    }
    _sharedTripSubscriptions.clear();
  }

  @override
  void dispose() {
    _userDocSubscription?.cancel();
    _broadcastSubscription?.cancel();
    _connectivitySubscription?.cancel();
    cancelAllSharedTripListeners();
    _debounceTimer?.cancel();
    _heartbeatTimer?.cancel();
    _retryTimer?.cancel();
    if (_lifecycleObserverRegistered) {
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
    }
    super.dispose();
  }

  /// Simple, fast, and resilient check for internet connection with multi-host fallback
  Future<bool> hasInternetConnection() async {
    if (_isTestEnvironment) {
      return false;
    }
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 6));
      if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
        return true;
      }
    } catch (_) {}

    try {
      final result = await InternetAddress.lookup('cloudflare.com')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  SyncRunStats _lastRunStats = SyncRunStats();

  /// Firestore traffic of the latest full sync.
  SyncRunStats get lastRunStats => _lastRunStats;

  bool _isSyncing = false;
  Future<void>? _activeSyncFuture;
  bool _hasPendingSyncRequest = false;

  /// Returns true if a synchronization process is actively executing
  bool get isSyncing => _isSyncing;

  /// Executes two-way bidirectional sync between local SQLite and Cloud Firestore.
  /// Uses Future Memoization with pending request queueing so concurrent callers trigger a follow-up sync.
  Future<void> performSync() => _performSyncInternal(force: false);

  /// Forces immediate cloud sync bypassing cooldowns (e.g. manual user interaction)
  Future<void> forceSync() => _performSyncInternal(force: true);

  Future<void> _performSyncInternal({bool force = false}) {
    _retryCount = 0;
    _retryTimer?.cancel();

    // Prevent hammering / redundant auto-sync within 10 seconds unless forced or previous sync failed
    if (!force &&
        !_isSyncing &&
        state.status == SyncStatus.upToDate &&
        state.lastSyncTime != null) {
      final elapsed = DateTime.now().difference(state.lastSyncTime!).inSeconds;
      if (elapsed < 10) {
        debugPrint(
          '[SyncEngine] Skipping redundant sync (synced $elapsed s ago)',
        );
        return Future.value();
      }
    }

    if (_activeSyncFuture != null) {
      debugPrint(
        '[SyncEngine] Sync already in progress, queuing follow-up sync',
      );
      _hasPendingSyncRequest = true;
      return _activeSyncFuture!;
    }

    _activeSyncFuture = _executeSync().whenComplete(() async {
      _activeSyncFuture = null;
      if (_hasPendingSyncRequest) {
        _hasPendingSyncRequest = false;
        debugPrint('[SyncEngine] Executing queued follow-up sync');
        await _performSyncInternal(force: force);
      }
    });

    return _activeSyncFuture!;
  }

  Future<void> _executeSync() async {
    _isSyncing = true;

    try {
      // 1. Check network connectivity
      final isOnline = await hasInternetConnection();
      if (!isOnline) {
        state = state.copyWith(status: SyncStatus.noInternet);
        _recordSyncLog(
          status: 'noInternet',
          itemsSynced: 0,
          errorMessage: 'No internet connection',
        );
        _scheduleRetry();
        return;
      }

      // Automatically sync latest exchange rates in background when online
      CurrencyService.syncRates();

      // Set status to syncing
      state = state.copyWith(status: SyncStatus.syncing);

      // Safely check if Firebase is initialized
      final bool isFirebaseReady = Firebase.apps.isNotEmpty;
      if (!isFirebaseReady && _firestoreInstance == null) {
        // Firebase credentials are not yet configured in this environment (offline mock sync)
        await Future.delayed(const Duration(milliseconds: 600));
        state = state.copyWith(
          status: SyncStatus.upToDate,
          lastSyncTime: DateTime.now(),
        );
        return;
      }

      // User Isolation (Critical): Fetch current user UID; return early if null
      final uid =
          _authInstance?.currentUser?.uid ??
          (isFirebaseReady ? FirebaseAuth.instance.currentUser?.uid : null);
      if (uid == null) {
        state = state.copyWith(
          status: SyncStatus.idle,
          errorMessage: 'user_session_not_found',
        );
        return;
      }

      // Feature restriction guard (Phase 3): Skip cloud sync if restricted by admin
      if (PreferencesService.instance
          .getRestrictedFeatures(uid: uid)
          .contains('cloud_sync')) {
        state = state.copyWith(
          status: SyncStatus.idle,
          errorMessage: 'cloud_sync_restricted',
        );
        return;
      }

      final firestore = _firestoreInstance ?? FirebaseFirestore.instance;

      // Update lastActiveAt in Firestore at most once per [lastActiveWriteInterval] (#3)
      final nowForActive = DateTime.now();
      if (_lastActiveWrittenAt == null ||
          nowForActive.difference(_lastActiveWrittenAt!) >=
              lastActiveWriteInterval) {
        try {
          final prefs = PreferencesService.instance;
          final syncReads = prefs.getSyncReads(uid);
          // O10 audience signals exist on the server only with analytics consent.
          final consent = prefs.isAnalyticsConsentGiven(uid: uid);
          final nextTrip = consent ? await _nextTripStart(uid) : null;
          final proGate = consent ? prefs.getProGateAt() : null;
          await firestore.collection('users').doc(uid).set({
            'lastActiveAt': nowForActive.toIso8601String(),
            // O10: per-day sync read meter for the panel's reads-per-active-user average.
            if (syncReads.isNotEmpty) 'syncReads': syncReads,
            'nextTripAt': nextTrip == null
                ? FieldValue.delete()
                : nextTrip.toIso8601String().substring(0, 10),
            'lastProGateAt': proGate == null
                ? FieldValue.delete()
                : proGate.toUtc().toIso8601String(),
          }, SetOptions(merge: true));
          _lastActiveWrittenAt = nowForActive;
        } catch (_) {}
      }

      // Remote Pro Status Sync (A3): server data is applied through the Keystore-backed
      // entitlement service. Plaintext SharedPreferences is never an input, and
      // `lastVerifiedAt` is only refreshed when the server actually grants Pro.
      try {
        // #4: reuse the live listener's snapshot when available instead of an extra get().
        Map<String, dynamic>? userData =
            (_userDocSubscription != null && _latestUserDocUid == uid)
            ? _latestUserDocData
            : null;
        if (userData == null) {
          final userDoc = await firestore.collection('users').doc(uid).get();
          userData = userDoc.exists ? userDoc.data() : null;
        }
        bool? resolvedIsPro;
        if (userData != null) {
          if (ProEntitlementService.hasRemoteProKey(userData)) {
            resolvedIsPro = await ProEntitlementService.instance
                .applyRemoteEntitlement(
                  remoteIsPro: ProEntitlementService.remoteProValue(userData),
                  expiresAt: ProEntitlementService.remoteExpiresAt(userData),
                  source: 'firestore_sync',
                  uid: uid,
                );
          }
          // The vault PIN is device-local only (C3); never read it from Firestore.
          if (userData.containsKey('vaultBiometricEnabled')) {
            final remoteBio = userData['vaultBiometricEnabled'] == true;
            await PreferencesService.instance.setVaultBiometricEnabled(
              remoteBio,
              uid: uid,
            );
          }
        }
        final effectiveIsPro =
            resolvedIsPro ??
            await ProEntitlementService.instance.resolveEffectivePro(uid: uid);
        onProStatusSynced?.call(effectiveIsPro);
        final r = ref;
        if (r != null) {
          r
              .read(proSubscriptionProvider.notifier)
              .setResolvedProStatus(effectiveIsPro);
          r.read(vaultControllerProvider.notifier).refreshSecurityState();
        }
      } catch (e) {
        debugPrint('[SyncEngine] Pro status sync notice: $e');
      }

      // World Travel Map Two-Way Cloud Sync
      try {
        await TravelMapService.instance.syncWithCloud(uid: uid);
      } catch (e) {
        debugPrint('[SyncEngine] Travel map sync in performSync notice: $e');
      }

      int processedItems = 0;
      final syncStartTime = DateTime.now().millisecondsSinceEpoch;
      final stats = _lastRunStats = SyncRunStats();

      // Firestore WriteBatch: Queue all remote mutations into batches
      WriteBatch batch = firestore.batch();
      int batchOpCount = 0;
      // D1: any failed batch means remote state is incomplete, so the delta cursors and
      // last_synced_at must not advance (the next sync re-reads and retries).
      bool batchCommitFailed = false;

      // Sync v2 bases (server JSON per record after this sync, see SyncMerge). A pushed record's
      // base only counts once its batch committed; all land in SQLite with the local upserts.
      final pendingBases = <(String, String), Map<String, dynamic>>{};
      final confirmedBases = <(String, String), Map<String, dynamic>>{};

      // K2: trips (or parent vault documents) the open batch writes under; see [batchFull].
      final batchTrips = <String>{};

      Future<void> commitPendingBatch() async {
        if (batchOpCount == 0) return;
        try {
          await batch.commit();
          confirmedBases.addAll(pendingBases);
        } catch (e, stack) {
          batchCommitFailed = true;
          debugPrint(
            '[SyncEngine] Batch commit FAILED (cursors will not advance): $e',
          );
          CrashReporter.recordNonFatal(
            e,
            stack,
            stage: 'sync_batch_commit',
            keys: {
              'sync_stage': 'batch_commit',
              'sync_batch_ops': batchOpCount,
              'sync_batch_trips': batchTrips.length,
            },
          );
        } finally {
          pendingBases.clear();
          batch = firestore.batch();
          batchOpCount = 0;
          batchTrips.clear();
        }
      }

      /// Call after adding a write to [batch]; [tripId] is the trip the rules check it against.
      Future<void> queueBatchOp([String? tripId]) async {
        batchOpCount++;
        if (tripId != null && tripId.isNotEmpty) batchTrips.add(tripId);
        if (batchFull(batchOpCount, batchTrips.length)) {
          await commitPendingBatch();
        }
      }

      // Queue lists for local SQLite atomic transaction
      final tripIdsToHardDelete = <String>[];
      final tripsToUpsertLocal = <Trip>[];

      final expenseIdsToHardDelete = <String>[];
      final expensesToUpsertLocal = <Expense>[];

      final docIdsToHardDelete = <String>[];
      final docsToUpsertLocal = <Document>[];

      final itemIdsToHardDelete = <String>[];
      final itemsToUpsertLocal = <PackingItem>[];

      final itinIdsToHardDelete = <String>[];
      final itinToUpsertLocal = <ItineraryItem>[];

      final settlementIdsToHardDelete = <String>[];
      final settlementsToUpsertLocal = <Settlement>[];

      // Viewer trips are read-only in firestore.rules: no write is ever queued for them, since a
      // single rejected write fails the whole batch and would stall every later sync.
      final myEmail =
          _authInstance?.currentUser?.email ??
          (isFirebaseReady ? FirebaseAuth.instance.currentUser?.email : null);
      final readOnlyTripIds = (await _dbHelper.getTrips(userId: uid))
          .where((t) => !t.canEditBy(uid, email: myEmail))
          .map((t) => t.id)
          .toSet();
      bool writable(String? tripId) =>
          tripId == null || !readOnlyTripIds.contains(tripId);

      // ===================================================================
      // ALGORITHM STEP 1: Process Soft-Deleted Records with LWW Conflict Check
      // If a remote edit is newer than the local deletion, remote edit wins.
      // Otherwise, batch delete from Firestore and queue hard delete in local SQLite.
      // ===================================================================

      // 1.1 Soft-deleted Trips strictly filtered by user_id
      final deletedTrips = await _dbHelper.getDeletedTrips(userId: uid);
      if (deletedTrips.isNotEmpty) {
        final tripDocs = await Future.wait(
          deletedTrips.map((trip) async {
            try {
              return await firestore.collection('trips').doc(trip.id).get();
            } catch (e) {
              debugPrint('[SyncEngine] fetch deleted trip notice: $e');
              return null;
            }
          }),
        );
        for (var i = 0; i < deletedTrips.length; i++) {
          final trip = deletedTrips[i];
          final doc = tripDocs[i];
          if (doc != null && doc.exists && doc.data() != null) {
            try {
              final remoteTrip = Trip.fromJson(doc.data()!);
              if (remoteTrip.updatedAt.isAfter(trip.updatedAt)) {
                tripsToUpsertLocal.add(remoteTrip);
                processedItems++;
                continue;
              }
            } catch (e) {
              debugPrint('[SyncEngine] parse remote trip notice: $e');
            }
            batch.delete(firestore.collection('trips').doc(trip.id));
            await queueBatchOp(trip.id);
          }
          tripIdsToHardDelete.add(trip.id);
          processedItems++;
        }
      }

      // 1.2 Soft-deleted Expenses strictly filtered by user_id
      final deletedExpenses = (await _dbHelper.getDeletedExpenses(userId: uid))
          .where((e) => writable(e.tripId))
          .toList();
      if (deletedExpenses.isNotEmpty) {
        final expenseDocs = await Future.wait(
          deletedExpenses.map((expense) async {
            try {
              return await firestore
                  .collection('expenses')
                  .doc(expense.id)
                  .get();
            } catch (e) {
              debugPrint('[SyncEngine] fetch deleted expense notice: $e');
              return null;
            }
          }),
        );
        for (var i = 0; i < deletedExpenses.length; i++) {
          final expense = deletedExpenses[i];
          final doc = expenseDocs[i];
          if (doc != null && doc.exists && doc.data() != null) {
            try {
              final remoteExpense = Expense.fromJson(doc.data()!);
              if (remoteExpense.updatedAt.isAfter(expense.updatedAt)) {
                expensesToUpsertLocal.add(remoteExpense);
                processedItems++;
                continue;
              }
            } catch (e) {
              debugPrint('[SyncEngine] parse remote expense notice: $e');
            }
            batch.delete(firestore.collection('expenses').doc(expense.id));
            await queueBatchOp(expense.tripId);
          }
          expenseIdsToHardDelete.add(expense.id);
          processedItems++;
        }
      }

      // 1.3 Soft-deleted Documents strictly filtered by user_id
      final deletedDocs = await _dbHelper.getDeletedDocuments(userId: uid);
      if (deletedDocs.isNotEmpty) {
        final docSnaps = await Future.wait(
          deletedDocs.map((doc) async {
            try {
              return await firestore.collection('documents').doc(doc.id).get();
            } catch (e) {
              debugPrint('[SyncEngine] fetch deleted doc notice: $e');
              return null;
            }
          }),
        );
        for (var i = 0; i < deletedDocs.length; i++) {
          final doc = deletedDocs[i];
          final docSnap = docSnaps[i];
          if (docSnap != null && docSnap.exists && docSnap.data() != null) {
            try {
              final remoteDoc = Document.fromJson(docSnap.data()!);
              if (remoteDoc.updatedAt.isAfter(doc.updatedAt)) {
                docsToUpsertLocal.add(remoteDoc);
                processedItems++;
                continue;
              }
            } catch (e) {
              debugPrint('[SyncEngine] parse remote doc notice: $e');
            }
            // Delete any chunks subcollection in Firestore to keep database clean
            try {
              final chunksSnap = await firestore
                  .collection('documents')
                  .doc(doc.id)
                  .collection('chunks')
                  .get();
              for (final c in chunksSnap.docs) {
                batch.delete(c.reference);
                // Chunk rules read the parent document, which counts like a trip.
                await queueBatchOp('documents/${doc.id}');
              }
            } catch (_) {}

            // Delete binary file from Firebase Storage
            if (isFirebaseReady) {
              try {
                final storage = _storageInstance ?? FirebaseStorage.instance;
                final sp =
                    (doc.storagePath != null && doc.storagePath!.isNotEmpty)
                    ? doc.storagePath!
                    : 'users/$uid/vault/${doc.id}.bin';
                await storage.ref(sp).delete();
              } catch (_) {}
            }

            batch.delete(firestore.collection('documents').doc(doc.id));
            await queueBatchOp('documents/${doc.id}');
          }
          docIdsToHardDelete.add(doc.id);
          processedItems++;
        }
      }

      // 1.4 Soft-deleted Checklist Items strictly filtered by user_id
      final deletedItems = (await _dbHelper.getDeletedChecklistItems(
        userId: uid,
      )).where((i) => writable(i.tripId)).toList();
      final deletedCanonicalMap = <String, PackingItem>{};
      for (final di in deletedItems) {
        final dKey =
            CanonicalPackingCatalog.resolveCanonicalKey(di.name) ??
            CanonicalPackingCatalog.normalize(di.name);
        deletedCanonicalMap['${di.tripId ?? ""}:::$dKey'] = di;
      }

      if (deletedItems.isNotEmpty) {
        final itemDocs = await Future.wait(
          deletedItems.map((item) async {
            try {
              return await firestore
                  .collection('checklist_items')
                  .doc(item.id)
                  .get();
            } catch (e) {
              debugPrint('[SyncEngine] fetch deleted item notice: $e');
              return null;
            }
          }),
        );
        for (var i = 0; i < deletedItems.length; i++) {
          final item = deletedItems[i];
          final doc = itemDocs[i];
          if (doc != null && doc.exists && doc.data() != null) {
            try {
              final remoteItem = PackingItem.fromJson(doc.data()!);
              if (remoteItem.updatedAt.isAfter(item.updatedAt)) {
                itemsToUpsertLocal.add(remoteItem);
                processedItems++;
                continue;
              }
            } catch (e) {
              debugPrint('[SyncEngine] parse remote item notice: $e');
            }
            batch.delete(firestore.collection('checklist_items').doc(item.id));
            await queueBatchOp(item.tripId);
          }
          itemIdsToHardDelete.add(item.id);
          processedItems++;
        }
      }

      // 1.5 Soft-deleted Itinerary Items
      final deletedItin = (await _dbHelper.getDeletedItineraryItems(
        userId: uid,
      )).where((raw) => writable(raw['trip_id'] as String?)).toList();
      if (deletedItin.isNotEmpty) {
        for (final raw in deletedItin) {
          final id = raw['id'] as String;
          try {
            batch.delete(firestore.collection('itinerary_items').doc(id));
            await queueBatchOp(raw['trip_id'] as String?);
          } catch (_) {}
          itinIdsToHardDelete.add(id);
          processedItems++;
        }
      }

      // 1.6 Undone settlements ("mark as paid" undo): deleted remotely, then locally
      for (final settlement in await _dbHelper.getDeletedSettlements()) {
        if (writable(settlement.tripId)) {
          batch.delete(firestore.collection('settlements').doc(settlement.id));
          await queueBatchOp(settlement.tripId);
        }
        settlementIdsToHardDelete.add(settlement.id);
        processedItems++;
      }

      // Commit pending deletions immediately to Firestore before Step 2 reconciliation
      await commitPendingBatch();

      // ===================================================================
      // ALGORITHM STEP 2 (Sync v2): field-level three-way reconciliation
      // One canonical owner query (`user_id`) per collection, delta reads on the server commit
      // time, and only changed fields written back (see SyncMerge).
      // ===================================================================

      // Delta cursors: each query reads past the newest `server_updated_at` it saw last time, so
      // device clock skew can never hide a change. A query without a cursor (first sync, a newly
      // shared trip) reads everything once; cursors advance only when every batch committed.
      final newCursors = <String, int>{};
      Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> pull(
        List<String> cursorKeys,
        Query<Map<String, dynamic>> query,
      ) async {
        final known = [
          for (final key in cursorKeys)
            await _dbHelper.getLastSyncedAt(key: 'cursor:$key'),
        ];
        final since = known.any((c) => c == null || c <= 0)
            ? 0
            : known.whereType<int>().reduce(math.min);
        stats.queries++;
        QuerySnapshot<Map<String, dynamic>> snap;
        if (since > 0) {
          try {
            snap = await query
                .where(
                  SyncMerge.serverStamp,
                  isGreaterThan: Timestamp.fromMicrosecondsSinceEpoch(since),
                )
                .get();
          } catch (e) {
            debugPrint(
              '[SyncEngine] Delta query fallback to full read (index missing?): $e',
            );
            snap = await query.get();
          }
        } else {
          snap = await query.get();
        }
        stats.docsRead += snap.docs.length;
        // 1 marks "read in full once": documents without a stamp predate Sync v2 and are unchanged.
        var newest = math.max(since, 1);
        for (final doc in snap.docs) {
          final stamp = doc.data()[SyncMerge.serverStamp];
          if (stamp is Timestamp) {
            newest = math.max(newest, stamp.microsecondsSinceEpoch);
          }
        }
        for (var i = 0; i < cursorKeys.length; i++) {
          newCursors[cursorKeys[i]] = math.max(known[i] ?? 0, newest);
        }
        return snap.docs;
      }

      // Server documents of one collection as normalized model JSON, keyed by document id.
      // Soft-deleted ones stay in: a remote deletion merges into the local copy like any edit.
      void collect(
        Map<String, Map<String, dynamic>> into,
        Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
        Map<String, dynamic> Function(Map<String, dynamic> data) normalize,
        List<String> hardDeleted,
      ) {
        for (final doc in docs) {
          if (hardDeleted.contains(doc.id)) continue;
          try {
            final data = Map<String, dynamic>.from(doc.data());
            final id = data['id']?.toString();
            data['id'] = (id != null && id.isNotEmpty) ? id : doc.id;
            into[doc.id] = normalize(data);
          } catch (e) {
            debugPrint(
              '[SyncEngine] ${doc.reference.parent.id} parsing notice: $e',
            );
          }
        }
      }

      // Field-level reconcile of one record. Returns the JSON to store locally, or null when the
      // local copy is already current. Writes go to the batch; the new base is staged with them.
      Future<Map<String, dynamic>?> syncRecord(
        String collection,
        String id, {
        required Map<String, dynamic>? local,
        required Map<String, dynamic>? remote,
        required Map<String, dynamic>? base,
        required bool canPush,
        Set<String> exclude = const {},
      }) async {
        if (local == null) {
          if (remote == null || remote['is_deleted'] == 1) return null;
          confirmedBases[(collection, id)] = remote;
          processedItems++;
          return remote;
        }
        var target = local;
        var reference = base;
        Map<String, dynamic>? toStore;
        if (remote != null) {
          final result = SyncMerge.merge(
            local: local,
            remote: remote,
            base: base,
          );
          stats.conflicts += result.conflicts;
          target = result.merged;
          reference = remote;
          if (SyncMerge.differs(target, local)) toStore = target;
        } else if (base != null && !SyncMerge.differs(local, base)) {
          return null; // unchanged on both sides
        }
        final writes = canPush
            ? SyncMerge.writes(target, reference, exclude: exclude)
            : const <Map<String, Object?>>[];
        if (writes.isEmpty) {
          if (reference != null) confirmedBases[(collection, id)] = reference;
        } else {
          final docRef = firestore.collection(collection).doc(id);
          for (final write in writes) {
            batch.set(docRef, write, SetOptions(merge: true));
          }
          stats.writes += writes.length;
          // The server copy after these writes; excluded (owner-only) fields keep the server value.
          pendingBases[(collection, id)] = {
            ...target,
            for (final key in exclude)
              if (reference != null && reference.containsKey(key))
                key: reference[key],
          };
          batchOpCount += writes.length - 1;
          await queueBatchOp(
            collection == 'trips'
                ? id
                : (target['trip_id'] ?? reference?['trip_id']) as String?,
          );
        }
        if (toStore != null || writes.isNotEmpty) processedItems++;
        return toStore;
      }

      // 2.1 Trips: owned (canonical `user_id`) + shared where the user is a collaborator
      final tripBases = await _dbHelper.getSyncBases('trips');
      final remoteTrips = <String, Map<String, dynamic>>{};
      Map<String, dynamic> tripFromDoc(Map<String, dynamic> d) =>
          Trip.fromJson(d).toJson();
      try {
        collect(
          remoteTrips,
          await pull([
            'trips:owner',
          ], firestore.collection('trips').where('user_id', isEqualTo: uid)),
          tripFromDoc,
          tripIdsToHardDelete,
        );
      } catch (e) {
        debugPrint('[SyncEngine] Trip pull notice: $e');
      }
      final userEmail = myEmail;
      for (final member in [
        uid,
        if (userEmail != null && userEmail.isNotEmpty) userEmail,
      ]) {
        try {
          collect(
            remoteTrips,
            await pull(
              ['trips:member:$member'],
              firestore
                  .collection('trips')
                  .where('collaborators', arrayContains: member),
            ),
            tripFromDoc,
            tripIdsToHardDelete,
          );
        } catch (e) {
          debugPrint('[SyncEngine] Shared trip pull notice: $e');
        }
      }

      final localTrips = await _dbHelper.getTrips(
        userId: uid,
        includeDeleted: false,
      );
      for (final localTrip in localTrips) {
        final stored = await syncRecord(
          'trips',
          localTrip.id,
          local: localTrip.toJson(),
          remote: remoteTrips.remove(localTrip.id),
          base: tripBases[localTrip.id],
          canPush: writable(localTrip.id),
          // Membership fields are owner-only in the rules; other members never send them.
          exclude: localTrip.isOwnedBy(uid)
              ? const {}
              : SyncMerge.ownerOnlyFields,
        );
        if (stored != null) tripsToUpsertLocal.add(Trip.fromJson(stored));
      }
      for (final entry in remoteTrips.entries) {
        final stored = await syncRecord(
          'trips',
          entry.key,
          local: null,
          remote: entry.value,
          base: null,
          canPush: false,
        );
        if (stored != null) tripsToUpsertLocal.add(Trip.fromJson(stored));
      }

      // Trip-scoped records of shared trips are read per trip (whereIn chunks of 30, not N+1);
      // each trip keeps its own cursor so a newly joined trip is read in full once.
      // Trips pulled just now count too, so a fresh device gets their records in its first sync.
      final sharedTripIds = {
        for (final t in [...localTrips, ...tripsToUpsertLocal])
          if (t.isCollaborative && !t.isDeleted) t.id,
      }.toList();
      Future<void> pullShared(
        String collection,
        Map<String, Map<String, dynamic>> into,
        Map<String, dynamic> Function(Map<String, dynamic> data) normalize,
        List<String> hardDeleted,
      ) async {
        for (var i = 0; i < sharedTripIds.length; i += whereInChunkSize) {
          final chunk = sharedTripIds.sublist(
            i,
            math.min(i + whereInChunkSize, sharedTripIds.length),
          );
          try {
            collect(
              into,
              await pull(
                [for (final id in chunk) '$collection:trip:$id'],
                firestore
                    .collection(collection)
                    .where('trip_id', whereIn: chunk),
              ),
              normalize,
              hardDeleted,
            );
          } catch (e) {
            debugPrint('[SyncEngine] Shared $collection pull notice: $e');
          }
        }
      }

      // 2.2 Expenses (owned + every expense of shared trips)
      final expenseBases = await _dbHelper.getSyncBases('expenses');
      final remoteExpenses = <String, Map<String, dynamic>>{};
      Map<String, dynamic> expenseFromDoc(Map<String, dynamic> d) =>
          Expense.fromJson(d).toJson();
      try {
        collect(
          remoteExpenses,
          await pull([
            'expenses:owner',
          ], firestore.collection('expenses').where('user_id', isEqualTo: uid)),
          expenseFromDoc,
          expenseIdsToHardDelete,
        );
      } catch (e) {
        debugPrint('[SyncEngine] Expense pull notice: $e');
      }
      await pullShared(
        'expenses',
        remoteExpenses,
        expenseFromDoc,
        expenseIdsToHardDelete,
      );

      final localExpenses = await _dbHelper.getExpenses(
        userId: uid,
        includeDeleted: false,
      );
      for (final localExpense in localExpenses) {
        final stored = await syncRecord(
          'expenses',
          localExpense.id,
          local: localExpense.toJson(),
          remote: remoteExpenses.remove(localExpense.id),
          base: expenseBases[localExpense.id],
          canPush: writable(localExpense.tripId),
        );
        if (stored != null) expensesToUpsertLocal.add(Expense.fromJson(stored));
      }
      for (final entry in remoteExpenses.entries) {
        final stored = await syncRecord(
          'expenses',
          entry.key,
          local: null,
          remote: entry.value,
          base: null,
          canPush: false,
        );
        if (stored != null) expensesToUpsertLocal.add(Expense.fromJson(stored));
      }

      // 2.3 Documents (private vault metadata; file bytes go to Storage, never Firestore)
      final docBases = await _dbHelper.getSyncBases('documents');
      final remoteDocs = <String, Map<String, dynamic>>{};
      try {
        collect(
          remoteDocs,
          await pull(
            ['documents:owner'],
            firestore.collection('documents').where('user_id', isEqualTo: uid),
          ),
          (d) => Document.fromJson(d).toJson(),
          docIdsToHardDelete,
        );
      } catch (e) {
        debugPrint('[SyncEngine] Document pull notice: $e');
      }

      final localDocs = await _dbHelper.getDocuments(
        userId: uid,
        includeDeleted: false,
      );

      final isProUser = PreferencesService.instance.isProUser(uid: uid);
      int runningVaultBytes = await _dbHelper.getTotalVaultStorageBytes(
        userId: uid,
      );
      int quotaSkippedFiles = 0;

      for (final localDoc in localDocs) {
        var docToPush = localDoc;
        // Upload to Firebase Storage with AES-256 binary encryption. If the upload can't happen
        // now, the document is left for the next sync: file bytes are never written to Firestore (C4).
        if ((docToPush.storagePath == null || docToPush.storagePath!.isEmpty) &&
            docToPush.localImagePath.isNotEmpty) {
          if (!isFirebaseReady) continue;
          try {
            final f = File(docToPush.localImagePath);
            // #10: async file IO so large vault files never block the UI thread (ANR).
            if (await f.exists()) {
              final bytes = await f.readAsBytes();
              final security = SecurityService.instance;
              // Files already in the current AES-GCM format (encrypted with this user's key at
              // add time) are uploaded as-is; legacy/plain files are (re-)encrypted once.
              final alreadyGcm = security.isGcmEncrypted(bytes);
              final plainSize = alreadyGcm
                  ? bytes.length -
                        SecurityService.headerLength -
                        SecurityService.gcmNonceLength -
                        SecurityService.gcmTagLength
                  : null;

              Uint8List? rawBytes;
              if (!alreadyGcm) {
                rawBytes = security.isEncrypted(bytes)
                    ? await security.decryptBytes(
                        bytes,
                        userId: docToPush.userId,
                      )
                    : bytes;
              }
              final fileSize = plainSize ?? rawBytes!.length;

              // #14: 10 MB single-file limit & cloud quota (50MB Free / 5GB Pro). Skip ONLY the
              // file upload; metadata is still pushed below and the UI gets a quota flag.
              if (fileSize > ProFeatureGate.kMaxSingleFileBytes ||
                  !ProFeatureGate.canSyncToCloud(
                    isPro: isProUser,
                    totalCloudBytes: runningVaultBytes + fileSize,
                  )) {
                debugPrint(
                  '[SyncEngine] Cloud quota / file size limit reached for doc ${docToPush.id}. Skipping file upload only.',
                );
                quotaSkippedFiles++;
                throw const _QuotaSkip();
              }

              runningVaultBytes += fileSize;
              final encryptedBytes = alreadyGcm
                  ? bytes
                  : await security.encryptBytes(rawBytes!, userId: uid);
              final rawLength = fileSize;
              final ext = p
                  .extension(docToPush.localImagePath)
                  .replaceAll('.', '')
                  .toLowerCase();
              final storagePath = 'users/$uid/vault/${docToPush.id}.bin';

              try {
                final storage = _storageInstance ?? FirebaseStorage.instance;
                await storage
                    .ref(storagePath)
                    .putData(
                      encryptedBytes,
                      SettableMetadata(contentType: 'application/octet-stream'),
                    );
              } catch (storageErr) {
                debugPrint(
                  '[SyncEngine] Storage upload failed for ${docToPush.id}; retry on next sync: $storageErr',
                );
                runningVaultBytes -= rawLength;
                continue;
              }
              docToPush = docToPush.copyWith(
                storagePath: storagePath,
                fileSizeBytes: rawLength,
                fileExtension: ext.isNotEmpty
                    ? ext
                    : (docToPush.isPdf ? 'pdf' : 'jpg'),
                clearCloudData: true,
              );
              docsToUpsertLocal.add(docToPush);
            }
          } on _QuotaSkip {
            // Fall through: metadata push still happens (file stays local until space is available).
          } catch (e) {
            debugPrint(
              '[SyncEngine] Vault upload preparation failed for ${docToPush.id}; retry on next sync: $e',
            );
            continue;
          }
        }

        // Metadata only: any legacy plaintext payload is stripped (and cleared remotely, since
        // the field differs from the server copy).
        final stored = await syncRecord(
          'documents',
          docToPush.id,
          local: docToPush.copyWith(userId: uid, clearCloudData: true).toJson(),
          remote: remoteDocs.remove(docToPush.id),
          base: docBases[docToPush.id],
          canPush: true,
        );
        if (stored != null) docsToUpsertLocal.add(Document.fromJson(stored));
      }
      for (final entry in remoteDocs.entries) {
        final stored = await syncRecord(
          'documents',
          entry.key,
          local: null,
          remote: entry.value,
          base: null,
          canPush: false,
        );
        if (stored != null) docsToUpsertLocal.add(Document.fromJson(stored));
      }

      // 2.4 Checklist Items (field-level, with Cross-ID Canonical Deduplication)
      await _dbHelper.deduplicateChecklistItems(userId: uid);
      final itemBases = await _dbHelper.getSyncBases('checklist_items');
      final remoteItemsMap = <String, PackingItem>{};
      final remoteItemJson = <String, Map<String, dynamic>>{};
      try {
        collect(
          remoteItemJson,
          await pull(
            ['checklist_items:owner'],
            firestore
                .collection('checklist_items')
                .where('user_id', isEqualTo: uid),
          ),
          (d) => PackingItem.fromJson(d).toJson(),
          itemIdsToHardDelete,
        );
      } catch (e) {
        debugPrint('[SyncEngine] Checklist pull notice: $e');
      }
      for (final entry in remoteItemJson.entries) {
        if (entry.value['is_deleted'] != 1) {
          remoteItemsMap[entry.key] = PackingItem.fromJson(entry.value);
        }
      }

      final localItems = await _dbHelper.getChecklistItems(
        userId: uid,
        includeDeleted: false,
      );
      final localItemsMap = <String, PackingItem>{
        for (final i in localItems) i.id: i,
      };

      // Map local items by canonical key for cross-id deduplication
      final localCanonicalMap = <String, PackingItem>{};
      for (final i in localItems) {
        final key =
            CanonicalPackingCatalog.resolveCanonicalKey(i.name) ??
            CanonicalPackingCatalog.normalize(i.name);
        localCanonicalMap['${i.tripId ?? ""}:::$key'] = i;
      }

      // Remote items deduplication against duplicate Firestore documents
      final remoteGroups = <String, List<PackingItem>>{};
      for (final rItem in remoteItemsMap.values) {
        final rKey =
            CanonicalPackingCatalog.resolveCanonicalKey(rItem.name) ??
            CanonicalPackingCatalog.normalize(rItem.name);
        final groupKey = '${rItem.tripId ?? ""}:::$rKey';

        // Check if this item was deleted locally
        final deletedMatch = deletedCanonicalMap[groupKey];
        if (deletedMatch != null &&
            !rItem.updatedAt.isAfter(deletedMatch.updatedAt) &&
            writable(rItem.tripId)) {
          // User deleted this canonical item locally and remote is not newer!
          // Purge duplicate remote doc from Firestore and skip upsert
          batch.delete(firestore.collection('checklist_items').doc(rItem.id));
          await queueBatchOp(rItem.tripId);
          continue;
        }

        remoteGroups.putIfAbsent(groupKey, () => []).add(rItem);
      }

      final sanitizedRemoteMap = <String, PackingItem>{};
      for (final entry in remoteGroups.entries) {
        final group = entry.value;
        if (group.length > 1 && writable(group.first.tripId)) {
          group.sort((a, b) {
            if (a.isPacked != b.isPacked) return a.isPacked ? -1 : 1;
            final aDet = a.id.startsWith('default_') || a.id.startsWith('tpl_');
            final bDet = b.id.startsWith('default_') || b.id.startsWith('tpl_');
            if (aDet != bDet) return aDet ? -1 : 1;
            return b.updatedAt.compareTo(a.updatedAt);
          });
          // Delete remote duplicate docs from Firestore
          for (var i = 1; i < group.length; i++) {
            batch.delete(
              firestore.collection('checklist_items').doc(group[i].id),
            );
            await queueBatchOp(group[i].tripId);
          }
        }
        sanitizedRemoteMap[group.first.id] = group.first;
      }

      for (final localItem in localItems) {
        final remoteItem = sanitizedRemoteMap[localItem.id];
        if (remoteItem == null) {
          final isCleared = PreferencesService.instance.hasClearedChecklist(
            uid: uid,
          );
          if (isCleared && localItem.id.startsWith('default_')) {
            itemIdsToHardDelete.add(localItem.id);
            continue;
          }
        }
        final stored = await syncRecord(
          'checklist_items',
          localItem.id,
          local: localItem.copyWith(userId: uid).toJson(),
          // A remote soft-delete still merges in (it is filtered out of the dedup groups).
          remote:
              (remoteItem != null ||
                  remoteItemJson[localItem.id]?['is_deleted'] == 1)
              ? remoteItemJson[localItem.id]
              : null,
          base: itemBases[localItem.id],
          canPush: writable(localItem.tripId),
        );
        if (stored != null) {
          itemsToUpsertLocal.add(PackingItem.fromJson(stored));
        }
      }

      for (final entry in sanitizedRemoteMap.entries) {
        if (itemIdsToHardDelete.contains(entry.key)) continue;
        if (!localItemsMap.containsKey(entry.key)) {
          final rItem = entry.value;
          final rKey =
              CanonicalPackingCatalog.resolveCanonicalKey(rItem.name) ??
              CanonicalPackingCatalog.normalize(rItem.name);
          final groupKey = '${rItem.tripId ?? ""}:::$rKey';

          final deletedMatch = deletedCanonicalMap[groupKey];
          if (deletedMatch != null &&
              !rItem.updatedAt.isAfter(deletedMatch.updatedAt) &&
              writable(rItem.tripId)) {
            batch.delete(firestore.collection('checklist_items').doc(rItem.id));
            await queueBatchOp(rItem.tripId);
            continue;
          }

          if (localCanonicalMap.containsKey(groupKey) &&
              writable(rItem.tripId)) {
            // Duplicate item with different ID between remote and local!
            // Prefer packed state and delete legacy remote doc from Firestore
            final matchingLocal = localCanonicalMap[groupKey]!;
            if (rItem.isPacked && !matchingLocal.isPacked) {
              final updatedLocal = matchingLocal.copyWith(
                isPacked: true,
                updatedAt: DateTime.now(),
              );
              itemsToUpsertLocal.add(updatedLocal);
              await syncRecord(
                'checklist_items',
                matchingLocal.id,
                local: updatedLocal.copyWith(userId: uid).toJson(),
                remote: null,
                base: itemBases[matchingLocal.id],
                canPush: true,
              );
            }
            batch.delete(firestore.collection('checklist_items').doc(rItem.id));
            await queueBatchOp(rItem.tripId);
          } else {
            final stored = await syncRecord(
              'checklist_items',
              rItem.id,
              local: null,
              remote: remoteItemJson[rItem.id],
              base: null,
              canPush: false,
            );
            if (stored != null) {
              itemsToUpsertLocal.add(PackingItem.fromJson(stored));
            }
          }
        }
      }

      // 2.5 Itinerary Items (owned + every item of shared trips)
      final itinBases = await _dbHelper.getSyncBases('itinerary_items');
      final remoteItin = <String, Map<String, dynamic>>{};
      Map<String, dynamic> itinFromDoc(Map<String, dynamic> d) =>
          ItineraryItem.fromMap(d).toMap();
      try {
        collect(
          remoteItin,
          await pull(
            ['itinerary_items:owner'],
            firestore
                .collection('itinerary_items')
                .where('user_id', isEqualTo: uid),
          ),
          itinFromDoc,
          itinIdsToHardDelete,
        );
      } catch (e) {
        debugPrint('[SyncEngine] Itinerary pull notice: $e');
      }
      await pullShared(
        'itinerary_items',
        remoteItin,
        itinFromDoc,
        itinIdsToHardDelete,
      );

      final rawLocalItin = await _dbHelper.getItineraryItems(
        userId: uid,
        includeDeleted: false,
      );
      for (final localItem in rawLocalItin.map(ItineraryItem.fromMap)) {
        final stored = await syncRecord(
          'itinerary_items',
          localItem.id,
          local: localItem.toMap(),
          remote: remoteItin.remove(localItem.id),
          base: itinBases[localItem.id],
          canPush: writable(localItem.tripId),
        );
        if (stored != null) {
          itinToUpsertLocal.add(ItineraryItem.fromMap(stored));
        }
      }
      for (final entry in remoteItin.entries) {
        final stored = await syncRecord(
          'itinerary_items',
          entry.key,
          local: null,
          remote: entry.value,
          base: null,
          canPush: false,
        );
        if (stored != null) {
          itinToUpsertLocal.add(ItineraryItem.fromMap(stored));
        }
      }

      // 2.6 Settlements of shared trips (v17). Records are immutable, so only presence and the
      // undo flag sync: pull new ones, apply remote undos, push the ones this user recorded.
      final settlementBases = await _dbHelper.getSyncBases('settlements');
      final remoteSettlements = <String, Map<String, dynamic>>{};
      await pullShared(
        'settlements',
        remoteSettlements,
        (d) => Settlement.fromMap(d).toJson(),
        settlementIdsToHardDelete,
      );
      final localSettlements = await _dbHelper.getSettlements();
      final localSettlementIds = localSettlements.map((e) => e.id).toSet();
      for (final settlement in localSettlements) {
        final remote = remoteSettlements[settlement.id];
        if (remote != null) {
          if (remote['is_deleted'] == 1) {
            settlementIdsToHardDelete.add(settlement.id);
          } else {
            confirmedBases[('settlements', settlement.id)] = remote;
          }
        } else if (!settlementBases.containsKey(settlement.id) &&
            settlement.userId == uid &&
            writable(settlement.tripId)) {
          await syncRecord(
            'settlements',
            settlement.id,
            local: settlement.toJson(),
            remote: null,
            base: null,
            canPush: true,
          );
        }
      }
      for (final entry in remoteSettlements.entries) {
        if (localSettlementIds.contains(entry.key) ||
            entry.value['is_deleted'] == 1) {
          continue;
        }
        settlementsToUpsertLocal.add(Settlement.fromMap(entry.value));
        confirmedBases[('settlements', entry.key)] = entry.value;
        processedItems++;
      }

      // Commit any pending Firestore WriteBatch operations
      await commitPendingBatch();

      // Restore missing files for documents pulled from cloud vault
      final resolvedDocsToUpsert = <VaultDocument>[];
      try {
        final appDir = await getApplicationDocumentsDirectory();
        final vaultDir = Directory(p.join(appDir.path, 'vault_docs'));
        if (!await vaultDir.exists()) {
          await vaultDir.create(recursive: true);
        }

        for (final doc in docsToUpsertLocal) {
          var updatedDoc = doc;
          final localFile = File(doc.filePath);
          final fileExists = await localFile.exists();

          if (!fileExists) {
            Uint8List? fileBytes;

            // 1. Prioritize restoring from Firebase Storage
            if (isFirebaseReady) {
              try {
                final storage = _storageInstance ?? FirebaseStorage.instance;
                final sp =
                    (doc.storagePath != null && doc.storagePath!.isNotEmpty)
                    ? doc.storagePath!
                    : 'users/${doc.userId}/vault/${doc.id}.bin';
                final data = await storage.ref(sp).getData();
                if (data != null && data.isNotEmpty) {
                  fileBytes = SecurityService.instance.isEncrypted(data)
                      ? await SecurityService.instance.decryptBytes(
                          data,
                          userId: doc.userId,
                        )
                      : data;
                }
              } catch (e) {
                debugPrint(
                  '[SyncEngine] Storage download notice, falling back to legacy chunks: $e',
                );
              }
            }

            // 2. Legacy fallback: cloudDataBase64
            if (fileBytes == null &&
                doc.cloudDataBase64 != null &&
                doc.cloudDataBase64!.isNotEmpty) {
              try {
                fileBytes = base64Decode(doc.cloudDataBase64!);
              } catch (_) {}
            } else if (fileBytes == null && doc.fileSizeBytes > 0) {
              // 3. Legacy fallback: chunks subcollection in Firestore
              try {
                QuerySnapshot<Map<String, dynamic>>? chunksSnap;
                try {
                  chunksSnap = await firestore
                      .collection('documents')
                      .doc(doc.id)
                      .collection('chunks')
                      .orderBy('index')
                      .get();
                } catch (e) {
                  debugPrint(
                    '[SyncEngine] ordered chunks query notice, trying unindexed get: $e',
                  );
                  chunksSnap = await firestore
                      .collection('documents')
                      .doc(doc.id)
                      .collection('chunks')
                      .get();
                }

                if (chunksSnap.docs.isNotEmpty) {
                  final sortedDocs = chunksSnap.docs.toList()
                    ..sort((a, b) {
                      final idxA = (a.data()['index'] as num?)?.toInt() ?? 0;
                      final idxB = (b.data()['index'] as num?)?.toInt() ?? 0;
                      return idxA.compareTo(idxB);
                    });
                  final buffer = StringBuffer();
                  for (final c in sortedDocs) {
                    final piece = c.data()['chunk'] as String?;
                    if (piece != null && piece.isNotEmpty) buffer.write(piece);
                  }
                  final chunkedStr = buffer.toString().trim();
                  if (chunkedStr.isNotEmpty) {
                    var cleanChunked = chunkedStr;
                    if (cleanChunked.contains(',')) {
                      cleanChunked = cleanChunked.split(',').last;
                    }
                    fileBytes = base64Decode(cleanChunked);
                  }
                }
              } catch (e) {
                debugPrint('[SyncEngine] Error restoring chunked document: $e');
              }
            }

            if (fileBytes != null) {
              try {
                final ext =
                    doc.fileExtension ??
                    (doc.filePath.split('.').length > 1
                        ? doc.filePath.split('.').last
                        : 'bin');
                final restoredPath = p.join(
                  vaultDir.path,
                  '${doc.id}_restored.$ext',
                );
                final restoredFile = File(restoredPath);
                final encryptedBytes = await SecurityService.instance
                    .encryptBytes(fileBytes, userId: doc.userId);
                await restoredFile.writeAsBytes(encryptedBytes);

                String? migratedStoragePath = doc.storagePath;
                // Auto-migration: if document was recovered from legacy chunks/base64, migrate to Firebase Storage
                if ((migratedStoragePath == null ||
                        migratedStoragePath.isEmpty) &&
                    isFirebaseReady) {
                  try {
                    final storage =
                        _storageInstance ?? FirebaseStorage.instance;
                    final sp = 'users/${doc.userId}/vault/${doc.id}.bin';
                    await storage
                        .ref(sp)
                        .putData(
                          encryptedBytes,
                          SettableMetadata(
                            contentType: 'application/octet-stream',
                          ),
                        );
                    migratedStoragePath = sp;
                  } catch (migErr) {
                    debugPrint(
                      '[SyncEngine] Auto-migration to Firebase Storage notice: $migErr',
                    );
                  }
                }

                updatedDoc = doc.copyWith(
                  filePath: restoredPath,
                  storagePath: migratedStoragePath,
                );
              } catch (e) {
                debugPrint('[SyncEngine] Error writing restored file: $e');
              }
            }
          }
          resolvedDocsToUpsert.add(updatedDoc);
        }
      } catch (e) {
        debugPrint(
          '[SyncEngine] Error preparing vault directory for restore: $e',
        );
        resolvedDocsToUpsert.addAll(docsToUpsertLocal);
      }

      // Final sanity filtering: ensure no queued deleted IDs are in upsert lists!
      tripsToUpsertLocal.removeWhere((t) => tripIdsToHardDelete.contains(t.id));
      expensesToUpsertLocal.removeWhere(
        (e) => expenseIdsToHardDelete.contains(e.id),
      );
      resolvedDocsToUpsert.removeWhere(
        (d) => docIdsToHardDelete.contains(d.id),
      );
      itemsToUpsertLocal.removeWhere((i) => itemIdsToHardDelete.contains(i.id));

      // SQLite Transactions: Atomic update on local SQLite to avoid UI freezing
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        // 1. Execute queued local hard deletes
        for (final id in tripIdsToHardDelete) {
          await txn.delete(
            AppConstants.tableTrips,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        for (final id in expenseIdsToHardDelete) {
          await txn.delete(
            AppConstants.tableExpenses,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        for (final id in docIdsToHardDelete) {
          await txn.delete(
            AppConstants.tableDocuments,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        for (final id in itemIdsToHardDelete) {
          await txn.delete(
            AppConstants.tableChecklistItems,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        for (final id in itinIdsToHardDelete) {
          await txn.delete(
            AppConstants.tableItineraryItems,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        for (final id in settlementIdsToHardDelete) {
          await txn.delete(
            AppConstants.tableSettlements,
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        // 2. Execute queued local upserts (LWW remote wins & new remote items)
        for (final trip in tripsToUpsertLocal) {
          try {
            final effectiveTrip = trip.userId.isNotEmpty
                ? trip
                : trip.copyWith(userId: uid);
            await txn.insert(
              AppConstants.tableTrips,
              effectiveTrip.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } catch (e) {
            debugPrint('[SyncEngine] Local trip upsert error: $e');
          }
        }
        for (final expense in expensesToUpsertLocal) {
          try {
            final effectiveExpense = expense.userId.isNotEmpty
                ? expense
                : expense.copyWith(userId: uid);
            await txn.insert(
              AppConstants.tableExpenses,
              effectiveExpense.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } catch (e) {
            debugPrint('[SyncEngine] Local expense upsert error: $e');
          }
        }
        for (final doc in resolvedDocsToUpsert) {
          try {
            await txn.insert(
              AppConstants.tableDocuments,
              doc.copyWith(userId: uid).toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } catch (e) {
            debugPrint('[SyncEngine] Local document upsert error: $e');
          }
        }
        for (final item in itemsToUpsertLocal) {
          try {
            await txn.insert(
              AppConstants.tableChecklistItems,
              item.copyWith(userId: uid).toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } catch (e) {
            debugPrint('[SyncEngine] Local checklist item upsert error: $e');
          }
        }
        for (final item in itinToUpsertLocal) {
          try {
            final effectiveItem = item.userId.isNotEmpty
                ? item
                : item.copyWith(userId: uid);
            await txn.insert(
              AppConstants.tableItineraryItems,
              effectiveItem.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } catch (e) {
            debugPrint('[SyncEngine] Local itinerary upsert error: $e');
          }
        }

        for (final settlement in settlementsToUpsertLocal) {
          try {
            await txn.insert(
              AppConstants.tableSettlements,
              settlement.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } catch (e) {
            debugPrint('[SyncEngine] Local settlement upsert error: $e');
          }
        }

        // Deduplicate checklist items atomically in SQLite after sync upsert
        await _dbHelper.deduplicateChecklistItems(executor: txn, userId: uid);

        // 3. Sync v2 bases: atomic with the upserts above, dropped for hard-deleted records
        for (final entry in confirmedBases.entries) {
          await _dbHelper.setSyncBase(
            entry.key.$1,
            entry.key.$2,
            entry.value,
            executor: txn,
          );
        }
        for (final (collection, ids) in [
          ('trips', tripIdsToHardDelete),
          ('expenses', expenseIdsToHardDelete),
          ('documents', docIdsToHardDelete),
          ('checklist_items', itemIdsToHardDelete),
          ('itinerary_items', itinIdsToHardDelete),
          ('settlements', settlementIdsToHardDelete),
        ]) {
          for (final id in ids) {
            await _dbHelper.deleteSyncBase(collection, id, executor: txn);
          }
        }

        // 4. Advance the delta cursors and last_synced_at only when every batch committed (D1)
        if (!batchCommitFailed) {
          final syncedAt = DateTime.fromMillisecondsSinceEpoch(syncStartTime)
              .toIso8601String();
          for (final entry in {
            ...newCursors.map((k, v) => MapEntry('cursor:$k', v)),
            'sync_engine_last_synced_at': syncStartTime,
          }.entries) {
            await txn.insert(AppConstants.tableSyncMetadata, {
              'key': entry.key,
              'value': syncedAt,
              'last_synced_at': entry.value,
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        } else {
          debugPrint(
            '[SyncEngine] Skipping cursor / last_synced_at update: at least one batch failed.',
          );
        }
      });

      // 4. Meter and sync aggregate vault storage to users/{uid} profile in Firestore
      try {
        final totalStorage = await _dbHelper.getTotalVaultStorageBytes(
          userId: uid,
        );
        // #3: only write when the value actually changed.
        final cachedUserDoc = _latestUserDocUid == uid
            ? _latestUserDocData
            : null;
        final remoteStorage = cachedUserDoc == null
            ? null
            : cachedUserDoc['totalVaultStorageBytes'];
        final knownValue =
            _lastReportedVaultBytes ??
            (remoteStorage is num ? remoteStorage.toInt() : null);
        if (knownValue != totalStorage) {
          await firestore.collection('users').doc(uid).set({
            'totalVaultStorageBytes': totalStorage,
            'storage_updated_at': syncStartTime,
          }, SetOptions(merge: true));
        }
        _lastReportedVaultBytes = totalStorage;
      } catch (e) {
        debugPrint('[SyncEngine] Storage metering update notice: $e');
      }

      // Mark sync as completed and up to date (+ #14 cloud quota flag for the UI)
      state = state.copyWith(
        status: SyncStatus.upToDate,
        lastSyncTime: DateTime.fromMillisecondsSinceEpoch(syncStartTime),
        syncedCount: processedItems,
        isCloudQuotaExceeded: quotaSkippedFiles > 0,
        quotaSkippedFiles: quotaSkippedFiles,
      );
      _recordSyncLog(
        status: 'upToDate',
        itemsSynced: processedItems,
        conflictsResolved: stats.conflicts,
        timestamp: DateTime.fromMillisecondsSinceEpoch(syncStartTime),
      );

      try {
        await PreferencesService.instance.addSyncReads(
          uid,
          stats.docsRead,
          DateTime.now(),
        );
      } catch (_) {}

      // Reset retry count on successful sync
      _retryCount = 0;
      _retryTimer?.cancel();

      // Live listeners for shared trips in the K7 window; older ones follow the delta sync.
      for (final trip in [...localTrips, ...tripsToUpsertLocal]) {
        listenIfLive(trip);
      }

      // Refresh active domain UI controllers when remote mutations occurred
      final r = ref;
      if (r != null) {
        try {
          if (tripsToUpsertLocal.isNotEmpty || tripIdsToHardDelete.isNotEmpty) {
            r.read(tripControllerProvider.notifier).loadTrips(userId: uid);
          }
          if (itemsToUpsertLocal.isNotEmpty || itemIdsToHardDelete.isNotEmpty) {
            r.read(checklistControllerProvider.notifier).loadItems(userId: uid);
          }
          if (docsToUpsertLocal.isNotEmpty || docIdsToHardDelete.isNotEmpty) {
            r.read(vaultControllerProvider.notifier).loadDocuments(userId: uid);
          }
          if (itinToUpsertLocal.isNotEmpty || itinIdsToHardDelete.isNotEmpty) {
            for (final t in localTrips) {
              r.read(itineraryControllerFamily(t.id).notifier).loadItinerary();
            }
          }
          if (settlementsToUpsertLocal.isNotEmpty ||
              settlementIdsToHardDelete.isNotEmpty) {
            for (final tripId in {
              ...settlementsToUpsertLocal.map((e) => e.tripId),
            }) {
              r.read(expenseControllerProvider(tripId).notifier).loadExpenses();
            }
          }
          r
              .read(travelMapControllerProvider.notifier)
              .loadCountries(userId: uid);
        } catch (_) {}
      }
    } catch (e) {
      state = state.copyWith(
        status: SyncStatus.failed,
        errorMessage: e.toString(),
      );
      _recordSyncLog(
        status: 'failed',
        itemsSynced: 0,
        errorMessage: e.toString(),
      );
      _scheduleRetry();
    } finally {
      _isSyncing = false;
    }
  }

  /// Appends diagnostic sync attempt log into persistent local preferences
  void _recordSyncLog({
    required String status,
    int itemsSynced = 0,
    int conflictsResolved = 0,
    String? errorMessage,
    DateTime? timestamp,
  }) {
    try {
      final now = timestamp ?? DateTime.now();
      final entry = SyncLogEntry(
        id: 'sync_${now.millisecondsSinceEpoch}',
        timestamp: now,
        status: status,
        itemsSynced: itemsSynced,
        conflictsResolved: conflictsResolved,
        errorMessage: errorMessage,
      );
      PreferencesService.instance.addSyncHistoryItem(entry.toJson());
    } catch (e) {
      debugPrint('[SyncEngine] Log record notice: $e');
    }
  }
}

/// Riverpod Provider exposing the two-way sync engine
final syncEngineProvider = StateNotifierProvider<SyncEngine, SyncState>((ref) {
  final engine = SyncEngine(ref: ref);
  ref.listen<User?>(authUserProvider, (prev, next) {
    if (next != null) {
      engine.listenToUserDoc(next.uid);
      // Auto-trigger full two-way sync as soon as user logs in or switches
      engine.performSync();
    } else {
      engine.cancelUserDocSubscription();
    }
  });
  final initialUser = ref.read(authUserProvider);
  if (initialUser != null) {
    engine.listenToUserDoc(initialUser.uid);
    // Cold start auto-sync if user is already authenticated
    Future.microtask(() => engine.performSync());
  }
  return engine;
});
