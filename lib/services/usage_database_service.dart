import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/data_usage_model.dart';

class UsageDatabaseService {
  static final UsageDatabaseService _instance = UsageDatabaseService._internal();
  factory UsageDatabaseService() => _instance;
  UsageDatabaseService._internal();

  UsageDatabaseService.forTesting(this._customDbPath);

  String? _customDbPath;
  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    await init();
    return _db!;
  }

  Future<void> init() async {
    if (_db != null && _db!.isOpen) return;

    if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String dbPath;
    if (_customDbPath != null) {
      dbPath = _customDbPath!;
    } else {
      final dir = await getApplicationDocumentsDirectory();
      dbPath = p.join(dir.path, 'netpulse_usage.db');
    }

    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE daily_device_usage (
            date_key TEXT PRIMARY KEY,
            wifi_rx_bytes INTEGER NOT NULL DEFAULT 0,
            wifi_tx_bytes INTEGER NOT NULL DEFAULT 0,
            mobile_rx_bytes INTEGER NOT NULL DEFAULT 0,
            mobile_tx_bytes INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE app_usage_records (
            period_key TEXT NOT NULL,
            package_name TEXT NOT NULL,
            app_name TEXT NOT NULL,
            uid INTEGER NOT NULL DEFAULT 0,
            wifi_rx_bytes INTEGER NOT NULL DEFAULT 0,
            wifi_tx_bytes INTEGER NOT NULL DEFAULT 0,
            mobile_rx_bytes INTEGER NOT NULL DEFAULT 0,
            mobile_tx_bytes INTEGER NOT NULL DEFAULT 0,
            icon_bytes BLOB,
            PRIMARY KEY (period_key, package_name)
          )
        ''');
      },
    );
  }

  /// Auto-Sync UPSERT from OS database (NetworkStatsManager or Desktop counters)
  Future<void> upsertDailyRecords(List<DailyUsageRecord> records) async {
    if (records.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final record in records) {
      batch.insert(
        'daily_device_usage',
        record.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<DailyUsageRecord?> getDailyRecord(String dateKey) async {
    final db = await database;
    final rows = await db.query(
      'daily_device_usage',
      where: 'date_key = ?',
      whereArgs: [dateKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DailyUsageRecord.fromMap(rows.first);
  }

  Future<List<DailyUsageRecord>> getRecentDailyRecords({required int limit}) async {
    final db = await database;
    final rows = await db.query(
      'daily_device_usage',
      orderBy: 'date_key DESC',
      limit: limit,
    );
    return rows.map(DailyUsageRecord.fromMap).toList();
  }

  Future<void> replaceAppUsageForPeriod(
    UsagePeriod period,
    List<AppUsageInfo> apps,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'app_usage_records',
        where: 'period_key = ?',
        whereArgs: [period.key],
      );
      final batch = txn.batch();
      for (final app in apps) {
        batch.insert(
          'app_usage_records',
          app.toDbMap(period.key),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<AppUsageInfo>> getAppUsageForPeriod(UsagePeriod period) async {
    final db = await database;
    final rows = await db.query(
      'app_usage_records',
      where: 'period_key = ?',
      whereArgs: [period.key],
    );
    final list = rows.map(AppUsageInfo.fromDbMap).toList();
    list.sort(
      (a, b) => b
          .getTotalBytes(UsageNetworkType.all)
          .compareTo(a.getTotalBytes(UsageNetworkType.all)),
    );
    return list;
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}
