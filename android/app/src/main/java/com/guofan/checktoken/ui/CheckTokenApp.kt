package com.guofan.checktoken.ui

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.input.TextObfuscationMode
import androidx.compose.foundation.text.input.rememberTextFieldState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Analytics
import androidx.compose.material.icons.outlined.ArrowOutward
import androidx.compose.material.icons.outlined.Bolt
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Key
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.outlined.WifiOff
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Divider
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.material3.OutlinedSecureTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.guofan.checktoken.data.AccountSnapshot
import com.guofan.checktoken.data.CredentialKind
import com.guofan.checktoken.data.Metric
import com.guofan.checktoken.data.MonitoredAccount
import com.guofan.checktoken.data.MonitorState
import com.guofan.checktoken.data.MonitorViewModel
import com.guofan.checktoken.data.Provider
import com.guofan.checktoken.data.Region
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.max

private val Ink = Color(0xFF080E18)
private val Panel = Color(0xFF111A29)
private val PanelBright = Color(0xFF172338)
private val Border = Color(0xFF28354A)
private val Cyan = Color(0xFF63E5D2)
private val Muted = Color(0xFF94A2B7)
private val Amber = Color(0xFFFFBF69)
private val Red = Color(0xFFFF7E84)
private val Green = Color(0xFF72E6B1)

private data class CatalogPlatform(val name: String, val group: String, val status: String, val detail: String)

private val CatalogPlatforms = listOf(
    CatalogPlatform("OpenAI API", "API / 组织报表", "管理员接口待接入", "Usage/Costs 需要组织范围与权限"),
    CatalogPlatform("Anthropic API", "API / 组织报表", "管理员接口待接入", "Usage/Cost 需要组织管理员凭证"),
    CatalogPlatform("Gemini / Gemini CLI", "API / CLI", "请求用量待接入", "API Key 可记录请求 usage；账户余量需云项目权限"),
    CatalogPlatform("Grok / xAI", "API / 账户", "平台适配待接入", "等待稳定官方额度查询字段"),
    CatalogPlatform("Kimi / Moonshot", "API / 账户", "平台适配待接入", "模型调用和账户额度分开处理"),
    CatalogPlatform("智谱 BigModel / GLM", "API / 套餐", "平台适配待接入", "普通 Key 与 Coding Plan 分开"),
    CatalogPlatform("OpenRouter", "API / Key", "优先接入", "Key 用量与限制适合做账户卡"),
    CatalogPlatform("GitHub Copilot", "组织指标", "管理员接口待接入", "组织/企业权限，不等于个人订阅余额"),
    CatalogPlatform("Cursor / Windsurf / Kiro", "客户端登录", "登录态待接入", "需要 OAuth/客户端会话，暂不抓取私有网页接口"),
    CatalogPlatform("Qoder / Trae / Cline / Kilo Code", "客户端 / 网关", "登录态待接入", "按官方开放接口或自定义网关接入"),
    CatalogPlatform("Ollama", "本机服务", "本机状态待接入", "显示模型服务状态，不存在云账户额度"),
    CatalogPlatform("New API / One API / Sub2API", "自建网关", "自定义适配待接入", "用户填写 HTTPS 地址和 JSON 字段映射")
)

@Composable
fun WidgetConfigTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = darkColorScheme(primary = Cyan, onPrimary = Ink, background = Ink, surface = Panel, onBackground = Color.White, onSurface = Color.White, secondary = Color(0xFF9EAFFF)), content = content)
}

private enum class Page(val label: String) { OVERVIEW("总览"), TRENDS("趋势"), SETTINGS("设置") }

@Composable
fun CheckTokenApp(model: MonitorViewModel = viewModel()) {
    val state by model.state.collectAsState()
    var page by remember { mutableStateOf(Page.OVERVIEW) }
    var showAdd by remember { mutableStateOf(false) }
    var deleteTarget by remember { mutableStateOf<MonitoredAccount?>(null) }

    MaterialTheme(colorScheme = darkColorScheme(
        primary = Cyan, onPrimary = Ink, background = Ink, surface = Panel,
        onBackground = Color(0xFFF4F7FB), onSurface = Color(0xFFF4F7FB), secondary = Color(0xFF9EAFFF)
    )) {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            val wideLayout = maxWidth >= 840.dp
            val cardColumns = if (maxWidth >= 1500.dp) 3 else 2
            Scaffold(
                containerColor = Ink,
                contentWindowInsets = WindowInsets(0),
                bottomBar = {
                    if (!wideLayout) NavigationBar(containerColor = Color(0xFF0C1421), tonalElevation = 0.dp) {
                        listOf(Page.OVERVIEW to Icons.Outlined.Home, Page.TRENDS to Icons.Outlined.Analytics, Page.SETTINGS to Icons.Outlined.Settings).forEach { (destination, icon) ->
                            NavigationBarItem(selected = page == destination, onClick = { page = destination }, icon = { Icon(icon, contentDescription = destination.label) }, label = { Text(destination.label, fontSize = 11.sp) }, alwaysShowLabel = true)
                        }
                    }
                }
            ) { padding ->
                Row(Modifier.fillMaxSize().padding(padding)) {
                    if (wideLayout) NavigationRail(containerColor = Color(0xFF0C1421), header = { Spacer(Modifier.height(14.dp)); Icon(Icons.Outlined.Bolt, null, tint = Cyan, modifier = Modifier.size(28.dp)); Spacer(Modifier.height(12.dp)) }) {
                        listOf(Page.OVERVIEW to Icons.Outlined.Home, Page.TRENDS to Icons.Outlined.Analytics, Page.SETTINGS to Icons.Outlined.Settings).forEach { (destination, icon) ->
                            NavigationRailItem(selected = page == destination, onClick = { page = destination }, icon = { Icon(icon, contentDescription = destination.label) }, label = { Text(destination.label, fontSize = 10.sp) }, alwaysShowLabel = true)
                        }
                    }
                    Column(Modifier.weight(1f).fillMaxHeight().padding(top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding())) {
                        when (page) {
                            Page.OVERVIEW -> OverviewPage(state, onAdd = { showAdd = true }, onRefresh = model::refreshAll, onRefreshOne = model::refreshOne, wideColumns = if (wideLayout) cardColumns else 1)
                            Page.TRENDS -> TrendsPage(state)
                            Page.SETTINGS -> SettingsPage(state, model, onAdd = { showAdd = true }, onDelete = { deleteTarget = it })
                        }
                    }
                }
            }
        }

        LaunchedEffect(Unit) {
            if (state.autoRefresh && state.accounts.isNotEmpty()) model.refreshAll()
        }

        if (showAdd) {
            AddAccountDialog(
                saving = state.saving,
                notice = state.notice,
                onDismiss = { if (!state.saving) showAdd = false },
                onAdd = { provider, alias, kind, region, secret ->
                    val success = model.addAccount(provider, alias, kind, region, secret)
                    if (success) showAdd = false
                    success
                }
            )
        }

        deleteTarget?.let { account ->
            AlertDialog(
                onDismissRequest = { deleteTarget = null },
                containerColor = PanelBright,
                title = { Text("移除 ${account.alias}？") },
                text = { Text("会从本机删除此账号的 API Key、缓存和历史数据。") },
                confirmButton = {
                    TextButton(onClick = { model.deleteAccount(account); deleteTarget = null }) {
                        Text("删除", color = Red)
                    }
                },
                dismissButton = { TextButton(onClick = { deleteTarget = null }) { Text("取消") } }
            )
        }
    }
}

