import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 카메라: the picture, the count above it, the shots below it. Always on black, so that nothing but the picture is bright.
struct CameraView: View {
    let model: ShootModel
    let camera: CameraModel
    @State private var showsOptions = Show.is("camera-options")
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        ZStack {
            Tokens.Colors.film.ignoresSafeArea()
            if hasFailed { problem } else if app.duo.isOnStage { DuoCameraView(shoot: model, camera: camera, model: app.duo) } else { Arranged(width: nil) { phone } wide: { wide } }
        }
        .foregroundStyle(Tokens.Colors.filmInk)
        .toolbar {
            FilmBarButton(title: L("닫기"), symbol: "xmark") { Task { await app.goHome() } }
            if !hasFailed { FilmBarButton(title: L("촬영 옵션"), symbol: "slider.horizontal.3", isAtEnd: true, isEnabled: !camera.isShooting) { showsOptions = true } }
        }
        #if os(iOS)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        // On an iPad the picture would jump when the bar goes away with the first count, so there it is gone from the beginning.
        .statusBarHidden(camera.isShooting || place != .phone)
        #endif
        .environment(\.colorScheme, .dark)
        .modifier(DuoLoss(camera: camera, model: app.duo))
        .sheet(isPresented: $showsOptions) { ShootingOptionsSheet(model: model).environment(app) }
        .onChange(of: showsOptions) { camera.isCovered = showsOptions }
        .task { if camera.state == .off { await camera.open() } }
    }

    private var hasFailed: Bool { if case .failed = camera.state { true } else { false } }

    private var phone: some View {
        VStack(spacing: 0) {
            countdown.frame(maxHeight: 166)
            CameraPicture(camera: camera)
            ShotGrid(places: camera.places, columns: camera.places.count > 8 ? 6 : 4, space: 8).frame(maxWidth: 520).padding(.top, 20)
            Spacer(minLength: Tokens.Space.m)
            controls.frame(maxWidth: 520)
        }
        .padding(.horizontal, place.margin)
        .padding(.bottom, place == .phone ? Tokens.Space.l : 40)
    }

    private var wide: some View {
        HStack(alignment: .center, spacing: 32) {
            CameraPicture(camera: camera).frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: 0) {
                countdown.frame(maxHeight: 170)
                Spacer(minLength: Tokens.Space.m)
                ShotGrid(places: camera.places, columns: camera.places.count > 8 ? 3 : 2, space: 10)
                Spacer(minLength: Tokens.Space.m)
                controls
            }
            .frame(width: 224)
        }
        .padding(.horizontal, place.margin)
        .padding(.top, Tokens.Space.s)
        .padding(.bottom, 40)
    }

    /// The number, or one line that says what comes next.
    private var countdown: some View {
        ZStack {
            if let count = camera.count {
                Text(verbatim: "\(count)")
                    .font(.custom(Tokens.Fonts.family, fixedSize: 180).weight(.bold)).monospacedDigit()
                    .minimumScaleFactor(0.3).lineLimit(1)
                    .contentTransition(.numericText(countsDown: true))
                    .transition(.opacity)
            } else {
                Text((camera.isShooting ? camera.label : camera.taken == 0 && camera.retaking == nil ? camera.hint : camera.label).keepingCounts)
                    .type(.body).foregroundStyle(Tokens.Colors.filmInk2).multilineTextAlignment(.center).padding(.horizontal, place == .phone ? Tokens.Space.l : 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Tokens.Motion.spring, value: camera.count)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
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
                .disabled(camera.isShooting)
                .accessibilityLabel(L("타이머"))
                .frame(maxWidth: .infinity)
            ShutterButton(camera: camera)
            Group {
                if camera.canChoose {
                    Button(L("고르기")) { camera.chooseNow() }.buttonStyle(.floating)
                } else if camera.retaking != nil, !camera.isShooting {
                    Button(L("취소")) { camera.cancelRetake() }.buttonStyle(.floating)
                } else if camera.canFlip {
                    Button(L("카메라 바꾸기"), systemImage: "arrow.triangle.2.circlepath.camera") { Task { await camera.flip() } }
                        .labelStyle(.iconOnly).buttonStyle(.floating).disabled(camera.isShooting)
                } else if camera.showsCameras {
                    Menu {
                        ForEach(camera.cameras) { one in Button(camera.name(one)) { Task { await camera.choose(one) } } }
                    } label: { Image(systemName: "web.camera") }
                        .menuStyle(.button).buttonStyle(.floating).fixedSize().disabled(camera.isShooting).accessibilityLabel(L("카메라 바꾸기"))
                } else { Color.clear.frame(width: 44, height: 44) }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var problem: some View {
        VStack(spacing: Tokens.Space.s) {
            Text(camera.problemTitle).type(.headline).accessibilityAddTraits(.isHeader)
            Text(camera.problemText).type(.body).foregroundStyle(Tokens.Colors.filmInk2).multilineTextAlignment(.center).frame(maxWidth: 320)
            Button(camera.problemAction) { Task { await camera.solveProblem() } }.buttonStyle(.main).fixedSize().padding(.top, Tokens.Space.l)
            Button(L("카메라 없이 해 보기")) { Task { await camera.openDemo() } }.buttonStyle(.quiet)
        }
        .padding(place.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The running picture, 4:3, with what lies on it.
struct CameraPicture: View {
    let camera: CameraModel
    @State private var flash = 0.0
    @State private var filterName: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        FeedView(camera.device.feed)
            .background(Tokens.Colors.filmCell)
            .overlay { if camera.showsFaceGuide { Guide() } }
            .overlay { Color.white.opacity(flash) }
            .overlay(alignment: .bottom) { VStack(spacing: Tokens.Space.s) { sign; pose }.padding(Tokens.Space.l) }
            .overlay { if let text = camera.prompt { chip(Text(text)) } }
            .overlay(alignment: .top) { if let filterName { chip(Text(filterName)).padding(Tokens.Space.l).transition(.opacity) } }
            .overlay { if camera.state == .opening { ProgressView().controlSize(.large) } }
            .aspectRatio(4 / 3, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture))
            .contentShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture))
            .onTapGesture { camera.tapPicture() }
            .gesture(DragGesture(minimumDistance: 30).onEnded { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height), !camera.isShooting else { return }
                camera.moveFilter(drag.translation.width < 0 ? 1 : -1)
            })
            .onChange(of: camera.filter.id) { withAnimation(Tokens.Motion.fade) { filterName = L(camera.filter.name) } }
            .task(id: filterName) {
                guard filterName != nil, (try? await Task.sleep(for: .seconds(1.2))) != nil else { return }
                withAnimation(Tokens.Motion.fade) { filterName = nil }
            }
            .onChange(of: camera.flashes) {
                guard !reduceMotion else { return }
                flash = 1
                withAnimation(.easeOut(duration: 0.45)) { flash = 0 }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(L("카메라 화면"))
            .accessibilityAdjustableAction { camera.moveFilter($0 == .increment ? 1 : -1) }
            .accessibilityValue(L(camera.filter.name))
    }

    @ViewBuilder private var sign: some View {
        switch camera.handsFree.hint {
        case .none: EmptyView()
        case .waiting(let text), .done(let text): chip(Text(text))
        case .holding(let text, let progress):
            HStack(spacing: Tokens.Space.s) {
                Circle().trim(from: 0, to: progress).stroke(Tokens.Colors.filmAccent, style: .init(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: 18, height: 18)
                Text(text)
            }
            .modifier(Chip())
        }
    }
    @ViewBuilder private var pose: some View {
        if let card = camera.pose {
            HStack(spacing: Tokens.Space.m) {
                if let figure = card.item.figure { PoseFigure(id: figure).frame(width: 52, height: 52) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.item.name).type(.headline)
                    if !card.item.text.isEmpty { Text(card.item.text).type(.small).foregroundStyle(Tokens.Colors.filmInk2) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 20))
            .accessibilityElement().accessibilityLabel(card.spoken)
            .transition(.opacity)
        }
    }
    private func chip(_ text: Text) -> some View { text.modifier(Chip()) }

    private struct Chip: ViewModifier {
        func body(content: Content) -> some View {
            content.type(.label).foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 9).background(.black.opacity(0.55), in: Capsule())
        }
    }
    /// Thirds, to place faces.
    private struct Guide: View {
        var body: some View {
            GeometryReader { s in
                Path { p in
                    for i in 1...2 {
                        let x = s.size.width * Double(i) / 3, y = s.size.height * Double(i) / 3
                        p.move(to: .init(x: x, y: 0)); p.addLine(to: .init(x: x, y: s.size.height))
                        p.move(to: .init(x: 0, y: y)); p.addLine(to: .init(x: s.size.width, y: y))
                    }
                }
                .stroke(.white.opacity(0.45), lineWidth: 1)
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// The drawing of a pose.
struct PoseFigure: View {
    let id: String
    @State private var image: CGImage?
    var body: some View {
        ZStack { if let image { Image(decorative: image, scale: 1).resizable().scaledToFit() } }
            .task(id: id) { image = await DrawingRoom.shared.figure(id, size: 160) }
    }
}

struct ShutterButton: View {
    let camera: CameraModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button { camera.press() } label: {
            ZStack {
                Circle().stroke(.white, lineWidth: 4).frame(width: 80, height: 80)
                RoundedRectangle(cornerRadius: camera.shutter == .stop ? 8 : 33)
                    .fill(camera.shutter == .stop ? Tokens.Colors.filmAccent : .white)
                    .frame(width: camera.shutter == .stop ? 30 : 66, height: camera.shutter == .stop ? 30 : 66)
            }
            .contentShape(Circle())
        }
        .buttonStyle(Press())
        .disabled(camera.shutter == .disabled)
        .opacity(camera.shutter == .disabled ? 0.35 : 1)
        .animation(reduceMotion ? nil : Tokens.Motion.spring, value: camera.shutter)
        .accessibilityLabel(camera.shutterName)
    }
    private struct Press: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.scaleEffect(configuration.isPressed ? 0.94 : 1).animation(Tokens.Motion.press, value: configuration.isPressed)
        }
    }
}

/// The taken photos and the places still to fill.
struct ShotGrid: View {
    let places: [CameraModel.Place]
    let columns: Int
    let space: CGFloat

    var body: some View {
        Grid(horizontalSpacing: space, verticalSpacing: space) {
            ForEach(Array(stride(from: 0, to: places.count, by: columns)), id: \.self) { row in
                GridRow { ForEach(places[row..<min(row + columns, places.count)]) { place in cell(place) } }
            }
        }
        .animation(Tokens.Motion.spring, value: places.count { $0.shot != nil })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("{0}장 중 {1}장을 찍었어요", places.count, places.count { $0.shot != nil }))
    }

    private func cell(_ place: CameraModel.Place) -> some View {
        RoundedRectangle(cornerRadius: Tokens.Radius.cell)
            .fill(Tokens.Colors.filmCell)
            .overlay { if let shot = place.shot { PhotoView(image: shot.image).transition(.opacity) } }
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.cell).strokeBorder(place.isNext || place.isRetaken ? Tokens.Colors.filmAccent : .clear, lineWidth: 2))
            .aspectRatio(4 / 3, contentMode: .fit)
    }
}

/// A photo that fills its place.
struct PhotoView: View {
    let image: any CanvasImage
    var body: some View {
        GeometryReader { space in
            if let picture = image as? Picture {
                Image(decorative: picture.cgImage, scale: 1).resizable().interpolation(.medium).scaledToFill().frame(width: space.size.width, height: space.size.height).clipped()
            }
        }
    }
}
