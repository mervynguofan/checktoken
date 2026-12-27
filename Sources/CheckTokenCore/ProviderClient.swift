import Foundation

public enum ProviderFailure: LocalizedError, Sendable {
    case invalidCredential
    case forbidden
    case rateLimited
    case server(Int)
    case invalidResponse
    case unsupportedCredential

    public var errorDescription: String? {
        switch self {
        case .invalidCredential: "凭证无效或已失效"
        case .forbidden: "凭证没有查询权限"
        case .rateLimited: "平台限流，请稍后重试"
        case .server(let status): "平台服务暂时不可用（HTTP \(status)）"
        case .invalidResponse: "平台返回的数据格式暂不支持"
        case .unsupportedCredential: "该平台不支持此类凭证查询"
        }
    }
}

public protocol HTTPTransport: Sendable {
    func get(_ url: URL, bearerToken: String) async throws -> Data
}

public struct URLSessionTransport: HTTPTransport {
    public init() {}

    public func get(_ url: URL, bearerToken: String) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw ProviderFailure.invalidResponse }
        switch response.statusCode {
        case 200..<300: return data
        case 401: throw ProviderFailure.invalidCredential
        case 403: throw ProviderFailure.forbidden
        case 429: throw ProviderFailure.rateLimited
        default: throw ProviderFailure.server(response.statusCode)
        }
    }
}

public enum ProviderClient {
    public static func fetch(
        account: MonitoredAccount,
        secret: String,
        transport: HTTPTransport = URLSessionTransport(),
        now: Date = .now
    ) async throws -> ProviderPayload {
        guard account.credentialKind != .loginAccount else { throw ProviderFailure.unsupportedCredential }
        switch account.provider {
        case .miniMax:
            return try await MiniMaxAdapter.fetch(account: account, secret: secret, transport: transport, now: now)
        case .miMo:
            return try await MiMoAdapter.fetch(account: account, secret: secret, transport: transport, now: now)
        case .deepSeek:
            return try await DeepSeekAdapter.fetch(account: account, secret: secret, transport: transport)
        default:
            throw ProviderFailure.unsupportedCredential
        }
    }
}

enum JSONValue {
    static func object(_ data: Data) throws -> [String: Any] {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ProviderFailure.invalidResponse
        }
        return object
    }

    static func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return Double(text) }
        return nil
    }

    static func string(_ value: Any?) -> String? {
        value as? String
    }

    static func date(_ value: Any?) -> Date? {
        if let seconds = number(value) {
            return Date(timeIntervalSince1970: seconds > 10_000_000_000 ? seconds / 1_000 : seconds)
        }
        guard let text = value as? String else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd", "yyyy-MM-dd'T'HH:mm:ssXXXXX"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return ISO8601DateFormatter().date(from: text)
    }

    static func url(_ string: String) -> URL {
        URL(string: string)!
    }
}
