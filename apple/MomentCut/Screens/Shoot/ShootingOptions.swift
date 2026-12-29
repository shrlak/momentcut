import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 촬영 옵션 over the camera. The same options, in the same order, as 설정 › 촬영.
struct ShootingOptionsSheet: View {
    let model: ShootModel
    @State private var height: CGFloat = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                ShootingOptions(model: model).padding(.horizontal, Tokens.Space.xl).padding(.vertical, Tokens.Space.m)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
                .scrollBounceBehavior(.basedOnSize)
                .sheetBar(L("촬영 옵션")) { dismiss() }
        }
        .modifier(SheetSize(width: 520, height: 640))
        #if os(iOS)
        .presentationDetents(height > 0 ? [.height(height + 72), .large] : [.large])
        #endif
    }
}

struct ShootingOptions: View {
    let model: ShootModel
    @Environment(AppModel.self) private var app

    var body: some View {
        let settings = app.settings, camera = model.camera
        VStack(alignment: .leading, spacing: Tokens.Space.xl) {
            OptionGroup(OptionSwitch.Group.shutter.title) {
                Line(name: L("타이머")) {
                    Segments(L("타이머"), Preferences.timers.map { ($0, SettingsModel.timerText($0)) }, value: Binding(get: { camera.timer }, set: { camera.choose(timer: $0) }))
                }
                if camera.handsFree.hasHand { OptionToggle(.handShutter) }
                if camera.handsFree.hasVoice { OptionToggle(.voiceShutter) }
            }
            OptionGroup(OptionSwitch.Group.picture.title) {
                Line(name: L("필터")) {
                    ValueMenu(text: L(camera.filter.name)) {
                        Picker(L("필터"), selection: Binding(get: { camera.filter.id }, set: { id in camera.filters.first { $0.id == id }.map(camera.choose(_:)) })) {
                            ForEach(camera.filters, id: \.id) { Text(L($0.name)).tag($0.id) }
                        }
                        .pickerStyle(.inline)
                    }
                }
                OptionToggle(.mirror)
                OptionToggle(.faceGuide)
            }
            OptionGroup(OptionSwitch.Group.fun.title) {
                Line(name: L("포즈")) {
                    Segments(L("포즈"), Preferences.PoseHelp.allCases.map { ($0, SettingsModel.name($0)) }, value: Binding(get: { model.poses.help }, set: { model.poses.help = $0 }))
                }
                OptionToggle(.motion)
                OptionToggle(.pet)
                if settings.isOn(.pet) { petSound }
            }
        }
        .animation(Tokens.Motion.spring, value: settings.isOn(.pet))
    }

    private var petSound: some View {
        Line(name: L("부르는 소리"), note: model.pets.timing) {
            HStack(spacing: Tokens.Space.m) {
                ValueMenu(text: PetModel.name(model.pets.sound)) {
                    ForEach(PetSound.allCases, id: \.self) { sound in Button(PetModel.name(sound)) { model.pets.choose(sound) } }
                }
                Button(L("들어 보기"), systemImage: "speaker.wave.2") { model.pets.test() }.labelStyle(.iconOnly).buttonStyle(.quiet)
            }
        }
    }
}

/// A group of options: a small name, then the lines. Space keeps the groups apart.
struct OptionGroup<Lines: View>: View {
    let name: String
    let lines: Lines
    @Environment(\.place) private var place
    init(_ name: String, @ViewBuilder lines: () -> Lines) { self.name = name; self.lines = lines() }

    var body: some View {
        VStack(alignment: .leading, spacing: place == .mac ? Tokens.Space.xs : Tokens.Space.s) {
            Text(name).type(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityAddTraits(.isHeader)
            lines
        }
    }
}

/// An option that is on or off, with its name from the model.
struct OptionToggle: View {
    let option: OptionSwitch
    var showsNote = false
    @Environment(AppModel.self) private var app
    init(_ option: OptionSwitch, showsNote: Bool = false) { self.option = option; self.showsNote = showsNote }

    var body: some View {
        let settings = app.settings
        Line(name: option.name, note: showsNote && !option.note.isEmpty ? option.note : nil) {
            Toggle(option.name, isOn: Binding(get: { settings.isOn(option) }, set: { settings.set(option, $0) })).labelsHidden().toggleStyle(.switch).accessibilityHint(option.note)
        }
    }
}
