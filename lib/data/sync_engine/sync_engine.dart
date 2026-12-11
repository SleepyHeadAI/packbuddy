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

part 'budget_sync_handler.dart';
part 'checklist_sync_handler.dart';
part 'itinerary_sync_handler.dart';
part 'notice_sync_handler.dart';
part 'shared_trip_listener.dart';
part 'sync_pass.dart';
part 'trip_sync_handler.dart';
part 'vault_sync_handler.dart';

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
  void listenToUserDoc(String uid) => _attachUserDocListener(uid);

  /// Cancels any active Firestore user profile and broadcast listener
  void cancelUserDocSubscription() {
    _userDocSubscription?.cancel();
    _userDocSubscription = null;
    _broadcastSubscription?.cancel();
    _broadcastSubscription = null;
    cancelAllSharedTripListeners();
  }

  /// Subscribes to real-time changes for a shared trip and its items & expenses (Phase 2)
  void listenToSharedTrip(String tripId) => _attachSharedTripListeners(tripId);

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

      final syncStartTime = DateTime.now().millisecondsSinceEpoch;
      final stats = _lastRunStats = SyncRunStats();

      final myEmail =
          _authInstance?.currentUser?.email ??
          (isFirebaseReady ? FirebaseAuth.instance.currentUser?.email : null);
      final readOnlyTripIds = (await _dbHelper.getTrips(userId: uid))
          .where((t) => !t.canEditBy(uid, email: myEmail))
          .map((t) => t.id)
          .toSet();
      final pass = _SyncPass(
        this,
        firestore,
        uid: uid,
        isFirebaseReady: isFirebaseReady,
        myEmail: myEmail,
        readOnlyTripIds: readOnlyTripIds,
        stats: stats,
      );

      // ===================================================================
      // ALGORITHM STEP 1: Process Soft-Deleted Records with LWW Conflict Check
      // If a remote edit is newer than the local deletion, remote edit wins.
      // Otherwise, batch delete from Firestore and queue hard delete in local SQLite.
      // ===================================================================
      await pass.deleteTrips();
      await pass.deleteExpenses();
      await pass.deleteDocuments();
      await pass.deleteChecklistItems();
      await pass.deleteItineraryItems();
      await pass.deleteSettlements();

      // Commit pending deletions immediately to Firestore before Step 2 reconciliation
      await pass.commitPendingBatch();

      // ===================================================================
      // ALGORITHM STEP 2 (Sync v2): field-level three-way reconciliation
      // One canonical owner query (`user_id`) per collection, delta reads on the server commit
      // time, and only changed fields written back (see SyncMerge).
      // ===================================================================
      await pass.reconcileTrips();
      await pass.reconcileExpenses();
      await pass.reconcileDocuments();
      await pass.reconcileChecklist();
      await pass.reconcileItinerary();
      await pass.reconcileSettlements();

      // Commit any pending Firestore WriteBatch operations
      await pass.commitPendingBatch();

      // Restore missing files for documents pulled from cloud vault
      await pass.restoreVaultFiles();

      await pass.applyLocal(syncStartTime);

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
        syncedCount: pass.processedItems,
        isCloudQuotaExceeded: pass.quotaSkippedFiles > 0,
        quotaSkippedFiles: pass.quotaSkippedFiles,
      );
      _recordSyncLog(
        status: 'upToDate',
        itemsSynced: pass.processedItems,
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
      for (final trip in [...pass.localTrips, ...pass.tripsToUpsertLocal]) {
        listenIfLive(trip);
      }

      // Refresh active domain UI controllers when remote mutations occurred
      final r = ref;
      if (r != null) {
        try {
          if (pass.tripsToUpsertLocal.isNotEmpty ||
              pass.tripIdsToHardDelete.isNotEmpty) {
            r.read(tripControllerProvider.notifier).loadTrips(userId: uid);
          }
          if (pass.itemsToUpsertLocal.isNotEmpty ||
              pass.itemIdsToHardDelete.isNotEmpty) {
            r.read(checklistControllerProvider.notifier).loadItems(userId: uid);
          }
          if (pass.docsToUpsertLocal.isNotEmpty ||
              pass.docIdsToHardDelete.isNotEmpty) {
            r.read(vaultControllerProvider.notifier).loadDocuments(userId: uid);
          }
          if (pass.itinToUpsertLocal.isNotEmpty ||
              pass.itinIdsToHardDelete.isNotEmpty) {
            for (final t in pass.localTrips) {
              r.read(itineraryControllerFamily(t.id).notifier).loadItinerary();
            }
          }
          if (pass.settlementsToUpsertLocal.isNotEmpty ||
              pass.settlementIdsToHardDelete.isNotEmpty) {
            for (final tripId in {
              ...pass.settlementsToUpsertLocal.map((e) => e.tripId),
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
