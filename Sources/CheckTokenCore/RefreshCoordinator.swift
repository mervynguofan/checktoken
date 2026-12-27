import Foundation

public final class RefreshCoordinator: @unchecked Sendable {
    private let store: LocalStore
    private let keychain: KeychainStore
    private let transport: any HTTPTransport

    public init(
        store: LocalStore,
        keychain: KeychainStore = KeychainStore(),
        transport: any HTTPTransport = URLSessionTransport()
    ) {
        self.store = store
        self.keychain = keychain
        self.transport = transport
    }

    public func refreshAll(force: Bool = false) async {
        guard let accounts = try? store.read().accounts else { return }
        for start in stride(from: 0, to: accounts.count, by: 3) {
            let batch = accounts[start..<min(start + 3, accounts.count)]
            await withTaskGroup(of: Void.self) { group in
                for account in batch {
                    group.addTask {
                        _ = try? await self.refresh(account, force: force)
                    }
                }
            }
        }
    }

    public func refresh(_ account: MonitoredAccount, force: Bool = false) async throws {
        let now = Date()
        if !force,
           let nextAllowedAt = try store.read().snapshots.first(where: { $0.accountID == account.id })?.nextAllowedAt,
           nextAllowedAt > now {
            return
        }
        do {
            let secret = try keychain.load(for: account.id)
            let payload = try await fetchWithRetry(account: account, secret: secret, now: now)
            try store.update { document in
                let snapshot = AccountSnapshot(
                    accountID: account.id,
                    fetchedAt: now,
                    metrics: payload.metrics,
                    errorMessage: payload.warningMessage,
                    lastAttemptAt: now
                )
                document.snapshots.removeAll { $0.accountID == account.id }
                document.snapshots.append(snapshot)
                var history = Dictionary(uniqueKeysWithValues: document.history.map { ($0.id, $0) })
                for point in payload.history { history[point.id] = point }
                for metric in payload.metrics {
                    guard let value = metric.remaining else { continue }
                    let measure: UsageMeasure
                    switch metric.kind {
                    case .balance: measure = .balance
                    case .planCredits: measure = .planCredits
                    case .quotaPercent, .quotaCount: measure = .quotaRemaining
                    }
                    let point = UsagePoint(
                        accountID: account.id,
                        day: now,
                        model: "\(metric.label) · \(metric.unit)",
                        measure: measure,
                        value: value,
                        source: "CheckToken 本地采样"
                    )
                    history[point.id] = point
                }
                let cutoff = now.addingTimeInterval(TimeInterval(-document.settings.retentionDays * 86_400))
                document.history = history.values.filter { $0.day >= cutoff }.sorted { $0.day < $1.day }
            }
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "查询失败，请稍后重试"
            try? store.update { document in
                if let index = document.snapshots.firstIndex(where: { $0.accountID == account.id }) {
                    document.snapshots[index].errorMessage = message
                    document.snapshots[index].lastAttemptAt = now
                    if let failure = error as? ProviderFailure, case .rateLimited = failure {
                        let failures = min(document.snapshots[index].failureCount + 1, 5)
                        document.snapshots[index].failureCount = failures
                        document.snapshots[index].nextAllowedAt = now.addingTimeInterval(TimeInterval(min(60, 5 * (1 << (failures - 1))) * 60))
                    }
                } else {
                    let firstCooldown: Date?
                    if let failure = error as? ProviderFailure, case .rateLimited = failure {
                        firstCooldown = now.addingTimeInterval(5 * 60)
                    } else {
                        firstCooldown = nil
                    }
                    document.snapshots.append(AccountSnapshot(
                        accountID: account.id,
                        fetchedAt: nil,
                        metrics: [],
                        errorMessage: message,
                        lastAttemptAt: now,
                        nextAllowedAt: firstCooldown,
                        failureCount: 1
                    ))
                }
            }
            throw error
        }
    }

    private func fetchWithRetry(account: MonitoredAccount, secret: String, now: Date) async throws -> ProviderPayload {
        for attempt in 0..<3 {
            do {
                return try await ProviderClient.fetch(
                    account: account,
                    secret: secret,
                    transport: transport,
                    now: now
                )
            } catch ProviderFailure.server(let status) where status >= 500 && attempt < 2 {
                try await Task.sleep(nanoseconds: UInt64(1 << attempt) * 1_000_000_000)
            } catch is URLError where attempt < 2 {
                try await Task.sleep(nanoseconds: UInt64(1 << attempt) * 1_000_000_000)
            }
        }
        throw ProviderFailure.invalidResponse
    }
}
