package com.example.netpulse

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

class DataUsageNotificationService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var lastRxBytes: Long = -1L
    private var lastTxBytes: Long = -1L
    private var lastTimestampMs: Long = 0L
    private var tickCount = 0

    private val updateRunnable = object : Runnable {
        override fun run() {
            if (!isRunning) return
            updateNotificationAndWidget()
            handler.postDelayed(this, 2000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannel()
        val initialNotification = buildNotification(
            title = "↓ 0 B/s  •  ↑ 0 B/s",
            subtitle = "Today 0.0 MB"
        )
        startForeground(NOTIFICATION_ID, initialNotification)
        handler.post(updateRunnable)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun updateNotificationAndWidget() {
        val live = TrafficStatsHelper.getLiveCounters()
        val curRx = live["totalRx"] ?: 0L
        val curTx = live["totalTx"] ?: 0L
        val now = System.currentTimeMillis()

        var rxSpeed = 0L
        var txSpeed = 0L

        if (lastRxBytes >= 0L && lastTxBytes >= 0L && now > lastTimestampMs) {
            val elapsedSec = ((now - lastTimestampMs) / 1000.0).coerceAtLeast(1.0)
            rxSpeed = ((curRx - lastRxBytes).coerceAtLeast(0L) / elapsedSec).toLong()
            txSpeed = ((curTx - lastTxBytes).coerceAtLeast(0L) / elapsedSec).toLong()
        }

        lastRxBytes = curRx
        lastTxBytes = curTx
        lastTimestampMs = now

        val today = TrafficStatsHelper.getTodaySummary(this)
        val wifiTotal = (today["wifiRx"] ?: 0L) + (today["wifiTx"] ?: 0L)
        val mobileTotal = (today["mobileRx"] ?: 0L) + (today["mobileTx"] ?: 0L)
        val totalToday = wifiTotal + mobileTotal

        val title =
            "↓ ${TrafficStatsHelper.formatSpeed(rxSpeed)}  •  ↑ ${TrafficStatsHelper.formatSpeed(txSpeed)}"
        val subtitle =
            "Today ${TrafficStatsHelper.formatBytes(totalToday)}  •  Wi-Fi ${TrafficStatsHelper.formatBytes(wifiTotal)}  •  Cell ${TrafficStatsHelper.formatBytes(mobileTotal)}"

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(NOTIFICATION_ID, buildNotification(title, subtitle))

        tickCount++
        if (tickCount % 5 == 0) {
            DataUsageWidgetProvider.updateAllWidgets(this)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "NetPulse Live Data Monitor",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Displays real-time network speed and daily MB/GB usage"
                setShowBadge(false)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(title: String, subtitle: String): Notification {
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val openIntent = Intent(this, MainActivity::class.java)
        val pendingOpen = PendingIntent.getActivity(this, 0, openIntent, pendingFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle(title)
            .setContentText(subtitle)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentIntent(pendingOpen)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }

    companion object {
        const val CHANNEL_ID = "netpulse_usage_monitor_channel"
        const val NOTIFICATION_ID = 4102
        const val ACTION_STOP = "com.example.netpulse.STOP_MONITOR"

        @Volatile
        var isRunning: Boolean = false
    }
}
