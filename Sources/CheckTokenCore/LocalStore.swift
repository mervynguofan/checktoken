import Darwin
import Foundation

public final class LocalStore: @unchecked Sendable {
    /// 小组件扩展自身的容器目录。
    /// 未使用 Team ID 证书签名时，macOS 不会把 App Group 权限授予小组件扩展，
    /// 主程序会额外把展示用快照写入这里，扩展读取时自动回退。
    public static var widgetContainerDirectory: URL? {
        #if os(macOS)
        // 小组件进程被沙盒重定向了主目录，只能用 applicationSupportDirectory 定位自身容器；
        // 主程序不在沙盒中，需要显式拼出小组件扩展的容器路径，两边才能指向同一处。
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        if bundleID.hasSuffix(".widget") {
            return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
                .appendingPathComponent("CheckToken", isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
            "Library/Containers/com.guofan.checktoken.widget/Data/Library/Application Support/CheckToken",
            isDirectory: true
        )
        #else
        return nil
        #endif
    }

    public static var appGroupID: String {
        #if os(iOS)
        return "group.com.guofan.checktoken"
        #else
        return Bundle.main.object(forInfoDictionaryKey: "CheckTokenAppGroup") as? String ?? "group.com.guofan.checktoken"
        #endif
    }

    public let directory: URL
    private let documentURL: URL
    private let widgetURL: URL
    private let lockURL: URL

    public init(directory: URL? = nil) throws {
        if let directory {
            self.directory = directory
        } else if let shared = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) {
            self.directory = shared.appendingPathComponent("CheckToken", isDirectory: true)
        } else {
            let support = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            self.directory = support.appendingPathComponent("CheckToken", isDirectory: true)
        }
        documentURL = self.directory.appendingPathComponent("monitor.json")
        widgetURL = self.directory.appendingPathComponent("widget.json")
        lockURL = self.directory.appendingPathComponent("monitor.lock")
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }

    public func read() throws -> MonitorDocument {
        try locked {
            try readDocument()
        }
    }

    @discardableResult
    public func update(_ change: (inout MonitorDocument) throws -> Void) throws -> MonitorDocument {
        try locked {
            var document = try readDocument()
            try change(&document)
            let data = try JSONEncoder.storage.encode(document)
            try data.write(to: documentURL, options: .atomic)
            chmod(documentURL.path, S_IRUSR | S_IWUSR)
            try? writeWidgetSnapshot(from: document)
            return document
        }
    }

    public func readWidgetSnapshot() throws -> WidgetSnapshot {
        var lastError: Error?
        for url in widgetSnapshotURLs {
            do {
                let data = try Data(contentsOf: url)
                return try JSONDecoder.storage.decode(WidgetSnapshot.self, from: data)
            } catch {
                lastError = error
            }
        }
        throw lastError ?? CocoaError(.fileNoSuchFile)
    }

    /// 优先读取 App Group 中的快照；读不到时回退到小组件自己的容器
    private var widgetSnapshotURLs: [URL] {
        var urls = [widgetURL]
        if let fallback = Self.widgetContainerDirectory {
            urls.append(fallback.appendingPathComponent("widget.json"))
        }
        return urls
    }

    private func readDocument() throws -> MonitorDocument {
        guard FileManager.default.fileExists(atPath: documentURL.path) else { return MonitorDocument() }
        let data = try Data(contentsOf: documentURL)
        return try JSONDecoder.storage.decode(MonitorDocument.self, from: data)
    }

    private func writeWidgetSnapshot(from document: MonitorDocument) throws {
        let cards = document.accounts.map { account in
            let snapshot = document.snapshots.first { $0.accountID == account.id }
            let metric = snapshot?.metrics.first
            let value: String
            let detail: String
            if let metric, let remaining = metric.remaining {
                value = NumberDisplay.value(remaining, unit: metric.unit)
                detail = metric.label
            } else {
                value = "—"
                detail = snapshot?.errorMessage ?? "平台未提供可显示额度"
            }
            return WidgetCard(
                id: account.id,
                provider: account.provider.displayName,
                alias: account.alias,
                value: value,
                detail: detail,
                resetsAt: metric?.resetsAt,
                fetchedAt: snapshot?.fetchedAt,
                staleAfter: document.settings.automaticEnabled ? snapshot?.fetchedAt?.addingTimeInterval(
                    TimeInterval(max(document.settings.intervalMinutes * 2, 45) * 60)
                ) : nil,
                hasError: snapshot?.errorMessage != nil,
                progress: progressValue(metric)
            )
        }
        let widgetSnapshot = WidgetSnapshot(generatedAt: .now, cards: cards)
        let data = try JSONEncoder.storage.encode(widgetSnapshot)
        try data.write(to: widgetURL, options: .atomic)
        chmod(widgetURL.path, S_IRUSR | S_IWUSR)
        if let fallback = Self.widgetContainerDirectory {
            do {
                try FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
                try data.write(to: fallback.appendingPathComponent("widget.json"), options: .atomic)
                chmod(fallback.appendingPathComponent("widget.json").path, S_IRUSR | S_IWUSR)
            } catch {
                // 小组件容器不可写时忽略：App Group 中的快照仍然有效
            }
        }
    }

    private func progressValue(_ metric: UsageMetric?) -> Double? {
        guard let metric, let remaining = metric.remaining, let total = metric.total, total > 0 else { return nil }
        return min(max(remaining / total, 0), 1)
    }

    private func locked<T>(_ operation: () throws -> T) throws -> T {
        let descriptor = open(lockURL.path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw CocoaError(.fileWriteNoPermission) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else { throw CocoaError(.fileWriteUnknown) }
        defer { flock(descriptor, LOCK_UN) }
        return try operation()
    }
}

public enum NumberDisplay {
    public static func value(_ value: Double, unit: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let isCurrency = unit == "CNY" || unit == "USD"
        formatter.minimumFractionDigits = isCurrency ? 2 : 0
        formatter.maximumFractionDigits = unit == "%" ? 1 : (isCurrency ? 2 : 0)
        let number = formatter.string(from: NSNumber(value: value)) ?? String(value)
        return unit == "%" ? "\(number)%" : "\(number) \(unit)"
    }
}

extension JSONEncoder {
    static var storage: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

extension JSONDecoder {
    static var storage: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
