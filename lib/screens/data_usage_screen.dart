import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/data_usage_model.dart';
import '../services/data_usage_service.dart';
import '../theme/app_theme.dart';

class DataUsageScreen extends StatefulWidget {
  const DataUsageScreen({super.key});

  @override
  State<DataUsageScreen> createState() => _DataUsageScreenState();
}

class _DataUsageScreenState extends State<DataUsageScreen>
    with WidgetsBindingObserver {
  final DataUsageService _usageService = DataUsageService();

  UsagePeriod _selectedPeriod = UsagePeriod.today;
  UsageNetworkType _selectedNetwork = UsageNetworkType.all;

  DeviceUsageSummary? _summary;
  LiveTrafficSpeed _liveSpeed = LiveTrafficSpeed.zero();
  StreamSubscription<LiveTrafficSpeed>? _liveSub;

  bool _isSyncing = true;
  bool _isNotificationEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initScreen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _liveSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Auto re-check permission & re-sync when user returns from Android Settings
      _syncData();
    }
  }

  Future<void> _initScreen() async {
    _liveSub = _usageService.watchLiveTrafficSpeed().listen((speed) {
      if (mounted) {
        setState(() {
          _liveSpeed = speed;
        });
      }
    });

    final notifRunning = await _usageService.isNotificationServiceRunning();
    if (mounted) {
      setState(() {
        _isNotificationEnabled = notifRunning;
      });
    }

    // Load cached SQLite records immediately for instant UI response
    final cached = await _usageService.loadCachedFromSqlite(_selectedPeriod);
    if (mounted && cached.dailyRecords.isNotEmpty) {
      setState(() {
        _summary = cached;
      });
    }

    await _syncData();
  }

  Future<void> _syncData() async {
    if (mounted) {
      setState(() => _isSyncing = true);
    }
    final synced = await _usageService.syncAndLoadUsage(_selectedPeriod);
    final notifRunning = await _usageService.isNotificationServiceRunning();
    if (mounted) {
      setState(() {
        _summary = synced;
        _isNotificationEnabled = notifRunning;
        _isSyncing = false;
      });
    }
  }

  Future<void> _onPeriodChanged(UsagePeriod period) async {
    if (_selectedPeriod == period) return;
    setState(() {
      _selectedPeriod = period;
    });
    final cached = await _usageService.loadCachedFromSqlite(period);
    if (mounted) {
      setState(() {
        _summary = cached;
      });
    }
    await _syncData();
  }

  Future<void> _onToggleNotification(bool value) async {
    if (!_usageService.isAndroid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primary,
          content: const Text(
            'Status bar notification service is available on Android devices.',
            style: TextStyle(color: Colors.white, fontSize: 12),
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    final active = await _usageService.toggleNotificationService(value);
    if (mounted) {
      setState(() {
        _isNotificationEnabled = active;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primary,
          content: Text(
            active
                ? 'Live traffic monitor enabled in status bar notification'
                : 'Live traffic monitor notification stopped',
            style: TextStyle(color: AppTheme.onPrimary, fontSize: 12),
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  Future<void> _onRequestPinWidget() async {
    if (!_usageService.isAndroid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primary,
          content: const Text(
            'Home Screen Widget is available when installed on Android.',
            style: TextStyle(color: Colors.white, fontSize: 12),
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    final pinned = await _usageService.requestPinWidget();
    await _usageService.refreshHomeWidget();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.primary,
        content: Text(
          pinned
              ? 'Confirm widget placement on your Android Home Screen'
              : 'Widget updated! You can also add "NetPulse Daily Traffic" from your Home Screen Widgets menu.',
          style: TextStyle(color: AppTheme.onPrimary, fontSize: 12),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final totalBytes = summary?.getTotalBytes(_selectedNetwork) ?? 0;
    final rxBytes = summary?.getRxBytes(_selectedNetwork) ?? 0;
    final txBytes = summary?.getTxBytes(_selectedNetwork) ?? 0;
    final rxRatio = summary?.getRxRatio(_selectedNetwork) ?? 0.5;
    final txRatio = summary?.getTxRatio(_selectedNetwork) ?? 0.5;
    final totalParts = DataUsageFormatter.splitValueAndUnit(totalBytes);

    final wifiTotal = summary?.getTotalBytes(UsageNetworkType.wifi) ?? 0;
    final mobileTotal = summary?.getTotalBytes(UsageNetworkType.mobile) ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DATA USAGE'),
        actions: [
          IconButton(
            icon: _isSyncing
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primary,
                    ),
                  )
                : const Icon(Icons.sync, size: 20),
            tooltip: 'Sync OS Database to SQLite',
            onPressed: _isSyncing ? null : _syncData,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _syncData,
        color: AppTheme.primary,
        backgroundColor: AppTheme.surface,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            // 1. Live Packet Speed Banner
            _buildLiveSpeedBanner(),

            const SizedBox(height: 14),

            // 2. Period Filter & Network Type Filter
            _buildFilterControls(),

            const SizedBox(height: 14),

            // 3. Main Total Device Traffic Card (MB / GB)
            _buildTotalSummaryCard(
              totalValue: totalParts['value'] ?? '0',
              totalUnit: totalParts['unit'] ?? 'B',
              rxBytes: rxBytes,
              txBytes: txBytes,
              rxRatio: rxRatio,
              txRatio: txRatio,
              wifiTotal: wifiTotal,
              mobileTotal: mobileTotal,
            ),

            const SizedBox(height: 14),

            // 4. User Choice: Notification Monitor & Home Screen Widget
            _buildExternalMonitorCard(),

            const SizedBox(height: 20),

            // 5. Daily SQLite History Section
            _buildDailyHistorySection(summary),

            const SizedBox(height: 20),

            // 6. Per-App Usage Breakdown Section
            _buildAppUsageSection(summary, totalBytes),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveSpeedBanner() {
    final syncTime = _summary != null
        ? DateFormat('HH:mm:ss').format(_summary!.lastSyncedAt)
        : '--:--';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppTheme.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'LIVE PACKET STREAM',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppTheme.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'SQLite • $syncTime',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.south_rounded,
                        size: 18,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'INCOMING (RX)',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: AppTheme.textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            DataUsageFormatter.formatSpeed(
                              _liveSpeed.rxBytesPerSec,
                            ),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 32,
                color: AppTheme.border,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.north_rounded,
                        size: 18,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'OUTGOING (TX)',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: AppTheme.textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            DataUsageFormatter.formatSpeed(
                              _liveSpeed.txBytesPerSec,
                            ),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterControls() {
    return Column(
      children: [
        // Time Period Selector (Today / 7 Days / 30 Days)
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: UsagePeriod.values.map((period) {
              final isSelected = _selectedPeriod == period;
              return Expanded(
                child: GestureDetector(
                  onTap: () => _onPeriodChanged(period),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      period.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: isSelected
                            ? AppTheme.onPrimary
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        // Network Type Selector (All / Wi-Fi / Cellular)
        Row(
          children: UsageNetworkType.values.map((netType) {
            final isSelected = _selectedNetwork == netType;
            final IconData icon = netType == UsageNetworkType.wifi
                ? Icons.wifi
                : netType == UsageNetworkType.mobile
                    ? Icons.cell_tower
                    : Icons.all_inclusive;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: netType != UsageNetworkType.values.last ? 8 : 0,
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _selectedNetwork = netType),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.surfaceMuted
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? AppTheme.primary
                            : AppTheme.border,
                        width: isSelected ? 1.4 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          size: 14,
                          color: isSelected
                              ? AppTheme.textPrimary
                              : AppTheme.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            netType.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? AppTheme.textPrimary
                                  : AppTheme.textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTotalSummaryCard({
    required String totalValue,
    required String totalUnit,
    required int rxBytes,
    required int txBytes,
    required double rxRatio,
    required double txRatio,
    required int wifiTotal,
    required int mobileTotal,
  }) {
    final rxPercent = (rxRatio * 100).round();
    final txPercent = (100 - rxPercent).clamp(0, 100);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TOTAL TRAFFIC (${_selectedPeriod.label})',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: AppTheme.textMuted,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _selectedNetwork.label,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                totalValue,
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                totalUnit,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Proportion Bar (Incoming vs Outgoing)
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  Expanded(
                    flex: (rxRatio * 100).round().clamp(5, 95),
                    child: Container(color: AppTheme.primary),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: (txRatio * 100).round().clamp(5, 95),
                    child: Container(color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Incoming & Outgoing Breakdown Boxes
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppTheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '↓ MASUK ($rxPercent%)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DataUsageFormatter.formatBytes(rxBytes),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Downloaded packets',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppTheme.textMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '↑ KELUAR ($txPercent%)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DataUsageFormatter.formatBytes(txBytes),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Uploaded packets',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          Divider(height: 1, color: AppTheme.border),
          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.wifi, size: 14, color: AppTheme.textMuted),
                  const SizedBox(width: 6),
                  Text(
                    'Wi-Fi: ${DataUsageFormatter.formatBytes(wifiTotal)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Icon(
                    Icons.cell_tower,
                    size: 14,
                    color: AppTheme.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Cellular: ${DataUsageFormatter.formatBytes(mobileTotal)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExternalMonitorCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QUICK DISPLAY & WIDGET OPTIONS',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          // 1. Live Status Bar Notification Toggle
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  size: 18,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status Bar Notification Monitor',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Show live ↓/↑ speed & today MB/GB in notification bar',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Switch(
                value: _isNotificationEnabled,
                activeTrackColor: AppTheme.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: _onToggleNotification,
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: AppTheme.border),
          ),
          // 2. Pin Home Screen Widget Button
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.widgets_outlined,
                  size: 18,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Home Screen Traffic Widget',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Place daily MB/GB summary card on home screen',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: _onRequestPinWidget,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.textPrimary,
                  backgroundColor: AppTheme.surfaceMuted,
                  side: BorderSide(color: AppTheme.borderDark),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  '+ WIDGET',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyHistorySection(DeviceUsageSummary? summary) {
    final records = summary?.dailyRecords ?? [];
    final nonZeroRecords = records
        .where((r) => r.getTotalBytes(_selectedNetwork) > 0 || r == records.first)
        .take(7)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'DAILY SQLITE LOG (OS SYNCED)',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: AppTheme.textMuted,
              ),
            ),
            Text(
              '${records.length} day(s) stored',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (nonZeroRecords.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.border),
            ),
            child: Center(
              child: Text(
                'No daily traffic records synced yet.',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ),
          )
        else
          ...nonZeroRecords.map((day) {
            final dayRx = day.getRxBytes(_selectedNetwork);
            final dayTx = day.getTxBytes(_selectedNetwork);
            final dayTotal = day.getTotalBytes(_selectedNetwork);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceMuted,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      Icons.calendar_today_outlined,
                      size: 15,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatDateKey(day.dateKey),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '↓ ${DataUsageFormatter.formatBytes(dayRx)}   •   ↑ ${DataUsageFormatter.formatBytes(dayTx)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      DataUsageFormatter.formatBytes(dayTotal),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildAppUsageSection(DeviceUsageSummary? summary, int totalDeviceBytes) {
    final hasPerm = summary?.hasUsagePermission ?? false;
    final isAndroid = _usageService.isAndroid;
    final allApps = summary?.apps ?? [];
    final filteredApps = allApps
        .where((app) => app.getTotalBytes(_selectedNetwork) > 0)
        .toList()
      ..sort(
        (a, b) => b
            .getTotalBytes(_selectedNetwork)
            .compareTo(a.getTotalBytes(_selectedNetwork)),
      );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isAndroid
                  ? 'PER-APP TRAFFIC BREAKDOWN'
                  : 'INTERFACE TRAFFIC BREAKDOWN',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: AppTheme.textMuted,
              ),
            ),
            if (filteredApps.isNotEmpty)
              Text(
                '${filteredApps.length} active',
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // Permission Prompt Banner on Android when Usage Access is not yet granted
        if (isAndroid && !hasPerm)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.lock_open_rounded,
                      size: 20,
                      color: AppTheme.textPrimary,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Usage Access Permission Required',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'To read historical daily data & per-application MB/GB breakdown from the Android OS database (NetworkStatsManager), please grant Usage Access to NetPulse.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _usageService.openUsageSettings(),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                    icon: const Icon(Icons.settings_outlined, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'GRANT USAGE ACCESS',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (filteredApps.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Center(
              child: Text(
                'No application traffic recorded for this filter.',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ),
          )
        else
          ...filteredApps.map((app) {
            final appRx = app.getRxBytes(_selectedNetwork);
            final appTx = app.getTxBytes(_selectedNetwork);
            final appTotal = app.getTotalBytes(_selectedNetwork);
            final maxAppTotal = filteredApps.first.getTotalBytes(_selectedNetwork);
            final barProgress = maxAppTotal > 0
                ? (appTotal / maxAppTotal).clamp(0.03, 1.0)
                : 0.0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      // App Icon
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: app.iconBytes != null && app.iconBytes!.isNotEmpty
                            ? Image.memory(
                                app.iconBytes!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.apps_rounded,
                                  size: 20,
                                  color: AppTheme.textSecondary,
                                ),
                              )
                            : Icon(
                                Icons.apps_rounded,
                                size: 20,
                                color: AppTheme.textSecondary,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              app.appName,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '↓ ${DataUsageFormatter.formatBytes(appRx)}   •   ↑ ${DataUsageFormatter.formatBytes(appTx)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        DataUsageFormatter.formatBytes(appTotal),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: barProgress,
                      minHeight: 5,
                      backgroundColor: AppTheme.surfaceMuted,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  String _formatDateKey(String dateKey) {
    try {
      final parsed = DateTime.parse(dateKey);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final target = DateTime(parsed.year, parsed.month, parsed.day);
      final diff = today.difference(target).inDays;

      final formatted = DateFormat('dd MMM yyyy').format(parsed);
      if (diff == 0) return 'Today ($formatted)';
      if (diff == 1) return 'Yesterday ($formatted)';
      return DateFormat('EEE, dd MMM').format(parsed);
    } catch (_) {
      return dateKey;
    }
  }
}
