import 'dart:typed_data';

enum UsagePeriod {
  today,
  sevenDays,
  thirtyDays;

  String get key {
    switch (this) {
      case UsagePeriod.today:
        return 'today';
      case UsagePeriod.sevenDays:
        return '7d';
      case UsagePeriod.thirtyDays:
        return '30d';
    }
  }

  String get label {
    switch (this) {
      case UsagePeriod.today:
        return 'TODAY';
      case UsagePeriod.sevenDays:
        return '7 DAYS';
      case UsagePeriod.thirtyDays:
        return '30 DAYS';
    }
  }

  int get daysCount {
    switch (this) {
      case UsagePeriod.today:
        return 1;
      case UsagePeriod.sevenDays:
        return 7;
      case UsagePeriod.thirtyDays:
        return 30;
    }
  }
}

enum UsageNetworkType {
  all,
  wifi,
  mobile;

  String get label {
    switch (this) {
      case UsageNetworkType.all:
        return 'ALL';
      case UsageNetworkType.wifi:
        return 'WI-FI';
      case UsageNetworkType.mobile:
        return 'CELLULAR';
    }
  }
}

class DataUsageFormatter {
  static const int _kb = 1024;
  static const int _mb = 1024 * 1024;
  static const int _gb = 1024 * 1024 * 1024;

  static String formatBytes(int bytes) {
    final safeBytes = bytes < 0 ? 0 : bytes;
    if (safeBytes < _kb) {
      return '$safeBytes B';
    } else if (safeBytes < _mb) {
      return '${(safeBytes / _kb).toStringAsFixed(1)} KB';
    } else if (safeBytes < _gb) {
      return '${(safeBytes / _mb).toStringAsFixed(1)} MB';
    } else {
      return '${(safeBytes / _gb).toStringAsFixed(2)} GB';
    }
  }

  static Map<String, String> splitValueAndUnit(int bytes) {
    final safeBytes = bytes < 0 ? 0 : bytes;
    if (safeBytes < _kb) {
      return {'value': '$safeBytes', 'unit': 'B'};
    } else if (safeBytes < _mb) {
      return {'value': (safeBytes / _kb).toStringAsFixed(1), 'unit': 'KB'};
    } else if (safeBytes < _gb) {
      return {'value': (safeBytes / _mb).toStringAsFixed(1), 'unit': 'MB'};
    } else {
      return {'value': (safeBytes / _gb).toStringAsFixed(2), 'unit': 'GB'};
    }
  }

  static String formatSpeed(int bytesPerSec) {
    final safe = bytesPerSec < 0 ? 0 : bytesPerSec;
    if (safe < _kb) {
      return '$safe B/s';
    } else if (safe < _mb) {
      return '${(safe / _kb).toStringAsFixed(1)} KB/s';
    } else {
      return '${(safe / _mb).toStringAsFixed(2)} MB/s';
    }
  }
}

class LiveTrafficSpeed {
  final int rxBytesPerSec;
  final int txBytesPerSec;
  final int totalRxBytes;
  final int totalTxBytes;

  const LiveTrafficSpeed({
    required this.rxBytesPerSec,
    required this.txBytesPerSec,
    required this.totalRxBytes,
    required this.totalTxBytes,
  });

  factory LiveTrafficSpeed.zero() => const LiveTrafficSpeed(
        rxBytesPerSec: 0,
        txBytesPerSec: 0,
        totalRxBytes: 0,
        totalTxBytes: 0,
      );
}

class DailyUsageRecord {
  final String dateKey; // YYYY-MM-DD
  final int wifiRxBytes;
  final int wifiTxBytes;
  final int mobileRxBytes;
  final int mobileTxBytes;
  final int updatedAt;

  const DailyUsageRecord({
    required this.dateKey,
    required this.wifiRxBytes,
    required this.wifiTxBytes,
    required this.mobileRxBytes,
    required this.mobileTxBytes,
    required this.updatedAt,
  });

  int getRxBytes(UsageNetworkType type) {
    switch (type) {
      case UsageNetworkType.wifi:
        return wifiRxBytes;
      case UsageNetworkType.mobile:
        return mobileRxBytes;
      case UsageNetworkType.all:
        return wifiRxBytes + mobileRxBytes;
    }
  }

  int getTxBytes(UsageNetworkType type) {
    switch (type) {
      case UsageNetworkType.wifi:
        return wifiTxBytes;
      case UsageNetworkType.mobile:
        return mobileTxBytes;
      case UsageNetworkType.all:
        return wifiTxBytes + mobileTxBytes;
    }
  }

  int getTotalBytes(UsageNetworkType type) => getRxBytes(type) + getTxBytes(type);