@Composable
private fun OverviewPage(
    state: MonitorState,
    onAdd: () -> Unit,
    onRefresh: () -> Unit,
    onRefreshOne: (String) -> Unit,
    wideColumns: Int = 1
) {
    Column(Modifier.fillMaxSize()) {
        HeaderBar("控制台", "PLATFORM MONITOR", onRefresh, state.refreshing)
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(start = 20.dp, end = 20.dp, top = 4.dp, bottom = 22.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            item {
                Column(Modifier.padding(top = 9.dp)) {
                    Text("所有用量，一屏掌握", fontSize = 28.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.7).sp)
                    Spacer(Modifier.height(7.dp))
                    Text("多平台账号实时状态", color = Muted, fontSize = 14.sp)
                }
            }
            item { OverviewSummary(state) }
            if (state.notice != null) {
                item {
                    Text(state.notice, color = if (state.notice.contains("失败") || state.notice.contains("无效")) Amber else Muted, fontSize = 12.sp, modifier = Modifier.padding(horizontal = 2.dp))
                }
            }
            if (state.accounts.isEmpty()) {
                item { EmptyState(onAdd) }
            } else if (wideColumns > 1) {
                item {
                    FlowRow(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                        maxItemsInEachRow = wideColumns
                    ) {
                        state.accounts.forEach { account ->
                            Box(Modifier.fillMaxWidth(1f / wideColumns - 0.015f)) {
                                AccountCard(account, state.snapshots[account.id], state.refreshing, onRefresh = { onRefreshOne(account.id) })
                            }
                        }
                    }
                }
            } else {
                items(state.accounts, key = { it.id }) { account ->
                    AccountCard(account, state.snapshots[account.id], state.refreshing, onRefresh = { onRefreshOne(account.id) })
                }
            }
            item {
                Button(
                    onClick = onAdd,
                    modifier = Modifier.fillMaxWidth().height(54.dp),
                    shape = RoundedCornerShape(16.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = PanelBright, contentColor = Cyan)
                ) {
                    Icon(Icons.Outlined.Add, null)
                    Spacer(Modifier.width(8.dp))
                    Text("添加平台账号", fontWeight = FontWeight.SemiBold)
                }
            }
            item { Text("API Key 使用 Android Keystore 加密后保存在本机", color = Muted.copy(alpha = 0.72f), fontSize = 11.sp, modifier = Modifier.fillMaxWidth().padding(top = 2.dp, bottom = 6.dp)) }
        }
    }
}

@Composable
private fun HeaderBar(title: String, eyebrow: String, onRefresh: () -> Unit, refreshing: Boolean) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(Modifier.size(37.dp).clip(RoundedCornerShape(12.dp)).background(Brush.linearGradient(listOf(Color(0xFF1F5870), Color(0xFF193043)))), contentAlignment = Alignment.Center) {
            Icon(Icons.Outlined.Bolt, null, tint = Cyan, modifier = Modifier.size(20.dp))
        }
        Spacer(Modifier.width(11.dp))
        Column(Modifier.weight(1f)) {
            Text(eyebrow, color = Cyan, fontSize = 9.sp, letterSpacing = 1.45.sp, fontWeight = FontWeight.Bold)
            Text(title, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
        }
        IconButton(onClick = onRefresh, enabled = !refreshing) {
            if (refreshing) CircularProgressIndicator(Modifier.size(19.dp), color = Cyan, strokeWidth = 2.dp)
            else Icon(Icons.Outlined.Refresh, "刷新所有账号", tint = Muted)
        }
    }
}

