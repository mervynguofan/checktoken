import CheckTokenCore
import Foundation
import ServiceManagement
import SwiftUI
import WidgetKit

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var document = MonitorDocument()
    @Published private(set) var isRefreshing = false
    @Published var statusMessage: String?

    private var store: LocalStore?
    private let keychain = KeychainStore()
    private var refreshTask: Task<Void, Never>?
    let updater = UpdateController()

    init() {
        do {
            let store = try LocalStore()
            self.store = store
            document = try store.read()
        } catch {
            store = nil
            statusMessage = "无法打开本地数据：\(error.localizedDescription)"
        }
        if document.settings.automaticEnabled && document.settings.backgroundEnabled {
            do {
                try setAgentEnabled(false)
                try setAgentEnabled(true)
            } catch {
                statusMessage = "后台刷新未启动：\(error.localizedDescription)"
                if let store {
                    document = (try? store.update { $0.settings.backgroundEnabled = false }) ?? document
                }
            }
        }
        configureForegroundRefresh()
    }

    func reload() {
        guard let store else { return }
        do {
            document = try store.read()
        } catch {
            statusMessage = "读取数据失败：\(error.localizedDescription)"
        }
    }

    func refreshAll(force: Bool = false) async {
        guard let store, !isRefreshing, !document.accounts.isEmpty else { return }
        isRefreshing = true
        await RefreshCoordinator(store: store).refreshAll(force: force)
        reload()
        WidgetCenter.shared.reloadAllTimelines()
        isRefreshing = false
    }

    func refresh(_ account: MonitoredAccount) async {
        guard let store else { return }
        do {
            try await RefreshCoordinator(store: store).refresh(account, force: true)
        } catch {
            statusMessage = "\(account.alias)：\(error.localizedDescription)"
        }
        reload()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func saveAccount(_ account: MonitoredAccount, secret: String) throws {
        guard let store else { throw AppError.storageUnavailable }
        let previousAccount = document.accounts.first { $0.id == account.id }
        let isNew = previousAccount == nil
        let trimmedSecret = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        if (isNew || previousAccount?.credentialKind != account.credentialKind) && trimmedSecret.isEmpty {
            throw AppError.secretRequired
        }
        var previousSecret: String?
        if !isNew { previousSecret = try? keychain.load(for: account.id) }
        if !trimmedSecret.isEmpty { try keychain.save(trimmedSecret, for: account.id) }
        do {
            document = try store.update { document in
                if let index = document.accounts.firstIndex(where: { $0.id == account.id }) {
                    document.accounts[index] = account
                } else {
                    document.accounts.append(account)
                }
            }
        } catch {
            if let previousSecret {
                try? keychain.save(previousSecret, for: account.id)
            } else if isNew {
                try? keychain.delete(for: account.id)
            }
            throw error
        }
        WidgetCenter.shared.reloadAllTimelines()
        Task { await refresh(account) }
    }

    func deleteAccount(_ account: MonitoredAccount) throws {
        guard let store else { throw AppError.storageUnavailable }
        let previousSecret = try? keychain.load(for: account.id)
        try keychain.delete(for: account.id)
        do {
            document = try store.update { document in
                document.accounts.removeAll { $0.id == account.id }
                document.snapshots.removeAll { $0.accountID == account.id }
                document.history.removeAll { $0.accountID == account.id }
            }
        } catch {
            if let previousSecret { try? keychain.save(previousSecret, for: account.id) }
            throw error
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func updateSettings(_ settings: RefreshSettings) {
        guard let store else { return }
        do {
            let previous = document.settings
            document = try store.update { $0.settings = settings }
            if previous.backgroundEnabled != settings.backgroundEnabled {
                do {
                    try setAgentEnabled(settings.backgroundEnabled)
                } catch {
                    document = try store.update { $0.settings = previous }
                    throw error
                }
            }
            if previous.retentionDays != settings.retentionDays {
                document = try store.update { document in
                    let cutoff = Date().addingTimeInterval(TimeInterval(-settings.retentionDays * 86_400))
                    document.history.removeAll { $0.day < cutoff }
                }
            }
            configureForegroundRefresh()
        } catch {
            statusMessage = "保存设置失败：\(error.localizedDescription)"
            reload()
        }
    }

    private func setAgentEnabled(_ enabled: Bool) throws {
        let service = SMAppService.agent(plistName: "com.guofan.checktoken.refresh.plist")
        if enabled {
            if service.status != .enabled { try service.register() }
        } else if service.status != .notRegistered {
            try service.unregister()
        }
    }

    private func configureForegroundRefresh() {
        refreshTask?.cancel()
        let settings = document.settings
        guard settings.automaticEnabled else { return }
        if settings.backgroundEnabled {
            refreshTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 30_000_000_000)
                    if Task.isCancelled { return }
                    self?.reload()
                }
            }
            return
        }
        guard settings.intervalMinutes > 0 else { return }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(settings.intervalMinutes) * 60_000_000_000)
                if Task.isCancelled { return }
                await self?.refreshAll()
            }
        }
    }
}

enum AppError: LocalizedError {
    case storageUnavailable
    case secretRequired

    var errorDescription: String? {
        switch self {
        case .storageUnavailable: "本地数据目录不可用"
        case .secretRequired: "请输入 API Key"
        }
    }
}