  Map<String, dynamic> toMap() {
    return {
      'date_key': dateKey,
      'wifi_rx_bytes': wifiRxBytes,
      'wifi_tx_bytes': wifiTxBytes,
      'mobile_rx_bytes': mobileRxBytes,
      'mobile_tx_bytes': mobileTxBytes,
      'updated_at': updatedAt,
    };
  }

  factory DailyUsageRecord.fromMap(Map<String, dynamic> map) {
    return DailyUsageRecord(
      dateKey: map['date_key'] as String,
      wifiRxBytes: (map['wifi_rx_bytes'] as num?)?.toInt() ?? 0,
      wifiTxBytes: (map['wifi_tx_bytes'] as num?)?.toInt() ?? 0,
      mobileRxBytes: (map['mobile_rx_bytes'] as num?)?.toInt() ?? 0,
      mobileTxBytes: (map['mobile_tx_bytes'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updated_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class AppUsageInfo {
  final String packageName;
  final String appName;
  final int uid;
  final int wifiRxBytes;
  final int wifiTxBytes;
  final int mobileRxBytes;
  final int mobileTxBytes;
  final Uint8List? iconBytes;

  const AppUsageInfo({
    required this.packageName,
    required this.appName,
    required this.uid,
    required this.wifiRxBytes,
    required this.wifiTxBytes,
    required this.mobileRxBytes,
    required this.mobileTxBytes,
    this.iconBytes,
  });

  int getRxBytes(UsageNetworkType type) {
    switch (type) {
      case UsageNetworkType.wifi:
        return wifiRxBytes;
      case UsageNetworkType.mobile:
        return mobileRxBytes;
      case UsageNetworkType.all:
        return wifiRxBytes + mobileRxBytes;
    }
  }

  int getTxBytes(UsageNetworkType type) {
    switch (type) {
      case UsageNetworkType.wifi:
        return wifiTxBytes;
      case UsageNetworkType.mobile:
        return mobileTxBytes;
      case UsageNetworkType.all:
        return wifiTxBytes + mobileTxBytes;
    }
  }

  int getTotalBytes(UsageNetworkType type) => getRxBytes(type) + getTxBytes(type);

  Map<String, dynamic> toDbMap(String periodKey) {
    return {
      'period_key': periodKey,
      'package_name': packageName,
      'app_name': appName,
      'uid': uid,
      'wifi_rx_bytes': wifiRxBytes,
      'wifi_tx_bytes': wifiTxBytes,
      'mobile_rx_bytes': mobileRxBytes,
      'mobile_tx_bytes': mobileTxBytes,
      'icon_bytes': iconBytes,
    };
  }

  factory AppUsageInfo.fromDbMap(Map<String, dynamic> map) {
    Uint8List? icon;
    final rawIcon = map['icon_bytes'];
    if (rawIcon is Uint8List) {
      icon = rawIcon;
    } else if (rawIcon is List<int>) {
      icon = Uint8List.fromList(rawIcon);
    }

    return AppUsageInfo(
      packageName: map['package_name'] as String,
      appName: map['app_name'] as String,
      uid: (map['uid'] as num?)?.toInt() ?? 0,
      wifiRxBytes: (map['wifi_rx_bytes'] as num?)?.toInt() ?? 0,
      wifiTxBytes: (map['wifi_tx_bytes'] as num?)?.toInt() ?? 0,
      mobileRxBytes: (map['mobile_rx_bytes'] as num?)?.toInt() ?? 0,
      mobileTxBytes: (map['mobile_tx_bytes'] as num?)?.toInt() ?? 0,
      iconBytes: icon,
    );
  }
}

class DeviceUsageSummary {
  final List<DailyUsageRecord> dailyRecords;
  final List<AppUsageInfo> apps;
  final bool hasUsagePermission;
  final bool isPerAppSupported;
  final DateTime lastSyncedAt;

  const DeviceUsageSummary({
    required this.dailyRecords,
    required this.apps,
    required this.hasUsagePermission,
    required this.isPerAppSupported,
    required this.lastSyncedAt,
  });

  int getRxBytes(UsageNetworkType type) {
    return dailyRecords.fold(0, (sum, item) => sum + item.getRxBytes(type));
  }

  int getTxBytes(UsageNetworkType type) {
    return dailyRecords.fold(0, (sum, item) => sum + item.getTxBytes(type));
  }

  int getTotalBytes(UsageNetworkType type) => getRxBytes(type) + getTxBytes(type);

  double getRxRatio(UsageNetworkType type) {
    final total = getTotalBytes(type);
    if (total <= 0) return 0.5;
    return (getRxBytes(type) / total).clamp(0.0, 1.0);
  }

  double getTxRatio(UsageNetworkType type) {
    final total = getTotalBytes(type);
    if (total <= 0) return 0.5;
    return (getTxBytes(type) / total).clamp(0.0, 1.0);
  }
}
