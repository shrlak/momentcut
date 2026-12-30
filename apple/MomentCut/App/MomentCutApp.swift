import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

@main
struct MomentCutApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppLife.self) private var life
    #endif
    @State private var app: AppModel

    init() {
        AppFonts.register()
        #if os(iOS)
        Self.dressBars()
        #endif
        DrawingRoom.prepare(samples: Samples.couple)
        let app = AppModel(devices: .live, makers: .live)
        _app = State(initialValue: app)
        ReminderTaps.shared.listen(for: app)
        #if os(macOS)
        AppLife.app = app
        #endif
    }

    #if os(iOS)
    /// The system draws these texts itself and has to be told the typeface.
    @MainActor private static func dressBars() {
        func font(_ size: CGFloat, _ weight: UIFont.Weight, _ style: UIFont.TextStyle) -> UIFont {
            let face = UIFontDescriptor(fontAttributes: [.family: Tokens.Fonts.family, .traits: [UIFontDescriptor.TraitKey.weight: weight]])
            return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: face, size: size))
        }
        let words = font(15, .medium, .callout)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: words, .foregroundColor: UIColor(Tokens.Colors.ink2)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: words, .foregroundColor: UIColor(Tokens.Colors.ink)], for: .selected)
        UINavigationBar.appearance().titleTextAttributes = [.font: font(17, .semibold, .headline)]
    }
    #endif

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ShowRoom.wanted != nil { ShowRoom() } else { RootView(app: app) }
            #else
            RootView(app: app)
            #endif
        }
        .commands { AppCommands(app: app) }
        #if os(macOS)
        .defaultSize(width: 1280, height: 832)
        .windowToolbarStyle(.unified(showsTitle: false))
        #endif
    }
}

/// The menu bar of a Mac and of an iPad with a keyboard. What a key does is decided by the app model, the menus only show it.
struct AppCommands: Commands {
    let app: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .appSettings) { key(L("설정"), ",", .settings) }
        CommandGroup(replacing: .undoRedo) {
            key(L("되돌리기"), "z", .undo)
            Button(L("다시 하기")) { app.perform(.redo) }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!app.keys.allows(.redo))
        }
        CommandGroup(replacing: .saveItem) { key(L("저장"), "s", .save) }
        CommandGroup(replacing: .printItem) { key(L("인쇄"), "p", .print) }
        CommandGroup(before: .toolbar) {
            ForEach(Array(AppSection.allCases.enumerated()), id: \.element) { index, section in
                key(section.title, KeyEquivalent(Character("\(index + 1)")), .section(section))
            }
            Divider()
            key(L("확대"), "+", .zoomIn)
            key(L("축소"), "-", .zoomOut)
            key(L("화면에 맞추기"), "0", .zoomToFit)
            Divider()
            layer(L("한 층 앞으로"), .upArrow, .layerUp)
            layer(L("한 층 뒤로"), .downArrow, .layerDown)
            Divider()
        }
    }
    private func layer(_ name: String, _ key: KeyEquivalent, _ command: KeyCommand) -> some View {
        Button(name) { app.perform(command) }.keyboardShortcut(key, modifiers: .option).disabled(!app.keys.allows(command))
    }

    private func key(_ name: String, _ key: KeyEquivalent, _ command: KeyCommand) -> some View {
        Button(name) { app.perform(command) }.keyboardShortcut(key, modifiers: .command).disabled(!app.keys.allows(command))
    }
}
