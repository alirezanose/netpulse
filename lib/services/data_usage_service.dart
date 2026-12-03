import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/data_usage_model.dart';
import 'storage_service.dart';
import 'usage_database_service.dart';

class DataUsageService {
  static final DataUsageService _instance = DataUsageService._internal();
  factory DataUsageService() => _instance;
  DataUsageService._internal();

  static const MethodChannel _channel =
      MethodChannel('com.example.netpulse/data_usage');

  final UsageDatabaseService _dbService = UsageDatabaseService();
  final StorageService _storageService = StorageService();

  bool get isAndroid => !kIsWeb && Platform.isAndroid;

  Future<bool> hasUsagePermission() async {
    if (!isAndroid) return true;
    try {
      final granted = await _channel.invokeMethod<bool>('hasUsagePermission');
      return granted ?? false;
    } catch (e) {
      debugPrint('Error checking usage permission: $e');
      return false;
    }
  }

  Future<bool> openUsageSettings() async {
    if (!isAndroid) return false;
    try {
      final opened = await _channel.invokeMethod<bool>('openUsageSettings');
      return opened ?? false;
    } catch (e) {
      debugPrint('Error opening usage settings: $e');
      return false;
    }
  }

  Future<bool> isNotificationServiceRunning() async {
    if (!isAndroid) return false;
    try {
      final running =
          await _channel.invokeMethod<bool>('isNotificationServiceRunning');
      return running ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleNotificationService(bool enable) async {
    await _storageService.savePreference('live_notification_enabled', enable);
    if (!isAndroid) return false;
    try {
      final state = await _channel.invokeMethod<bool>(
        'toggleNotificationService',
        {'enable': enable},
      );
      return state ?? false;
    } catch (e) {
      debugPrint('Error toggling notification service: $e');
      return false;
    }
  }

  Future<bool> requestPinWidget() async {
    if (!isAndroid) return false;
    try {
      final pinned = await _channel.invokeMethod<bool>('requestPinWidget');
      return pinned ?? false;
    } catch (e) {
      debugPrint('Error pinning widget: $e');
      return false;
    }
  }

  Future<void> refreshHomeWidget() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('refreshHomeWidget');
    } catch (_) {}
  }

  /// Synchronizes OS built-in usage database (NetworkStatsManager on Android,
  /// /proc/net/dev on Linux, netstat -e on Windows) into local SQLite database.
  Future<DeviceUsageSummary> syncAndLoadUsage(UsagePeriod period) async {
    await _dbService.init();

    bool hasPerm = true;
    if (isAndroid) {
      hasPerm = await hasUsagePermission();
      await _syncAndroidToSqlite(period, hasPerm);
    } else {
      await _syncDesktopToSqlite(period);
    }

    final dailyRecords =
        await _dbService.getRecentDailyRecords(limit: period.daysCount);
    final apps = await _dbService.getAppUsageForPeriod(period);

    return DeviceUsageSummary(
      dailyRecords: dailyRecords,
      apps: apps,
      hasUsagePermission: hasPerm,
      isPerAppSupported: isAndroid,
      lastSyncedAt: DateTime.now(),
    );
  }

  /// Loads cached data immediately from SQLite before background OS sync finishes
  Future<DeviceUsageSummary> loadCachedFromSqlite(UsagePeriod period) async {
    await _dbService.init();
    final hasPerm = await hasUsagePermission();
    final dailyRecords =
        await _dbService.getRecentDailyRecords(limit: period.daysCount);
    final apps = await _dbService.getAppUsageForPeriod(period);

    return DeviceUsageSummary(
      dailyRecords: dailyRecords,
      apps: apps,
      hasUsagePermission: hasPerm,
      isPerAppSupported: isAndroid,
      lastSyncedAt: DateTime.now(),
    );
  }

