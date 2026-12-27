import Foundation

public enum ProviderID: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case miniMax = "minimax"
    case miMo = "mimo"
    case deepSeek = "deepseek"
    case openrouter = "openrouter"
    case codex = "codex"
    case openai_api = "openai_api"
    case grok = "grok"
    case kimi = "kimi"
    case cursor = "cursor"
    case grok_build = "grok_build"
    case workbuddy = "workbuddy"
    case muse_code = "muse_code"
    case mistral = "mistral"
    case devin = "devin"
    case antigravity = "antigravity"
    case github_copilot = "github_copilot"
    case kiro = "kiro"
    case gemini_cli = "gemini_cli"
    case gemini = "gemini"
    case jetbrains_ai = "jetbrains_ai"
    case kilo_code = "kilo_code"
    case augment_code = "augment_code"
    case trae = "trae"
    case zed = "zed"
    case perplexity = "perplexity"
    case windsurf = "windsurf"
    case opencode_go = "opencode_go"
    case glm_z_ai = "glm_z_ai"
    case codingPlan = "coding_plan"
    case qoder = "qoder"
    case opencode_zen = "opencode_zen"
    case command_code = "command_code"
    case ollama = "ollama"
    case factory = "factory"
    case amp = "amp"
    case zenmux = "zenmux"
    case aihubmix = "aihubmix"
    case cline = "cline"
    case warp = "warp"
    case bailianCodingPlan = "bailian_coding_plan"
    case anthropic_api = "anthropic_api"
    case claude = "claude"
    case xai_api = "xai_api"
    case moonshot = "moonshot"
    case bigmodel = "bigmodel"
    case stepfun = "stepfun"
    case novita_ai = "novita_ai"
    case requesty = "requesty"
    case poe = "poe"
    case hyperbolic = "hyperbolic"
    case deepinfra = "deepinfra"
    case synthetic = "synthetic"
    case chutes = "chutes"
    case vercel_ai_gateway = "vercel_ai_gateway"
    case fireworks = "fireworks"
    case new_api = "new_api"
    case one_api = "one_api"
    case sub2api = "sub2api"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .miniMax: "MiniMax"
        case .miMo: "小米 MiMo"
        case .deepSeek: "DeepSeek"
        case .codingPlan: "豆包 Coding Plan"
        case .bailianCodingPlan: "百炼 Coding Plan"
        case .glm_z_ai: "GLM / Z.ai"
        case .xai_api: "xAI API"
        case .anthropic_api: "Anthropic API"
        default: rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
}

public enum CredentialKind: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case standard
    case tokenPlan
    case loginAccount

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standard: "普通 API Key"
        case .tokenPlan: "Token Plan Key"
        case .loginAccount: "登录账户"
        }
    }
}

public enum MiniMaxRegion: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case global
    case china

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .global: "国际区"
        case .china: "中国区"
        }
    }
}

public struct MonitoredAccount: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var provider: ProviderID
    public var alias: String
    public var credentialKind: CredentialKind
    public var region: MiniMaxRegion
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        provider: ProviderID,
        alias: String,
        credentialKind: CredentialKind = .standard,
        region: MiniMaxRegion = .global,
        createdAt: Date = .now
    ) {
        self.id = id
        self.provider = provider
        self.alias = alias
        self.credentialKind = credentialKind
        self.region = region
        self.createdAt = createdAt
    }
}

public enum MetricKind: String, Codable, Equatable, Sendable {
    case balance
    case planCredits
    case quotaPercent
    case quotaCount
}

public struct UsageMetric: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var kind: MetricKind
    public var label: String
    public var unit: String
    public var remaining: Double?
    public var used: Double?
    public var total: Double?
    public var resetsAt: Date?
    public var scope: String
    public var displayValue: String?

    public init(
        id: String,
        kind: MetricKind,
        label: String,
        unit: String,
        remaining: Double?,
        used: Double? = nil,
        total: Double? = nil,
        resetsAt: Date? = nil,
        scope: String,
        displayValue: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.label = label
        self.unit = unit
        self.remaining = remaining
        self.used = used
        self.total = total
        self.resetsAt = resetsAt
        self.scope = scope
        self.displayValue = displayValue
    }

    public var remainingFraction: Double? {
        guard let remaining, let total, total > 0 else { return nil }
        return min(max(remaining / total, 0), 1)
    }
}

