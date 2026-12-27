import CheckTokenCoreiOS
import SwiftUI
import WidgetKit

@main
struct CheckTokenIOSApp: App {
    @StateObject private var model = IOSModel()
    var body: some Scene {
        WindowGroup { IOSRootView().environmentObject(model).preferredColorScheme(.dark) }
    }
}

@MainActor
final class IOSModel: ObservableObject {
    @Published var document = MonitorDocument()
    @Published var status: String?
    private let store: LocalStore?
    private let keychain = KeychainStore()
    init() { store = try? LocalStore(); if store == nil { status = "无法创建安全数据目录" }; reload() }
    func reload() { guard let store else { return }; document = (try? store.read()) ?? MonitorDocument() }
    func add(_ account: MonitoredAccount, secret: String) async throws {
        guard let store else { throw IOSAppError.storageUnavailable }
        try keychain.save(secret, for: account.id)
        try store.update { $0.accounts.append(account) }
        do { try await RefreshCoordinator(store: store).refresh(account, force: true) }
        catch { status = "已保存；首次查询失败：\(error.localizedDescription)" }
        reload(); WidgetCenter.shared.reloadAllTimelines()
    }
    func refreshAll() async { guard let store else { return }; await RefreshCoordinator(store: store).refreshAll(force: true); reload(); WidgetCenter.shared.reloadAllTimelines() }
    func delete(_ account: MonitoredAccount) { guard let store else { return }; try? keychain.delete(for: account.id); try? store.update { $0.accounts.removeAll { $0.id == account.id }; $0.snapshots.removeAll { $0.accountID == account.id }; $0.history.removeAll { $0.accountID == account.id } }; reload(); WidgetCenter.shared.reloadAllTimelines() }
}

