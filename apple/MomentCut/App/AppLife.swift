import MomentFeatures
import SwiftUI

/// Leaving the app: photos that are not finished are written down first.
#if os(macOS)
@MainActor final class AppLife: NSObject, NSApplicationDelegate {
    static var app: AppModel?

    static func goToBack(_ app: AppModel) { Task { await app.wentToBack() } }

    /// Asks when photos would be lost, and for the PIN in event mode.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let app = Self.app else { return .terminateNow }
        Task { sender.reply(toApplicationShouldTerminate: await app.mayQuit()) }
        return .terminateLater
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
#else
@MainActor enum AppLife {
    /// The system gives the app some seconds to finish writing.
    static func goToBack(_ app: AppModel) {
        var id = UIBackgroundTaskIdentifier.invalid
        let end = { if id != .invalid { UIApplication.shared.endBackgroundTask(id); id = .invalid } }
        id = UIApplication.shared.beginBackgroundTask(expirationHandler: end)
        Task { await app.wentToBack(); end() }
    }
}
#endif