  Future<void> _syncAndroidToSqlite(UsagePeriod period, bool hasPerm) async {
    try {
      final rawBuckets = await _channel.invokeMethod<List<dynamic>>(
        'syncDailyUsage',
        {'days': 30},
      );
      if (rawBuckets != null && rawBuckets.isNotEmpty) {
        final records = rawBuckets.map((item) {
          final map = Map<String, dynamic>.from(item as Map);
          return DailyUsageRecord.fromMap(map);
        }).toList();
        await _dbService.upsertDailyRecords(records);
      }

      if (hasPerm) {
        final rawApps = await _channel.invokeMethod<List<dynamic>>(
          'getAppUsage',
          {'days': period.daysCount},
        );
        if (rawApps != null) {
          final apps = rawApps.map((item) {
            final map = Map<String, dynamic>.from(item as Map);
            return AppUsageInfo.fromDbMap(map);
          }).toList();
          await _dbService.replaceAppUsageForPeriod(period, apps);
        }
      }
    } catch (e) {
      debugPrint('Error syncing Android stats to SQLite: $e');
    }
  }

  Future<void> _syncDesktopToSqlite(UsagePeriod period) async {
    try {
      final counters = await getRawLiveCounters();
      final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      final todayRecord = DailyUsageRecord(
        dateKey: todayKey,
        wifiRxBytes: counters['wifiRx'] ?? 0,
        wifiTxBytes: counters['wifiTx'] ?? 0,
        mobileRxBytes: counters['mobileRx'] ?? 0,
        mobileTxBytes: counters['mobileTx'] ?? 0,
        updatedAt: nowMs,
      );
      await _dbService.upsertDailyRecords([todayRecord]);

      // Populate per-interface breakdown in app_usage_records on Desktop
      final ifaceApps = await _readLinuxInterfacesAsApps();
      if (ifaceApps.isNotEmpty) {
        await _dbService.replaceAppUsageForPeriod(period, ifaceApps);
      }
    } catch (e) {
      debugPrint('Error syncing desktop counters to SQLite: $e');
    }
  }

  Future<Map<String, int>> getRawLiveCounters() async {
    if (isAndroid) {
      try {
        final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'getLiveCounters',
        );
        if (res != null) {
          return {
            'totalRx': (res['totalRx'] as num?)?.toInt() ?? 0,
            'totalTx': (res['totalTx'] as num?)?.toInt() ?? 0,
            'wifiRx': (res['wifiRx'] as num?)?.toInt() ?? 0,
            'wifiTx': (res['wifiTx'] as num?)?.toInt() ?? 0,
            'mobileRx': (res['mobileRx'] as num?)?.toInt() ?? 0,
            'mobileTx': (res['mobileTx'] as num?)?.toInt() ?? 0,
          };
        }
      } catch (e) {
        debugPrint('Error getting Android live counters: $e');
      }
    } else if (!kIsWeb && Platform.isLinux) {
      return _readLinuxProcNetDev();
    } else if (!kIsWeb && Platform.isWindows) {
      return _readWindowsNetstat();
    }

