import AppIntents
import CheckTokenCore
import OSLog
import SwiftUI
import WidgetKit

private let widgetLog = Logger(subsystem: "com.guofan.checktoken", category: "widget")

struct WidgetAccountEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "监控账号")
    static var defaultQuery = WidgetAccountQuery()

    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct WidgetAccountQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WidgetAccountEntity] {
        let entities = try await suggestedEntities()
        return entities.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [WidgetAccountEntity] {
        let cards = SharedWidgetData.loadCards()
        return cards.map { WidgetAccountEntity(id: $0.id.uuidString, name: "\($0.provider) · \($0.alias)") }
    }

    func defaultResult() async -> WidgetAccountEntity? {
        nil
    }
}

struct AccountSelectionIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "选择监控账号"
    static var description = IntentDescription("不选择时按顺序展示全部账号。")

    @Parameter(title: "账号")
    var account: WidgetAccountEntity?
}

struct CheckTokenEntry: TimelineEntry {
    let date: Date
    let cards: [WidgetCard]
    /// 小尺寸下逐个轮播时当前展示的账号索引
    let focusIndex: Int?
}

enum SharedWidgetData {
    /// 读取共享快照；小组件与主程序必须拿到同一份数据
    static func loadCards() -> [WidgetCard] {
        do {
            let store = try LocalStore()
            let snapshot = try store.readWidgetSnapshot()
            widgetLog.info("读取小组件快照成功，账号数 \(snapshot.cards.count)，目录 \(store.directory.path, privacy: .public)")
            return snapshot.cards
        } catch {
            widgetLog.error("读取小组件快照失败：\(error.localizedDescription, privacy: .public)")
            return []
        }
    }
}

struct CheckTokenTimeline: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CheckTokenEntry {
        CheckTokenEntry(date: .now, cards: [], focusIndex: nil)
    }

    func snapshot(for configuration: AccountSelectionIntent, in context: Context) async -> CheckTokenEntry {
        entry(for: configuration, family: context.family, index: 0)
    }

    func timeline(for configuration: AccountSelectionIntent, in context: Context) async -> Timeline<CheckTokenEntry> {
        let cards = selectedCards(for: configuration)
        guard !cards.isEmpty else {
            return Timeline(entries: [CheckTokenEntry(date: .now, cards: [], focusIndex: nil)], policy: .after(.now.addingTimeInterval(15 * 60)))
        }
        switch context.family {
        case .systemSmall:
            // 小尺寸轮播：每个账号一条时间线，系统自动逐个更新
            let step: TimeInterval = 15 * 60
            let entries = cards.indices.map { index in
                CheckTokenEntry(date: .now.addingTimeInterval(step * Double(index)), cards: cards, focusIndex: index)
            }
            return Timeline(entries: entries, policy: .after(.now.addingTimeInterval(step * Double(cards.count))))
        default:
            return Timeline(
                entries: [CheckTokenEntry(date: .now, cards: cards, focusIndex: nil)],
                policy: .after(.now.addingTimeInterval(15 * 60))
            )
        }
    }

    private func entry(for configuration: AccountSelectionIntent, family: WidgetFamily, index: Int) -> CheckTokenEntry {
        let cards = selectedCards(for: configuration)
        return CheckTokenEntry(date: .now, cards: cards, focusIndex: family == .systemSmall ? (cards.isEmpty ? nil : index % cards.count) : nil)
    }

    /// 选中的账号若已失效或与快照不匹配，回退为展示全部账号，避免出现空白小组件
    private func selectedCards(for configuration: AccountSelectionIntent) -> [WidgetCard] {
        let all = SharedWidgetData.loadCards()
        guard let selected = configuration.account?.id else { return all }
        let matched = all.filter { $0.id.uuidString == selected }
        if matched.isEmpty {
            widgetLog.notice("配置中的账号 \(selected, privacy: .public) 不在快照中，回退展示全部账号")
            return all
        }
        return matched
    }
}

