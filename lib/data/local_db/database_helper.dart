import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/currency_service.dart';
import '../../features/budget/domain/trip.dart';
import '../../features/budget/domain/expense.dart';
import '../../features/budget/domain/settlement.dart';
import '../../features/vault/domain/document.dart';
import '../../features/checklist/domain/packing_item.dart';
import '../../features/checklist/domain/canonical_packing_catalog.dart';

part 'budget_dao.dart';
part 'checklist_dao.dart';
part 'search_dao.dart';
part 'sync_queue_dao.dart';
part 'travel_map_dao.dart';
part 'trip_dao.dart';
part 'vault_dao.dart';

/// SQLite Database Helper providing offline-first local persistence, multi-tenant security, and soft-delete CRUD
class DatabaseHelper
    with
        _SyncQueueDao,
        _TripDao,
        _BudgetDao,
        _VaultDao,
        _ChecklistDao,
        _TravelMapDao,
        _SearchDao {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  @override
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(AppConstants.databaseName);
    return _database!;
  }

  /// Resolves current authenticated user UID safely
  @override
  String get _currentUserId {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  String? get _currentUserEmail {
    try {
      final email = FirebaseAuth.instance.currentUser?.email?.trim();
      return (email == null || email.isEmpty) ? null : email;
    } catch (_) {
      return null;
    }
  }

  /// #16 Account isolation: a signed-in user sees only their own trips and shared trips that
  /// explicitly list them (uid or e-mail) as a collaborator. Guest (empty / NULL user_id) rows
  /// are migrated to the account at sign-in and are never shown to a signed-in account.
  /// SQL pre-filter: own rows + rows carrying share metadata; the exact membership check
  /// happens in Dart on the decoded collaborator list.
  static const String _tripOwnerOrShareCandidateSql =
      "(user_id = ? OR is_shared = 1 OR collaborators <> '[]')";
  static const String _guestTripsSql = "(user_id = '' OR user_id IS NULL)";

  @visibleForTesting
  static bool isTripVisibleTo(Trip trip, String uid, {String? email}) {
    if (trip.userId == uid) return true;
    if (trip.collaborators.contains(uid)) return true;
    if (email != null && email.isNotEmpty) {
      final lower = email.toLowerCase();
      return trip.collaborators.any((c) => c.trim().toLowerCase() == lower);
    }
    return false;
  }

  Future<Database> _initDB(String fileName) async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final path = join(documentsDirectory.path, fileName);

    final db = await openDatabase(
      path,
      version: AppConstants.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onUpgrade: _onUpgradeDB,
    );

    // Self-healing schema validation on open: guarantees missing columns are added on any existing device
    await _ensureSchemaIntegrity(db);

    return db;
  }

  /// Verifies critical table columns exist and dynamically creates them if missing
  static Future<void> _ensureSchemaIntegrity(Database db) async {
    // 1. Checklist Items table integrity
    try {
      final info = await db.rawQuery(
        'PRAGMA table_info(${AppConstants.tableChecklistItems})',
      );
      final cols = info
          .map((row) => (row['name'] as String?)?.toLowerCase())
          .toSet();
      if (!cols.contains('assigned_to')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableChecklistItems} ADD COLUMN assigned_to TEXT',
        );
      }
      if (!cols.contains('packed_by')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableChecklistItems} ADD COLUMN packed_by TEXT',
        );
      }
      if (!cols.contains('user_id')) {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableChecklistItems} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      }
    } catch (_) {}

    // 2. Documents table integrity (crucial for is_private column and cloud sync resilience)
    try {
      final docInfo = await db.rawQuery(
        'PRAGMA table_info(${AppConstants.tableDocuments})',
      );
      final docCols = docInfo
          .map((row) => (row['name'] as String?)?.toLowerCase())
          .toSet();
      if (!docCols.contains('is_private')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN is_private INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!docCols.contains('cloud_data_base64')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN cloud_data_base64 TEXT',
        );
      }
      if (!docCols.contains('storage_path')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN storage_path TEXT',
        );
      }
      if (!docCols.contains('file_extension')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN file_extension TEXT',
        );
      }
      if (!docCols.contains('file_size_bytes')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN file_size_bytes INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!docCols.contains('sub_category')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN sub_category TEXT',
        );
      }
      if (!docCols.contains('trip_id')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN trip_id TEXT',
        );
      }
      if (!docCols.contains('file_type')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN file_type TEXT',
        );
      }
      if (!docCols.contains('notes')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN notes TEXT',
        );
      }
      if (!docCols.contains('user_id')) {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      }
    } catch (_) {}

    // 3. Trips table integrity
    try {
      final tripInfo = await db.rawQuery(
        'PRAGMA table_info(${AppConstants.tableTrips})',
      );
      final tripCols = tripInfo
          .map((row) => (row['name'] as String?)?.toLowerCase())
          .toSet();
      if (!tripCols.contains('country_code')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN country_code TEXT',
        );
      }
      if (!tripCols.contains('transport_mode')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN transport_mode TEXT',
        );
      }
      if (!tripCols.contains('notes')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN notes TEXT',
        );
      }
      if (!tripCols.contains('user_id')) {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      }
    } catch (_) {}

    // 4. Expenses table integrity
    try {
      final expInfo = await db.rawQuery(
        'PRAGMA table_info(${AppConstants.tableExpenses})',
      );
      final expCols = expInfo
          .map((row) => (row['name'] as String?)?.toLowerCase())
          .toSet();
      if (!expCols.contains('payment_method')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN payment_method TEXT',
        );
      }
      if (!expCols.contains('notes')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN notes TEXT',
        );
      }
      if (!expCols.contains('user_id')) {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      }
      if (!expCols.contains('created_by_name')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN created_by_name TEXT',
        );
      }
      for (final col in _v16ExpenseColumns.entries) {
        if (!expCols.contains(col.key)) {
          await db.execute(
            'ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN ${col.key} ${col.value}',
          );
        }
      }
    } catch (_) {}

    // 4b. v17 columns, settlements table and indexes (all idempotent)
    try {
      await _addMissingV17Schema(db);
    } catch (e) {
      debugPrint('[DatabaseHelper] v17 schema integrity notice: $e');
    }

    // 5. Itinerary Items table integrity
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS ${AppConstants.tableItineraryItems} (
          id TEXT PRIMARY KEY NOT NULL,
          user_id TEXT NOT NULL,
          trip_id TEXT NOT NULL,
          day_number INTEGER NOT NULL,
          date TEXT NOT NULL,
          time TEXT,
          end_time TEXT,
          title TEXT NOT NULL,
          description TEXT,
          location TEXT,
          category TEXT NOT NULL DEFAULT 'sightseeing',
          cost REAL,
          currency TEXT,
          is_completed INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          created_by_name TEXT,
          FOREIGN KEY (trip_id) REFERENCES ${AppConstants.tableTrips}(id) ON DELETE CASCADE
        )
      ''');
      final itinInfo = await db.rawQuery(
        'PRAGMA table_info(${AppConstants.tableItineraryItems})',
      );
      final itinCols = itinInfo
          .map((row) => (row['name'] as String?)?.toLowerCase())
          .toSet();
      if (!itinCols.contains('created_by_name')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableItineraryItems} ADD COLUMN created_by_name TEXT',
        );
      }
      if (!itinCols.contains('order_index')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableItineraryItems} ADD COLUMN order_index INTEGER NOT NULL DEFAULT 0',
        );
      }
    } catch (_) {}
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Trips Table (Multi-tenant with user_id)
    await db.execute('''
      CREATE TABLE ${AppConstants.tableTrips} (
        id TEXT PRIMARY KEY NOT NULL,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        destination TEXT NOT NULL,
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        default_currency TEXT NOT NULL,
        budget_limit REAL,
        country_code TEXT,
        transport_mode TEXT,
        notes TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        is_shared INTEGER NOT NULL DEFAULT 0,
        invite_code TEXT,
        collaborators TEXT NOT NULL DEFAULT '[]',
        shared_role TEXT,
        member_roles TEXT NOT NULL DEFAULT '{}'
      )
    ''');

    // 2. Expenses Table (Multi-tenant with user_id)
    await db.execute('''
      CREATE TABLE ${AppConstants.tableExpenses} (
        id TEXT PRIMARY KEY NOT NULL,
        user_id TEXT NOT NULL,
        trip_id TEXT NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        amount_minor INTEGER,
        currency TEXT NOT NULL,
        category TEXT NOT NULL,
        date TEXT NOT NULL,
        payment_method TEXT,
        notes TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_by_name TEXT,
        order_index INTEGER NOT NULL DEFAULT 0,
        paid_by_name TEXT,
        exchange_rate_to_trip REAL,
        trip_currency_snapshot TEXT,
        paid_by_uid TEXT,
        split_among TEXT,
        split_amounts TEXT,
        FOREIGN KEY (trip_id) REFERENCES ${AppConstants.tableTrips}(id) ON DELETE CASCADE
      )
    ''');

    // 3. Document Vault Table (Multi-tenant with user_id)
    await db.execute('''
      CREATE TABLE ${AppConstants.tableDocuments} (
        id TEXT PRIMARY KEY NOT NULL,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        sub_category TEXT,
        local_image_path TEXT NOT NULL,
        trip_id TEXT,
        file_type TEXT,
        notes TEXT,
        file_size_bytes INTEGER NOT NULL DEFAULT 0,
        cloud_data_base64 TEXT,
        storage_path TEXT,
        file_extension TEXT,
        is_private INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        expiry_date INTEGER
      )
    ''');

    // 4. Checklist Items Table (Multi-tenant with user_id)
    await db.execute('''
      CREATE TABLE ${AppConstants.tableChecklistItems} (
        id TEXT PRIMARY KEY NOT NULL,
        user_id TEXT NOT NULL,
        trip_id TEXT,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        is_packed INTEGER NOT NULL DEFAULT 0,
        tag TEXT NOT NULL DEFAULT 'CARRY-ON',
        compartment TEXT NOT NULL DEFAULT 'Main Cabin',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        assigned_to TEXT,
        packed_by TEXT,
        assigned_to_uid TEXT,
        FOREIGN KEY (trip_id) REFERENCES ${AppConstants.tableTrips}(id) ON DELETE SET NULL
      )
    ''');

    // 5. Sync Metadata Table
    await db.execute('''
      CREATE TABLE ${AppConstants.tableSyncMetadata} (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL,
        last_synced_at INTEGER NOT NULL
      )
    ''');

    // 6. Travel Map Table (Multi-tenant with user_id)
    await db.execute('''
      CREATE TABLE ${AppConstants.tableTravelMap} (
        code TEXT NOT NULL,
        user_id TEXT NOT NULL,
        status TEXT NOT NULL,
        visited_date INTEGER,
        notes TEXT,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (user_id, code)
      )
    ''');

    // 7. Itinerary Items Table (Multi-tenant with user_id)
    await db.execute('''
      CREATE TABLE ${AppConstants.tableItineraryItems} (
        id TEXT PRIMARY KEY NOT NULL,
        user_id TEXT NOT NULL,
        trip_id TEXT NOT NULL,
        day_number INTEGER NOT NULL,
        date TEXT NOT NULL,
        time TEXT,
        end_time TEXT,
        title TEXT NOT NULL,
        description TEXT,
        location TEXT,
        category TEXT NOT NULL DEFAULT 'sightseeing',
        cost REAL,
        currency TEXT,
        is_completed INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_by_name TEXT,
        order_index INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (trip_id) REFERENCES ${AppConstants.tableTrips}(id) ON DELETE CASCADE
      )
    ''');

    // 8. Settlements Table (v17): recorded "paid back" transfers, never part of spending totals
    await db.execute(_settlementsTableSql);

    await _createIndexes(db);
  }

  Future<void> _onUpgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN country_code TEXT',
        );
        await db.execute(
          'ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN transport_mode TEXT',
        );
        await db.execute(
          'ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN notes TEXT',
        );
      } catch (_) {}

      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN payment_method TEXT',
        );
        await db.execute(
          'ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN notes TEXT',
        );
      } catch (_) {}
    }

    if (oldVersion < 3) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN trip_id TEXT',
        );
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN file_type TEXT',
        );
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN notes TEXT',
        );
      } catch (_) {}
    }

    if (oldVersion < 4) {
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS ${AppConstants.tableChecklistItems} (
            id TEXT PRIMARY KEY NOT NULL,
            user_id TEXT NOT NULL DEFAULT '',
            trip_id TEXT,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            quantity INTEGER NOT NULL DEFAULT 1,
            is_packed INTEGER NOT NULL DEFAULT 0,
            tag TEXT NOT NULL DEFAULT 'CARRY-ON',
            compartment TEXT NOT NULL DEFAULT 'Main Cabin',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (trip_id) REFERENCES ${AppConstants.tableTrips}(id) ON DELETE SET NULL
          )
        ''');
      } catch (_) {}
    }

    if (oldVersion < 5) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN sub_category TEXT',
        );
      } catch (_) {}
    }

    // Version 6: Multi-tenant user_id column migration for security isolation
    if (oldVersion < 6) {
      try {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableTrips} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      } catch (_) {}
      try {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      } catch (_) {}
      try {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      } catch (_) {}
      try {
        await db.execute(
          "ALTER TABLE ${AppConstants.tableChecklistItems} ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
        );
      } catch (_) {}
    }

    // Version 7: Add file_size_bytes column to documents table for storage metering
    if (oldVersion < 7) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN file_size_bytes INTEGER NOT NULL DEFAULT 0',
        );
      } catch (_) {}
    }

    // Version 8: Deduplicate checklist items sharing canonical key or normalized title
    if (oldVersion < 8) {
      try {
        await deduplicateChecklistItems(executor: db);
      } catch (_) {}
    }

    // Version 9: Add cloud_data_base64 and file_extension for cloud vault backup & recovery
    if (oldVersion < 9) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN cloud_data_base64 TEXT',
        );
      } catch (_) {}
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN file_extension TEXT',
        );
      } catch (_) {}
    }

    // Version 10: Add assigned_to and packed_by columns to checklist_items table
    if (oldVersion < 10) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableChecklistItems} ADD COLUMN assigned_to TEXT',
        );
      } catch (_) {}
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableChecklistItems} ADD COLUMN packed_by TEXT',
        );
      } catch (_) {}
    }

    // Version 11: Add travel_map table for offline-first and persistent marked countries across app reinstall
    if (oldVersion < 11) {
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS ${AppConstants.tableTravelMap} (
            code TEXT NOT NULL,
            user_id TEXT NOT NULL,
            status TEXT NOT NULL,
            visited_date INTEGER,
            notes TEXT,
            updated_at INTEGER NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (user_id, code)
          )
        ''');
      } catch (_) {}
    }

    // Version 12: Add is_private column to documents table for vault privacy isolation
    if (oldVersion < 12) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableDocuments} ADD COLUMN is_private INTEGER NOT NULL DEFAULT 0',
        );
      } catch (_) {}
    }

    // Version 13: Add itinerary_items table for day-by-day activity planning
    if (oldVersion < 13) {
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS ${AppConstants.tableItineraryItems} (
            id TEXT PRIMARY KEY NOT NULL,
            user_id TEXT NOT NULL,
            trip_id TEXT NOT NULL,
            day_number INTEGER NOT NULL,
            date TEXT NOT NULL,
            time TEXT,
            end_time TEXT,
            title TEXT NOT NULL,
            description TEXT,
            location TEXT,
            category TEXT NOT NULL DEFAULT 'sightseeing',
            cost REAL,
            currency TEXT,
            is_completed INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (trip_id) REFERENCES ${AppConstants.tableTrips}(id) ON DELETE CASCADE
          )
        ''');
      } catch (_) {}
    }

    // Version 14: Add end_time column to itinerary_items table for dual time support
    if (oldVersion < 14) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableItineraryItems} ADD COLUMN end_time TEXT',
        );
      } catch (_) {}
    }

    // Version 15: Add order_index column to itinerary_items table for manual drag & drop reordering
    if (oldVersion < 15) {
      try {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableItineraryItems} ADD COLUMN order_index INTEGER NOT NULL DEFAULT 0',
        );
      } catch (_) {}
    }

    // Version 16: payer attribution + exchange rate frozen at entry time (NULL on legacy rows = live rate)
    if (oldVersion < 16) {
      for (final col in _v16ExpenseColumns.entries) {
        try {
          await db.execute(
            'ALTER TABLE ${AppConstants.tableExpenses} ADD COLUMN ${col.key} ${col.value}',
          );
        } catch (_) {}
      }
    }

    // Version 17: collaboration columns out of trips.notes, split / payer ids, settlements,
    // document expiry and indexes. Runs inside sqflite's upgrade transaction (all or nothing).
    if (oldVersion < 17 && newVersion >= 17) {
      await _addMissingV17Schema(db);
      await _moveLegacyCollabNotes(db);
    }

    // Version 18: money as integer minor units (`amount_minor`), backfilled from `amount`.
    if (oldVersion < 18 && newVersion >= 18) {
      await _addAmountMinor(db);
    }

    // Version 19: packing item assignee on shared trips (O6). Idempotent.
    if (oldVersion < 19 && newVersion >= 19) {
      final info = await db.rawQuery(
        'PRAGMA table_info(${AppConstants.tableChecklistItems})',
      );
      if (info.isNotEmpty && !info.any((c) => c['name'] == 'assigned_to_uid')) {
        await db.execute(
          'ALTER TABLE ${AppConstants.tableChecklistItems} ADD COLUMN assigned_to_uid TEXT',
        );
      }
    }
  }

  static const List<String> _moneyTables = [
    AppConstants.tableExpenses,
    AppConstants.tableSettlements,
  ];

  /// SQL for the minor-unit factor of a row's `currency` (mirrors [CurrencyService.minorFactor]).
  static String _minorFactorSql() {
    String list(Set<String> codes) => codes.map((c) => "'$c'").join(',');
    return 'CASE WHEN UPPER(TRIM(currency)) IN (${list(CurrencyService.zeroDecimalCurrencies)}) THEN 1 '
        'WHEN UPPER(TRIM(currency)) IN (${list(CurrencyService.threeDecimalCurrencies)}) THEN 1000 ELSE 100 END';
  }

  /// Adds `amount_minor` and fills it from the legacy REAL `amount` (half away from zero,
  /// like [CurrencyService.toMinor]). `updated_at` is untouched, so nothing re-syncs. Idempotent.
  static Future<void> _addAmountMinor(DatabaseExecutor db) async {
    for (final table in _moneyTables) {
      final info = await db.rawQuery('PRAGMA table_info($table)');
      if (info.isEmpty) continue;
      final hasColumn = info.any(
        (row) => (row['name'] as String?)?.toLowerCase() == 'amount_minor',
      );
      if (!hasColumn) {
        await db.execute('ALTER TABLE $table ADD COLUMN amount_minor INTEGER');
      }
      await db.execute(
        'UPDATE $table SET amount_minor = CAST(ROUND(amount * (${_minorFactorSql()})) AS INTEGER) '
        'WHERE amount_minor IS NULL',
      );
    }
  }

  static const Map<String, String> _v16ExpenseColumns = {
    'paid_by_name': 'TEXT',
    'exchange_rate_to_trip': 'REAL',
    'trip_currency_snapshot': 'TEXT',
  };

  static const Map<String, Map<String, String>> _v17Columns = {
    AppConstants.tableTrips: {
      'is_shared': 'INTEGER NOT NULL DEFAULT 0',
      'invite_code': 'TEXT',
      'collaborators': "TEXT NOT NULL DEFAULT '[]'",
      'shared_role': 'TEXT',
      'member_roles': "TEXT NOT NULL DEFAULT '{}'",
    },
    AppConstants.tableExpenses: {
      'paid_by_uid': 'TEXT',
      'split_among': 'TEXT',
      'split_amounts': 'TEXT',
    },
    AppConstants.tableDocuments: {'expiry_date': 'INTEGER'},
  };

  static const String _settlementsTableSql =
      '''
    CREATE TABLE IF NOT EXISTS ${AppConstants.tableSettlements} (
      id TEXT PRIMARY KEY NOT NULL,
      user_id TEXT NOT NULL,
      trip_id TEXT NOT NULL,
      from_uid TEXT NOT NULL,
      to_uid TEXT NOT NULL,
      amount REAL NOT NULL,
      amount_minor INTEGER,
      currency TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      is_deleted INTEGER NOT NULL DEFAULT 0,
      FOREIGN KEY (trip_id) REFERENCES ${AppConstants.tableTrips}(id) ON DELETE CASCADE
    )
  ''';

  /// Indexes for the hot query paths: per-trip lists and per-user sync scans, both filtered by
  /// `is_deleted`. `IF NOT EXISTS` makes them safe on fresh installs, upgrades and every open.
  @visibleForTesting
  static const List<String> indexStatements = [
    'CREATE INDEX IF NOT EXISTS idx_trips_user_deleted ON ${AppConstants.tableTrips}(user_id, is_deleted)',
    'CREATE INDEX IF NOT EXISTS idx_expenses_trip_deleted ON ${AppConstants.tableExpenses}(trip_id, is_deleted)',
    'CREATE INDEX IF NOT EXISTS idx_expenses_user_deleted ON ${AppConstants.tableExpenses}(user_id, is_deleted)',
    'CREATE INDEX IF NOT EXISTS idx_checklist_trip_deleted ON ${AppConstants.tableChecklistItems}(trip_id, is_deleted)',
    'CREATE INDEX IF NOT EXISTS idx_checklist_user_deleted ON ${AppConstants.tableChecklistItems}(user_id, is_deleted)',
    'CREATE INDEX IF NOT EXISTS idx_itinerary_trip_deleted ON ${AppConstants.tableItineraryItems}(trip_id, is_deleted, day_number)',
    'CREATE INDEX IF NOT EXISTS idx_itinerary_user_deleted ON ${AppConstants.tableItineraryItems}(user_id, is_deleted)',
    'CREATE INDEX IF NOT EXISTS idx_documents_user_deleted ON ${AppConstants.tableDocuments}(user_id, is_deleted)',
    'CREATE INDEX IF NOT EXISTS idx_documents_trip ON ${AppConstants.tableDocuments}(trip_id)',
    'CREATE INDEX IF NOT EXISTS idx_settlements_trip_deleted ON ${AppConstants.tableSettlements}(trip_id, is_deleted)',
  ];

  static Future<void> _createIndexes(DatabaseExecutor db) async {
    for (final sql in indexStatements) {
      try {
        await db.execute(sql);
      } catch (e) {
        debugPrint(
          '[DatabaseHelper] index notice: $e',
        ); // a missing legacy table must not block the rest
      }
    }
  }

  /// Adds whatever v17 column, table or index is missing. Idempotent.
  static Future<void> _addMissingV17Schema(DatabaseExecutor db) async {
    for (final table in _v17Columns.entries) {
      final info = await db.rawQuery('PRAGMA table_info(${table.key})');
      if (info.isEmpty) continue; // table absent (partial legacy schema)
      final cols = info
          .map((row) => (row['name'] as String?)?.toLowerCase())
          .toSet();
      for (final col in table.value.entries) {
        if (!cols.contains(col.key)) {
          await db.execute(
            'ALTER TABLE ${table.key} ADD COLUMN ${col.key} ${col.value}',
          );
        }
      }
    }
    await db.execute(_settlementsTableSql);
    await _createIndexes(db);
  }

  /// v17: moves the `<!--PB_COLLAB:json-->` block out of `trips.notes` into real columns and
  /// leaves only the user's own text in `notes`. `updated_at` is not touched (no sync churn).
  /// A block that cannot be decoded is left as is, so no note text is ever lost.
  static Future<void> _moveLegacyCollabNotes(DatabaseExecutor db) async {
    final rows = await db.query(
      AppConstants.tableTrips,
      columns: ['id', 'notes'],
      where: "notes LIKE '%<!--PB_COLLAB:%'",
    );
    for (final row in rows) {
      final raw = row['notes'] as String?;
      final legacy = Trip.decodeLegacyNotes(raw);
      if (legacy.notes == raw) continue;
      await db.update(
        AppConstants.tableTrips,
        {
          'notes': legacy.notes,
          'is_shared': legacy.isShared ? 1 : 0,
          'invite_code': legacy.inviteCode,
          'collaborators': jsonEncode(legacy.collaborators),
          'shared_role': legacy.sharedRole,
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
  }

  @visibleForTesting
  Future<void> createSchemaForTesting(Database db) =>
      _createDB(db, AppConstants.databaseVersion);

  @visibleForTesting
  Future<void> upgradeSchemaForTesting(
    Database db,
    int oldVersion,
    int newVersion,
  ) => _onUpgradeDB(db, oldVersion, newVersion);

  /// Points the singleton at an already-open database (in-memory FFI database in tests).
  @visibleForTesting
  static void setDatabaseForTesting(Database? db) => _database = db;

  /// Hard-deletes a shared trip and all of its child rows from this device only.
  /// Used when the user leaves (or is removed from) a trip someone else owns: no `is_deleted`
  /// tombstone is written, so nothing is queued for cloud deletion.
  Future<void> purgeLocalSharedTrip(String tripId) async {
    final db = await database;
    await db.transaction((txn) async {
      // checklist_items uses ON DELETE SET NULL, so children are removed explicitly.
      for (final table in [
        AppConstants.tableExpenses,
        AppConstants.tableChecklistItems,
        AppConstants.tableItineraryItems,
        AppConstants.tableSettlements,
      ]) {
        await txn.delete(table, where: 'trip_id = ?', whereArgs: [tripId]);
      }
      await txn.delete(
        AppConstants.tableTrips,
        where: 'id = ?',
        whereArgs: [tripId],
      );
    });
  }

  /// Completely wipes all local SQLite tables (useful for sign-outs)
  Future<void> clearAllData() async {
    if (_database == null) {
      try {
        final bindingName = WidgetsBinding.instance.runtimeType.toString();
        if (bindingName.contains('Test')) {
          return;
        }
      } catch (_) {}
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(AppConstants.tableExpenses);
      await txn.delete(AppConstants.tableChecklistItems);
      await txn.delete(AppConstants.tableDocuments);
      await txn.delete(AppConstants.tableTrips);
      await txn.delete(AppConstants.tableTravelMap);
      await txn.delete(AppConstants.tableItineraryItems);
      await txn.delete(AppConstants.tableSettlements);
      await txn.delete(AppConstants.tableSyncMetadata);
    });

    try {
      final appDir = await getApplicationDocumentsDirectory();
      final vaultDir = Directory(join(appDir.path, 'vault'));
      if (await vaultDir.exists()) {
        await vaultDir.delete(recursive: true);
      }
      final vaultDocsDir = Directory(join(appDir.path, 'vault_docs'));
      if (await vaultDocsDir.exists()) {
        await vaultDocsDir.delete(recursive: true);
      }
    } catch (_) {}
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
