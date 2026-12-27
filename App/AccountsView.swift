import CheckTokenCore
import SwiftUI

struct AccountsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showAdd = false
    @State private var editingAccount: MonitoredAccount?
    @State private var deletingAccount: MonitoredAccount?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top) {
                PageHeader(
                    eyebrow: "Credentials",
                    title: "账号管理",
                    subtitle: "同一平台可添加多个账号；密钥仅保存在本机 Keychain"
                )
                Spacer()
                Button {
                    showAdd = true
                } label: {
                    Label("添加账号", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            if model.document.accounts.isEmpty {
                ContentUnavailableView("没有监控账号", systemImage: "person.crop.circle.badge.plus")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(model.document.accounts) { account in
                            Panel {
                                HStack(spacing: 16) {
                                    Image(systemName: "bolt.horizontal.circle")
                                        .font(.title2)
                                        .foregroundStyle(.tint)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(account.alias).font(.headline)
                                        Text("\(account.provider.displayName) · \(account.credentialKind.displayName)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("编辑") { editingAccount = account }
                                    Button("删除", role: .destructive) { deletingAccount = account }
                                }
                            }
                        }
                    }
                }
            }
            PlatformCatalogPanel()
        }
        .sheet(isPresented: $showAdd) { AccountForm() }
        .sheet(item: $editingAccount) { account in AccountForm(existing: account) }
        .confirmationDialog(
            "删除账号和本地历史？",
            isPresented: Binding(
                get: { deletingAccount != nil },
                set: { if !$0 { deletingAccount = nil } }
            )
        ) {
            Button("删除", role: .destructive) {
                guard let account = deletingAccount else { return }
                do { try model.deleteAccount(account) }
                catch { model.statusMessage = error.localizedDescription }
                deletingAccount = nil
            }
            Button("取消", role: .cancel) { deletingAccount = nil }
        } message: {
            Text("此操作会移除该账号的凭证、快照和图表历史。")
        }
    }
}

private struct PlatformCatalogPanel: View {
    private var rows: [(String, String, String)] { ProviderID.allCases.map { provider in
        let supported = [.miniMax, .miMo, .deepSeek].contains(provider)
        return (provider.displayName, supported ? "API Key / 官方查询" : "API Key / 网页入口", supported ? "可自动刷新" : "暂无已验证查询接口")
    } }

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 10) {
                Text("平台入口目录").font(.headline)
                Text("平台目录覆盖参考中的全部入口。当前只有 MiniMax、MiMo、DeepSeek 接入并验证官方自动查询；其他平台暂显示官网入口状态。")
                    .font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.0).font(.subheadline.weight(.medium)).lineLimit(1)
                                Text(row.1).font(.caption2).foregroundStyle(.secondary)
                                Text(row.2).font(.caption2).foregroundStyle(row.2 == "可自动刷新" ? Color.accentColor : Color.orange)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(10).background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }.frame(maxHeight: 250)
            }
        }
    }
}

