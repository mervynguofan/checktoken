package com.guofan.checktoken.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import com.guofan.checktoken.MainActivity
import com.guofan.checktoken.R
import com.guofan.checktoken.data.AccountSnapshot
import com.guofan.checktoken.data.MonitorRepository
import com.guofan.checktoken.data.MonitoredAccount
import com.guofan.checktoken.data.Metric
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class CheckTokenWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        appWidgetIds.forEach { id -> manager.updateAppWidget(id, buildViews(context, id)) }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, CheckTokenWidgetProvider::class.java))
            onUpdate(context, manager, ids)
        }
    }

    private fun buildViews(context: Context, widgetId: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_check_token)
        val repository = MonitorRepository(context)
        val accounts = repository.loadAccounts()
        val snapshots = repository.loadSnapshots()
        val selectedId = context.getSharedPreferences("widget_preferences", Context.MODE_PRIVATE).getString("selected_$widgetId", "all") ?: "all"
        val displayedAccounts = if (selectedId == "all") accounts.take(2) else accounts.filter { it.id == selectedId }
        views.removeAllViews(R.id.widget_accounts)

        views.setTextViewText(R.id.widget_count, "${accounts.size} 个账号")
        val allFetchedAt = accounts.mapNotNull { snapshots[it.id]?.fetchedAtMillis }.maxOrNull()
        views.setTextViewText(R.id.widget_updated, allFetchedAt?.let { "更新于 ${SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(it))}" } ?: "等待首次同步")
        val errorCount = accounts.count { snapshots[it.id]?.error != null }
        views.setTextViewText(R.id.widget_status, if (errorCount == 0) "● 监控正常" else "● $errorCount 个账号需关注")
        views.setTextColor(R.id.widget_status, if (errorCount == 0) 0xFF72E6B1.toInt() else 0xFFFFBF69.toInt())

        if (displayedAccounts.isEmpty()) {
            val row = RemoteViews(context.packageName, R.layout.widget_account_row)
            row.setTextViewText(R.id.widget_provider, "尚未添加平台")
            row.setTextViewText(R.id.widget_value, "打开 CheckToken 添加账号")
            row.setTextViewText(R.id.widget_detail, "API Key 仅保存在本机")
            views.addView(R.id.widget_accounts, row)
        } else {
            displayedAccounts.forEach { account ->
                val snapshot = snapshots[account.id]
                val row = RemoteViews(context.packageName, R.layout.widget_account_row)
                row.setTextViewText(R.id.widget_provider, "${account.provider.title} · ${account.alias}")
                val metric = snapshot?.metrics?.firstOrNull()
                row.setTextViewText(R.id.widget_value, metric?.let(::formatMetric) ?: if (snapshot?.error != null) "查询失败" else "等待同步")
                row.setTextViewText(R.id.widget_detail, detail(snapshot, metric))
                if (snapshot?.error != null) row.setTextColor(R.id.widget_detail, 0xFFFFBF69.toInt())
                views.addView(R.id.widget_accounts, row)
            }
        }

        val launchIntent = Intent(context, MainActivity::class.java)
        val launchPending = PendingIntent.getActivity(context, 0, launchIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        views.setOnClickPendingIntent(R.id.widget_root, launchPending)
        return views
    }

    private fun detail(snapshot: AccountSnapshot?, metric: Metric?): String = when {
        snapshot?.error != null -> snapshot.error.take(58)
        metric?.resetAtMillis != null -> "重置 ${countdown(metric.resetAtMillis)} · ${snapshot?.fetchedAtMillis?.let { SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(it)) } ?: ""}"
        snapshot != null -> "同步 ${SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(snapshot.fetchedAtMillis))}"
        else -> "平台未提供重置时间"
    }

    private fun formatMetric(metric: Metric): String {
        metric.displayValue?.let { return it }
        val value = metric.value ?: return "—"
        val number = when {
            value >= 1_000_000 -> String.format(Locale.US, "%.2fM", value / 1_000_000)
            value >= 1_000 -> String.format(Locale.US, "%.1fK", value / 1_000)
            value >= 100 -> String.format(Locale.US, "%.0f", value)
            else -> String.format(Locale.US, "%.2f", value)
        }
        return "$number ${metric.unit}"
    }

    private fun countdown(target: Long): String {
        val mins = ((target - System.currentTimeMillis()) / 60_000).coerceAtLeast(0)
        return if (mins >= 1_440) "${mins / 1_440}天 ${(mins % 1_440) / 60}小时" else if (mins >= 60) "${mins / 60}小时 ${mins % 60}分" else "$mins 分钟"
    }

    companion object {
        const val ACTION_REFRESH = "com.guofan.checktoken.widget.REFRESH"

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, CheckTokenWidgetProvider::class.java))
            if (ids.isNotEmpty()) CheckTokenWidgetProvider().onUpdate(context, manager, ids)
        }
    }
}
