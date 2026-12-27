import CheckTokenCore
import Foundation
import SwiftUI
import WidgetKit

@main
enum CheckTokenEntry {
    @MainActor
    static func main() async {
        if CommandLine.arguments.contains("--refresh-agent") {
            await RefreshAgent.run()
        } else {
            CheckTokenApp.main()
        }
    }
}

struct CheckTokenApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .frame(minWidth: 760, minHeight: 560)
                .task {
                    if !model.document.settings.automaticEnabled || model.document.settings.backgroundEnabled {
                        model.reload()
                    } else {
                        await model.refreshAll()
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Button("刷新所有平台") {
                    Task { await model.refreshAll(force: true) }
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }
    }
}

enum RefreshAgent {
    static func run() async {
        guard let store = try? LocalStore() else { return }
        let coordinator = RefreshCoordinator(store: store)
        var nextRefresh = Date.distantPast
        while !Task.isCancelled {
            let settings: RefreshSettings
            do {
                settings = try store.read().settings
            } catch {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                continue
            }
            guard settings.automaticEnabled, settings.backgroundEnabled else { return }
            if settings.intervalMinutes > 0 && Date() >= nextRefresh {
                await coordinator.refreshAll()
                WidgetCenter.shared.reloadAllTimelines()
                nextRefresh = Date().addingTimeInterval(TimeInterval(settings.intervalMinutes * 60))
            }
            try? await Task.sleep(nanoseconds: 30_000_000_000)
        }
    }
}
