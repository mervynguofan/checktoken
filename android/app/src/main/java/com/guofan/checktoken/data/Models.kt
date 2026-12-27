package com.guofan.checktoken.data

import java.util.UUID

enum class Provider(val title: String, val tintArgb: Long) {
    MINIMAX("MiniMax", 0xFF6D5DFB),
    MIMO("小米 MiMo", 0xFF6D7CEA),
    DEEPSEEK("DeepSeek", 0xFF6D9BD9),
    OPENROUTER("OpenRouter", 0xFF6DBAC8),
    CODEX("Codex", 0xFF6DD9B7),
    OPENAI_API("OpenAI API", 0xFF6DF8A6),
    GROK("Grok", 0xFF6E1795),
    KIMI("Kimi", 0xFF6E3684),
    CURSOR("Cursor", 0xFF6E5573),
    GROK_BUILD("Grok Build", 0xFF6E7462),
    WORKBUDDY("WorkBuddy", 0xFF6E9351),
    MUSE_CODE("Muse Code", 0xFF6EB240),
    MISTRAL("Mistral", 0xFF6ED12F),
    DEVIN("Devin", 0xFF6EF01E),
    ANTIGRAVITY("Antigravity", 0xFF6F0F0D),
    GITHUB_COPILOT("GitHub Copilot", 0xFF6F2DFC),
    KIRO("Kiro", 0xFF6F4CEB),
    GEMINI_CLI("Gemini CLI", 0xFF6F6BDA),
    GEMINI("Gemini", 0xFF6F8AC9),
    JETBRAINS_AI("JetBrains AI", 0xFF6FA9B8),
    KILO_CODE("Kilo Code", 0xFF6FC8A7),
    AUGMENT_CODE("Augment Code", 0xFF6FE796),
    TRAE("Trae", 0xFF700685),
    ZED("Zed", 0xFF702574),
    PERPLEXITY("Perplexity", 0xFF704463),
    WINDSURF("Windsurf", 0xFF706352),
    OPENCODE_GO("OpenCode Go", 0xFF708241),
    GLM_Z_AI("GLM / Z.ai", 0xFF70A130),
    DOUBAO_CODING_PLAN("豆包 Coding Plan", 0xFF70C01F),
    QODER("Qoder", 0xFF70DF0E),
    OPENCODE_ZEN("OpenCode Zen", 0xFF70FDFD),
    COMMAND_CODE("Command Code", 0xFF711CEC),
    OLLAMA("Ollama", 0xFF713BDB),
    FACTORY("Factory", 0xFF715ACA),
    AMP("Amp", 0xFF7179B9),
    ZENMUX("ZenMux", 0xFF7198A8),
    AIHUBMIX("AIHubMix", 0xFF71B797),
    CLINE("Cline", 0xFF71D686),
    WARP("Warp", 0xFF71F575),
    CODING_PLAN("百炼 Coding Plan", 0xFF721464),
    ANTHROPIC_API("Anthropic API", 0xFF723353),
    CLAUDE("Claude", 0xFF725242),
    XAI_API("xAI API", 0xFF727131),
    MOONSHOT("Moonshot", 0xFF729020),
    BIGMODEL("智谱 BigModel", 0xFF72AF0F),
    STEPFUN("StepFun", 0xFF72CDFE),
    NOVITA_AI("Novita AI", 0xFF72ECED),
    REQUESTY("Requesty", 0xFF730BDC),
    POE("Poe", 0xFF732ACB),
    HYPERBOLIC("Hyperbolic", 0xFF7349BA),
    DEEPINFRA("DeepInfra", 0xFF7368A9),
    SYNTHETIC("Synthetic", 0xFF738798),
    CHUTES("Chutes", 0xFF73A687),
    VERCEL_AI_GATEWAY("Vercel AI Gateway", 0xFF73C576),
    FIREWORKS("Fireworks", 0xFF73E465),
    NEW_API("New API", 0xFF740354),
    ONE_API("One API", 0xFF742243),
    SUB2API("Sub2API", 0xFF744132)
}

enum class CredentialKind(val title: String) {
    STANDARD("普通 Key"),
    TOKEN_PLAN("Token Plan"),
    LOGIN_ACCOUNT("登录账户")
}

enum class Region(val title: String) {
    GLOBAL("国际区"),
    CHINA("中国区")
}

data class MonitoredAccount(
    val id: String = UUID.randomUUID().toString(),
    val provider: Provider,
    val alias: String,
    val kind: CredentialKind,
    val region: Region = Region.GLOBAL
)

data class Metric(
    val id: String,
    val title: String,
    val value: Double?,
    val used: Double? = null,
    val total: Double? = null,
    val unit: String,
    val resetAtMillis: Long? = null,
    val scope: String,
    val displayValue: String? = null
)

data class DailyUsage(
    val dayMillis: Long,
    val model: String,
    val tokens: Double?,
    val requests: Double?
)

data class AccountSnapshot(
    val metrics: List<Metric>,
    val fetchedAtMillis: Long,
    val error: String? = null,
    val warning: String? = null
)

data class ProviderResult(val metrics: List<Metric>, val dailyUsage: List<DailyUsage> = emptyList(), val warning: String? = null)

data class MonitorState(
    val accounts: List<MonitoredAccount> = emptyList(),
    val snapshots: Map<String, AccountSnapshot> = emptyMap(),
    val dailyUsage: Map<String, List<DailyUsage>> = emptyMap(),
    val refreshing: Boolean = false,
    val saving: Boolean = false,
    val autoRefresh: Boolean = true,
    val intervalMinutes: Int = 15,
    val notice: String? = null
)
