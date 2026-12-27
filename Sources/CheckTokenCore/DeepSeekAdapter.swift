import Foundation

enum DeepSeekAdapter {
    static func fetch(account: MonitoredAccount, secret: String, transport: HTTPTransport) async throws -> ProviderPayload {
        guard account.credentialKind == .standard else { throw ProviderFailure.unsupportedCredential }
        let url = JSONValue.url("https://api.deepseek.com/user/balance")
        let root = try JSONValue.object(await transport.get(url, bearerToken: secret))
        guard let balances = root["balance_infos"] as? [[String: Any]] else {
            throw ProviderFailure.invalidResponse
        }
        let metrics = balances.compactMap { balance -> UsageMetric? in
            guard let currency = JSONValue.string(balance["currency"]),
                  let remaining = JSONValue.number(balance["total_balance"]) else { return nil }
            return UsageMetric(
                id: "balance-\(currency)",
                kind: .balance,
                label: "账户余额",
                unit: currency,
                remaining: remaining,
                scope: "账号"
            )
        }
        guard !metrics.isEmpty else { throw ProviderFailure.invalidResponse }
        return ProviderPayload(metrics: metrics)
    }
}
