package com.example.netpulse

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class DataUsageWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateAppWidget(context, appWidgetManager, appWidgetId, newOptions)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH_WIDGET) {
            updateAllWidgets(context)
        }
    }

    companion object {
        const val ACTION_REFRESH_WIDGET = "com.example.netpulse.ACTION_REFRESH_WIDGET"

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, DataUsageWidgetProvider::class.java)
            )
            if (ids.isNotEmpty()) {
                for (id in ids) {
                    updateAppWidget(context, manager, id)
                }
            }
        }

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            optionsBundle: Bundle? = null
        ) {
            val options = optionsBundle ?: appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 140)
            val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 70)

            val summary = TrafficStatsHelper.getTodaySummary(context)
            val wifiRx = summary["wifiRx"] ?: 0L
            val wifiTx = summary["wifiTx"] ?: 0L
            val mobileRx = summary["mobileRx"] ?: 0L
            val mobileTx = summary["mobileTx"] ?: 0L

            val totalRx = wifiRx + mobileRx
            val totalTx = wifiTx + mobileTx
            val totalToday = totalRx + totalTx
            val wifiTotal = wifiRx + wifiTx
            val mobileTotal = mobileRx + mobileTx

            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }

            val launchIntent = Intent(context, MainActivity::class.java)
            val launchPending = PendingIntent.getActivity(context, 0, launchIntent, pendingFlags)

            // Adaptive layout: 1x1 compact tile vs 2x1 / 2x2 / 2x3 / 3x3 scalable layout
            val isCompactTile = minWidth < 110

            val views = if (isCompactTile) {
                RemoteViews(context.packageName, R.layout.widget_data_usage_compact).apply {
                    setTextViewText(R.id.widget_total_usage, TrafficStatsHelper.formatBytes(totalToday))
                    setTextViewText(R.id.widget_compact_sub, "↓ ${TrafficStatsHelper.formatBytes(totalRx)}")
                    setOnClickPendingIntent(R.id.widget_root, launchPending)
                }
            } else {
                val isExpanded = minHeight >= 115 && minWidth >= 150
                val showFooter = minHeight >= 145
                val dateStr = SimpleDateFormat("dd MMM", Locale.US)
                    .format(Date())
                    .uppercase(Locale.US)

                RemoteViews(context.packageName, R.layout.widget_data_usage).apply {
                    setTextViewText(
                        R.id.widget_date_label,
                        if (isExpanded) "TODAY • $dateStr" else "TODAY"
                    )
                    setTextViewText(
                        R.id.widget_total_usage,
                        TrafficStatsHelper.formatBytes(totalToday)
                    )
                    setTextViewText(
                        R.id.widget_inline_io,
                        "↓ ${TrafficStatsHelper.formatBytes(totalRx)}  •  ↑ ${TrafficStatsHelper.formatBytes(totalTx)}"
                    )
                    setTextViewText(R.id.widget_rx_text, TrafficStatsHelper.formatBytes(totalRx))
                    setTextViewText(R.id.widget_tx_text, TrafficStatsHelper.formatBytes(totalTx))
                    setTextViewText(
                        R.id.widget_footer_net,
                        "Wi-Fi ${TrafficStatsHelper.formatBytes(wifiTotal)}  •  Cell ${TrafficStatsHelper.formatBytes(mobileTotal)}"
                    )

                    setViewVisibility(
                        R.id.widget_inline_io,
                        if (isExpanded) View.GONE else View.VISIBLE
                    )
                    setViewVisibility(
                        R.id.widget_boxes_container,
                        if (isExpanded) View.VISIBLE else View.GONE
                    )
                    setViewVisibility(
                        R.id.widget_footer_net,
                        if (showFooter) View.VISIBLE else View.GONE
                    )

                    setOnClickPendingIntent(R.id.widget_root, launchPending)

                    val refreshIntent = Intent(context, DataUsageWidgetProvider::class.java).apply {
                        action = ACTION_REFRESH_WIDGET
                    }
                    val refreshPending =
                        PendingIntent.getBroadcast(context, 1, refreshIntent, pendingFlags)
                    setOnClickPendingIntent(R.id.widget_refresh_btn, refreshPending)
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