    return {
      'totalRx': 0,
      'totalTx': 0,
      'wifiRx': 0,
      'wifiTx': 0,
      'mobileRx': 0,
      'mobileTx': 0,
    };
  }

  Future<Map<String, int>> _readLinuxProcNetDev() async {
    int wifiRx = 0;
    int wifiTx = 0;
    int mobileRx = 0;
    int mobileTx = 0;

    try {
      final file = File('/proc/net/dev');
      if (await file.exists()) {
        final lines = await file.readAsLines();
        for (var i = 2; i < lines.length; i++) {
          final line = lines[i].trim();
          if (line.isEmpty || !line.contains(':')) continue;
          final parts = line.split(':');
          final iface = parts[0].trim();
          if (iface == 'lo') continue;

          final fields = parts[1].trim().split(RegExp(r'\s+'));
          if (fields.length >= 9) {
            final rx = int.tryParse(fields[0]) ?? 0;
            final tx = int.tryParse(fields[8]) ?? 0;
            if (iface.startsWith('wwan') ||
                iface.startsWith('rmnet') ||
                iface.startsWith('ccmni') ||
                iface.startsWith('usb')) {
              mobileRx += rx;
              mobileTx += tx;
            } else {
              wifiRx += rx;
              wifiTx += tx;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error reading /proc/net/dev: $e');
    }

    return {
      'totalRx': wifiRx + mobileRx,
      'totalTx': wifiTx + mobileTx,
      'wifiRx': wifiRx,
      'wifiTx': wifiTx,
      'mobileRx': mobileRx,
      'mobileTx': mobileTx,
    };
  }

  Future<List<AppUsageInfo>> _readLinuxInterfacesAsApps() async {
    final List<AppUsageInfo> list = [];
    if (kIsWeb || !Platform.isLinux) return list;

    try {
      final file = File('/proc/net/dev');
      if (await file.exists()) {
        final lines = await file.readAsLines();
        int idx = 1;
        for (var i = 2; i < lines.length; i++) {
          final line = lines[i].trim();
          if (line.isEmpty || !line.contains(':')) continue;
          final parts = line.split(':');
          final iface = parts[0].trim();
          if (iface == 'lo') continue;

          final fields = parts[1].trim().split(RegExp(r'\s+'));
          if (fields.length >= 9) {
            final rx = int.tryParse(fields[0]) ?? 0;
            final tx = int.tryParse(fields[8]) ?? 0;
            if (rx + tx <= 0) continue;

            list.add(
              AppUsageInfo(
                packageName: 'interface.$iface',
                appName: 'Interface: $iface',
                uid: idx++,
                wifiRxBytes: rx,
                wifiTxBytes: tx,
                mobileRxBytes: 0,
                mobileTxBytes: 0,
              ),
            );
          }
        }
      }
    } catch (_) {}
    list.sort(
      (a, b) => b
          .getTotalBytes(UsageNetworkType.all)
          .compareTo(a.getTotalBytes(UsageNetworkType.all)),
    );
    return list;
  }

  Future<Map<String, int>> _readWindowsNetstat() async {
    int rx = 0;
    int tx = 0;
    try {
      final res = await Process.run('netstat', ['-e']);
      if (res.exitCode == 0) {
        final lines = res.stdout.toString().split('\n');
        for (final line in lines) {
          if (line.trim().toLowerCase().startsWith('bytes')) {
            final parts = line.trim().split(RegExp(r'\s+'));
            if (parts.length >= 3) {
              rx = int.tryParse(parts[1]) ?? 0;
              tx = int.tryParse(parts[2]) ?? 0;
            }
          }
        }
      }
    } catch (_) {}

    return {
      'totalRx': rx,
      'totalTx': tx,
      'wifiRx': rx,
      'wifiTx': tx,
      'mobileRx': 0,
      'mobileTx': 0,
    };
  }

  Stream<LiveTrafficSpeed> watchLiveTrafficSpeed() async* {
    int? prevRx;
    int? prevTx;
    DateTime? prevTime;

    while (true) {
      final counters = await getRawLiveCounters();
      final curRx = counters['totalRx'] ?? 0;
      final curTx = counters['totalTx'] ?? 0;
      final now = DateTime.now();

      int rxSpeed = 0;
      int txSpeed = 0;

      if (prevRx != null && prevTx != null && prevTime != null) {
        final elapsedMs = now.difference(prevTime).inMilliseconds;
        if (elapsedMs > 0) {
          final diffRx = (curRx - prevRx).clamp(0, 1 << 62);
          final diffTx = (curTx - prevTx).clamp(0, 1 << 62);
          rxSpeed = ((diffRx * 1000) / elapsedMs).round();
          txSpeed = ((diffTx * 1000) / elapsedMs).round();
        }
      }

      prevRx = curRx;
      prevTx = curTx;
      prevTime = now;

      yield LiveTrafficSpeed(
        rxBytesPerSec: rxSpeed,
        txBytesPerSec: txSpeed,
        totalRxBytes: curRx,
        totalTxBytes: curTx,
      );

      await Future.delayed(const Duration(seconds: 1));
    }
  }
}