private struct AccountForm: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let existing: MonitoredAccount?
    @State private var provider: ProviderID
    @State private var alias: String
    @State private var credentialKind: CredentialKind
    @State private var region: MiniMaxRegion
    @State private var secret = ""
    @State private var errorMessage: String?

    init(existing: MonitoredAccount? = nil) {
        self.existing = existing
        _provider = State(initialValue: existing?.provider ?? .miMo)
        _alias = State(initialValue: existing?.alias ?? "")
        _credentialKind = State(initialValue: existing?.credentialKind ?? .standard)
        _region = State(initialValue: existing?.region ?? .global)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(existing == nil ? "添加监控账号" : "编辑监控账号")
                .font(.title2.bold())
            Form {
                Picker("平台", selection: $provider) {
                    ForEach(ProviderID.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .disabled(existing != nil)

                TextField("账号别名", text: $alias)

                if provider == .miMo {
                    Picker("凭证类型", selection: $credentialKind) {
                        ForEach(CredentialKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    Text("普通 sk- Key：查询账户余额与按日用量；tp- Key：查询 Token Plan 套餐积分与周期。两种 Key 返回的数据不同。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if provider == .miniMax {
                    Text("请使用 M Plan 专用 Key。普通模型 API Key 不代表可查询套餐余量；窗口状态与重置时间以官方返回为准。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("区域", selection: $region) {
                        ForEach(MiniMaxRegion.allCases) { region in
                            Text(region.displayName).tag(region)
                        }
                    }
                }

                if provider == .deepSeek {
                    Text("DeepSeek 官方余额接口不提供套餐重置倒计时或账户日用量历史。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if ![.miniMax, .miMo, .deepSeek].contains(provider) {
                    Text("平台官网入口：\(providerWebsite(provider))")
                        .font(.caption).textSelection(.enabled)
                    Text("此平台尚无已验证的自动余量接口。Key 不会保存为监控账号，避免显示虚假用量。可先打开官网；后续接入官方 API 或自定义网关后再启用定时刷新。")
                        .font(.caption).foregroundStyle(.orange)
                    Link("打开平台官网", destination: URL(string: "https://\(providerWebsite(provider))")!)
                }
                SecureField(existing == nil ? "API Key" : "新 API Key（留空则保持不变）", text: $secret)
                    .disabled(![.miniMax, .miMo, .deepSeek].contains(provider))
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red).font(.caption)
            }
            HStack {
                Spacer()
                Button("取消") { dismiss() }
                Button("保存") { save() }
                    .buttonStyle(.borderedProminent)
                    .disabled(alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || ![.miniMax, .miMo, .deepSeek].contains(provider))
            }
        }
        .padding(26)
        .frame(width: 500)
        .onChange(of: provider) { _, provider in
            credentialKind = provider == .miniMax ? .tokenPlan : .standard
        }
    }

    private func save() {
        let account = MonitoredAccount(
            id: existing?.id ?? UUID(),
            provider: provider,
            alias: alias.trimmingCharacters(in: .whitespacesAndNewlines),
            credentialKind: provider == .miniMax ? .tokenPlan : credentialKind,
            region: region,
            createdAt: existing?.createdAt ?? .now
        )
        do {
            try model.saveAccount(account, secret: secret)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private func providerWebsite(_ provider: ProviderID) -> String {
    let sites: [ProviderID: String] = [
        .miniMax: "platform.minimaxi.com", .miMo: "platform.xiaomimimo.com", .deepSeek: "platform.deepseek.com",
        .openrouter: "openrouter.ai/settings/keys", .openai_api: "platform.openai.com/usage", .codex: "chatgpt.com/codex/settings/usage",
        .grok: "grok.com", .grok_build: "grok.com", .kimi: "www.kimi.com", .cursor: "cursor.com/dashboard", .workbuddy: "www.codebuddy.cn",
        .muse_code: "www.musecode.ai", .mistral: "console.mistral.ai", .devin: "app.devin.ai", .antigravity: "antigravity.google",
        .github_copilot: "github.com/settings/copilot", .kiro: "kiro.dev", .gemini_cli: "geminicli.com", .gemini: "aistudio.google.com",
        .jetbrains_ai: "account.jetbrains.com", .kilo_code: "kilo.ai", .augment_code: "www.augmentcode.com", .trae: "www.trae.ai", .zed: "zed.dev/account",
        .perplexity: "www.perplexity.ai", .windsurf: "windsurf.com", .opencode_go: "opencode.ai/go", .glm_z_ai: "z.ai", .codingPlan: "console.volcengine.com",
        .qoder: "qoder.com", .opencode_zen: "opencode.ai/zen", .command_code: "commandcode.ai", .ollama: "ollama.com", .factory: "app.factory.ai", .amp: "ampcode.com",
        .zenmux: "zenmux.ai", .aihubmix: "aihubmix.com", .cline: "app.cline.bot", .warp: "www.warp.dev", .bailianCodingPlan: "bailian.console.aliyun.com",
        .anthropic_api: "platform.claude.com", .claude: "claude.ai/settings/usage", .xai_api: "console.x.ai", .moonshot: "platform.moonshot.cn", .bigmodel: "bigmodel.cn",
        .stepfun: "platform.stepfun.com", .novita_ai: "novita.ai", .requesty: "app.requesty.ai", .poe: "poe.com", .hyperbolic: "app.hyperbolic.xyz",
        .deepinfra: "deepinfra.com", .synthetic: "synthetic.new", .chutes: "chutes.ai", .vercel_ai_gateway: "vercel.com/ai-gateway", .fireworks: "fireworks.ai"
    ]
    return sites[provider] ?? "请在目录文档查看该平台官网"
}