struct CheckTokenWidget: Widget {
    let kind = "CheckTokenWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: AccountSelectionIntent.self, provider: CheckTokenTimeline()) { entry in
            CheckTokenWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(
                        colors: [Color(red: 0.05, green: 0.11, blue: 0.18), Color(red: 0.03, green: 0.07, blue: 0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
                .widgetURL(URL(string: "checktoken://overview"))
        }
        .configurationDisplayName("Token 监控")
        .description("查看平台余额、套餐余量与下次重置时间。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct CheckTokenWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CheckTokenEntry

    var body: some View {
        Group {
            if entry.cards.isEmpty {
                emptyState
            } else {
                switch family {
                case .systemSmall: smallLayout
                case .systemMedium: mediumLayout
                default: largeLayout
                }
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.11, blue: 0.18), Color(red: 0.03, green: 0.07, blue: 0.12)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    // 小尺寸：单个账号的关键信息，随时间线自动轮播
    private var smallLayout: some View {
        let card = focusedCard
        return VStack(alignment: .leading, spacing: 4) {
            header
            Spacer(minLength: 0)
            Text(card.provider)
                .font(.caption2)
                .foregroundStyle(.cyan)
                .lineLimit(1)
            Text(card.value)
                .font(.title3.monospacedDigit().bold())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(card.alias)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
            if card.hasError {
                Label("查询异常", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2).foregroundStyle(.orange).lineLimit(1)
            } else if let reset = card.resetsAt {
                Text(reset, style: .relative)
                    .font(.caption2).foregroundStyle(.cyan).lineLimit(1)
            }
            Spacer(minLength: 0)
            footer
        }
    }

    // 中尺寸：每个账号一行关键信息
    private var mediumLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            ForEach(entry.cards.prefix(3)) { card in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Circle()
                        .fill(card.hasError ? Color.orange : Color.cyan)
                        .frame(width: 6, height: 6)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(card.alias == card.provider ? card.provider : "\(card.provider) · \(card.alias)")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                        Text(card.detail)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.5))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(card.value)
                            .font(.callout.monospacedDigit().bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if let reset = card.resetsAt, !card.hasError {
                            Text(reset, style: .relative)
                                .font(.caption2).foregroundStyle(.cyan).lineLimit(1)
                        }
                    }
                }
                if card.id != entry.cards.prefix(3).last?.id {
                    Divider().overlay(.white.opacity(0.12))
                }
            }
            Spacer(minLength: 0)
            footer
        }
    }

    // 大尺寸：尽可能多的账号信息
    private var largeLayout: some View {
        VStack(alignment: .leading, spacing: 9) {
            header
            ForEach(entry.cards.prefix(5)) { card in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(card.hasError ? Color.orange : Color.cyan)
                            .frame(width: 6, height: 6)
                        Text(card.provider)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.cyan)
                        if card.alias != card.provider {
                            Text(card.alias)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.7))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if card.hasError {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                    Text(card.value)
                        .font(.title3.monospacedDigit().bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: 8) {
                        Text(card.detail)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if let reset = card.resetsAt {
                            Text(reset, style: .relative)
                                .font(.caption2)
                                .foregroundStyle(.cyan)
                                .lineLimit(1)
                        }
                    }
                    ProgressView(value: card.progress ?? 0)
                        .tint(.cyan)
                        .opacity(card.progress == nil ? 0 : 1)
                }
                Divider().overlay(.white.opacity(0.12))
            }
            Spacer(minLength: 0)
            footer
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("CHECK / TOKEN")
                .font(.caption2.monospaced().bold())
                .foregroundStyle(.cyan)
            Spacer(minLength: 0)
            if family != .systemSmall, entry.cards.count > 1 {
                Text("\(entry.cards.count) 个账号")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.5))
            }
            Image(systemName: "bolt.fill")
                .foregroundStyle(.cyan)
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            if let latest = entry.cards.compactMap(\.fetchedAt).max() {
                Text("更新于 \(latest.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.45))
            }
            Spacer(minLength: 0)
            if let stale = entry.cards.first(where: { $0.staleAfter != nil })?.staleAfter, entry.date > stale {
                Text("数据已过期")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var focusedCard: WidgetCard {
        let index = entry.focusIndex ?? 0
        return entry.cards[min(index, entry.cards.count - 1)]
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            Image(systemName: "bolt.slash")
                .font(.title3)
                .foregroundStyle(.cyan.opacity(0.8))
            Text("打开应用添加账号")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
            Text("添加后此处显示额度与重置时间")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.45))
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}

@main
struct CheckTokenWidgetBundle: WidgetBundle {
    var body: some Widget {
        CheckTokenWidget()
    }
}
