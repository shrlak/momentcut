import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI
import UniformTypeIdentifiers

/// 프레임 스튜디오: the frame large, five tools and one place for their controls. The tools are the system's tabs (a list at the side on the Mac).
struct StudioView: View {
    @Bindable var model: StudioModel
    @State private var renames = false
    @State private var newName = ""
    @State private var picksFile = false
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        tools
            .sheet(isPresented: $model.showsLayers) { StudioLayersSheet(model: model) }
            .modifier(StudioLeaving(model: model))
            .alert(L("프레임 이름"), isPresented: $renames) {
                TextField(model.suggestedName, text: $newName)
                Button(L("취소"), role: .cancel) {}
                Button(L("바꾸기")) { model.rename(newName) }
            }
            .onChange(of: renames) { app.isTyping = renames }
            .fileImporter(isPresented: $picksFile, allowedContentTypes: [.image, .json]) { result in
                if case .success(let url) = result { Task { if let data = await readChosenFile(url) { await model.importFile(name: url.lastPathComponent, data: data) } } }
            }
            .task(id: ObjectIdentifier(model)) {
                await model.start()
                if Show.is("studio-layers") { try? await Task.sleep(for: .seconds(0.8)); model.showsLayers = true }
            }
    }

    #if os(macOS)
    private var tools: some View {
        // The tools are the list at the side of the window (SideBar).
        NavigationStack { page }
    }
    #else
    private var tools: some View {
        TabView(selection: Binding(get: { model.tool }, set: { model.show($0) })) {
            ForEach(StudioModel.Tool.allCases) { tool in
                Tab(value: tool) { NavigationStack { page } } label: {
                    Label { Text(tool.name) } icon: { Image(systemName: tool.symbol).environment(\.symbolVariants, .none) }
                }
            }
        }
        .tabViewStyle(.tabBarOnly)
    }
    #endif

    private var page: some View {
        StudioPage(model: model)
            .background(Tokens.Colors.paper)
            .toolbarTitleDisplayMode(.inline)
            .toolbar { bar }
    }

    // MARK: the bar

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        BarStart {
            Button(L("닫기"), systemImage: "xmark") { Task { await app.closeCover() } }.labelStyle(.iconOnly)
        }
        BarGap()
        BarStart { steps }
        BarEnd {
            // With very large text the bar has no room for it, and 저장 must stay.
            if !size.isAccessibilitySize { layers.labelStyle(.iconOnly) }
            Menu(L("더 보기"), systemImage: "ellipsis") {
                if size.isAccessibilitySize { layers }
                StudioMenu(model: model, rename: { newName = model.name; renames = true }, pickFile: { picksFile = true })
            }
        }
        ToolbarItem(placement: saving) {
            BarMain(L("저장")) { Task { await model.save() } }
                .disabled(model.isSaving)
                .help(model.statusText)
                .accessibilityHint(model.statusText)
        }
    }
    private var layers: some View { Button(L("레이어"), systemImage: "square.3.layers.3d") { model.showsLayers = true } }
    private var saving: ToolbarItemPlacement {
        #if os(macOS)
        .automatic
        #else
        .confirmationAction
        #endif
    }
    @ViewBuilder private var steps: some View {
        Button(L("되돌리기"), systemImage: "arrow.uturn.backward") { model.undo() }.labelStyle(.iconOnly).disabled(!model.canUndo)
        Button(L("다시 하기"), systemImage: "arrow.uturn.forward") { model.redo() }.labelStyle(.iconOnly).disabled(!model.canRedo)
    }
}

extension StudioModel.Tool {
    var symbol: String {
        switch self {
        case .background: "paintpalette"
        case .slots: "square.grid.2x2"
        case .text: "textformat"
        case .sticker: "face.smiling"
        case .picture: "photo"
        }
    }
}

