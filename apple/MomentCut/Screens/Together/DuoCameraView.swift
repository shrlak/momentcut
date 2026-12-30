import MomentFeatures
import MomentPlatform
import MomentServices
import PhotosUI
import SwiftUI

/// The camera while a friend is in the picture. `CameraView` shows it inside its black page and keeps its toolbar.
struct DuoCameraView: View {
    let shoot: ShootModel
    let camera: CameraModel
    let model: DuoModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        Arranged(width: nil) { phone } wide: { wide }
            .toolbar { FilmBarName(heading) }
    }

    private var heading: String { model.isConnected ? L("친구와 찍는 중") : model.role == nil ? L("연결이 끊겼어요") : L("친구를 기다려요") }

    private var phone: some View {
        VStack(spacing: 0) {
            count.frame(maxHeight: 110)
            stage
            VStack(spacing: 18) { choices }.frame(maxWidth: 520).padding(.top, Tokens.Space.xl)
            Spacer(minLength: Tokens.Space.m)
            controls.frame(maxWidth: 520)
        }
        .padding(.horizontal, place.margin)
        .padding(.bottom, place == .phone ? Tokens.Space.l : 40)
    }

    private var wide: some View {
        HStack(alignment: .center, spacing: Tokens.Space.xl) {
            stage.frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: 18) {
                choices
                count.frame(maxHeight: .infinity)
                controls
            }
            .frame(width: 248)
        }
        .padding(.leading, 20).padding(.trailing, place.margin)
        .padding(.top, Tokens.Space.s)
        .padding(.bottom, 40)
    }

    private var stage: some View {
        DuoStageView(model: model, stage: (camera.device as? LiveCamera)?.stage, flashes: camera.flashes + model.flashes)
            .overlay {
                if model.role == .host, !model.isConnected {
                    Button(L("코드 보기")) { app.open(AppSheet.duo) }.buttonStyle(.floating)
                }
            }
    }

    // MARK: count

    /// The host sees the own count, the friend the one that comes from the host.
    private var number: String { model.role == .guest ? model.count : camera.count.map { "\($0)" } ?? "" }
    private var line: String {
        if model.role == .guest { return model.isManual ? model.countText : model.labelText }
        if !model.isConnected { return model.status }
        return camera.isShooting || camera.taken > 0 ? camera.prompt ?? camera.label : L("끌어서 서로의 자리를 옮겨요")
    }
    private var count: some View {
        ZStack {
            if number.isEmpty {
                Text(line).type(.body).foregroundStyle(Tokens.Colors.filmInk2).multilineTextAlignment(.center)
            } else {
                Text(verbatim: number)
                    .font(.custom(Tokens.Fonts.family, fixedSize: 120).weight(.bold)).monospacedDigit()
                    .minimumScaleFactor(0.3).lineLimit(1)
                    .contentTransition(.numericText(countsDown: true))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Tokens.Motion.spring, value: number)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    // MARK: one picture out of two

    @ViewBuilder private var choices: some View {
        let mode = model.shownArrangement.mode
        if model.role != .guest {
            Segments(L("배경"), DuoMode.allCases.map { ($0, $0.name) }, value: Binding(get: { mode }, set: { model.choose($0) }), full: true).disabled(!model.canChooseBackground)
        }
        Group {
            switch mode {
            case .one where model.role != .guest: DuoBackgrounds(model: model)
            case .one: note(L("배경은 친구가 골라요"))
            case .blend: note(L("두 방의 배경이 가운데에서 이어져요"))
            case .split: note(L("각자의 배경 그대로 찍어요"))
            }
        }
        .animation(Tokens.Motion.fade, value: mode)
        if model.friendSeesHalves { note(L("친구 화면에는 나란히 보여요. 사진은 여기 보이는 그대로 가요.")) }
    }
    private func note(_ text: String) -> some View {
        Text(text).type(.label).foregroundStyle(Tokens.Colors.filmInk.opacity(0.7)).multilineTextAlignment(.center)
    }

    private var controls: some View {
        HStack {
            Menu {
                Picker(L("타이머"), selection: Binding(get: { camera.timer }, set: { camera.choose(timer: $0) })) {
                    ForEach(Preferences.timers, id: \.self) { Text(SettingsModel.timerText($0)).tag($0) }
                }
                .pickerStyle(.inline)
            } label: { Text(SettingsModel.timerText(camera.timer)) }
                .menuStyle(.button).buttonStyle(.floating).fixedSize()
                .disabled(camera.isShooting || model.role == .guest)
                .accessibilityLabel(L("타이머"))
                .frame(maxWidth: .infinity)
            ShutterButton(camera: camera)
            Group {
                if camera.canChoose, model.role != .guest {
                    Button(L("고르기")) { camera.chooseNow() }.buttonStyle(.floating)
                } else {
                    Button(L("자리 바꾸기"), systemImage: "arrow.left.arrow.right") { model.swap() }
                        .labelStyle(.iconOnly).buttonStyle(.floating).disabled(!model.canSwap)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// The question when the friend is gone. It stands outside the dark camera, so that its buttons have the colours of every other question.
struct DuoLoss: ViewModifier {
    let camera: CameraModel
    let model: DuoModel
    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        content
            .alert(L("친구와 연결이 끊겼어요"), isPresented: Binding(get: { model.lostAs != nil }, set: { if !$0 { model.forgetLoss() } }), presenting: model.lostAs) { role in
                Button(L("다시 연결하기")) { connectAgain(as: role) }
                if camera.canChoose {
                    Button(L("찍은 사진으로 꾸미기")) { model.forgetLoss(); camera.chooseNow() }
                }
                Button(L("혼자 찍기"), role: .cancel) { model.forgetLoss() }
            } message: { Text(lossText($0)) }
    }

    /// A closed room gets a new code, so the host has to send a new link.
    private func lossText(_ role: DuoModel.Role) -> String {
        let kept = camera.taken > 0 ? L("찍은 사진은 그대로 있어요.") + " " : ""
        return kept + (role == .guest ? L("친구의 방이 열려 있으면 다시 들어가요.") : L("새 링크를 보내면 다시 이어져요."))
    }
    private func connectAgain(as role: DuoModel.Role) {
        guard role == .guest else { Task { await app.open(TogetherCard.duo) }; return }
        app.open(AppSheet.duo)
        Task { await model.join() }
    }
}

/// The backgrounds of the app and an own photo.
struct DuoBackgrounds: View {
    let model: DuoModel
    @State private var item: PhotosPickerItem?
    @Environment(\.place) private var place

    var body: some View {
        Group {
            if place == .phone {
                ScrollView(.horizontal) { HStack(spacing: 6) { all(width: 58, height: 44) } }.scrollIndicators(.never).scrollClipDisabled()
            } else {
                LazyVGrid(columns: [GridItem(.fixed(90), spacing: 8), GridItem(.fixed(90))], spacing: 8) { all(width: 86, height: 60) }
            }
        }
        .disabled(!model.canChooseBackground)
        .sensoryFeedback(.selection, trigger: model.arrangement.background)
        .onChange(of: item) {
            guard let item else { return }
            self.item = nil
            Task { if let data = try? await item.loadTransferable(type: Data.self), let photo = Picture(data: data, side: 1600) { model.choose(photo: photo) } }
        }
    }

    @ViewBuilder private func all(width: CGFloat, height: CGFloat) -> some View {
        ForEach(LiveStage.scenes, id: \.self) { id in
            let isChosen = model.arrangement.background == .scene(id)
            Button { model.choose(.scene(id)) } label: {
                BundlePicture(name: "backdrop-" + id).modifier(Tile(width: width, height: height, isChosen: isChosen))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Self.name(id))
            .accessibilityAddTraits(isChosen ? .isSelected : [])
        }
        PhotosPicker(selection: $item, matching: .images) {
            ZStack {
                Tokens.Colors.filmCell
                if model.arrangement.background == .photo, let photo = model.stagePhoto { PhotoView(image: photo) } else { Image(systemName: "photo.badge.plus") }
            }
            .modifier(Tile(width: width, height: height, isChosen: model.arrangement.background == .photo))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("내 사진을 배경으로"))
    }

    private struct Tile: ViewModifier {
        let width: CGFloat, height: CGFloat, isChosen: Bool
        func body(content: Content) -> some View {
            content.frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
                .padding(2)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(isChosen ? Tokens.Colors.filmAccent : .clear, lineWidth: 2))
                .contentShape(Rectangle())
        }
    }

    private static func name(_ id: String) -> String {
        switch id {
        case "sunset": L("노을")
        case "studio": L("스튜디오")
        case "room": L("방")
        case "sea": L("바다")
        case "blossom": L("벚꽃")
        case "forest": L("숲")
        case "night": L("밤")
        default: L("눈")
        }
    }
}
