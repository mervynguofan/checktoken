import Foundation
import Sparkle

@MainActor
final class UpdateController {
    private let controller: SPUStandardUpdaterController?

    var isConfigured: Bool { controller != nil }

    init() {
        let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String
        let publicKey = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String
        if let feed, feed.hasPrefix("https://"), let publicKey, !publicKey.isEmpty {
            controller = SPUStandardUpdaterController(
                startingUpdater: true,
                updaterDelegate: nil,
                userDriverDelegate: nil
            )
        } else {
            controller = nil
        }
    }

    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }
}
