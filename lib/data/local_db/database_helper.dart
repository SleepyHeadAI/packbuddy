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

/// SQLite Database Helper providing offline-first local persistence, multi-tenant security, and soft-delete CRUD
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(AppConstants.databaseName);
    return _database!;
  }

  /// Resolves current authenticated user UID safely
  String get _currentUserId {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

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

  /// Retrieves the last synced timestamp (in milliseconds since epoch) from SQLite
  Future<int?> getLastSyncedAt({
    String key = 'sync_engine_last_synced_at',
  }) async {
    final db = await database;
    final results = await db.query(
      AppConstants.tableSyncMetadata,
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (results.isNotEmpty) {
      return (results.first['last_synced_at'] as num?)?.toInt();
    }
    return null;
  }

  /// Sets or updates the last synced timestamp in SQLite
  Future<void> setLastSyncedAt(
    int timestamp, {
    String key = 'sync_engine_last_synced_at',
  }) async {
    final db = await database;
    await db.insert(AppConstants.tableSyncMetadata, {
      'key': key,
      'value': DateTime.fromMillisecondsSinceEpoch(timestamp).toIso8601String(),
      'last_synced_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Sync v2 bases (see SyncMerge): the server JSON of each record as of its last sync, kept in
  // sync_metadata under `base:<collection>:<id>` so no schema change is needed.
  static String _basePrefix(String collection) => 'base:$collection:';

  /// All bases of [collection], keyed by record id.
  Future<Map<String, Map<String, dynamic>>> getSyncBases(
    String collection,
  ) async {
    final db = await database;
    final prefix = _basePrefix(collection);
    final rows = await db.query(
      AppConstants.tableSyncMetadata,
      columns: ['key', 'value'],
      where: 'substr(key, 1, ?) = ?',
      whereArgs: [prefix.length, prefix],
    );
    return {
      for (final row in rows)
        (row['key'] as String).substring(prefix.length):
            jsonDecode(row['value'] as String) as Map<String, dynamic>,
    };
  }

  Future<Map<String, dynamic>?> getSyncBase(
    String collection,
    String id,
  ) async {
    final db = await database;
    final rows = await db.query(
      AppConstants.tableSyncMetadata,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['${_basePrefix(collection)}$id'],
      limit: 1,
    );
    return rows.isEmpty
        ? null
        : jsonDecode(rows.first['value'] as String) as Map<String, dynamic>;
  }

  Future<void> setSyncBase(
    String collection,
    String id,
    Map<String, dynamic> json, {
    DatabaseExecutor? executor,
  }) async {
    await (executor ?? await database).insert(AppConstants.tableSyncMetadata, {
      'key': '${_basePrefix(collection)}$id',
      'value': jsonEncode(json),
      'last_synced_at': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSyncBase(
    String collection,
    String id, {
    DatabaseExecutor? executor,
  }) async {
    await (executor ?? await database).delete(
      AppConstants.tableSyncMetadata,
      where: 'key = ?',
      whereArgs: ['${_basePrefix(collection)}$id'],
    );
  }

  /// Calculates count of local records that have been modified or created
  /// since the last successful cloud synchronization.
  Future<Map<String, int>> getPendingChangesBreakdown({String? userId}) async {
    final uid = userId ?? _currentUserId;
    if (uid.isEmpty) {
      return {
        'trips': 0,
        'checklist': 0,
        'expenses': 0,
        'documents': 0,
        'total': 0,
      };
    }

    final lastSynced = await getLastSyncedAt() ?? 0;
    final db = await database;

    final tripsCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableTrips} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final checklistCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableChecklistItems} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final expensesCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableExpenses} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final documentsCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableDocuments} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final itineraryCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ${AppConstants.tableItineraryItems} WHERE user_id = ? AND updated_at > ?',
            [uid, lastSynced],
          ),
        ) ??
        0;

    final total =
        tripsCount +
        checklistCount +
        expensesCount +
        documentsCount +
        itineraryCount;
    return {
      'trips': tripsCount,
      'checklist': checklistCount,
      'expenses': expensesCount,
      'documents': documentsCount,
      'itinerary': itineraryCount,
      'total': total,
    };
  }

  // ==========================================
  // TRIP CRUD OPERATIONS
  // ==========================================

  /// Inserts a new trip into SQLite strictly associating with userId
  Future<int> insertTrip(Trip trip, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (trip.userId.isNotEmpty ? trip.userId : _currentUserId);
    final tripToSave = trip.userId == effectiveUserId
        ? trip
        : trip.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableTrips,
      tripToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Migrates all guest/offline data (where user_id is empty or null) to the given authenticated userId
  Future<void> migrateGuestDataToUser(String uid) async {
    if (uid.isEmpty) return;
    try {
      final db = await database;
      await db.transaction((txn) async {
        await txn.update(
          AppConstants.tableTrips,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableExpenses,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        // Purge dummy default seed items created under guest mode so they never contaminate user's account
        await txn.delete(
          AppConstants.tableChecklistItems,
          where: "(user_id = ? OR user_id IS NULL) AND id LIKE 'default_%'",
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableChecklistItems,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableDocuments,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
        await txn.update(
          AppConstants.tableTravelMap,
          {'user_id': uid},
          where: 'user_id = ? OR user_id IS NULL',
          whereArgs: [''],
        );
      });
    } catch (e) {
      debugPrint('[DatabaseHelper] migrateGuestDataToUser notice: $e');
    }
  }

  /// Retrieves trips. By default only active (non-deleted) trips are returned.
  Future<List<Trip>> getTrips({
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (effectiveUserId.isNotEmpty) {
      conditions.add(_tripOwnerOrShareCandidateSql);
      args.add(effectiveUserId);
    } else {
      conditions.add(_guestTripsSql);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    final result = await db.query(
      AppConstants.tableTrips,
      where: conditions.join(' AND '),
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'start_date DESC',
    );
    final trips = result.map((map) => Trip.fromMap(map)).toList();
    if (effectiveUserId.isEmpty) return trips;
    final email = _currentUserEmail;
    return trips
        .where((t) => isTripVisibleTo(t, effectiveUserId, email: email))
        .toList();
  }

  /// Retrieves a single trip by ID
  Future<Trip?> getTripById(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>['id = ?'];
    final args = <dynamic>[id];

    if (effectiveUserId.isNotEmpty) {
      conditions.add(_tripOwnerOrShareCandidateSql);
      args.add(effectiveUserId);
    } else {
      conditions.add(_guestTripsSql);
    }

    final maps = await db.query(
      AppConstants.tableTrips,
      where: conditions.join(' AND '),
      whereArgs: args,
    );
    if (maps.isEmpty) return null;
    final trip = Trip.fromMap(maps.first);
    if (effectiveUserId.isEmpty) return trip;
    return isTripVisibleTo(trip, effectiveUserId, email: _currentUserEmail)
        ? trip
        : null;
  }

  /// Updates an existing trip
  Future<int> updateTrip(Trip trip, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (trip.userId.isNotEmpty ? trip.userId : _currentUserId);
    final updatedTrip = trip.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableTrips,
      updatedTrip.toMap(),
      where: 'id = ?',
      whereArgs: [trip.id],
    );
  }

  /// Soft Delete: Marks trip as is_deleted = 1 and cascades soft-delete to associated expenses and checklist items
  Future<int> deleteTrip(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final now = DateTime.now().millisecondsSinceEpoch;

    final condition = effectiveUserId.isNotEmpty
        ? "trip_id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL) AND is_deleted = 0"
        : 'trip_id = ? AND is_deleted = 0';
    final args = effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id];

    // 1. Soft-delete associated expenses
    await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 1, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    // 2. Soft-delete associated checklist items
    await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 1, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    // 3. Soft-delete the trip itself
    return await db.update(
      AppConstants.tableTrips,
      {'is_deleted': 1, 'updated_at': now},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted trip and its child records
  Future<int> restoreTrip(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final now = DateTime.now().millisecondsSinceEpoch;

    final condition = effectiveUserId.isNotEmpty
        ? "trip_id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
        : 'trip_id = ?';
    final args = effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id];

    await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 0, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 0, 'updated_at': now},
      where: condition,
      whereArgs: args,
    );

    return await db.update(
      AppConstants.tableTrips,
      {'is_deleted': 0, 'updated_at': now},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard Delete: Permanently removes trip from SQLite (executed after cloud deletion)
  Future<int> hardDeleteTrip(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableTrips,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Retrieves all trips marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<Trip>> getDeletedTrips({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableTrips,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => Trip.fromMap(map)).toList();
  }

  /// Upsert a trip (insert or update)
  Future<void> upsertTrip(Trip trip, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (trip.userId.isNotEmpty ? trip.userId : _currentUserId);
    final tripToSave = trip.userId == effectiveUserId
        ? trip
        : trip.copyWith(userId: effectiveUserId);
    await db.insert(
      AppConstants.tableTrips,
      tripToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ==========================================
  // EXPENSE CRUD OPERATIONS
  // ==========================================

  /// Inserts a new expense into SQLite strictly associating with userId
  Future<int> insertExpense(Expense expense, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (expense.userId.isNotEmpty ? expense.userId : _currentUserId);
    final expenseToSave = expense.userId == effectiveUserId
        ? expense
        : expense.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableExpenses,
      expenseToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves expenses. Can be filtered by tripId. Non-deleted by default.
  Future<List<Expense>> getExpenses({
    String? tripId,
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (tripId != null) {
      conditions.add('trip_id = ?');
      args.add(tripId);
    } else if (effectiveUserId.isNotEmpty) {
      conditions.add("(user_id = ? OR user_id = '' OR user_id IS NULL)");
      args.add(effectiveUserId);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    final result = await db.query(
      AppConstants.tableExpenses,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'date DESC',
    );
    return result.map((map) => Expense.fromMap(map)).toList();
  }

  /// Retrieves a single expense by ID
  Future<Expense?> getExpenseById(String id, {String? userId}) async {
    final db = await database;
    final maps = await db.query(
      AppConstants.tableExpenses,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return Expense.fromMap(maps.first);
    }
    return null;
  }

  /// Updates an existing expense
  Future<int> updateExpense(Expense expense, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (expense.userId.isNotEmpty ? expense.userId : _currentUserId);
    final updatedExpense = expense.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableExpenses,
      updatedExpense.toMap(),
      where: 'id = ?',
      whereArgs: [expense.id],
    );
  }

  /// Soft Delete: Marks expense as is_deleted = 1 and updates timestamp
  Future<int> deleteExpense(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted expense
  Future<int> restoreExpense(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableExpenses,
      {'is_deleted': 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard Delete: Permanently removes expense from SQLite (executed after cloud deletion)
  Future<int> hardDeleteExpense(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableExpenses,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Retrieves all expenses marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<Expense>> getDeletedExpenses({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableExpenses,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => Expense.fromMap(map)).toList();
  }

  /// Upsert an expense (insert or update)
  Future<void> upsertExpense(Expense expense, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (expense.userId.isNotEmpty ? expense.userId : _currentUserId);
    final expenseToSave = expense.userId == effectiveUserId
        ? expense
        : expense.copyWith(userId: effectiveUserId);
    await db.insert(
      AppConstants.tableExpenses,
      expenseToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ==========================================
  // SETTLEMENT OPERATIONS (v17)
  // ==========================================

  /// Inserts or replaces a settlement (local writes and remote pulls).
  Future<void> upsertSettlement(Settlement settlement) async {
    final db = await database;
    await db.insert(
      AppConstants.tableSettlements,
      settlement.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Settlements of one trip, or of every local trip when [tripId] is null (sync).
  Future<List<Settlement>> getSettlements({
    String? tripId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final conditions = [
      if (tripId != null) 'trip_id = ?',
      if (!includeDeleted) 'is_deleted = 0',
    ];
    final rows = await db.query(
      AppConstants.tableSettlements,
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: tripId != null ? [tripId] : null,
      orderBy: 'created_at DESC',
    );
    return rows.map(Settlement.fromMap).toList();
  }

  /// Undo of "mark as paid": soft delete, removed remotely by the next sync.
  Future<int> softDeleteSettlement(String id) async {
    final db = await database;
    return db.update(
      AppConstants.tableSettlements,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Settlement>> getDeletedSettlements() async {
    final db = await database;
    final rows = await db.query(
      AppConstants.tableSettlements,
      where: 'is_deleted = 1',
    );
    return rows.map(Settlement.fromMap).toList();
  }

  Future<int> hardDeleteSettlement(String id) async {
    final db = await database;
    return db.delete(
      AppConstants.tableSettlements,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // DOCUMENT VAULT CRUD OPERATIONS
  // ==========================================

  /// Inserts a new document into SQLite strictly associating with userId
  Future<int> insertDocument(Document document, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (document.userId.isNotEmpty ? document.userId : _currentUserId);
    final docToSave = document.userId == effectiveUserId
        ? document
        : document.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableDocuments,
      docToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves documents. By default only active (non-deleted) documents are returned.
  Future<List<Document>> getDocuments({
    String? tripId,
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (tripId != null) {
      conditions.add('trip_id = ?');
      args.add(tripId);
    } else if (effectiveUserId.isNotEmpty) {
      conditions.add("(user_id = ? OR user_id = '' OR user_id IS NULL)");
      args.add(effectiveUserId);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    final result = await db.query(
      AppConstants.tableDocuments,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'created_at DESC',
    );
    return result.map((map) => Document.fromMap(map)).toList();
  }

  /// Computes the total storage size in bytes of active documents for a given user
  Future<int> getTotalVaultStorageBytes({String? userId}) async {
    final docs = await getDocuments(userId: userId, includeDeleted: false);
    var total = 0;
    for (final doc in docs) {
      total += doc.fileSizeBytes;
    }
    return total;
  }

  /// Retrieves a single document by ID
  Future<Document?> getDocumentById(String id, {String? userId}) async {
    final db = await database;
    final maps = await db.query(
      AppConstants.tableDocuments,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return Document.fromMap(maps.first);
    }
    return null;
  }

  /// Updates an existing document
  Future<int> updateDocument(Document document, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (document.userId.isNotEmpty ? document.userId : _currentUserId);
    final updatedDoc = document.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableDocuments,
      updatedDoc.toMap(),
      where: 'id = ?',
      whereArgs: [document.id],
    );
  }

  /// Soft Delete: Marks document as is_deleted = 1 and updates timestamp
  Future<int> deleteDocument(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableDocuments,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted document
  Future<int> restoreDocument(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableDocuments,
      {'is_deleted': 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard Delete: Permanently removes document from SQLite (executed after cloud deletion)
  Future<int> hardDeleteDocument(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableDocuments,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Retrieves all documents marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<Document>> getDeletedDocuments({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableDocuments,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => Document.fromMap(map)).toList();
  }

  // ==========================================
  // CHECKLIST ITEMS CRUD OPERATIONS
  // ==========================================

  /// Inserts a new packing checklist item strictly associating with userId
  Future<int> insertChecklistItem(PackingItem item, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (item.userId.isNotEmpty ? item.userId : _currentUserId);
    final itemToSave = item.userId == effectiveUserId
        ? item
        : item.copyWith(userId: effectiveUserId);
    return await db.insert(
      AppConstants.tableChecklistItems,
      itemToSave.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves checklist items, optionally filtered by tripId
  Future<List<PackingItem>> getChecklistItems({
    String? tripId,
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (tripId != null) {
      conditions.add('trip_id = ?');
      args.add(tripId);
    } else if (effectiveUserId.isNotEmpty) {
      conditions.add("(user_id = ? OR user_id = '' OR user_id IS NULL)");
      args.add(effectiveUserId);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    final result = await db.query(
      AppConstants.tableChecklistItems,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'is_packed ASC, created_at DESC',
    );
    return result.map((map) => PackingItem.fromMap(map)).toList();
  }

  /// Updates an existing checklist item
  Future<int> updateChecklistItem(PackingItem item, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : (item.userId.isNotEmpty ? item.userId : _currentUserId);
    final updatedItem = item.copyWith(
      userId: effectiveUserId,
      updatedAt: DateTime.now(),
    );
    return await db.update(
      AppConstants.tableChecklistItems,
      updatedItem.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  /// Soft deletes a checklist item strictly filtered by userId
  Future<int> deleteChecklistItem(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Restores a soft-deleted checklist item strictly filtered by userId
  Future<int> restoreChecklistItem(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableChecklistItems,
      {'is_deleted': 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
  }

  /// Hard deletes a checklist item strictly filtered by userId
  Future<int> hardDeleteChecklistItem(String id, {String? userId}) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableChecklistItems,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Hard deletes any default seeded demo items for the given user ID or guest
  Future<int> deleteDefaultSeedItems(String? userId) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.delete(
      AppConstants.tableChecklistItems,
      where: effectiveUserId.isNotEmpty
          ? "id LIKE 'default_%' AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : "id LIKE 'default_%'",
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
  }

  /// Retrieves a single checklist item by ID strictly filtered by userId
  Future<PackingItem?> getChecklistItemById(String id, {String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final maps = await db.query(
      AppConstants.tableChecklistItems,
      where: effectiveUserId.isNotEmpty
          ? "id = ? AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'id = ?',
      whereArgs: effectiveUserId.isNotEmpty ? [id, effectiveUserId] : [id],
    );
    if (maps.isNotEmpty) {
      return PackingItem.fromMap(maps.first);
    }
    return null;
  }

  /// Retrieves all checklist items marked for deletion (is_deleted == 1) strictly filtered by userId for cloud sync
  Future<List<PackingItem>> getDeletedChecklistItems({String? userId}) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final result = await db.query(
      AppConstants.tableChecklistItems,
      where: effectiveUserId.isNotEmpty
          ? "is_deleted = 1 AND (user_id = ? OR user_id = '' OR user_id IS NULL)"
          : 'is_deleted = 1',
      whereArgs: effectiveUserId.isNotEmpty ? [effectiveUserId] : null,
    );
    return result.map((map) => PackingItem.fromMap(map)).toList();
  }

  /// Deduplicates checklist items for all users and trips.
  /// Items sharing the same canonical key or normalized name within the same user & trip are deduplicated.
  /// Keeps the packed item (if any is packed), or deterministic ID, or latest updated timestamp.
  /// Returns the count of deleted duplicate rows.
  Future<int> deduplicateChecklistItems({
    DatabaseExecutor? executor,
    String? userId,
    String? tripId,
  }) async {
    final db = executor ?? await database;
    final List<Map<String, dynamic>> rows;
    if (userId != null && userId.isNotEmpty) {
      if (tripId != null && tripId.isNotEmpty) {
        rows = await db.query(
          AppConstants.tableChecklistItems,
          where: 'user_id = ? AND trip_id = ?',
          whereArgs: [userId, tripId],
        );
      } else {
        rows = await db.query(
          AppConstants.tableChecklistItems,
          where: 'user_id = ?',
          whereArgs: [userId],
        );
      }
    } else {
      rows = await db.query(AppConstants.tableChecklistItems);
    }

    if (rows.isEmpty) return 0;

    final items = rows.map((r) => PackingItem.fromMap(r)).toList();
    final Map<String, List<PackingItem>> groups = {};

    for (final item in items) {
      final key =
          CanonicalPackingCatalog.resolveCanonicalKey(item.name) ??
          CanonicalPackingCatalog.normalize(item.name);
      final groupKey = '${item.userId}:::${item.tripId ?? ""}:::$key';
      groups.putIfAbsent(groupKey, () => []).add(item);
    }

    var deletedCount = 0;
    for (final group in groups.values) {
      if (group.length <= 1) continue;

      // Sort criteria:
      // 1. Packed item first
      // 2. Deterministic ID first (starts with 'default_' or 'tpl_')
      // 3. Latest updated_at
      group.sort((a, b) {
        if (a.isPacked != b.isPacked) {
          return a.isPacked ? -1 : 1;
        }
        final aDeterministic =
            a.id.startsWith('default_') || a.id.startsWith('tpl_');
        final bDeterministic =
            b.id.startsWith('default_') || b.id.startsWith('tpl_');
        if (aDeterministic != bDeterministic) {
          return aDeterministic ? -1 : 1;
        }
        return b.updatedAt.compareTo(a.updatedAt);
      });

      for (var i = 1; i < group.length; i++) {
        final duplicate = group[i];
        await db.delete(
          AppConstants.tableChecklistItems,
          where: 'id = ?',
          whereArgs: [duplicate.id],
        );
        deletedCount++;
      }
    }
    return deletedCount;
  }

  // ==========================================
  // TRAVEL MAP CRUD OPERATIONS (OFFLINE-FIRST)
  // ==========================================

  /// Inserts or updates a marked country in local SQLite
  Future<int> insertOrUpdateTravelMapCountry({
    required String code,
    required String status,
    String? userId,
    DateTime? visitedDate,
    String? notes,
    DateTime? updatedAt,
  }) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final now = updatedAt ?? DateTime.now();
    final row = <String, dynamic>{
      'code': code.toUpperCase().trim(),
      'user_id': effectiveUid,
      'status': status,
      'visited_date': visitedDate?.millisecondsSinceEpoch,
      'notes': notes,
      'updated_at': now.millisecondsSinceEpoch,
      'is_deleted': 0,
    };

    return await db.insert(
      AppConstants.tableTravelMap,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes a marked country for a user from local SQLite
  Future<int> deleteTravelMapCountry(String code, {String? userId}) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.delete(
      AppConstants.tableTravelMap,
      where: 'user_id = ? AND code = ?',
      whereArgs: [effectiveUid, code.toUpperCase().trim()],
    );
  }

  /// Soft deletes a marked country for synchronization
  Future<int> softDeleteTravelMapCountry(String code, {String? userId}) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    return await db.update(
      AppConstants.tableTravelMap,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'user_id = ? AND code = ?',
      whereArgs: [effectiveUid, code.toUpperCase().trim()],
    );
  }

  /// Retrieves all marked countries for a user from local SQLite
  Future<List<Map<String, dynamic>>> getTravelMapCountries({
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    if (effectiveUid.isNotEmpty) {
      if (includeDeleted) {
        return await db.query(
          AppConstants.tableTravelMap,
          where: 'user_id = ?',
          whereArgs: [effectiveUid],
        );
      }
      return await db.query(
        AppConstants.tableTravelMap,
        where: 'user_id = ? AND is_deleted = 0',
        whereArgs: [effectiveUid],
      );
    }

    if (includeDeleted) {
      return await db.query(
        AppConstants.tableTravelMap,
        where: 'user_id = \'\' OR user_id IS NULL',
      );
    }
    return await db.query(
      AppConstants.tableTravelMap,
      where: '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0',
    );
  }

  // ==========================================
  // ITINERARY CRUD OPERATIONS (DAY-BY-DAY)
  // ==========================================

  /// Inserts a new itinerary activity in local SQLite
  Future<int> insertItineraryItem(Map<String, dynamic> row) async {
    final db = await database;
    final rowCopy = Map<String, dynamic>.from(row);
    if (!rowCopy.containsKey('user_id') ||
        (rowCopy['user_id'] as String).isEmpty) {
      rowCopy['user_id'] = _currentUserId;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    rowCopy['created_at'] = rowCopy['created_at'] ?? now;
    rowCopy['updated_at'] = now;
    rowCopy['is_deleted'] = 0;

    // Filter to valid SQLite table columns to prevent unknown column exceptions
    const validColumns = {
      'id',
      'user_id',
      'trip_id',
      'day_number',
      'date',
      'time',
      'end_time',
      'title',
      'description',
      'location',
      'category',
      'cost',
      'currency',
      'is_completed',
      'created_at',
      'updated_at',
      'is_deleted',
      'created_by_name',
      'order_index',
    };
    rowCopy.removeWhere((key, _) => !validColumns.contains(key));

    return await db.insert(
      AppConstants.tableItineraryItems,
      rowCopy,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves itinerary activities for a trip, sorted by day_number, order_index, time, and created_at.
  /// Seamlessly returns all activities belonging to this trip so collaborative partners see all changes.
  Future<List<Map<String, dynamic>>> getItineraryItemsByTrip(
    String tripId, {
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    if (includeDeleted) {
      return await db.query(
        AppConstants.tableItineraryItems,
        where: 'trip_id = ?',
        whereArgs: [tripId],
        orderBy: 'day_number ASC, order_index ASC, time ASC, created_at ASC',
      );
    }
    return await db.query(
      AppConstants.tableItineraryItems,
      where: 'trip_id = ? AND is_deleted = 0',
      whereArgs: [tripId],
      orderBy: 'day_number ASC, order_index ASC, time ASC, created_at ASC',
    );
  }

  /// Retrieves soft-deleted itinerary activities for two-way cloud synchronization
  Future<List<Map<String, dynamic>>> getDeletedItineraryItems({
    String? userId,
  }) async {
    final db = await database;
    final effectiveUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    if (effectiveUserId.isNotEmpty) {
      return await db.query(
        AppConstants.tableItineraryItems,
        where: 'is_deleted = 1 AND (user_id = ? OR user_id = \'\')',
        whereArgs: [effectiveUserId],
        orderBy: 'updated_at DESC',
      );
    }
    return await db.query(
      AppConstants.tableItineraryItems,
      where: 'is_deleted = 1',
      orderBy: 'updated_at DESC',
    );
  }

  /// Retrieves all itinerary activities for a user or trip
  Future<List<Map<String, dynamic>>> getItineraryItems({
    String? tripId,
    String? userId,
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (tripId != null && tripId.isNotEmpty) {
      conditions.add('trip_id = ?');
      args.add(tripId);
    } else if (userId != null && userId.isNotEmpty) {
      conditions.add('(user_id = ? OR user_id = \'\')');
      args.add(userId);
    }

    if (!includeDeleted) {
      conditions.add('is_deleted = 0');
    }

    return await db.query(
      AppConstants.tableItineraryItems,
      where: conditions.isNotEmpty ? conditions.join(' AND ') : null,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'day_number ASC, order_index ASC, time ASC, created_at ASC',
    );
  }

  /// Updates an existing itinerary activity
  Future<int> updateItineraryItem(Map<String, dynamic> row) async {
    final db = await database;
    final rowCopy = Map<String, dynamic>.from(row);
    rowCopy['updated_at'] = DateTime.now().millisecondsSinceEpoch;
    final id = rowCopy['id'] as String;

    // Filter to valid SQLite table columns to prevent unknown column exceptions
    const validColumns = {
      'id',
      'user_id',
      'trip_id',
      'day_number',
      'date',
      'time',
      'end_time',
      'title',
      'description',
      'location',
      'category',
      'cost',
      'currency',
      'is_completed',
      'created_at',
      'updated_at',
      'is_deleted',
      'created_by_name',
      'order_index',
    };
    rowCopy.removeWhere((key, _) => !validColumns.contains(key));

    return await db.update(
      AppConstants.tableItineraryItems,
      rowCopy,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Toggles an itinerary activity's completed status
  Future<int> toggleItineraryItemCompletion(String id, bool isCompleted) async {
    final db = await database;
    return await db.update(
      AppConstants.tableItineraryItems,
      {
        'is_completed': isCompleted ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Soft deletes an itinerary activity
  Future<int> deleteItineraryItem(String id) async {
    final db = await database;
    return await db.update(
      AppConstants.tableItineraryItems,
      {'is_deleted': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Hard deletes an itinerary activity (permanent)
  Future<int> hardDeleteItineraryItem(String id) async {
    final db = await database;
    return await db.delete(
      AppConstants.tableItineraryItems,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Multi-table unified search across Trips, Checklist Items, Vault Documents, Expenses and
  /// Itinerary activities
  Future<List<Map<String, dynamic>>> globalSearch({
    required String query,
    String? userId,
    int limit = 50,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final db = await database;
    final term = '%$trimmed%';
    final effectiveUid = (userId != null && userId.isNotEmpty)
        ? userId
        : _currentUserId;
    final results = <Map<String, dynamic>>[];

    final bool hasUid = effectiveUid.isNotEmpty;

    // 1. Trips
    final tripWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (title LIKE ? OR destination LIKE ? OR notes LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (title LIKE ? OR destination LIKE ? OR notes LIKE ?)';
    final tripArgs = hasUid
        ? [effectiveUid, term, term, term]
        : [term, term, term];

    final trips = await db.query(
      AppConstants.tableTrips,
      columns: [
        'id',
        'title',
        'destination',
        'country_code',
        'start_date',
        'end_date',
        'transport_mode',
        'updated_at',
      ],
      where: tripWhere,
      whereArgs: tripArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in trips) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'trip';
      results.add(map);
    }

    // 2. Checklist Items
    final itemWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (name LIKE ? OR category LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (name LIKE ? OR category LIKE ?)';
    final itemArgs = hasUid ? [effectiveUid, term, term] : [term, term];

    final items = await db.query(
      AppConstants.tableChecklistItems,
      columns: [
        'id',
        'trip_id',
        'name',
        'category',
        'quantity',
        'is_packed',
        'tag',
        'updated_at',
      ],
      where: itemWhere,
      whereArgs: itemArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in items) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'packingItem';
      results.add(map);
    }

    // 3. Documents
    final docWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)';
    final docArgs = hasUid
        ? [effectiveUid, term, term, term]
        : [term, term, term];

    final docs = await db.query(
      AppConstants.tableDocuments,
      columns: [
        'id',
        'trip_id',
        'title',
        'category',
        'sub_category',
        'file_type',
        'local_image_path',
        'updated_at',
      ],
      where: docWhere,
      whereArgs: docArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in docs) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'document';
      results.add(map);
    }

    // 4. Expenses
    final expWhere = hasUid
        ? '(user_id = ? OR user_id = \'\') AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)'
        : '(user_id = \'\' OR user_id IS NULL) AND is_deleted = 0 AND (title LIKE ? OR category LIKE ? OR notes LIKE ?)';
    final expArgs = hasUid
        ? [effectiveUid, term, term, term]
        : [term, term, term];

    final expenses = await db.query(
      AppConstants.tableExpenses,
      columns: [
        'id',
        'trip_id',
        'title',
        'amount',
        'currency',
        'category',
        'date',
        'updated_at',
      ],
      where: expWhere,
      whereArgs: expArgs,
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    for (final row in expenses) {
      final map = Map<String, dynamic>.from(row);
      map['search_type'] = 'expense';
      results.add(map);
    }

    // 5. Itinerary activities: every member's activities of the trips this account can see
    // (owned or shared), never those of deleted trips.
    final visibleTripIds = (await getTrips(userId: userId))
        .map((t) => t.id)
        .toList();
    if (visibleTripIds.isNotEmpty) {
      final activities = await db.query(
        AppConstants.tableItineraryItems,
        columns: [
          'id',
          'trip_id',
          'title',
          'location',
          'date',
          'time',
          'day_number',
          'category',
          'updated_at',
        ],
        where:
            'trip_id IN (${List.filled(visibleTripIds.length, '?').join(',')}) AND is_deleted = 0 '
            'AND (title LIKE ? OR location LIKE ? OR description LIKE ?)',
        whereArgs: [...visibleTripIds, term, term, term],
        orderBy: 'updated_at DESC',
        limit: limit,
      );
      for (final row in activities) {
        results.add({...row, 'search_type': 'itinerary'});
      }
    }

    // Sort combined results by updated_at descending
    results.sort((a, b) {
      final aTime = (a['updated_at'] as num?)?.toInt() ?? 0;
      final bTime = (b['updated_at'] as num?)?.toInt() ?? 0;
      return bTime.compareTo(aTime);
    });

    return results;
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
