import Foundation

enum MiniMaxAdapter {
    static func fetch(account: MonitoredAccount, secret: String, transport: HTTPTransport, now: Date) async throws -> ProviderPayload {
        guard account.credentialKind == .tokenPlan else { throw ProviderFailure.unsupportedCredential }
        let host = account.region == .china ? "api.minimaxi.com" : "api.minimax.io"
        let url = JSONValue.url("https://\(host)/backend/account/token_plan/remains_percent")
        let root = try JSONValue.object(await transport.get(url, bearerToken: secret))
        if let baseResponse = root["base_resp"] as? [String: Any],
           let code = JSONValue.number(baseResponse["status_code"]), code != 0 {
            if code == 1004 || code == 1016 { throw ProviderFailure.invalidCredential }
            throw ProviderFailure.server(Int(code))
        }
        let entries = root["model_remains"] as? [[String: Any]] ?? []
        var metrics: [UsageMetric] = []
        for entry in entries {
            let model = JSONValue.string(entry["model_name"]) ?? "套餐"
            for window in [
                (prefix: "current_interval", label: "5 小时窗口", status: "current_interval_status", end: "current_interval_end_time", duration: "current_interval_remains_time"),
                (prefix: "current_weekly", label: "周窗口", status: "current_weekly_status", end: "current_weekly_end_time", duration: "current_weekly_remains_time")
            ] {
                let status = JSONValue.number(entry[window.status]).map(Int.init)
                let resetAt = JSONValue.number(entry[window.end]).map { Date(timeIntervalSince1970: $0 / 1_000) }
                    ?? JSONValue.date(entry[window.end])
                    ?? JSONValue.number(entry[window.duration]).map { now.addingTimeInterval($0 / 1_000) }
                if status == 3 {
                    metrics.append(UsageMetric(
                        id: "\(model)-\(window.prefix)",
                        kind: .quotaPercent,
                        label: "\(model) · \(window.label)",
                        unit: "%",
                        remaining: nil,
                        used: nil,
                        total: nil,
                        resetsAt: resetAt,
                        scope: "Token Plan · 无限制"
                    ))
                    continue
                }
                guard let total = percent(entry["\(window.prefix)_total_percent"]),
                      let used = percent(entry["\(window.prefix)_used_percent"]),
                      total > 0 else { continue }
                let remaining = max(0, total - used)
                metrics.append(UsageMetric(
                    id: "\(model)-\(window.prefix)",
                    kind: .quotaPercent,
                    label: "\(model) · \(window.label)",
                    unit: "%",
                    remaining: remaining,
                    used: used,
                    total: total,
                    resetsAt: resetAt,
                    scope: "Token Plan"
                ))
            }
        }
        guard !metrics.isEmpty else { throw ProviderFailure.invalidResponse }
        return ProviderPayload(metrics: metrics)
    }

    private static func percent(_ value: Any?) -> Double? {
        guard let raw = JSONValue.string(value) else { return JSONValue.number(value) }
        return Double(raw.trimmingCharacters(in: CharacterSet(charactersIn: "% \t\n")))
    }
}