@Composable
private fun OverviewSummary(state: MonitorState) {
    val failed = state.accounts.count { state.snapshots[it.id]?.error != null }
    val ready = state.accounts.size - failed
    Card(
        modifier = Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = Panel),
        shape = RoundedCornerShape(18.dp),
        border = androidx.compose.foundation.BorderStroke(1.dp, Border)
    ) {
        Column(Modifier.padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(8.dp).clip(CircleShape).background(if (failed == 0) Green else Amber))
                Spacer(Modifier.width(8.dp))
                Text(if (state.accounts.isEmpty()) "等待添加账号" else if (failed == 0) "监控正常" else "部分账号需要关注", color = if (failed == 0) Green else Amber, fontSize = 12.sp, fontWeight = FontWeight.Medium)
                Spacer(Modifier.weight(1f))
                Text(if (state.autoRefresh) "自动更新 · ${state.intervalMinutes} 分钟" else "手动更新", color = Muted, fontSize = 11.sp)
            }
            Spacer(Modifier.height(14.dp))
            Row(verticalAlignment = Alignment.Bottom) {
                Text("${state.accounts.size}", fontFamily = FontFamily.Monospace, fontSize = 32.sp, fontWeight = FontWeight.Medium, color = Color.White)
                Text(" 个账号", color = Muted, fontSize = 13.sp, modifier = Modifier.padding(start = 7.dp, bottom = 5.dp))
                Spacer(Modifier.weight(1f))
                if (state.accounts.isNotEmpty()) {
                    Text("$ready 正常", color = Green, fontSize = 12.sp)
                    if (failed > 0) Text(" · $failed 异常", color = Amber, fontSize = 12.sp)
                }
            }
            if (state.accounts.isNotEmpty()) {
                Spacer(Modifier.height(5.dp))
                val latest = state.snapshots.values.maxOfOrNull { it.fetchedAtMillis }
                Text("最近同步  ${latest?.let(::formatClock) ?: "等待首次刷新"}", color = Muted, fontSize = 11.sp)
            }
        }
    }
}

@Composable
private fun AccountCard(account: MonitoredAccount, snapshot: AccountSnapshot?, refreshing: Boolean, onRefresh: () -> Unit) {
    val providerColor = Color(account.provider.tintArgb)
    Card(
        modifier = Modifier.fillMaxWidth().animateContentSize(),
        shape = RoundedCornerShape(20.dp),
        colors = CardDefaults.cardColors(containerColor = Panel),
        border = androidx.compose.foundation.BorderStroke(1.dp, Border)
    ) {
        Column(Modifier.fillMaxWidth().padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(36.dp).clip(RoundedCornerShape(12.dp)).background(providerColor.copy(alpha = 0.14f)), contentAlignment = Alignment.Center) {
                    Text(account.provider.title.take(1), color = providerColor, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                }
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text(account.alias, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                    Text("${account.provider.title} · ${account.kind.title}", color = Muted, fontSize = 11.sp, maxLines = 1)
                }
                val hasError = snapshot?.error != null
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.clip(CircleShape).background((if (hasError) Amber else Green).copy(alpha = 0.12f)).padding(horizontal = 9.dp, vertical = 5.dp)) {
                    Icon(if (hasError) Icons.Outlined.ErrorOutline else Icons.Outlined.CheckCircle, null, tint = if (hasError) Amber else Green, modifier = Modifier.size(13.dp))
                    Spacer(Modifier.width(4.dp))
                    Text(if (hasError) "异常" else "在线", color = if (hasError) Amber else Green, fontSize = 10.sp)
                }
            }
            Spacer(Modifier.height(17.dp))
            val mainMetric = snapshot?.metrics?.firstOrNull()
            if (mainMetric != null) {
                Text(mainMetric.title, color = Muted, fontSize = 11.sp)
                Spacer(Modifier.height(3.dp))
                Row(verticalAlignment = Alignment.Bottom) {
                    Text(formatMetricValue(mainMetric), fontSize = 29.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.7).sp, color = Color(0xFFF5F8FC), maxLines = 1)
                    Spacer(Modifier.width(7.dp))
                    Text(mainMetric.unit, color = Muted, fontSize = 12.sp, modifier = Modifier.padding(bottom = 5.dp))
                }
                if (mainMetric.total != null && mainMetric.used != null && mainMetric.total > 0) {
                    Spacer(Modifier.height(12.dp))
                    val fraction = (mainMetric.value ?: 0.0).div(mainMetric.total).toFloat().coerceIn(0f, 1f)
                    Box(Modifier.fillMaxWidth().height(5.dp).clip(CircleShape).background(Color(0xFF263449))) {
                        Box(Modifier.fillMaxWidth(fraction).height(5.dp).clip(CircleShape).background(Brush.horizontalGradient(listOf(providerColor, Cyan))))
                    }
                    Spacer(Modifier.height(6.dp))
                    Text("已用 ${formatCompact(mainMetric.used)} / ${formatCompact(mainMetric.total)} ${mainMetric.unit}", color = Muted, fontSize = 10.sp)
                }
                if (mainMetric.resetAtMillis != null) {
                    Spacer(Modifier.height(11.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(6.dp).clip(CircleShape).background(Cyan))
                        Spacer(Modifier.width(7.dp))
                        Text("周期重置", color = Muted, fontSize = 11.sp)
                        Spacer(Modifier.weight(1f))
                        Text(countdown(mainMetric.resetAtMillis), color = Cyan, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Monospace)
                    }
                }
                if (snapshot.metrics.size > 1) {
                    Spacer(Modifier.height(10.dp))
                    snapshot.metrics.drop(1).take(2).forEach { metric ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 3.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(metric.title, color = Muted, fontSize = 10.sp, modifier = Modifier.weight(1f), maxLines = 1)
                            Text("${formatMetricValue(metric)} ${metric.unit}", color = Color(0xFFDCE4EF), fontSize = 11.sp, fontWeight = FontWeight.Medium)
                            metric.resetAtMillis?.let { Text("  ·  ${countdown(it)}", color = Cyan, fontSize = 9.sp) }
                        }
                    }
                }
            } else {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Outlined.WifiOff, null, tint = Muted, modifier = Modifier.size(17.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(if (snapshot?.error != null) "暂无可用快照" else "正在等待首次同步", color = Muted, fontSize = 12.sp)
                }
            }
            snapshot?.warning?.let {
                Spacer(Modifier.height(8.dp))
                Text(it, color = Amber, fontSize = 10.sp)
            }
            snapshot?.error?.let {
                Spacer(Modifier.height(8.dp))
                Text(it, color = Amber, fontSize = 10.sp, maxLines = 2)
            }
            Spacer(Modifier.height(12.dp))
            HorizontalDivider(color = Border.copy(alpha = 0.7f))
            Spacer(Modifier.height(9.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(snapshot?.fetchedAtMillis?.let { "更新于 ${formatClock(it)}" } ?: "尚未同步", color = Muted.copy(alpha = 0.78f), fontSize = 10.sp, modifier = Modifier.weight(1f))
                IconButton(onClick = onRefresh, enabled = !refreshing, modifier = Modifier.size(30.dp)) {
                    Icon(Icons.Outlined.Refresh, "刷新 ${account.alias}", tint = if (refreshing) Muted else Cyan, modifier = Modifier.size(17.dp))
                }
            }
        }
    }
}

