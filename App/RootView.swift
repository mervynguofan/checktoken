import CheckTokenCore
import SwiftUI

private enum SidebarPage: String, CaseIterable, Identifiable {
    case overview = "总览"
    case insights = "统计分析"
    case accounts = "账号管理"
    case settings = "设置"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .overview: "square.grid.2x2.fill"
        case .insights: "chart.xyaxis.line"
        case .accounts: "person.2.fill"
        case .settings: "gearshape.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: SidebarPage? = .overview

    var body: some View {
        NavigationSplitView {
            List(SidebarPage.allCases, selection: $selection) { page in
                Label(page.rawValue, systemImage: page.symbol)
                    .tag(page)
                    .padding(.vertical, 5)
            }
            .navigationTitle("CHECK / TOKEN")
            .listStyle(.sidebar)
            .frame(minWidth: 190)
        } detail: {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.035, green: 0.075, blue: 0.12), Color(nsColor: .windowBackgroundColor)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                Group {
                    switch selection ?? .overview {
                    case .overview: DashboardView()
                    case .insights: InsightsView()
                    case .accounts: AccountsView()
                    case .settings: SettingsView()
                    }
                }
                .padding(28)
            }
        }
        .tint(Color(red: 0.13, green: 0.76, blue: 0.88))
        .alert("提示", isPresented: Binding(
            get: { model.statusMessage != nil },
            set: { if !$0 { model.statusMessage = nil } }
        )) {
            Button("确定", role: .cancel) { model.statusMessage = nil }
        } message: {
            Text(model.statusMessage ?? "")
        }
    }
}

struct Panel<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.1)))
    }
}

struct PageHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(eyebrow.uppercased())
                .font(.caption.monospaced())
                .foregroundStyle(.tint)
            Text(title)
                .font(.system(size: 30, weight: .bold, design: .rounded))
            Text(subtitle)
                .foregroundStyle(.secondary)
        }
    }
}
