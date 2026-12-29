import MomentPlatform
import SwiftUI

@main
struct MomentCutApp: App {
    init() {
        AppFonts.register()
        DrawingRoom.prepare()
    }

    var body: some Scene {
        WindowGroup {
            PartsOverview().modifier(PlaceReader())
        }
    }
}
