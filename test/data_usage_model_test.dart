import 'package:flutter_test/flutter_test.dart';
import 'package:netpulse/models/data_usage_model.dart';
import 'package:netpulse/services/usage_database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('DataUsageFormatter Tests', () {
    test('formats bytes into B, KB, MB, and GB accurately', () {
      expect(DataUsageFormatter.formatBytes(512), '512 B');
      expect(DataUsageFormatter.formatBytes(2048), '2.0 KB');
      expect(DataUsageFormatter.formatBytes(5 * 1024 * 1024), '5.0 MB');
      expect(DataUsageFormatter.formatBytes(1536 * 1024 * 1024), '1.50 GB');
    });

    test('formats live speed per second accurately', () {
      expect(DataUsageFormatter.formatSpeed(0), '0 B/s');
      expect(DataUsageFormatter.formatSpeed(256 * 1024), '256.0 KB/s');
      expect(DataUsageFormatter.formatSpeed(2 * 1024 * 1024), '2.00 MB/s');
    });
  });

  group('DailyUsageRecord & DeviceUsageSummary Tests', () {
    test('calculates Wi-Fi, Mobile, and All totals and percentages', () {
      final d1 = DailyUsageRecord(
        dateKey: '2026-11-29',
        wifiRxBytes: 100 * 1024 * 1024,
        wifiTxBytes: 20 * 1024 * 1024,
        mobileRxBytes: 50 * 1024 * 1024,
        mobileTxBytes: 10 * 1024 * 1024,
        updatedAt: 1000,
      );
      final d2 = DailyUsageRecord(
        dateKey: '2026-11-30',
        wifiRxBytes: 200 * 1024 * 1024,
        wifiTxBytes: 30 * 1024 * 1024,
        mobileRxBytes: 50 * 1024 * 1024,
        mobileTxBytes: 40 * 1024 * 1024,
        updatedAt: 2000,
      );

      final summary = DeviceUsageSummary(
        dailyRecords: [d2, d1],
        apps: [],
        hasUsagePermission: true,
        isPerAppSupported: true,
        lastSyncedAt: DateTime.fromMillisecondsSinceEpoch(2000),
      );

      expect(
        summary.getRxBytes(UsageNetworkType.wifi),
        300 * 1024 * 1024,
      );
      expect(
        summary.getTxBytes(UsageNetworkType.wifi),
        50 * 1024 * 1024,
      );
      expect(
        summary.getTotalBytes(UsageNetworkType.mobile),
        150 * 1024 * 1024,
      );
      expect(
        summary.getTotalBytes(UsageNetworkType.all),
        500 * 1024 * 1024,
      );
    });
  });

  group('UsageDatabaseService SQLite Auto-Sync Tests', () {
    late UsageDatabaseService dbService;

    setUp(() async {
      dbService = UsageDatabaseService.forTesting(inMemoryDatabasePath);
      await dbService.init();
    });

    tearDown(() async {
      await dbService.close();
    });

    test('upserts OS daily usage records and queries by date range', () async {
      final initialRecord = DailyUsageRecord(
        dateKey: '2026-11-30',
        wifiRxBytes: 100000,
        wifiTxBytes: 25000,
        mobileRxBytes: 50000,
        mobileTxBytes: 10000,
        updatedAt: 1000,
      );

      await dbService.upsertDailyRecords([initialRecord]);
      var records = await dbService.getRecentDailyRecords(limit: 7);
      expect(records.length, 1);
      expect(records.first.wifiRxBytes, 100000);

      // Simulate OS sync update for the same day (UPSERT)
      final syncedRecord = DailyUsageRecord(
        dateKey: '2026-11-30',
        wifiRxBytes: 250000,
        wifiTxBytes: 60000,
        mobileRxBytes: 90000,
        mobileTxBytes: 20000,
        updatedAt: 2000,
      );
      final prevDayRecord = DailyUsageRecord(
        dateKey: '2026-11-29',
        wifiRxBytes: 500000,
        wifiTxBytes: 100000,
        mobileRxBytes: 120000,
        mobileTxBytes: 30000,
        updatedAt: 2000,
      );

      await dbService.upsertDailyRecords([syncedRecord, prevDayRecord]);
      records = await dbService.getRecentDailyRecords(limit: 7);

      expect(records.length, 2);
      expect(records.first.dateKey, '2026-11-30');
      expect(records.first.wifiRxBytes, 250000);
      expect(records.last.dateKey, '2026-11-29');
    });

    test('upserts and retrieves per-app usage records by period', () async {
      final apps = [
        AppUsageInfo(
          packageName: 'com.google.android.youtube',
          appName: 'YouTube',
          uid: 10123,
          wifiRxBytes: 500 * 1024 * 1024,
          wifiTxBytes: 20 * 1024 * 1024,
          mobileRxBytes: 150 * 1024 * 1024,
          mobileTxBytes: 10 * 1024 * 1024,
        ),
        AppUsageInfo(
          packageName: 'com.whatsapp',
          appName: 'WhatsApp',
          uid: 10124,
          wifiRxBytes: 40 * 1024 * 1024,
          wifiTxBytes: 30 * 1024 * 1024,
          mobileRxBytes: 80 * 1024 * 1024,
          mobileTxBytes: 50 * 1024 * 1024,
        ),
      ];

      await dbService.replaceAppUsageForPeriod(UsagePeriod.today, apps);
      final stored = await dbService.getAppUsageForPeriod(UsagePeriod.today);

      expect(stored.length, 2);
      expect(stored.first.appName, 'YouTube');
      expect(
        stored.first.getTotalBytes(UsageNetworkType.all),
        680 * 1024 * 1024,
      );
    });
  });
}