private struct IOSRootView: View {
    @EnvironmentObject private var model: IOSModel
    @State private var showAdd = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    var body: some View {
        TabView {
            NavigationStack { ScrollView { VStack(spacing: 14) {
                HStack { Label("PLATFORM MONITOR", systemImage: "bolt.fill").font(.caption.bold()).tracking(2).foregroundStyle(.teal); Spacer(); Button { Task { await model.refreshAll() } } label: { Image(systemName: "arrow.clockwise") } }
                HStack { Text("平台总览").font(.largeTitle.bold()); Spacer(); Button { showAdd = true } label: { Image(systemName: "plus") }.buttonStyle(.borderedProminent) }
                Text("账号与 API 套餐集中监控").font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 10) {
                    miniSummary("订阅账号", "\(model.document.accounts.count)", "person.2.fill")
                    miniSummary("运行正常", "\(healthyCount)", "checkmark.circle.fill")
                    miniSummary("需关注", "\(attentionCount)", "exclamationmark.triangle.fill")
                }
                if model.document.accounts.isEmpty { ContentUnavailableView("还没有订阅", systemImage: "chart.bar.xaxis", description: Text("选择平台并添加账号，查看可用额度和重置时间。")) }
                else { LazyVGrid(columns: [GridItem(.adaptive(minimum: horizontalSizeClass == .regular ? 300 : 250), spacing: 12)], spacing: 12) { ForEach(model.document.accounts) { account in accountCard(account) } } }
            }.padding() }.background(Color(red: 0.035, green: 0.055, blue: 0.09)).navigationBarHidden(true).sheet(isPresented: $showAdd) { IOSAddAccountView() } }
                .tabItem { Label("总览", systemImage: "square.grid.2x2.fill") }
            NavigationStack { List(model.document.accounts) { account in accountCard(account) }.navigationTitle("趋势") }.tabItem { Label("趋势", systemImage: "chart.xyaxis.line") }
            NavigationStack { Form { Section("平台目录") { Text("共 \(ProviderID.allCases.count) 个平台入口。当前 MiniMax、MiMo、DeepSeek 支持官方自动查询；其余平台显示官网入口和适配状态。") }; Section("刷新") { Text("iOS 由系统调度后台刷新，不保证固定执行时间。打开应用时可手动刷新。") } }.navigationTitle("设置") }.tabItem { Label("设置", systemImage: "gearshape") }
        }.tint(.teal).alert("提示", isPresented: Binding(get: { model.status != nil }, set: { if !$0 { model.status = nil } })) { Button("好", role: .cancel) { model.status = nil } } message: { Text(model.status ?? "") }
    }
    private var healthyCount: Int { model.document.snapshots.filter { $0.errorMessage == nil && $0.fetchedAt != nil }.count }
    private var attentionCount: Int { model.document.snapshots.filter { $0.errorMessage != nil }.count }
    private func miniSummary(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) { Label(title, systemImage: icon).font(.caption2).foregroundStyle(.secondary); Text(value).font(.title2.monospacedDigit().bold()) }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 13))
    }
    private func accountCard(_ account: MonitoredAccount) -> some View {
        let snapshot = model.document.snapshots.first { $0.accountID == account.id }
        return VStack(alignment: .leading, spacing: 10) {
            HStack { VStack(alignment: .leading) { Text(account.provider.displayName).font(.headline); Text(account.alias).font(.caption).foregroundStyle(.secondary) }; Spacer(); Button(role: .destructive) { model.delete(account) } label: { Image(systemName: "trash") } }
            if let snapshot, !snapshot.metrics.isEmpty { ForEach(snapshot.metrics) { metric in HStack { Text(metric.label); Spacer(); Text(metric.remaining.map { NumberDisplay.value($0, unit: metric.unit) } ?? "—").fontWeight(.semibold) }; if let reset = metric.resetsAt { Text("重置：\(reset.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary) } } } else { Text(snapshot?.errorMessage ?? "等待首次查询").font(.caption).foregroundStyle(.secondary) }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18)).overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08)))
    }
}

private struct IOSAddAccountView: View {
    @EnvironmentObject private var model: IOSModel
    @Environment(\.dismiss) private var dismiss
    @State private var provider: ProviderID = .miMo
    @State private var kind: CredentialKind = .standard
    @State private var alias = ""
    @State private var secret = ""
    @State private var search = ""
    @State private var region: MiniMaxRegion = .global
    @State private var error: String?
    private var supported: Bool { [.miniMax, .miMo, .deepSeek].contains(provider) }
    private var options: [CredentialKind] { provider == .miMo ? [.standard, .tokenPlan, .loginAccount] : (provider == .miniMax ? [.tokenPlan, .standard, .loginAccount] : [.standard, .loginAccount]) }
    private var visibleProviders: [ProviderID] { ProviderID.allCases.filter { search.isEmpty || $0.displayName.localizedCaseInsensitiveContains(search) } }
    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("搜索平台", text: $search).textInputAutocapitalization(.never)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 8)], spacing: 8) {
                        ForEach(visibleProviders) { item in Button { provider = item; kind = item == .miniMax ? .tokenPlan : .standard; alias = ""; secret = ""; error = nil } label: { HStack { Circle().fill(item == provider ? Color.teal : Color.gray).frame(width: 8, height: 8); Text(item.displayName).lineLimit(1); Spacer(minLength: 0) }.font(.caption.weight(item == provider ? .semibold : .regular)).padding(10).frame(maxWidth: .infinity).background(item == provider ? Color.teal.opacity(0.15) : Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 11)).overlay(RoundedRectangle(cornerRadius: 11).stroke(item == provider ? Color.teal : Color.gray.opacity(0.2))) }.buttonStyle(.plain) }
                    }
                } header: { Text("选择平台 · \(ProviderID.allCases.count) 个") }
                Section("凭证类型") { Picker("凭证", selection: $kind) { ForEach(options) { Text($0.displayName).tag($0) } }.pickerStyle(.segmented) }
                if provider == .miniMax { Section("服务区域") { Picker("区域", selection: $region) { ForEach(MiniMaxRegion.allCases) { Text($0.displayName).tag($0) } }.pickerStyle(.segmented) } }
                Section("订阅信息") { TextField("账号别名", text: $alias).textInputAutocapitalization(.words); if kind == .loginAccount { TextField("登录账号或备注", text: $secret).textInputAutocapitalization(.never) } else { SecureField("API Key", text: $secret).textInputAutocapitalization(.never) } }
                Section { Label(supported ? "官方查询已接入，可测试并保存" : "平台入口已加入；自动查询适配待接入", systemImage: supported ? "checkmark.circle.fill" : "info.circle.fill").foregroundStyle(supported ? .teal : .orange)
                    if !supported { Text("当前不会把此平台保存为可监控订阅。网页登录/OAuth 和后台额度查询需分别完成官方授权适配。") }
                    if let host = IOSWebsites[provider] { Link("打开平台官网", destination: URL(string: "https://\(host)")!) }
                    if let error { Text(error).foregroundStyle(.red) }
                }
                Section { Button { Task { do { let account = MonitoredAccount(provider: provider, alias: alias.trimmingCharacters(in: .whitespaces).isEmpty ? provider.displayName : alias, credentialKind: kind, region: region); try await model.add(account, secret: secret); dismiss() } catch { self.error = error.localizedDescription } } } label: { HStack { Spacer(); Text("添加订阅并查询").bold(); Spacer() } }.disabled(!supported || secret.trimmingCharacters(in: .whitespaces).isEmpty || kind == .loginAccount) }
            }
            .navigationTitle("添加平台").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } } }
        }
    }
}

