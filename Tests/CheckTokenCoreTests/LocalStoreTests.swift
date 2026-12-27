import Foundation
import XCTest
@testable import CheckTokenCore

final class LocalStoreTests: XCTestCase {
    func testAccountSnapshotAndWidgetContainOnlyDisplayData() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalStore(directory: directory)
        let account = MonitoredAccount(provider: .deepSeek, alias: "个人")
        let now = Date()

        try store.update { document in
            document.accounts.append(account)
            document.snapshots.append(AccountSnapshot(
                accountID: account.id,
                fetchedAt: now,
                metrics: [UsageMetric(
                    id: "balance-CNY",
                    kind: .balance,
                    label: "账户余额",
                    unit: "CNY",
                    remaining: 12.5,
                    scope: "账号"
                )],
                lastAttemptAt: now
            ))
        }

        let widget = try store.readWidgetSnapshot()
        XCTAssertEqual(widget.cards.count, 1)
        XCTAssertEqual(widget.cards[0].alias, "个人")
        XCTAssertEqual(widget.cards[0].value, NumberDisplay.value(12.5, unit: "CNY"))
        XCTAssertEqual(try store.read().accounts.count, 1)
        let persisted = try String(contentsOf: directory.appendingPathComponent("monitor.json"))
        XCTAssertFalse(persisted.contains("apiKey"))
        XCTAssertFalse(persisted.contains("secret"))
    }
}