/// The frame and the controls of the open tool.
private struct StudioPage: View {
    let model: StudioModel
    @ScaledMetric private var tray = 226.0
    /// The controls are folded away and the frame has the whole page.
    @State private var isFolded = false
    @Environment(\.place) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Arranged { phone } wide: { wide }
    }

    private var phone: some View {
        VStack(spacing: Tokens.Space.l) {
            StudioPreview(model: model).padding(.top, Tokens.Space.l).padding(.bottom, Tokens.Space.s)
            if place != .phone { HStack(spacing: Tokens.Space.l) { shapes; photos } }
            VStack(spacing: Tokens.Space.s) {
                handle
                if !isFolded {
                    ScrollView {
                        StudioTools(model: model).padding(.horizontal, place.margin).frame(maxWidth: .infinity, minHeight: tray, alignment: .bottom)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                    .frame(height: tray)
                    .transition(.opacity)
                }
            }
            .padding(.bottom, Tokens.Space.s)
        }
        .animation(reduceMotion ? Tokens.Motion.fade : Tokens.Motion.spring, value: isFolded)
        // Another tool was chosen to be used.
        .onChange(of: model.tool) { isFolded = false }
    }

    /// Pulled down or tapped, the controls fold; pulled up or tapped again, they come back.
    private var handle: some View {
        Capsule().fill(Tokens.Colors.line).frame(width: 36, height: 5)
            .frame(maxWidth: .infinity).frame(height: 13)
            .contentShape(Rectangle().inset(by: -14))
            .onTapGesture { isFolded.toggle() }
            .gesture(DragGesture(minimumDistance: 8).onEnded { move in
                if abs(move.translation.height) > 16 { isFolded = move.translation.height > 0 }
            })
            .accessibilityElement()
            .accessibilityLabel(L("도구 접기·펴기"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { isFolded.toggle() }
    }

    private var wide: some View {
        Stage {
            VStack(alignment: .leading, spacing: Tokens.Space.s) {
                Title(model.tool.name).animation(Tokens.Motion.fade, value: model.tool)
                Spacer(minLength: 0)
                HStack(spacing: Tokens.Space.l) { shapes; photos }
            }
        } middle: {
            StudioPreview(model: model).frame(maxWidth: DrawingRoom.ratio(model.cfg) > 0.5 ? .infinity : 270)
        } trail: {
            ScrollView { StudioTools(model: model) }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.never)
        }
    }

    @ViewBuilder private var shapes: some View {
        ValueMenu(text: HomeModel.name(count: model.shape.count)) { StudioCountPicker(model: model) }
        if StudioShapePicker.shapes(of: model).count > 1 { ValueMenu(text: model.shape.name) { StudioShapePicker(model: model) } }
    }
    @ViewBuilder private var photos: some View {
        if model.hasOwnPhotos {
            Button(model.photos == .own ? L("샘플 사진으로 보기") : L("내 사진으로 보기")) { model.photos = model.photos == .own ? .sample : .own }.buttonStyle(.quiet)
        }
    }
}

struct StudioCountPicker: View {
    let model: StudioModel
    var body: some View {
        Picker(L("사진 수"), selection: Binding(get: { model.shape.count }, set: { model.show(count: $0) })) {
            ForEach(FrameShape.counts, id: \.self) { Text(HomeModel.name(count: $0)).tag($0) }
        }
        .pickerStyle(.inline)
    }
}

struct StudioShapePicker: View {
    let model: StudioModel
    static func shapes(of model: StudioModel) -> [FrameShape] { FrameShape.all.filter { $0.count == model.shape.count } }
    var body: some View {
        Picker(L("모양"), selection: Binding(get: { model.shape.id }, set: { model.show(FrameShape.of($0)) })) {
            ForEach(Self.shapes(of: model)) { Text($0.name).tag($0.id) }
        }
        .pickerStyle(.inline)
    }
}

/// 더 보기: what is done with the whole frame.
private struct StudioMenu: View {
    let model: StudioModel
    let rename: () -> Void
    let pickFile: () -> Void
    @Environment(\.place) private var place

    var body: some View {
        Section(model.statusText) {
            Button(L("이 프레임으로 찍기"), systemImage: "camera") { Task { await model.shoot() } }
            if model.canUseOnPhotos { Button(L("사진에 적용"), systemImage: "photo.badge.checkmark") { Task { await model.useOnPhotos() } } }
            Button(L("이름 바꾸기"), systemImage: "character.cursor.ibeam", action: rename)
            if model.canSaveAsNew { Button(L("새 프레임으로 저장"), systemImage: "plus.square.on.square") { Task { await model.saveAsNew() } } }
            Button(L("마켓에 올리기"), systemImage: "storefront") { Task { await model.upload() } }
        }
        Section {
            Button(L("파일로 저장"), systemImage: "square.and.arrow.down") { Task { await model.exportPNG() } }
            Button(L("사진이 든 그림으로 저장"), systemImage: "photo") { Task { await model.exportPNG(preview: true) } }
        }
        Section { view }
        Section { another }
    }

    @ViewBuilder private var view: some View {
        if place == .phone {
            Menu(HomeModel.name(count: model.shape.count) + " · " + model.shape.name) {
                StudioCountPicker(model: model)
                if StudioShapePicker.shapes(of: model).count > 1 { StudioShapePicker(model: model) }
            }
            if model.hasOwnPhotos { Toggle(L("내 사진으로 보기"), isOn: Binding(get: { model.photos == .own }, set: { model.photos = $0 ? .own : .sample })) }
        }
        Menu(L("확대")) {
            Button(L("크게"), systemImage: "plus.magnifyingglass") { model.zoomIn() }.disabled(!model.canZoomIn)
            Button(L("작게"), systemImage: "minus.magnifyingglass") { model.zoomOut() }.disabled(!model.canZoomOut)
            Button(L("화면에 맞추기")) { model.zoomToFit() }
            Button(L("실제 크기")) { model.zoomToReal() }
        }
    }
    @ViewBuilder private var another: some View {
        Menu(L("새로 만들기")) {
            Button(L("빈 프레임")) { Task { await model.startNew() } }
            ForEach(model.themes) { theme in Button(StudioModel.name(theme.name)) { Task { await model.startNew(from: theme) } } }
        }
        if !model.saved.isEmpty {
            Menu(L("내 프레임") + " " + model.savedText) {
                ForEach(model.saved) { frame in Button(frame.name) { Task { await model.open(frame) } } }
            }
        }
        Button(L("파일이나 그림 불러오기"), systemImage: "square.and.arrow.up", action: pickFile)
    }
}

/// Asked before unsaved work is left: from below on iPhone, in the middle elsewhere.
private struct StudioLeaving: ViewModifier {
    let model: StudioModel
    @Environment(\.place) private var place

    func body(content: Content) -> some View {
        if place == .phone {
            content.confirmationDialog(title, isPresented: isAsking, titleVisibility: .visible, presenting: model.leaving) { answers($0) } message: { message($0) }
        } else {
            content.alert(title, isPresented: isAsking, presenting: model.leaving) { answers($0) } message: { message($0) }
        }
    }

    private var title: String { model.leaving?.title ?? "" }
    /// Closed without a button: stay. The answer of a button comes first.
    private var isAsking: Binding<Bool> {
        Binding(get: { model.leaving != nil }, set: { if !$0 { Task { @MainActor in model.answer(.stay) } } })
    }
    @ViewBuilder private func answers(_ question: StudioModel.LeaveQuestion) -> some View {
        Button(question.save) { model.answer(.save) }
        Button(question.leave) { model.answer(.leave) }
        Button(question.stay, role: .cancel) { model.answer(.stay) }
    }
    private func message(_ question: StudioModel.LeaveQuestion) -> some View { Text(question.message) }
}
