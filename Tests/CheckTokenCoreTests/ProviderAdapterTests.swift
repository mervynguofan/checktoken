import Foundation
import XCTest
@testable import CheckTokenCore

private struct MockTransport: HTTPTransport {
    let responses: [String: String]

    func get(_ url: URL, bearerToken: String) async throws -> Data {
        guard !bearerToken.isEmpty, let response = responses[url.path] else {
            throw ProviderFailure.invalidResponse
        }
        return Data(response.utf8)
    }
}

final class ProviderAdapterTests: XCTestCase {
    func testDeepSeekShowsBalanceWithoutInventingUsage() async throws {
        let account = MonitoredAccount(provider: .deepSeek, alias: "DeepSeek 个人")
        let transport = MockTransport(responses: [
            "/user/balance": #"{"is_available":true,"balance_infos":[{"currency":"CNY","total_balance":"12.50","granted_balance":"2.50","topped_up_balance":"10.00"}]}"#
        ])

        let payload = try await ProviderClient.fetch(account: account, secret: "test-key", transport: transport)

        XCTAssertEqual(payload.metrics.count, 1)
        XCTAssertEqual(payload.metrics[0].remaining, 12.5)
        XCTAssertNil(payload.metrics[0].used)
        XCTAssertNil(payload.metrics[0].total)
        XCTAssertTrue(payload.history.isEmpty)
    }

    func testMiMoPlanUsesCreditsAndUTCReset() async throws {
        let account = MonitoredAccount(provider: .miMo, alias: "MiMo 套餐", credentialKind: .tokenPlan)
        let transport = MockTransport(responses: [
            "/v1/platform/token_plan": #"{"object":"token_plan","period":{"start_at":"2026-09-21 23:59:59","end_at":"2027-09-21 23:59:59"},"quota":{"total_credits":10000000,"used_credits":1500000,"remaining_credits":8500000}}"#
        ])

        let payload = try await ProviderClient.fetch(account: account, secret: "tp-test", transport: transport)

        XCTAssertEqual(payload.metrics[0].kind, .planCredits)
        XCTAssertEqual(payload.metrics[0].remaining, 8_500_000)
        XCTAssertEqual(payload.metrics[0].used, 1_500_000)
        XCTAssertEqual(payload.metrics[0].total, 10_000_000)
        XCTAssertNotNil(payload.metrics[0].resetsAt)
        XCTAssertTrue(payload.history.isEmpty)
    }

    func testMiMoDailyUsageMergesRowsForSameModel() async throws {
        let account = MonitoredAccount(provider: .miMo, alias: "MiMo API")
        let transport = MockTransport(responses: [
            "/v1/platform/balance": #"{"object":"balance","balance_infos":[{"currency":"CNY","total_available":"23.40"}]}"#,
            "/v1/platform/usage/daily": #"{"object":"list","data":[{"date":"2026-11-03","resource_type":"model","name":"mimo-v2.6-pro","total_tokens":1000,"request_count":2},{"date":"2026-11-03","resource_type":"model","name":"mimo-v2.6-pro","total_tokens":500,"request_count":1},{"date":"2026-11-03","resource_type":"plugin","name":"web-search","request_count":3}]}"#
        ])

        let payload = try await ProviderClient.fetch(
            account: account,
            secret: "sk-test",
            transport: transport,
            now: ISO8601DateFormatter().date(from: "2026-11-04T12:00:00Z")!
        )

        XCTAssertEqual(payload.metrics[0].remaining, 23.4)
        XCTAssertEqual(payload.history.count, 2)
        XCTAssertEqual(payload.history.first { $0.measure == .tokens }?.value, 1_500)
        XCTAssertEqual(payload.history.first { $0.measure == .requests }?.value, 3)
    }

    func testMiMoBalanceSurvivesDailyUsageFailure() async throws {
        let account = MonitoredAccount(provider: .miMo, alias: "MiMo API")
        let transport = MockTransport(responses: [
            "/v1/platform/balance": #"{"balance_infos":[{"currency":"CNY","total_available":"7.00","frozen_balance":"2.00"}]}"#
        ])

        let payload = try await ProviderClient.fetch(account: account, secret: "sk-test", transport: transport)

        XCTAssertEqual(payload.metrics[0].remaining, 5)
        XCTAssertNotNil(payload.warningMessage)
        XCTAssertTrue(payload.history.isEmpty)
    }

    func testMiniMaxParsesPercentAndMillisecondReset() async throws {
        let account = MonitoredAccount(provider: .miniMax, alias: "MiniMax", credentialKind: .tokenPlan)
        let transport = MockTransport(responses: [
            "/backend/account/token_plan/remains_percent": #"{"model_remains":[{"model_name":"MiniMax-M2","current_interval_status":1,"current_interval_used_percent":"35.5%","current_interval_total_percent":"100%","current_interval_end_time":1790000000000,"current_weekly_status":3}],"base_resp":{"status_code":0}}"#
        ])

        let payload = try await ProviderClient.fetch(account: account, secret: "test-key", transport: transport)

        XCTAssertEqual(payload.metrics.count, 2)
        let interval = try XCTUnwrap(payload.metrics.first { $0.label.contains("5 小时") })
        XCTAssertEqual(interval.remaining, 64.5)
        XCTAssertEqual(interval.used, 35.5)
        XCTAssertEqual(interval.total, 100)
        XCTAssertEqual(interval.resetsAt, Date(timeIntervalSince1970: 1_790_000_000))
        let weekly = try XCTUnwrap(payload.metrics.first { $0.label.contains("周窗口") })
        XCTAssertEqual(weekly.scope, "Token Plan · 无限制")
        XCTAssertNil(weekly.remaining)
    }

    func testMiniMaxRejectsAuthenticationErrorInsideHTTP200() async throws {
        let account = MonitoredAccount(provider: .miniMax, alias: "MiniMax", credentialKind: .tokenPlan)
        let transport = MockTransport(responses: [
            "/backend/account/token_plan/remains_percent": #"{"base_resp":{"status_code":1004,"status_msg":"login fail"}}"#
        ])

        do {
            _ = try await ProviderClient.fetch(account: account, secret: "bad-key", transport: transport)
            XCTFail("Expected invalid credential")
        } catch ProviderFailure.invalidCredential {
        }
    }
}
