import Charts
import CheckTokenCore
import SwiftUI

struct InsightsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var accountID: UUID?
    @State private var measure: UsageMeasure = .requests
    @State private var rangeDays = 30
    @State private var hiddenModels: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(
                    eyebrow: "Analytics",
                    title: "模型调用分析",
                    subtitle: "MiMo 展示官方日用量；MiniMax 套餐与 DeepSeek 余额展示本机采样走势"
                )

                Panel {
                    HStack(spacing: 14) {
                        Picker("账号", selection: $accountID) {
                            ForEach(model.document.accounts) { account in
                                Text(account.alias).tag(Optional(account.id))
                            }
                        }
                        .frame(maxWidth: 250)

                        Picker("指标", selection: $measure) {
                            ForEach(availableMeasures, id: \.self) { measure in
                                Text(measure.displayName).tag(measure)
                            }
                        }
                        .frame(maxWidth: 180)

                        Picker("时间范围", selection: $rangeDays) {
                            Text("近 7 天").tag(7)
                            Text("近 30 天").tag(30)
                            Text("近 90 天").tag(90)
                        }
                        .frame(maxWidth: 160)
                        Menu("模型") {
                            ForEach(availableModels, id: \.self) { model in
                                Button {
                                    if hiddenModels.contains(model) {
                                        hiddenModels.remove(model)
                                    } else {
                                        hiddenModels.insert(model)
                                    }
                                } label: {
                                    Label(model, systemImage: hiddenModels.contains(model) ? "checkmark.circle.fill" : "circle")
                                }
                            }
                        }
                        Spacer()
                    }
                }

                if allPoints.isEmpty {
                    ContentUnavailableView(
                        "暂无真实调用历史",
                        systemImage: "chart.bar.xaxis",
                        description: Text("添加平台并完成首次同步后，MiMo 显示官方日用量；MiniMax、DeepSeek 显示本机采集的套餐余量或余额变化。")
                    )
                    .frame(maxWidth: .infinity, minHeight: 340)
                } else {
                    Panel {
                        VStack(alignment: .leading, spacing: 16) {
                            chartTitle(measure == .requests || measure == .tokens ? "每日\(measure.displayName)" : "\(measure.displayName)变化", symbol: "chart.bar.fill")
                            Chart(visiblePoints) { point in
                                BarMark(
                                    x: .value("日期", point.day, unit: .day),
                                    y: .value(measure.displayName, point.value)
                                )
                                .foregroundStyle(by: .value("模型", point.model))
                                .position(by: .value("模型", point.model))
                            }
                            .chartLegend(position: .bottom)
                            .frame(height: 260)
                        }
                    }

                    Panel {
                        VStack(alignment: .leading, spacing: 16) {
                            chartTitle("\(measure.displayName)走势", symbol: "chart.xyaxis.line")
                            Chart(visiblePoints) { point in
                                LineMark(
                                    x: .value("日期", point.day, unit: .day),
                                    y: .value(measure.displayName, point.value)
                                )
                                .foregroundStyle(by: .value("模型", point.model))
                                .symbol(by: .value("模型", point.model))
                                .interpolationMethod(.linear)
                            }
                            .chartLegend(position: .bottom)
                            .frame(height: 260)
                        }
                    }
                    Text(measure == .requests || measure == .tokens
                         ? "来源：\(allPoints.first?.source ?? "平台接口") · 每个数据点代表一个 UTC 自然日"
                         : "来源：本机定时采样 · 时间间隔受设备运行与平台刷新设置影响")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: 1300, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .onAppear { selectInitialAccount() }
        .onChange(of: model.document.accounts) { _, _ in selectInitialAccount() }
        .onChange(of: accountID) { _, _ in
            if let first = availableMeasures.first, !availableMeasures.contains(measure) { measure = first }
        }
    }

    private var availableMeasures: [UsageMeasure] {
        guard let accountID else { return UsageMeasure.allCases }
        let found = Set(model.document.history.filter { $0.accountID == accountID }.map(\.measure))
        return UsageMeasure.allCases.filter { found.contains($0) }
    }

    private var allPoints: [UsagePoint] {
        guard let accountID else { return [] }
        let cutoff = Date().addingTimeInterval(TimeInterval(-rangeDays * 86_400))
        return model.document.history
            .filter { $0.accountID == accountID && $0.measure == measure && $0.day >= cutoff }
            .sorted { $0.day < $1.day }
    }

    private var visiblePoints: [UsagePoint] {
        allPoints.filter { !hiddenModels.contains($0.model) }
    }

    private var availableModels: [String] {
        Array(Set(allPoints.map(\.model))).sorted()
    }

    private func selectInitialAccount() {
        if accountID == nil || !model.document.accounts.contains(where: { $0.id == accountID }) {
            accountID = model.document.accounts.first?.id
        }
        if let accountID, let first = availableMeasures.first, !availableMeasures.contains(measure) {
            measure = first
        }
    }

    private func chartTitle(_ title: String, symbol: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(.tint)
            Text(title).font(.headline)
            Spacer()
            Text("总计 \(Int(visiblePoints.reduce(0) { $0 + $1.value }))")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
        }
    }
}
