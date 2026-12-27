import CheckTokenCoreiOS
import SwiftUI
import WidgetKit

struct IOSProvider: TimelineProvider {
    func placeholder(in context: Context) -> IOSEntry { IOSEntry(date: .now, cards: []) }
    func getSnapshot(in context: Context, completion: @escaping (IOSEntry) -> Void) { completion(load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<IOSEntry>) -> Void) { let entry = load(); completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(900)))) }
    private func load() -> IOSEntry { let store = try? LocalStore(); let cards = (try? store?.readWidgetSnapshot().cards) ?? []; return IOSEntry(date: .now, cards: cards) }
}
struct IOSEntry: TimelineEntry { let date: Date; let cards: [WidgetCard] }
struct IOSWidgetView: View {
    var entry: IOSProvider.Entry
    var body: some View { VStack(alignment: .leading, spacing: 7) { HStack { Image(systemName: "bolt.fill").foregroundStyle(.teal); Text("PLATFORM MONITOR").font(.caption2.bold()).tracking(1); Spacer(); Text(entry.date, style: .time).font(.caption2).foregroundStyle(.secondary) }; if entry.cards.isEmpty { Spacer(); Text("打开 CheckToken 添加订阅").font(.caption); Spacer() } else { ForEach(Array(entry.cards.prefix(3))) { card in HStack { VStack(alignment: .leading) { Text(card.provider).font(.caption.bold()); Text(card.alias).font(.caption2).foregroundStyle(.secondary) }; Spacer(); Text(card.value).font(.caption.bold()) } } } }.padding().containerBackground(.black.gradient, for: .widget) }
}
@main struct IOSCheckTokenWidget: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "CheckToken.iOS.Widget", provider: IOSProvider()) { IOSWidgetView(entry: $0) }.configurationDisplayName("CheckToken 额度").description("查看已配置平台的额度和重置状态").supportedFamilies([.systemSmall, .systemMedium, .systemLarge]) } }