@Composable
private fun EmptyState(onAdd: () -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(22.dp), border = androidx.compose.foundation.BorderStroke(1.dp, Border), modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.fillMaxWidth().padding(vertical = 28.dp, horizontal = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Box(Modifier.size(58.dp).clip(RoundedCornerShape(19.dp)).background(Color(0xFF173044)), contentAlignment = Alignment.Center) {
                Icon(Icons.Outlined.Key, null, tint = Cyan, modifier = Modifier.size(27.dp))
            }
            Spacer(Modifier.height(15.dp))
            Text("连接你的第一个平台", fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(7.dp))
            Text("选择平台并添加 API Key，CheckToken 会按平台能力展示余量和周期。", color = Muted, fontSize = 12.sp, lineHeight = 18.sp)
            Spacer(Modifier.height(17.dp))
            Button(onClick = onAdd, shape = RoundedCornerShape(13.dp), colors = ButtonDefaults.buttonColors(containerColor = Cyan, contentColor = Ink)) {
                Icon(Icons.Outlined.Add, null, modifier = Modifier.size(17.dp))
                Spacer(Modifier.width(7.dp))
                Text("添加平台", fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
private fun TrendsPage(state: MonitorState) {
    val trendAccounts = state.accounts
    val trendAccountIds = trendAccounts.map { it.id }
    var selectedId by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(trendAccountIds) {
        if (selectedId !in trendAccountIds) selectedId = trendAccountIds.firstOrNull()
    }
    var mode by remember { mutableIntStateOf(0) }
    var chartStyle by remember { mutableIntStateOf(0) }
    val account = trendAccounts.firstOrNull { it.id == selectedId }
    val points = state.dailyUsage[selectedId].orEmpty()
    val snapshotMetrics = selectedId?.let { state.snapshots[it]?.metrics }.orEmpty()
    val byDay = points.groupBy { it.dayMillis }.toSortedMap().map { (day, rows) ->
        day to rows.sumOf { if (mode == 0) it.tokens ?: 0.0 else it.requests ?: 0.0 }
    }.takeLast(30)

    Column(Modifier.fillMaxSize()) {
        HeaderBar("用量趋势", "USAGE INSIGHTS", onRefresh = {}, refreshing = false)
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp)) {
            Spacer(Modifier.height(9.dp))
            Text("用量走势", fontSize = 27.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.5).sp)
            Spacer(Modifier.height(6.dp))
            Text("按平台能力显示日用量或当前额度结构", color = Muted, fontSize = 13.sp)
            Spacer(Modifier.height(19.dp))
            if (account == null) {
                Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(19.dp), border = androidx.compose.foundation.BorderStroke(1.dp, Border)) {
                    Column(Modifier.fillMaxWidth().padding(22.dp)) {
                        Icon(Icons.Outlined.Analytics, null, tint = Cyan)
                        Spacer(Modifier.height(12.dp))
                        Text("暂无平台账号", fontWeight = FontWeight.SemiBold)
                        Spacer(Modifier.height(6.dp))
                        Text("添加 MiniMax、MiMo 或 DeepSeek 后，此页会根据各平台返回的日用量或额度数据绘制图表。", color = Muted, fontSize = 12.sp, lineHeight = 18.sp)
                    }
                }
            } else {
                AccountChooser(trendAccounts, selectedId!!, { selectedId = it })
                Spacer(Modifier.height(13.dp))
                if (points.isEmpty()) {
                    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(19.dp), border = androidx.compose.foundation.BorderStroke(1.dp, Border)) {
                        Column(Modifier.padding(16.dp)) {
                            Text("${account.provider.title} · 当前指标", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                            Spacer(Modifier.height(5.dp))
                            Text("此平台未提供日用量历史；柱图按当前查询结果绘制，不代表时间趋势。", color = Muted, fontSize = 10.sp)
                            Spacer(Modifier.height(16.dp))
                            if (snapshotMetrics.any { it.total != null }) {
                                MetricSnapshotChart(snapshotMetrics.filter { it.total != null })
                            }
                            snapshotMetrics.forEach { metric ->
                                Row(Modifier.fillMaxWidth().padding(vertical = 5.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Text(metric.title, Modifier.weight(1f), color = Muted, fontSize = 11.sp)
                                    Text(metric.displayValue ?: "${metric.value?.let(::formatCompact) ?: "—"} ${metric.unit}", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }
                } else {
                SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                    listOf("Token 用量", "调用次数").forEachIndexed { index, label ->
                        SegmentedButton(selected = mode == index, onClick = { mode = index }, shape = SegmentedButtonDefaults.itemShape(index, 2)) { Text(label, fontSize = 11.sp) }
                    }
                }
                Spacer(Modifier.height(8.dp))
                SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                    listOf("折线趋势", "柱状对比").forEachIndexed { index, label ->
                        SegmentedButton(selected = chartStyle == index, onClick = { chartStyle = index }, shape = SegmentedButtonDefaults.itemShape(index, 2)) { Text(label, fontSize = 11.sp) }
                    }
                }
                Spacer(Modifier.height(13.dp))
                Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(19.dp), border = androidx.compose.foundation.BorderStroke(1.dp, Border)) {
                    Column(Modifier.padding(16.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(account.alias, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                Text("UTC 自然日 · 最近 30 天", color = Muted, fontSize = 10.sp)
                            }
                            Text(if (mode == 0) "TOKEN" else "REQUESTS", color = Cyan, fontSize = 9.sp, letterSpacing = 1.sp, fontWeight = FontWeight.Bold)
                        }
                        Spacer(Modifier.height(13.dp))
                        if (byDay.size >= 2) {
                            UsageChart(byDay.map { it.second }, chartStyle == 1)
                            Spacer(Modifier.height(8.dp))
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(formatDay(byDay.first().first), color = Muted, fontSize = 9.sp)
                                Text(formatDay(byDay.last().first), color = Muted, fontSize = 9.sp)
                            }
                            Spacer(Modifier.height(16.dp))
                            val total = byDay.sumOf { it.second }
                            Text("区间总计", color = Muted, fontSize = 11.sp)
                            Spacer(Modifier.height(3.dp))
                            Text("${formatCompact(total)} ${if (mode == 0) "tokens" else "次"}", fontSize = 23.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Monospace)
                        } else {
                            Box(Modifier.fillMaxWidth().height(155.dp), contentAlignment = Alignment.Center) {
                                Text("需要至少两天的数据才能绘制趋势", color = Muted, fontSize = 12.sp)
                            }
                        }
                    }
                }
                Spacer(Modifier.height(15.dp))
                Text("MiMo 数据按 UTC 日期返回；每个图表只展示当前所选账号。", color = Muted, fontSize = 11.sp, lineHeight = 16.sp)
                }
            }
            Spacer(Modifier.height(22.dp))
        }
    }
}

@Composable
private fun AccountChooser(accounts: List<MonitoredAccount>, selected: String, onSelect: (String) -> Unit) {
    var expanded by remember { mutableStateOf(false) }
    val current = accounts.firstOrNull { it.id == selected }
    Box {
        Surface(shape = RoundedCornerShape(14.dp), color = PanelBright, border = androidx.compose.foundation.BorderStroke(1.dp, Border), modifier = Modifier.clickable { expanded = true }) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 11.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(current?.alias ?: "选择账号", modifier = Modifier.weight(1f), fontSize = 13.sp)
                Text("⌄", color = Cyan, fontSize = 18.sp)
            }
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            accounts.forEach { account -> DropdownMenuItem(text = { Text("${account.provider.title} · ${account.alias}") }, onClick = { onSelect(account.id); expanded = false }) }
        }
    }
}

