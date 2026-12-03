package com.example.netpulse

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    private val channelName = "com.example.netpulse/data_usage"
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsagePermission" -> {
                        result.success(TrafficStatsHelper.hasUsagePermission(this))
                    }

                    "openUsageSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "getLiveCounters" -> {
                        result.success(TrafficStatsHelper.getLiveCounters())
                    }

                    "syncDailyUsage" -> {
                        val days = call.argument<Int>("days") ?: 30
                        executor.execute {
                            val buckets = TrafficStatsHelper.getDailyBuckets(applicationContext, days)
                            DataUsageWidgetProvider.updateAllWidgets(applicationContext)
                            mainHandler.post {
                                result.success(buckets)
                            }
                        }
                    }

                    "getAppUsage" -> {
                        val days = call.argument<Int>("days") ?: 1
                        executor.execute {
                            val cal = Calendar.getInstance().apply {
                                add(Calendar.DAY_OF_YEAR, -(days - 1).coerceAtLeast(0))
                                set(Calendar.HOUR_OF_DAY, 0)
                                set(Calendar.MINUTE, 0)
                                set(Calendar.SECOND, 0)
                                set(Calendar.MILLISECOND, 0)
                            }
                            val startMillis = cal.timeInMillis
                            val endMillis = System.currentTimeMillis()
                            val apps = TrafficStatsHelper.getAppUsageList(
                                applicationContext,
                                startMillis,
                                endMillis
                            )
                            mainHandler.post {
                                result.success(apps)
                            }
                        }
                    }

                    "toggleNotificationService" -> {
                        val enable = call.argument<Boolean>("enable") ?: false
                        try {
                            if (enable) {
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                    if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                                        PackageManager.PERMISSION_GRANTED
                                    ) {
                                        requestPermissions(
                                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                            4103
                                        )
                                    }
                                }
                                val serviceIntent =
                                    Intent(this, DataUsageNotificationService::class.java)
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    startForegroundService(serviceIntent)
                                } else {
                                    startService(serviceIntent)
                                }
                                result.success(true)
                            } else {
                                val stopIntent =
                                    Intent(this, DataUsageNotificationService::class.java).apply {
                                        action = DataUsageNotificationService.ACTION_STOP
                                    }
                                stopService(stopIntent)
                                result.success(false)
                            }
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "isNotificationServiceRunning" -> {
                        result.success(DataUsageNotificationService.isRunning)
                    }

                    "requestPinWidget" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val appWidgetManager = AppWidgetManager.getInstance(this)
                                val provider = ComponentName(
                                    this,
                                    DataUsageWidgetProvider::class.java
                                )
                                if (appWidgetManager.isRequestPinAppWidgetSupported) {
                                    val pinned =
                                        appWidgetManager.requestPinAppWidget(provider, null, null)
                                    DataUsageWidgetProvider.updateAllWidgets(applicationContext)
                                    result.success(pinned)
                                } else {
                                    result.success(false)
                                }
                            } else {
                                result.success(false)
                            }
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "refreshHomeWidget" -> {
                        DataUsageWidgetProvider.updateAllWidgets(applicationContext)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
