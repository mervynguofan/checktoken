import Foundation

enum MiMoAdapter {
    static func fetch(account: MonitoredAccount, secret: String, transport: HTTPTransport, now: Date) async throws -> ProviderPayload {
        switch account.credentialKind {
        case .standard:
            return try await fetchStandard(account: account, secret: secret, transport: transport, now: now)
        case .tokenPlan:
            return try await fetchPlan(secret: secret, transport: transport)
        case .loginAccount:
            throw ProviderFailure.unsupportedCredential
        }
    }

    private static func fetchStandard(
        account: MonitoredAccount,
        secret: String,
        transport: HTTPTransport,
        now: Date
    ) async throws -> ProviderPayload {
        guard secret.hasPrefix("sk-") else { throw ProviderFailure.unsupportedCredential }
        let balanceURL = JSONValue.url("https://api.xiaomimimo.com/v1/platform/balance")
        let balanceRoot = try JSONValue.object(await transport.get(balanceURL, bearerToken: secret))
        guard let balances = balanceRoot["balance_infos"] as? [[String: Any]] else {
            throw ProviderFailure.invalidResponse
        }
        let metrics = balances.compactMap { balance -> UsageMetric? in
            guard let currency = JSONValue.string(balance["currency"]),
                  let totalAvailable = JSONValue.number(balance["total_available"]) else { return nil }
            let frozen = JSONValue.number(balance["frozen_balance"]) ?? 0
            return UsageMetric(
                id: "balance-\(currency)",
                kind: .balance,
                label: "账户可用余额",
                unit: currency,
                remaining: max(0, totalAvailable - frozen),
                scope: "账号（可能包含其他 API Key）"
            )
        }
        guard !metrics.isEmpty else { throw ProviderFailure.invalidResponse }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.startOfDay(for: now)
        let earliest = JSONValue.date("2026-09-01")!
        let start = max(calendar.date(byAdding: .day, value: -30, to: today)!, earliest)
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = calendar
        dateFormatter.timeZone = calendar.timeZone
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startText = dateFormatter.string(from: start)
        let endText = dateFormatter.string(from: today)
        var components = URLComponents(string: "https://api.xiaomimimo.com/v1/platform/usage/daily")!
        components.queryItems = [
            URLQueryItem(name: "start_date", value: startText),
            URLQueryItem(name: "end_date", value: endText)
        ]
        let records: [[String: Any]]
        do {
            let usageRoot = try JSONValue.object(await transport.get(components.url!, bearerToken: secret))
            guard let data = usageRoot["data"] as? [[String: Any]] else {
                throw ProviderFailure.invalidResponse
            }
            records = data
        } catch {
            return ProviderPayload(metrics: metrics, warningMessage: "余额已更新，日用量查询失败")
        }
        var points: [UsagePoint] = []
        for record in records where JSONValue.string(record["resource_type"]) == "model" {
            guard let day = JSONValue.date(record["date"]),
                  let model = JSONValue.string(record["name"]) else { continue }
            if let tokens = JSONValue.number(record["total_tokens"]) {
                points.append(UsagePoint(
                    accountID: account.id,
                    day: day,
                    model: model,
                    measure: .tokens,
                    value: tokens,
                    source: "MiMo 官方日用量"
                ))
            }
            if let requests = JSONValue.number(record["request_count"]) {
                points.append(UsagePoint(
                    accountID: account.id,
                    day: day,
                    model: model,
                    measure: .requests,
                    value: requests,
                    source: "MiMo 官方日用量"
                ))
            }
        }
        var merged: [String: UsagePoint] = [:]
        for point in points {
            if var existing = merged[point.id] {
                existing.value += point.value
                merged[point.id] = existing
            } else {
                merged[point.id] = point
            }
        }
        return ProviderPayload(metrics: metrics, history: Array(merged.values))
    }

    private static func fetchPlan(secret: String, transport: HTTPTransport) async throws -> ProviderPayload {
        guard secret.hasPrefix("tp-") else { throw ProviderFailure.unsupportedCredential }
        let url = JSONValue.url("https://token-plan-cn.xiaomimimo.com/v1/platform/token_plan")
        let root = try JSONValue.object(await transport.get(url, bearerToken: secret))
        guard let quota = root["quota"] as? [String: Any],
              let total = JSONValue.number(quota["total_credits"]),
              let used = JSONValue.number(quota["used_credits"]),
              let remaining = JSONValue.number(quota["remaining_credits"]) else {
            throw ProviderFailure.invalidResponse
        }
        let period = root["period"] as? [String: Any]
        let metric = UsageMetric(
            id: "plan-credits",
            kind: .planCredits,
            label: "Token Plan 积分余量",
            unit: "积分",
            remaining: remaining,
            used: used,
            total: total,
            resetsAt: JSONValue.date(period?["end_at"]),
            scope: "个人版套餐"
        )
        return ProviderPayload(metrics: [metric])
    }
}