@Composable
private fun MetricSnapshotChart(metrics: List<Metric>) {
    val fractions = metrics.map { metric -> metric.total?.takeIf { it > 0 }?.let { (metric.value ?: 0.0) / it } ?: 0.65 }
    Canvas(Modifier.fillMaxWidth().height(92.dp)) {
        val gap = 9.dp.toPx()
        val barWidth = ((size.width - gap * (fractions.size - 1).coerceAtLeast(0)) / fractions.size.coerceAtLeast(1)).coerceAtLeast(5.dp.toPx())
        fractions.forEachIndexed { index, fraction ->
            val x = index * (barWidth + gap)
            val h = (size.height * fraction.coerceIn(0.05, 1.0).toFloat()).coerceAtLeast(3.dp.toPx())
            drawRoundRect(Color(0xFF243348), Offset(x, 0f), Size(barWidth, size.height), CornerRadius(7.dp.toPx()))
            drawRoundRect(Brush.verticalGradient(listOf(Cyan, Color(0xFF3984D8))), Offset(x, size.height - h), Size(barWidth, h), CornerRadius(7.dp.toPx()))
        }
    }
}

@Composable
private fun UsageChart(values: List<Double>, barMode: Boolean) {
    val maxValue = max(1.0, values.maxOrNull() ?: 1.0)
    Canvas(Modifier.fillMaxWidth().height(156.dp).padding(horizontal = 3.dp, vertical = 7.dp)) {
        val left = 2.dp.toPx()
        val right = size.width - 2.dp.toPx()
        val top = 5.dp.toPx()
        val bottom = size.height - 5.dp.toPx()
        repeat(4) { i ->
            val y = top + (bottom - top) * i / 3f
            drawLine(Color(0xFF273347), Offset(left, y), Offset(right, y), 1.dp.toPx())
        }
        if (values.size < 2) return@Canvas
        val step = (right - left) / (values.size - 1)
        if (barMode) {
            val barW = (step * 0.56f).coerceAtLeast(2.dp.toPx())
            values.forEachIndexed { index, value ->
                val fraction = (value / maxValue).toFloat().coerceIn(0.012f, 1f)
                val x = left + step * index
                val y = bottom - (bottom - top) * fraction
                drawRoundRect(Cyan.copy(alpha = if (index == values.lastIndex) 0.95f else 0.48f), Offset(x - barW / 2, y), androidx.compose.ui.geometry.Size(barW, bottom - y), cornerRadius = androidx.compose.ui.geometry.CornerRadius(barW / 2))
            }
        } else {
            val path = Path()
            values.forEachIndexed { index, value ->
                val x = left + step * index
                val y = bottom - (bottom - top) * (value / maxValue).toFloat().coerceIn(0f, 1f)
                if (index == 0) path.moveTo(x, y) else path.lineTo(x, y)
            }
            drawPath(path, Brush.horizontalGradient(listOf(Cyan, Color(0xFF95B9FF))), style = Stroke(width = 3.dp.toPx(), cap = StrokeCap.Round))
            val lastY = bottom - (bottom - top) * (values.last() / maxValue).toFloat().coerceIn(0f, 1f)
            drawCircle(Cyan, radius = 4.dp.toPx(), center = Offset(right, lastY))
        }
    }
}

