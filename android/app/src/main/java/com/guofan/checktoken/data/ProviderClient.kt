package com.guofan.checktoken.data

import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.nio.charset.StandardCharsets
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone

object ProviderClient {
    fun fetch(account: MonitoredAccount, secret: String): ProviderResult {
        require(account.kind != CredentialKind.LOGIN_ACCOUNT) { "该平台登录态尚未接入；请使用普通 Key 或平台官网" }
        return when (account.provider) {
        Provider.MINIMAX -> fetchMiniMax(account, secret)
        Provider.MIMO -> if (account.kind == CredentialKind.TOKEN_PLAN) fetchMiMoPlan(secret) else fetchMiMo(account, secret)
        Provider.DEEPSEEK -> fetchDeepSeek(account, secret)
        else -> error("该平台暂未提供官方自动查询接口，请使用平台网页或自定义 JSON 网关")
        }
    }

    private fun fetchMiniMax(account: MonitoredAccount, secret: String): ProviderResult {
        require(account.kind == CredentialKind.TOKEN_PLAN) { "MiniMax 当前仅支持 M Plan Key 查询" }
        val host = if (account.region == Region.CHINA) "api.minimaxi.com" else "api.minimax.io"
        val root = request("https://$host/backend/account/token_plan/remains_percent", secret)
        val base = root.optJSONObject("base_resp")
        if (base != null && base.optInt("status_code") != 0) {
            val code = base.optInt("status_code")
            if (code == 1004 || code == 1016) error("API Key 无效或已失效")
            error("MiniMax 返回状态 $code")
        }
        val entries = root.optJSONArray("model_remains") ?: JSONArray()
        val metrics = mutableListOf<Metric>()
        for (i in 0 until entries.length()) {
            val item = entries.optJSONObject(i) ?: continue
            val model = item.optString("model_name", "套餐")
            val windows = listOf(
                listOf("current_interval", "5 小时窗口", "current_interval_status", "current_interval_end_time", "current_interval_remains_time"),
                listOf("current_weekly", "周窗口", "current_weekly_status", "current_weekly_end_time", "current_weekly_remains_time")
            )
            windows.forEach { fields ->
                val (prefix, label, statusField, resetField, durationField) = fields
                val status = numberOrNull(item.opt(statusField))?.toInt()
                val resetAt = absoluteMillisValue(item.opt(resetField)) ?: durationMillisValue(item.opt(durationField))
                if (status == 3) {
                    metrics += Metric("$model-$prefix", "$model · $label", null, unit = "", resetAtMillis = resetAt, scope = "M Plan", displayValue = "无限制")
                    return@forEach
                }
                val total = percentValue(item.opt("${prefix}_total_percent"))
                val used = percentValue(item.opt("${prefix}_used_percent"))
                if (total != null && used != null && total > 0) {
                    metrics += Metric("$model-$prefix", "$model · $label", (total - used).coerceAtLeast(0.0), used, total, "%", resetAt, "M Plan")
                }
            }
        }
        check(metrics.isNotEmpty()) { "MiniMax 响应中没有识别到套餐窗口字段" }
        return ProviderResult(metrics)
    }

    private fun percentValue(value: Any?): Double? = numberOrNull(value) ?: value?.toString()?.trim()?.removeSuffix("%")?.toDoubleOrNull()

    private fun durationMillisValue(value: Any?): Long? = numberOrNull(value)?.let { System.currentTimeMillis() + it.toLong() }

    private fun absoluteMillisValue(value: Any?): Long? = numberOrNull(value)?.toLong()?.takeIf { it > 0 }?.let { if (it > 10_000_000_000L) it else it * 1000 }
        ?: (value as? String)?.let { parseInstant(it) }