private let IOSWebsites: [ProviderID: String] = [
    .miniMax:"platform.minimaxi.com", .miMo:"platform.xiaomimimo.com", .deepSeek:"platform.deepseek.com", .openrouter:"openrouter.ai/settings/keys", .codex:"chatgpt.com/codex/settings/usage", .openai_api:"platform.openai.com/usage", .grok:"grok.com", .kimi:"www.kimi.com", .cursor:"cursor.com/dashboard", .grok_build:"grok.com", .workbuddy:"www.codebuddy.cn", .muse_code:"musecode.ai", .mistral:"console.mistral.ai", .devin:"app.devin.ai", .antigravity:"antigravity.google", .github_copilot:"github.com/settings/copilot", .kiro:"kiro.dev", .gemini_cli:"geminicli.com", .gemini:"aistudio.google.com", .jetbrains_ai:"account.jetbrains.com", .kilo_code:"kilo.ai", .augment_code:"www.augmentcode.com", .trae:"www.trae.ai", .zed:"zed.dev/account", .perplexity:"www.perplexity.ai", .windsurf:"windsurf.com", .opencode_go:"opencode.ai/go", .glm_z_ai:"z.ai", .codingPlan:"console.volcengine.com", .qoder:"qoder.com", .opencode_zen:"opencode.ai/zen", .command_code:"commandcode.ai", .ollama:"ollama.com", .factory:"app.factory.ai", .amp:"ampcode.com", .zenmux:"zenmux.ai", .aihubmix:"aihubmix.com", .cline:"app.cline.bot", .warp:"www.warp.dev", .bailianCodingPlan:"bailian.console.aliyun.com", .anthropic_api:"platform.claude.com", .claude:"claude.ai/settings/usage", .xai_api:"console.x.ai", .moonshot:"platform.moonshot.cn", .bigmodel:"bigmodel.cn", .stepfun:"platform.stepfun.com", .novita_ai:"novita.ai", .requesty:"app.requesty.ai", .poe:"poe.com", .hyperbolic:"app.hyperbolic.xyz", .deepinfra:"deepinfra.com", .synthetic:"synthetic.new", .chutes:"chutes.ai", .vercel_ai_gateway:"vercel.com/ai-gateway", .fireworks:"fireworks.ai"
]

private enum IOSAppError: Error { case storageUnavailable }