public enum UsageMeasure: String, Codable, CaseIterable, Hashable, Sendable {
    case requests
    case tokens
    case balance
    case quotaRemaining
    case planCredits

    public var displayName: String {
        switch self {
        case .requests: "调用次数"
        case .tokens: "Token 用量"
        case .balance: "余额"
        case .quotaRemaining: "套餐余量"
        case .planCredits: "套餐积分"
        }
    }
}

public struct UsagePoint: Codable, Identifiable, Equatable, Sendable {
    public var accountID: UUID
    public var day: Date
    public var model: String
    public var measure: UsageMeasure
    public var value: Double
    public var source: String

    public var id: String {
        "\(accountID.uuidString)|\(Int(day.timeIntervalSince1970))|\(model)|\(measure.rawValue)|\(source)"
    }

    public init(accountID: UUID, day: Date, model: String, measure: UsageMeasure, value: Double, source: String) {
        self.accountID = accountID
        self.day = day
        self.model = model
        self.measure = measure
        self.value = value
        self.source = source
    }
}

public struct AccountSnapshot: Codable, Equatable, Sendable {
    public var accountID: UUID
    public var fetchedAt: Date?
    public var metrics: [UsageMetric]
    public var errorMessage: String?
    public var lastAttemptAt: Date
    public var nextAllowedAt: Date?
    public var failureCount: Int

    public init(
        accountID: UUID,
        fetchedAt: Date?,
        metrics: [UsageMetric],
        errorMessage: String? = nil,
        lastAttemptAt: Date,
        nextAllowedAt: Date? = nil,
        failureCount: Int = 0
    ) {
        self.accountID = accountID
        self.fetchedAt = fetchedAt
        self.metrics = metrics
        self.errorMessage = errorMessage
        self.lastAttemptAt = lastAttemptAt
        self.nextAllowedAt = nextAllowedAt
        self.failureCount = failureCount
    }
}

public struct RefreshSettings: Codable, Equatable, Sendable {
    public var automaticEnabled: Bool
    public var backgroundEnabled: Bool
    public var intervalMinutes: Int
    public var retentionDays: Int

    public init(
        automaticEnabled: Bool = true,
        backgroundEnabled: Bool = false,
        intervalMinutes: Int = 15,
        retentionDays: Int = 90
    ) {
        self.automaticEnabled = automaticEnabled
        self.backgroundEnabled = backgroundEnabled
        self.intervalMinutes = intervalMinutes
        self.retentionDays = retentionDays
    }

    public static let allowedIntervals = [5, 15, 30, 60, 180]
}

public struct MonitorDocument: Codable, Sendable {
    public var accounts: [MonitoredAccount]
    public var snapshots: [AccountSnapshot]
    public var history: [UsagePoint]
    public var settings: RefreshSettings

    public init(
        accounts: [MonitoredAccount] = [],
        snapshots: [AccountSnapshot] = [],
        history: [UsagePoint] = [],
        settings: RefreshSettings = .init()
    ) {
        self.accounts = accounts
        self.snapshots = snapshots
        self.history = history
        self.settings = settings
    }
}

public struct ProviderPayload: Sendable {
    public var metrics: [UsageMetric]
    public var history: [UsagePoint]
    public var warningMessage: String?

    public init(metrics: [UsageMetric], history: [UsagePoint] = [], warningMessage: String? = nil) {
        self.metrics = metrics
        self.history = history
        self.warningMessage = warningMessage
    }
}

public struct WidgetCard: Codable, Identifiable, Sendable {
    public var id: UUID
    public var provider: String
    public var alias: String
    public var value: String
    public var detail: String
    public var resetsAt: Date?
    public var fetchedAt: Date?
    public var staleAfter: Date?
    public var hasError: Bool
    /// 剩余比例（0-1），仅平台返回总量与剩余量时才有
    public var progress: Double?
}

public struct WidgetSnapshot: Codable, Sendable {
    public var generatedAt: Date
    public var cards: [WidgetCard]
}