    private fun fetchMiMo(account: MonitoredAccount, secret: String): ProviderResult {
        require(secret.startsWith("sk-")) { "MiMo 普通账号需要 sk- Key" }
        val balanceRoot = request("https://api.xiaomimimo.com/v1/platform/balance", secret)
        val balances = balanceRoot.optJSONArray("balance_infos") ?: error("MiMo 余额响应格式暂不支持")
        val metrics = mutableListOf<Metric>()
        for (i in 0 until balances.length()) {
            val balance = balances.optJSONObject(i) ?: continue
            val currency = balance.optString("currency", "")
            val available = numberOrNull(balance.opt("total_available")) ?: continue
            val frozen = numberOrNull(balance.opt("frozen_balance")) ?: 0.0
            metrics += Metric("balance-$currency", "账户可用余额", (available - frozen).coerceAtLeast(0.0), unit = currency, scope = "账号（可能包含其他 API Key）")
        }
        check(metrics.isNotEmpty()) { "MiMo 余额响应中没有可用余额" }

        val utc = TimeZone.getTimeZone("UTC")
        val format = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = utc }
        val end = Calendar.getInstance(utc)
        val start = end.clone() as Calendar
        start.add(Calendar.DAY_OF_YEAR, -30)
        val usageUrl = "https://api.xiaomimimo.com/v1/platform/usage/daily?start_date=${format.format(start.time)}&end_date=${format.format(end.time)}"
        return try {
            val usageRoot = request(usageUrl, secret)
            val data = usageRoot.optJSONArray("data") ?: error("MiMo 日用量响应格式暂不支持")
            val points = mutableListOf<DailyUsage>()
            for (i in 0 until data.length()) {
                val item = data.optJSONObject(i) ?: continue
                if (item.optString("resource_type") != "model") continue
                val date = parseDay(item.optString("date")) ?: continue
                points += DailyUsage(
                    dayMillis = date,
                    model = item.optString("name", "模型"),
                    tokens = numberOrNull(item.opt("total_tokens")),
                    requests = numberOrNull(item.opt("request_count"))
                )
            }
            ProviderResult(metrics, points, if (points.isEmpty()) "余额已更新，暂未取得日用量记录" else null)
        } catch (_: Exception) {
            ProviderResult(metrics, warning = "余额已更新，日用量查询失败")
        }
    }

    private fun fetchMiMoPlan(secret: String): ProviderResult {
        require(secret.startsWith("tp-")) { "MiMo Token Plan 个人 Key 应以 tp- 开头" }
        val root = request("https://token-plan-cn.xiaomimimo.com/v1/platform/token_plan", secret)
        val quota = root.optJSONObject("quota") ?: error("MiMo Token Plan 响应格式暂不支持")
        val total = numberOrNull(quota.opt("total_credits")) ?: error("缺少套餐总积分")
        val used = numberOrNull(quota.opt("used_credits")) ?: error("缺少已用积分")
        val remaining = numberOrNull(quota.opt("remaining_credits")) ?: error("缺少剩余积分")
        val reset = dateValue(root.optJSONObject("period")?.opt("end_at"))
        return ProviderResult(listOf(Metric("plan-credits", "Token Plan 积分余量", remaining, used, total, "积分", reset, "个人版套餐")))
    }

    private fun fetchDeepSeek(account: MonitoredAccount, secret: String): ProviderResult {
        require(account.kind == CredentialKind.STANDARD) { "DeepSeek 使用普通 API Key" }
        val root = request("https://api.deepseek.com/user/balance", secret)
        val balances = root.optJSONArray("balance_infos") ?: error("DeepSeek 余额响应格式暂不支持")
        val metrics = mutableListOf<Metric>()
        for (i in 0 until balances.length()) {
            val balance = balances.optJSONObject(i) ?: continue
            val currency = balance.optString("currency", "")
            val remaining = numberOrNull(balance.opt("total_balance")) ?: continue
            metrics += Metric("balance-$currency", "账户余额", remaining, unit = currency, scope = "账号")
        }
        check(metrics.isNotEmpty()) { "DeepSeek 没有返回账户余额" }
        return ProviderResult(metrics)
    }

    private fun request(url: String, token: String): JSONObject {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.requestMethod = "GET"
        connection.connectTimeout = 15_000
        connection.readTimeout = 20_000
        connection.setRequestProperty("Authorization", "Bearer $token")
        connection.setRequestProperty("Accept", "application/json")
        return try {
            val status = connection.responseCode
            val stream = if (status in 200..299) connection.inputStream else connection.errorStream
            val body = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }.orEmpty()
            if (status == 401) error("API Key 无效或已失效")
            if (status == 403) error("API Key 没有查询权限")
            if (status == 429) error("平台限流，请稍后重试")
            if (status !in 200..299) error("平台暂时不可用（HTTP $status）")
            JSONObject(body)
        } catch (error: IOException) {
            throw IOException("网络请求失败：${error.message ?: "请检查网络"}", error)
        } finally {
            connection.disconnect()
        }
    }

    private fun numberOrNull(value: Any?): Double? = when (value) {
        is Number -> value.toDouble()
        is String -> value.toDoubleOrNull()
        else -> null
    }

    private fun dateValue(value: Any?): Long? = when (value) {
        is Number -> {
            val raw = value.toLong()
            if (raw <= 0) null else if (raw > 10_000_000_000L) raw else raw * 1000
        }
        is String -> parseInstant(value)
        else -> null
    }

    private fun durationValue(value: Any?): Long? = numberOrNull(value)?.let { System.currentTimeMillis() + (it * 1000).toLong() }

    private fun parseDay(value: String): Long? = runCatching {
        SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }.parse(value)?.time
    }.getOrNull()

    private fun parseInstant(value: String): Long? {
        val patterns = listOf("yyyy-MM-dd'T'HH:mm:ssXXX", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd")
        return patterns.firstNotNullOfOrNull { pattern ->
            runCatching {
                val parser = SimpleDateFormat(pattern, Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
                parser.parse(value)?.time
            }.getOrNull()
        }
    }
}