@Composable
private fun SettingsPage(
    state: MonitorState,
    model: MonitorViewModel,
    onAdd: () -> Unit,
    onDelete: (MonitoredAccount) -> Unit
) {
    Column(Modifier.fillMaxSize()) {
        HeaderBar("偏好设置", "PREFERENCES", onRefresh = {}, refreshing = false)
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp)) {
            Spacer(Modifier.height(9.dp))
            Text("监控设置", fontSize = 27.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(17.dp))
            SettingCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("自动刷新", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                        Spacer(Modifier.height(4.dp))
                        Text("应用在后台时由系统尽力调度", color = Muted, fontSize = 11.sp)
                    }
                    Switch(checked = state.autoRefresh, onCheckedChange = { model.setRefresh(it) })
                }
                if (state.autoRefresh) {
                    Spacer(Modifier.height(14.dp))
                    Text("刷新间隔", color = Muted, fontSize = 11.sp)
                    Spacer(Modifier.height(9.dp))
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                        listOf(15, 30, 60, 180).forEach { minutes ->
                            val selected = minutes == state.intervalMinutes
                            Surface(
                                shape = RoundedCornerShape(11.dp),
                                color = if (selected) Cyan.copy(alpha = 0.15f) else PanelBright,
                                border = androidx.compose.foundation.BorderStroke(1.dp, if (selected) Cyan.copy(alpha = 0.5f) else Border),
                                modifier = Modifier.clickable { model.setRefresh(true, minutes) }
                            ) {
                                Text(if (minutes < 60) "$minutes 分钟" else "${minutes / 60} 小时", color = if (selected) Cyan else Muted, fontSize = 11.sp, modifier = Modifier.padding(horizontal = 12.dp, vertical = 9.dp))
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            SettingCard {
                Text("已连接账号", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(10.dp))
                if (state.accounts.isEmpty()) Text("尚未添加账号", color = Muted, fontSize = 12.sp)
                state.accounts.forEachIndexed { index, account ->
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
                        Box(Modifier.size(30.dp).clip(RoundedCornerShape(9.dp)).background(Color(account.provider.tintArgb).copy(alpha = 0.15f)), contentAlignment = Alignment.Center) {
                            Text(account.provider.title.take(1), color = Color(account.provider.tintArgb), fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        }
                        Spacer(Modifier.width(9.dp))
                        Column(Modifier.weight(1f)) {
                            Text(account.alias, fontSize = 12.sp, fontWeight = FontWeight.Medium)
                            Text("${account.provider.title} · ${account.kind.title}", color = Muted, fontSize = 10.sp)
                        }
                        IconButton(onClick = { onDelete(account) }, modifier = Modifier.size(34.dp)) { Icon(Icons.Outlined.DeleteOutline, "删除账号", tint = Muted, modifier = Modifier.size(18.dp)) }
                    }
                    if (index != state.accounts.lastIndex) HorizontalDivider(color = Border.copy(alpha = 0.55f))
                }
                Spacer(Modifier.height(8.dp))
                TextButton(onClick = onAdd) {
                    Icon(Icons.Outlined.Add, null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(5.dp))
                    Text("添加账号")
                }
            }
            Spacer(Modifier.height(12.dp))
            SettingCard {
                Text("平台目录", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(5.dp))
                Text("添加平台已覆盖完整目录。当前只有 MiniMax、MiMo、DeepSeek 支持官方自动查询；其余入口暂不支持后台额度查询。", color = Muted, fontSize = 11.sp, lineHeight = 17.sp)
                Spacer(Modifier.height(10.dp))
                CatalogPlatforms.forEach { platform ->
                    Column(Modifier.fillMaxWidth().padding(vertical = 5.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(platform.name, Modifier.weight(1f), fontSize = 12.sp, fontWeight = FontWeight.Medium)
                            Text(platform.status, color = if (platform.status == "优先接入") Cyan else Amber, fontSize = 10.sp)
                        }
                        Text("${platform.group} · ${platform.detail}", color = Muted, fontSize = 10.sp, lineHeight = 15.sp)
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            SettingCard {
                Text("安全与数据", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(10.dp))
                Text("API Key 使用 Android Keystore 保护的 AES-GCM 密钥加密，保存在应用本机私有空间。查询请求由手机直接发送至对应平台。", color = Muted, fontSize = 11.sp, lineHeight = 17.sp)
                Spacer(Modifier.height(8.dp))
                Text("历史数据保留 90 天。Android 省电策略可能延迟后台刷新和桌面小组件更新。", color = Muted, fontSize = 11.sp, lineHeight = 17.sp)
            }
            Spacer(Modifier.height(22.dp))
        }
    }
}

@Composable
private fun SettingCard(content: @Composable ColumnScope.() -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(18.dp), border = androidx.compose.foundation.BorderStroke(1.dp, Border), modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.padding(15.dp), content = content)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Suppress("DEPRECATION")
@Composable
private fun AddAccountDialog(
    saving: Boolean,
    notice: String?,
    onDismiss: () -> Unit,
    onAdd: suspend (Provider, String, CredentialKind, Region, String) -> Boolean
) {
    var provider by remember { mutableStateOf(Provider.MIMO) }
    var query by remember { mutableStateOf("") }
    val uriHandler = LocalUriHandler.current
    var kind by remember { mutableStateOf(CredentialKind.STANDARD) }
    var region by remember { mutableStateOf(Region.GLOBAL) }
    var alias by remember { mutableStateOf("") }
    val secretState = rememberTextFieldState()
    var showSecret by remember { mutableStateOf(false) }
    var attemptFailed by remember { mutableStateOf(false) }
    var working by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val allowedKinds = when (provider) {
        Provider.MINIMAX -> listOf(CredentialKind.TOKEN_PLAN, CredentialKind.LOGIN_ACCOUNT)
        Provider.MIMO -> CredentialKind.entries
        Provider.DEEPSEEK -> listOf(CredentialKind.STANDARD, CredentialKind.LOGIN_ACCOUNT)
        else -> listOf(CredentialKind.STANDARD, CredentialKind.LOGIN_ACCOUNT)
    }
    if (kind !in allowedKinds) kind = allowedKinds.first()

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = PanelBright,
        title = {
            Column {
                Text("添加平台", fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(4.dp))
                Text("连接后立即验证并获取第一份快照", color = Muted, fontSize = 11.sp)
            }
        },
        text = {
            Column(Modifier.fillMaxWidth().heightIn(max = 590.dp).verticalScroll(rememberScrollState())) {
                Text("选择平台 · ${Provider.entries.size} 个", color = Muted, fontSize = 11.sp)
                Spacer(Modifier.height(7.dp))
                EntryField("搜索平台", query, { query = it }, "输入平台名称", KeyboardType.Text, KeyboardCapitalization.None)
                Spacer(Modifier.height(8.dp))
                val groups = Provider.entries.filter { it.title.contains(query, ignoreCase = true) }.groupBy { providerGroup(it) }
                groups.forEach { (group, items) ->
                    Text(group, color = Cyan, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                    Spacer(Modifier.height(5.dp))
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                        items.forEach { item ->
                            val selected = provider == item
                            Surface(
                                shape = RoundedCornerShape(12.dp),
                                color = if (selected) Color(item.tintArgb).copy(alpha = 0.16f) else Panel,
                                border = androidx.compose.foundation.BorderStroke(1.dp, if (selected) Color(item.tintArgb).copy(alpha = 0.55f) else Border),
                                modifier = Modifier.clickable { provider = item; kind = if (item == Provider.MINIMAX) CredentialKind.TOKEN_PLAN else CredentialKind.STANDARD; alias = ""; secretState.edit { replace(0, length, "") }; attemptFailed = false }
                            ) {
                                Row(Modifier.padding(horizontal = 10.dp, vertical = 9.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Box(Modifier.size(8.dp).clip(CircleShape).background(Color(item.tintArgb)))
                                    Spacer(Modifier.width(6.dp))
                                    Text(item.title, color = if (selected) Color(item.tintArgb) else Color.White, fontSize = 11.sp, fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal)
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                }
                Spacer(Modifier.height(13.dp))
                if (allowedKinds.size > 1) {
                    Text("凭证类型", color = Muted, fontSize = 11.sp)
                    Spacer(Modifier.height(6.dp))
                    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                        allowedKinds.forEachIndexed { index, item ->
                            SegmentedButton(selected = kind == item, onClick = { kind = item }, shape = SegmentedButtonDefaults.itemShape(index, allowedKinds.size)) { Text(item.title, fontSize = 10.sp) }
                        }
                    }
                    Spacer(Modifier.height(12.dp))
                }
                if (provider == Provider.MINIMAX) {
                    Text("服务区域", color = Muted, fontSize = 11.sp)
                    Spacer(Modifier.height(6.dp))
                    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                        Region.entries.forEachIndexed { index, item ->
                            SegmentedButton(selected = region == item, onClick = { region = item }, shape = SegmentedButtonDefaults.itemShape(index, Region.entries.size)) { Text(item.title, fontSize = 10.sp) }
                        }
                    }
                    Spacer(Modifier.height(12.dp))
                }
                Text(if (provider in setOf(Provider.MINIMAX, Provider.MIMO, Provider.DEEPSEEK)) "官方查询已接入" else "网页登录/API Key 入口 · 自动查询适配待接入", color = if (provider in setOf(Provider.MINIMAX, Provider.MIMO, Provider.DEEPSEEK)) Cyan else Amber, fontSize = 10.sp)
                Spacer(Modifier.height(6.dp))
                EntryField("账号别名", alias, { alias = it }, "例如：个人主账号", keyboardType = KeyboardType.Text, capitalization = KeyboardCapitalization.Words)
                Spacer(Modifier.height(10.dp))
                OutlinedSecureTextField(
                    state = secretState,
                    label = { Text(if (kind == CredentialKind.LOGIN_ACCOUNT) "登录账号 / 备注" else "API Key") },
                    placeholder = { Text(if (kind == CredentialKind.LOGIN_ACCOUNT) "输入账号备注，网页登录稍后接入" else if (provider == Provider.MIMO && kind == CredentialKind.TOKEN_PLAN) "tp-…" else "粘贴 API Key") },
                    modifier = Modifier.fillMaxWidth(),
                    textObfuscationMode = if (showSecret) TextObfuscationMode.Visible else TextObfuscationMode.System,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password, capitalization = KeyboardCapitalization.None, autoCorrectEnabled = false),
                    trailingIcon = { TextButton(onClick = { showSecret = !showSecret }) { Text(if (showSecret) "隐藏" else "显示", fontSize = 10.sp) } },
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Cyan, focusedLabelColor = Cyan,
                        unfocusedBorderColor = Border, unfocusedLabelColor = Muted,
                        focusedTextColor = Color.White, unfocusedTextColor = Color.White,
                        cursorColor = Cyan
                    )
                )
                if (attemptFailed) {
                    Spacer(Modifier.height(8.dp))
                    Text(notice?.takeIf { it != "正在测试 API Key…" } ?: "连接失败，请检查 Key 和权限后重试。", color = Amber, fontSize = 11.sp, lineHeight = 15.sp)
                } else if (working || saving) {
                    Spacer(Modifier.height(8.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        CircularProgressIndicator(Modifier.size(14.dp), color = Cyan, strokeWidth = 2.dp)
                        Spacer(Modifier.width(8.dp))
                        Text("正在测试连接…", color = Muted, fontSize = 11.sp)
                    }
                }
                Spacer(Modifier.height(10.dp))
                Text(
                    when (provider) {
                        Provider.MINIMAX -> "MiniMax：使用 M Plan 专用 Key，并选对中国区/国际区。普通模型 API Key 不等于套餐 Key；窗口百分比与重置时间按官方返回显示。"
                        Provider.MIMO -> if (kind == CredentialKind.TOKEN_PLAN) "MiMo Token Plan：tp- Key 查询套餐积分与周期。普通 sk- Key 查询账户余额与按日用量。" else "MiMo 普通 Key：查询账户余额和按日用量；余额可能是账户级范围。"
                        Provider.DEEPSEEK -> "DeepSeek：普通 API Key 查询账户余额；官方余额接口不提供重置倒计时或账户日用量历史。"
                        else -> "该平台提供网页入口。后台自动查询需要官方接口或自定义 JSON 网关配置。"
                    },
                    color = Muted.copy(alpha = 0.9f), fontSize = 10.sp, lineHeight = 15.sp
                )
                Spacer(Modifier.height(6.dp))
                Text("Key 仅保存在这台设备。连接测试会直接请求所选平台官方接口。", color = Muted.copy(alpha = 0.82f), fontSize = 10.sp, lineHeight = 15.sp)
            }
        },
        confirmButton = {
            Button(
                enabled = !working && !saving && secretState.text.isNotBlank() && provider in setOf(Provider.MINIMAX, Provider.MIMO, Provider.DEEPSEEK) && kind != CredentialKind.LOGIN_ACCOUNT,
                onClick = {
                    working = true
                    attemptFailed = false
                    scope.launch {
                        val success = onAdd(provider, alias, kind, region, secretState.text.toString())
                        working = false
                        if (!success) attemptFailed = true
                    }
                },
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Cyan, contentColor = Ink)
            ) {
                if (working || saving) CircularProgressIndicator(Modifier.size(15.dp), color = Ink, strokeWidth = 2.dp)
                else Text(if (provider in setOf(Provider.MINIMAX, Provider.MIMO, Provider.DEEPSEEK) && kind != CredentialKind.LOGIN_ACCOUNT) "测试并添加" else "当前方式暂不可添加", fontWeight = FontWeight.SemiBold)
            }
        },
        dismissButton = { TextButton(onClick = onDismiss, enabled = !working && !saving) { Text("取消", color = Muted) } }
    )
}

private fun providerGroup(provider: Provider): String = when (provider) {
    Provider.MINIMAX, Provider.MIMO, Provider.DEEPSEEK, Provider.OPENROUTER, Provider.OPENAI_API, Provider.ANTHROPIC_API, Provider.XAI_API, Provider.MOONSHOT, Provider.BIGMODEL, Provider.STEPFUN, Provider.NOVITA_AI, Provider.REQUESTY, Provider.HYPERBOLIC, Provider.DEEPINFRA, Provider.SYNTHETIC, Provider.CHUTES, Provider.VERCEL_AI_GATEWAY, Provider.FIREWORKS, Provider.ZENMUX, Provider.AIHUBMIX -> "API / 模型平台"
    Provider.CODEX, Provider.GROK, Provider.KIMI, Provider.CURSOR, Provider.GROK_BUILD, Provider.WORKBUDDY, Provider.MUSE_CODE, Provider.MISTRAL, Provider.DEVIN, Provider.ANTIGRAVITY, Provider.GITHUB_COPILOT, Provider.KIRO, Provider.GEMINI_CLI, Provider.GEMINI, Provider.JETBRAINS_AI, Provider.KILO_CODE, Provider.AUGMENT_CODE, Provider.TRAE, Provider.ZED, Provider.PERPLEXITY, Provider.WINDSURF, Provider.QODER, Provider.CLAUDE, Provider.POE -> "账号 / 编程助手"
    Provider.NEW_API, Provider.ONE_API, Provider.SUB2API -> "自建中转站"
    else -> "Coding Plan / 网关 / 本地"
}

@Composable
private fun EntryField(label: String, value: String, onValueChange: (String) -> Unit, placeholder: String, keyboardType: KeyboardType, capitalization: KeyboardCapitalization) {
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        label = { Text(label) },
        placeholder = { Text(placeholder) },
        modifier = Modifier.fillMaxWidth(),
        singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = keyboardType, capitalization = capitalization),
        colors = OutlinedTextFieldDefaults.colors(focusedBorderColor = Cyan, focusedLabelColor = Cyan, unfocusedBorderColor = Border, unfocusedLabelColor = Muted, focusedTextColor = Color.White, unfocusedTextColor = Color.White, cursorColor = Cyan)
    )
}

private fun formatMetricValue(metric: Metric): String {
    metric.displayValue?.let { return it }
    val value = metric.value ?: return "—"
    return when {
        metric.unit == "%" -> String.format(Locale.US, "%.1f", value)
        metric.unit.equals("USD", true) || metric.unit.equals("CNY", true) -> String.format(Locale.US, "%.2f", value)
        else -> formatCompact(value)
    }
}

private fun formatCompact(value: Double): String = when {
    value >= 1_000_000 -> String.format(Locale.US, "%.2fM", value / 1_000_000)
    value >= 10_000 -> String.format(Locale.US, "%.1fK", value / 1_000)
    value >= 1_000 -> String.format(Locale.US, "%.2fK", value / 1_000)
    value >= 100 -> String.format(Locale.US, "%.0f", value)
    value >= 10 -> String.format(Locale.US, "%.1f", value)
    else -> String.format(Locale.US, "%.2f", value)
}

private fun countdown(targetMillis: Long): String {
    val remaining = targetMillis - System.currentTimeMillis()
    if (remaining <= 0) return "已到期"
    val minutes = remaining / 60_000
    val days = minutes / 1_440
    val hours = (minutes % 1_440) / 60
    val mins = minutes % 60
    return when {
        days > 0 -> "${days}天 ${hours}小时"
        hours > 0 -> "${hours}小时 ${mins}分"
        else -> "${mins}分钟"
    }
}

private fun formatClock(millis: Long): String = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(millis))
private fun formatDay(millis: Long): String = SimpleDateFormat("MM/dd", Locale.getDefault()).format(Date(millis))
