import CheckTokenCore
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top) {
                    PageHeader(
                        eyebrow: "Live monitor",
                        title: "用量总览",
                        subtitle: "不同平台的额度、余额与用量按原始单位分别展示"
                    )
                    Spacer()
                    Button {
                        Task { await model.refreshAll(force: true) }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                    .disabled(model.isRefreshing || model.document.accounts.isEmpty)
                }

                HStack(spacing: 14) {
                    SummaryTile(title: "监控账号", value: "\(model.document.accounts.count)", symbol: "person.2")
                    SummaryTile(title: "正常", value: "\(healthyCount)", symbol: "checkmark.circle")
                    SummaryTile(title: "需关注", value: "\(errorCount)", symbol: "exclamationmark.triangle")
                }

                if model.document.accounts.isEmpty {
                    ContentUnavailableView(
                        "尚未添加账号",
                        systemImage: "key.horizontal",
                        description: Text("前往账号管理，添加 MiniMax、小米 MiMo 或 DeepSeek 凭证。")
                    )
                    .frame(maxWidth: .infinity, minHeight: 280)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 16)], spacing: 16) {
                        ForEach(model.document.accounts) { account in
                            AccountOverviewCard(
                                account: account,
                                snapshot: model.document.snapshots.first { $0.accountID == account.id }
                            ) {
                                Task { await model.refresh(account) }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 1300, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private var healthyCount: Int {
        model.document.snapshots.filter { $0.errorMessage == nil && $0.fetchedAt != nil }.count
    }

    private var errorCount: Int {
        model.document.snapshots.filter { $0.errorMessage != nil }.count
    }
}

private struct SummaryTile: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        Panel {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 13) {
                    Text(title).font(.caption).foregroundStyle(.secondary)
                    Text(value).font(.system(size: 30, weight: .bold, design: .rounded))
                }
                Spacer()
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(.tint)
            }
        }
    }
}

private struct AccountOverviewCard: View {
    let account: MonitoredAccount
    let snapshot: AccountSnapshot?
    let refresh: () -> Void

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(account.provider.displayName)
                            .font(.caption.monospaced())
                            .foregroundStyle(.tint)
                        Text(account.alias)
                            .font(.title3.bold())
                    }
                    Spacer()
                    Button(action: refresh) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .help("刷新此账号")
                }

                if let snapshot, !snapshot.metrics.isEmpty {
                    ForEach(snapshot.metrics) { metric in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(metric.label).font(.subheadline)
                                Spacer()
                                Text(metric.displayValue ?? metric.remaining.map { NumberDisplay.value($0, unit: metric.unit) } ?? "未提供")
                                    .font(.system(.subheadline, design: .monospaced).bold())
                            }
                            Text(metric.scope)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                            if let fraction = metric.remainingFraction {
                                ProgressView(value: fraction)
                                    .tint(fraction < 0.15 ? .orange : .cyan)
                            }
                            if let used = metric.used {
                                let usedText = NumberDisplay.value(used, unit: metric.unit)
                                if let total = metric.total {
                                    Text("已用 \(usedText) / 总量 \(NumberDisplay.value(total, unit: metric.unit))")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("已用 \(usedText)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            if let resetsAt = metric.resetsAt {
                                HStack(spacing: 4) {
                                    Text("重置")
                                    Text(resetsAt, style: .relative)
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let nextAllowedAt = snapshot.nextAllowedAt, nextAllowedAt > .now {
                        HStack(spacing: 4) {
                            Text("平台限流，自动重试")
                            Text(nextAllowedAt, style: .relative)
                        }
                        .font(.caption)
                        .foregroundStyle(.orange)
                    }
                } else {
                    Text(snapshot?.errorMessage ?? "尚未获取数据")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(minHeight: 62)
                }

                Divider()
                HStack {
                    if snapshot?.fetchedAt == nil && snapshot?.errorMessage == nil {
                        Label("未同步", systemImage: "clock")
                            .foregroundStyle(.secondary)
                    } else if snapshot?.errorMessage != nil {
                        Label(snapshot?.fetchedAt == nil ? "查询异常" : "部分数据", systemImage: "exclamationmark.circle.fill")
                            .foregroundStyle(.orange)
                    } else {
                        Label("已连接", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                    Spacer()
                    if let fetchedAt = snapshot?.fetchedAt {
                        Text(fetchedAt, style: .relative)
                    } else {
                        Text("未同步")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}
