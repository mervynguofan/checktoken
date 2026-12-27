package com.guofan.checktoken.data

import android.content.Context
import com.guofan.checktoken.widget.CheckTokenWidgetProvider
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit

class MonitorRepository(private val context: Context) {
    private val prefs = context.getSharedPreferences("monitor_data", Context.MODE_PRIVATE)
    val vault = SecretVault(context)

    fun loadAccounts(): List<MonitoredAccount> = runCatching {
        val array = JSONArray(prefs.getString("accounts", "[]") ?: "[]")
        (0 until array.length()).map { index ->
            val item = array.getJSONObject(index)
            MonitoredAccount(
                id = item.getString("id"),
                provider = Provider.valueOf(item.getString("provider")),
                alias = item.getString("alias"),
                kind = CredentialKind.valueOf(item.getString("kind")),
                region = Region.valueOf(item.optString("region", Region.GLOBAL.name))
            )
        }
    }.getOrDefault(emptyList())

    fun saveAccounts(accounts: List<MonitoredAccount>) {
        val array = JSONArray()
        accounts.forEach { account ->
            array.put(JSONObject().apply {
                put("id", account.id)
                put("provider", account.provider.name)
                put("alias", account.alias)
                put("kind", account.kind.name)
                put("region", account.region.name)
            })
        }
        prefs.edit().putString("accounts", array.toString()).apply()
    }

    fun loadSnapshots(): Map<String, AccountSnapshot> = runCatching {
        val root = JSONObject(prefs.getString("snapshots", "{}") ?: "{}")
        root.keys().asSequence().associateWith { id ->
            val item = root.getJSONObject(id)
            val metrics = item.getJSONArray("metrics").let { array ->
                (0 until array.length()).map { index ->
                    val metric = array.getJSONObject(index)
                    Metric(
                        id = metric.getString("id"),
                        title = metric.getString("title"),
                        value = metric.optNullableDouble("value"),
                        used = metric.optNullableDouble("used"),
                        total = metric.optNullableDouble("total"),
                        unit = metric.getString("unit"),
                        resetAtMillis = metric.optNullableLong("resetAt"),
                        scope = metric.getString("scope")
                    )
                }
            }
            AccountSnapshot(metrics, item.getLong("fetchedAt"), item.optString("error").ifBlank { null }, item.optString("warning").ifBlank { null })
        }
    }.getOrDefault(emptyMap())

    fun saveSnapshots(snapshots: Map<String, AccountSnapshot>) {
        val root = JSONObject()
        snapshots.forEach { (id, snapshot) ->
            val metrics = JSONArray()
            snapshot.metrics.forEach { metric ->
                metrics.put(JSONObject().apply {
                    put("id", metric.id)
                    put("title", metric.title)
                    put("value", metric.value ?: JSONObject.NULL)
                    put("used", metric.used ?: JSONObject.NULL)
                    put("total", metric.total ?: JSONObject.NULL)
                    put("unit", metric.unit)
                    put("resetAt", metric.resetAtMillis ?: JSONObject.NULL)
                    put("scope", metric.scope)
                })
            }
            root.put(id, JSONObject().apply {
                put("metrics", metrics)
                put("fetchedAt", snapshot.fetchedAtMillis)
                put("error", snapshot.error ?: "")
                put("warning", snapshot.warning ?: "")
            })
        }
        prefs.edit().putString("snapshots", root.toString()).apply()
        CheckTokenWidgetProvider.refresh(context)
    }

    fun loadUsage(): Map<String, List<DailyUsage>> = runCatching {
        val root = JSONObject(prefs.getString("daily_usage", "{}") ?: "{}")
        root.keys().asSequence().associateWith { id ->
            val array = root.getJSONArray(id)
            (0 until array.length()).map { index ->
                val item = array.getJSONObject(index)
                DailyUsage(item.getLong("day"), item.getString("model"), item.optNullableDouble("tokens"), item.optNullableDouble("requests"))
            }
        }
    }.getOrDefault(emptyMap())

    fun saveUsage(usage: Map<String, List<DailyUsage>>) {
        val root = JSONObject()
        usage.forEach { (id, points) ->
            root.put(id, JSONArray().apply {
                points.forEach { point -> put(JSONObject().apply {
                    put("day", point.dayMillis)
                    put("model", point.model)
                    put("tokens", point.tokens ?: JSONObject.NULL)
                    put("requests", point.requests ?: JSONObject.NULL)
                }) }
            })
        }
        prefs.edit().putString("daily_usage", root.toString()).apply()
    }

    fun autoRefresh(): Boolean = prefs.getBoolean("auto_refresh", true)
    fun intervalMinutes(): Long = prefs.getLong("interval_minutes", 15L)
    fun saveRefresh(enabled: Boolean, minutes: Long) { prefs.edit().putBoolean("auto_refresh", enabled).putLong("interval_minutes", minutes).apply() }

    suspend fun refreshAll(accounts: List<MonitoredAccount>, previous: Map<String, AccountSnapshot>, previousUsage: Map<String, List<DailyUsage>>): Pair<Map<String, AccountSnapshot>, Map<String, List<DailyUsage>>> {
        val snapshots = previous.toMutableMap()
        val usage = previousUsage.toMutableMap()
        accounts.forEach { account ->
            val now = System.currentTimeMillis()
            try {
                val secret = vault.get(account.id) ?: error("找不到已保存的 API Key，请重新添加账号")
                val result = ProviderClient.fetch(account, secret)
                snapshots[account.id] = AccountSnapshot(result.metrics, now, warning = result.warning)
                if (result.dailyUsage.isNotEmpty()) usage[account.id] = result.dailyUsage
            } catch (error: Exception) {
                snapshots[account.id] = AccountSnapshot(
                    metrics = previous[account.id]?.metrics.orEmpty(),
                    fetchedAtMillis = previous[account.id]?.fetchedAtMillis ?: now,
                    error = error.message ?: "查询失败"
                )
            }
        }
        saveSnapshots(snapshots)
        saveUsage(usage)
        return snapshots to usage
    }

    fun pruneUsage(usage: Map<String, List<DailyUsage>>): Map<String, List<DailyUsage>> {
        val min = System.currentTimeMillis() - TimeUnit.DAYS.toMillis(90)
        return usage.mapValues { (_, points) -> points.filter { it.dayMillis >= min } }
    }
}

private fun JSONObject.optNullableDouble(name: String): Double? = if (isNull(name)) null else optDouble(name).takeIf { !it.isNaN() }
private fun JSONObject.optNullableLong(name: String): Long? = if (isNull(name)) null else optLong(name).takeIf { it > 0 }
