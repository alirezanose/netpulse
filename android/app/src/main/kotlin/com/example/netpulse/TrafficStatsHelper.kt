package com.example.netpulse

import android.app.AppOpsManager
import android.app.usage.NetworkStats
import android.app.usage.NetworkStatsManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.ConnectivityManager
import android.net.TrafficStats
import android.os.Build
import android.os.Process
import java.io.ByteArrayOutputStream
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

object TrafficStatsHelper {

    fun hasUsagePermission(context: Context): Boolean {
        return try {
            val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    context.packageName
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    context.packageName
                )
            }
            mode == AppOpsManager.MODE_ALLOWED
        } catch (_: Exception) {
            false
        }
    }

    fun getLiveCounters(): Map<String, Long> {
        val totalRx = TrafficStats.getTotalRxBytes().coerceAtLeast(0L)
        val totalTx = TrafficStats.getTotalTxBytes().coerceAtLeast(0L)
        val mobileRx = TrafficStats.getMobileRxBytes().coerceAtLeast(0L)
        val mobileTx = TrafficStats.getMobileTxBytes().coerceAtLeast(0L)
        val wifiRx = (totalRx - mobileRx).coerceAtLeast(0L)
        val wifiTx = (totalTx - mobileTx).coerceAtLeast(0L)

        return mapOf(
            "totalRx" to totalRx,
            "totalTx" to totalTx,
            "wifiRx" to wifiRx,
            "wifiTx" to wifiTx,
            "mobileRx" to mobileRx,
            "mobileTx" to mobileTx
        )
    }

    fun queryDeviceBucket(
        statsManager: NetworkStatsManager,
        networkType: Int,
        startMillis: Long,
        endMillis: Long
    ): Pair<Long, Long> {
        return try {
            val bucket = statsManager.querySummaryForDevice(
                networkType,
                null,
                startMillis,
                endMillis
            )
            Pair(bucket.rxBytes.coerceAtLeast(0L), bucket.txBytes.coerceAtLeast(0L))
        } catch (_: Exception) {
            Pair(0L, 0L)
        }
    }

    fun getTodaySummary(context: Context): Map<String, Long> {
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val startOfDay = cal.timeInMillis
        val now = System.currentTimeMillis()

        if (hasUsagePermission(context)) {
            val statsManager =
                context.getSystemService(Context.NETWORK_STATS_SERVICE) as? NetworkStatsManager
            if (statsManager != null) {
                @Suppress("DEPRECATION")
                val wifi = queryDeviceBucket(
                    statsManager,
                    ConnectivityManager.TYPE_WIFI,
                    startOfDay,
                    now
                )
                @Suppress("DEPRECATION")
                val mobile = queryDeviceBucket(
                    statsManager,
                    ConnectivityManager.TYPE_MOBILE,
                    startOfDay,
                    now
                )
                return mapOf(
                    "wifiRx" to wifi.first,
                    "wifiTx" to wifi.second,
                    "mobileRx" to mobile.first,
                    "mobileTx" to mobile.second
                )
            }
        }

        // Fallback to boot TrafficStats counters if Usage Permission not yet granted
        val live = getLiveCounters()
        return mapOf(
            "wifiRx" to (live["wifiRx"] ?: 0L),
            "wifiTx" to (live["wifiTx"] ?: 0L),
            "mobileRx" to (live["mobileRx"] ?: 0L),
            "mobileTx" to (live["mobileTx"] ?: 0L)
        )
    }

    fun getDailyBuckets(context: Context, days: Int): List<Map<String, Any>> {
        val result = mutableListOf<Map<String, Any>>()
        val dateFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        val hasPerm = hasUsagePermission(context)
        val statsManager =
            context.getSystemService(Context.NETWORK_STATS_SERVICE) as? NetworkStatsManager
        val now = System.currentTimeMillis()

        for (offset in 0 until days) {
            val startCal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, -offset)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val startMillis = startCal.timeInMillis
            val endMillis = if (offset == 0) {
                now
            } else {
                startMillis + (24L * 60L * 60L * 1000L) - 1L
            }
            val dateKey = dateFormat.format(Date(startMillis))

            var wifiRx = 0L
            var wifiTx = 0L
            var mobileRx = 0L
            var mobileTx = 0L

            if (hasPerm && statsManager != null) {
                @Suppress("DEPRECATION")
                val wifi = queryDeviceBucket(
                    statsManager,
                    ConnectivityManager.TYPE_WIFI,
                    startMillis,
                    endMillis
                )
                @Suppress("DEPRECATION")
                val mobile = queryDeviceBucket(
                    statsManager,
                    ConnectivityManager.TYPE_MOBILE,
                    startMillis,
                    endMillis
                )
                wifiRx = wifi.first
                wifiTx = wifi.second
                mobileRx = mobile.first
                mobileTx = mobile.second
            } else if (offset == 0) {
                val live = getLiveCounters()
                wifiRx = live["wifiRx"] ?: 0L
                wifiTx = live["wifiTx"] ?: 0L
                mobileRx = live["mobileRx"] ?: 0L
                mobileTx = live["mobileTx"] ?: 0L
            }

            result.add(
                mapOf(
                    "date_key" to dateKey,
                    "wifi_rx_bytes" to wifiRx,
                    "wifi_tx_bytes" to wifiTx,
                    "mobile_rx_bytes" to mobileRx,
                    "mobile_tx_bytes" to mobileTx,
                    "updated_at" to now
                )
            )
        }
        return result
    }

    private class UidAccumulator(
        var wifiRx: Long = 0L,
        var wifiTx: Long = 0L,
        var mobileRx: Long = 0L,
        var mobileTx: Long = 0L
    )

    fun getAppUsageList(
        context: Context,
        startMillis: Long,
        endMillis: Long
    ): List<Map<String, Any?>> {
        if (!hasUsagePermission(context)) return emptyList()

        val statsManager =
            context.getSystemService(Context.NETWORK_STATS_SERVICE) as? NetworkStatsManager
                ?: return emptyList()

        val uidMap = mutableMapOf<Int, UidAccumulator>()

        fun collectForType(networkType: Int, isWifi: Boolean) {
            var stats: NetworkStats? = null
            try {
                stats = statsManager.querySummary(networkType, null, startMillis, endMillis)
                val bucket = NetworkStats.Bucket()
                while (stats.hasNextBucket()) {
                    stats.getNextBucket(bucket)
                    val uid = bucket.uid
                    val rx = bucket.rxBytes.coerceAtLeast(0L)
                    val tx = bucket.txBytes.coerceAtLeast(0L)
                    if (rx == 0L && tx == 0L) continue
                    val acc = uidMap.getOrPut(uid) { UidAccumulator() }
                    if (isWifi) {
                        acc.wifiRx += rx
                        acc.wifiTx += tx
                    } else {
                        acc.mobileRx += rx
                        acc.mobileTx += tx
                    }
                }
            } catch (_: Exception) {
            } finally {
                try {
                    stats?.close()
                } catch (_: Exception) {
                }
            }
        }

        @Suppress("DEPRECATION")
        collectForType(ConnectivityManager.TYPE_WIFI, true)
        @Suppress("DEPRECATION")
        collectForType(ConnectivityManager.TYPE_MOBILE, false)

        val pm = context.packageManager
        val entries = uidMap.entries
            .sortedByDescending { it.value.wifiRx + it.value.wifiTx + it.value.mobileRx + it.value.mobileTx }
            .take(35)

        val appList = mutableListOf<Map<String, Any?>>()

        for ((uid, acc) in entries) {
            val total = acc.wifiRx + acc.wifiTx + acc.mobileRx + acc.mobileTx
            if (total <= 0L) continue

            var packageName = "uid.$uid"
            var appName = when (uid) {
                NetworkStats.Bucket.UID_REMOVED -> "Uninstalled Apps"
                NetworkStats.Bucket.UID_TETHERING -> "Hotspot & Tethering"
                1000 -> "Android System"
                else -> "System Process ($uid)"
            }
            var iconBytes: ByteArray? = null

            val packages = pm.getPackagesForUid(uid)
            if (!packages.isNullOrEmpty()) {
                packageName = packages.first()
                try {
                    val appInfo = pm.getApplicationInfo(packageName, 0)
                    val label = pm.getApplicationLabel(appInfo).toString()
                    if (label.isNotBlank()) {
                        appName = label
                    }
                    val drawable = pm.getApplicationIcon(appInfo)
                    iconBytes = drawableToPngBytes(drawable)
                } catch (_: Exception) {
                }
            }

            appList.add(
                mapOf(
                    "package_name" to packageName,
                    "app_name" to appName,
                    "uid" to uid,
                    "wifi_rx_bytes" to acc.wifiRx,
                    "wifi_tx_bytes" to acc.wifiTx,
                    "mobile_rx_bytes" to acc.mobileRx,
                    "mobile_tx_bytes" to acc.mobileTx,
                    "icon_bytes" to iconBytes
                )
            )
        }

        return appList
    }

    private fun drawableToPngBytes(drawable: Drawable): ByteArray? {
        return try {
            val size = 64
            val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                Bitmap.createScaledBitmap(drawable.bitmap, size, size, true)
            } else {
                val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bmp)
                drawable.setBounds(0, 0, canvas.width, canvas.height)
                drawable.draw(canvas)
                bmp
            }
            val stream = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 85, stream)
            stream.toByteArray()
        } catch (_: Exception) {
            null
        }
    }

    fun formatBytes(bytes: Long): String {
        val safe = bytes.coerceAtLeast(0L)
        val kb = 1024.0
        val mb = kb * 1024.0
        val gb = mb * 1024.0
        return when {
            safe < 1024L -> "$safe B"
            safe < 1024L * 1024L -> String.format(Locale.US, "%.1f KB", safe / kb)
            safe < 1024L * 1024L * 1024L -> String.format(Locale.US, "%.1f MB", safe / mb)
            else -> String.format(Locale.US, "%.2f GB", safe / gb)
        }
    }

    fun formatSpeed(bytesPerSec: Long): String {
        val safe = bytesPerSec.coerceAtLeast(0L)
        val kb = 1024.0
        val mb = kb * 1024.0
        return when {
            safe < 1024L -> "$safe B/s"
            safe < 1024L * 1024L -> String.format(Locale.US, "%.1f KB/s", safe / kb)
            else -> String.format(Locale.US, "%.2f MB/s", safe / mb)
        }
    }
}
