import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI
import UniformTypeIdentifiers

/// 행사 프레임: a frame with the name of the event, for all shapes at once.
struct EventKitView: View {
    let model: EventKitModel
    @State private var picture: (any CanvasImage)?
    @State private var showsMore = false
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        StepPage(title: L("행사 프레임")) {
            EnginePicture(image: picture).paper().accessibilityHidden(true)
        } tray: { form } action: {
            Button(model.isMaking ? L("만드는 중…") : L("행사 프레임 쓰기"), action: make).buttonStyle(.main).disabled(model.isMaking)
        }
        .task(id: model.form) {
            // Waits for a pause in typing.
            guard (try? await Task.sleep(for: .milliseconds(60))) != nil else { return }
            picture = model.preview("strip", scale: 1)
        }
        .navigationBarBackButtonHidden(model.hasInput)
        .toolbar {
            if model.hasInput {
                BarStart {
                    Button(L("뒤로"), systemImage: "chevron.left") { Task { if await model.leave() { app.back() } } }.labelStyle(.iconOnly)
                }
            }
        }
        .sheet(isPresented: $showsMore) { EventLookSheet(model: model).environment(app).environment(\.place, place) }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.m) {
            kinds
            FormField(model.form.kind.placeholder, text: Bindable(model).form.name).accessibilityLabel(L("행사 이름"))
            if let error = model.nameError ?? model.error { Text(error).type(.small).foregroundStyle(Tokens.Colors.danger) }
            Line(name: L("날짜")) {
                if model.form.day == nil {
                    Button(L("날짜 넣기")) { model.form.day = Date() }.buttonStyle(.quiet)
                } else {
                    DatePicker(L("날짜"), selection: Binding(get: { model.form.day ?? Date() }, set: { model.form.day = $0 }), displayedComponents: .date).labelsHidden()
                    Button(L("날짜 빼기"), systemImage: "xmark.circle.fill") { model.form.day = nil }.buttonStyle(.quietIcon).foregroundStyle(Tokens.Colors.ink2)
                }
            }
            Line(name: L("행사 앨범에 모으기")) { Toggle(L("행사 앨범에 모으기"), isOn: Bindable(model).form.collect).labelsHidden().toggleStyle(.switch) }
            Line(name: L("문구, 색과 로고")) { Button(L("바꾸기"), systemImage: "slider.horizontal.3") { showsMore = true }.buttonStyle(.quiet) }
        }
    }

    private var kinds: some View {
        // Six equal places. With a long word all six get smaller together; at last a name of two words takes two lines.
        ViewThatFits(in: .horizontal) {
            kindRow(1)
            kindRow(0.82)
            kindRow(0.82, isTall: true)
        }
        // Six beside each other, like the tabs of the app
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: model.form.kind)
    }
    private func kindRow(_ scale: CGFloat, isTall: Bool = false) -> some View {
        EvenColumns(most: 6, least: 6, gap: Tokens.Space.xs) {
            ForEach(Self.order) { kind in
                let isChosen = model.form.kind == kind, name = Self.short(kind)
                Button { withAnimation(Tokens.Motion.fade) { model.form.choose(kind) } } label: {
                    VStack(spacing: 4) {
                        Image(systemName: Self.symbol(kind)).imageScale(.large).frame(height: 24)
                        ZStack(alignment: .top) {
                            if isTall { Text(verbatim: "\n").hidden() }
                            Text(isTall ? name.replacingOccurrences(of: " ", with: "\n") : name).fontWeight(isChosen ? .semibold : .regular).lineLimit(isTall ? 2 : 1).minimumScaleFactor(0.7)
                        }
                        .type(.small, scale: scale)
                        .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 3)
                    .padding(.vertical, isTall ? 6 : 0)
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .background(isChosen ? Tokens.Colors.fill : .clear, in: RoundedRectangle(cornerRadius: 14))
                    .contentShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(kind.name)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
    }
    private static let order: [EventKind] = [.wedding, .birthday, .company, .church, .club, .other]
    private static func symbol(_ kind: EventKind) -> String {
        switch kind {
        case .wedding: "heart"
        case .birthday: "party.popper"
        case .company: "crown"
        case .church: "sun.max"
        case .club: "person.2"
        case .other: "sparkles"
        }
    }
    private static func short(_ kind: EventKind) -> String {
        switch kind {
        case .birthday: L("생일")
        case .company: L("회사")
        default: kind.name
        }
    }

    /// The new frame is on the home screen afterwards; with the lock the setup of 행사 모드 opens by itself.
    private func make() {
        let locks = model.form.lock
        Task {
            guard let event = await model.create(), !locks, await model.use(event) else { return }
            app.back()
            app.select(.shoot)
        }
    }
}

/// The rest of an event frame: phrase, hashtag, initials, colours, logo.
private struct EventLookSheet: View {
    let model: EventKitModel
    @State private var picksLogo = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section(L("문구")) {
                    TextField(L("문구"), text: Bindable(model).form.phrase)
                    ForEach(model.phrases, id: \.self) { phrase in
                        Button { model.form.phrase = phrase } label: {
                            HStack { Text(phrase); Spacer(); if model.form.phrase == phrase { Image(systemName: "checkmark").foregroundStyle(Tokens.Colors.accent) } }.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(model.form.phrase == phrase ? .isSelected : [])
                    }
                }
                Section(L("더 넣기")) {
                    TextField(L("해시태그"), text: Bindable(model).form.hashtag)
                    if model.form.hasMonogram { TextField(L("이니셜 (예: M ♥ J)"), text: Bindable(model).form.monogram) }
                    if model.form.logo == nil {
                        Button(L("로고 넣기")) { picksLogo = true }
                    } else {
                        Button(L("로고 빼기"), role: .destructive) { model.removeLogo() }
                    }
                    if let error = model.logoError { Text(error).foregroundStyle(Tokens.Colors.danger) }
                }
                Section(L("색")) {
                    HStack(spacing: Tokens.Space.m) { ForEach(Array(model.swatches.enumerated()), id: \.offset) { index, colors in swatch(index, colors) } }
                    ColorPicker(L("바탕색"), selection: colour(\.background), supportsOpacity: false)
                    ColorPicker(L("글자색"), selection: colour(\.accent), supportsOpacity: false)
                }
                Section { Toggle(L("만든 뒤 행사 모드로 고정하기"), isOn: Bindable(model).form.lock) }
            }
            .formStyle(.grouped)
            .sheetBar(L("문구, 색과 로고")) { dismiss() }
        }
        .modifier(SheetSize(width: 480, height: 640))
        .fileImporter(isPresented: $picksLogo, allowedContentTypes: [.png, .jpeg]) { result in
            guard case .success(let url) = result else { return }
            let isOpen = url.startAccessingSecurityScopedResource()
            defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
            if let file = try? Data(contentsOf: url) { model.setLogo(file) }
        }
    }

    private func swatch(_ index: Int, _ colors: EventKind.Colors) -> some View {
        Button { model.form.colors = colors } label: {
            Circle().fill(Color(hex: colors.background)).overlay(Circle().stroke(Tokens.Colors.line, lineWidth: 0.5))
                .overlay { Circle().fill(Color(hex: colors.accent)).frame(width: 14, height: 14) }
                .padding(4)
                .overlay(Circle().stroke(model.form.colors == colors ? Tokens.Colors.accent : .clear, lineWidth: 2))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("색 {0}", index + 1))
        .accessibilityAddTraits(model.form.colors == colors ? .isSelected : [])
    }
    private func colour(_ part: WritableKeyPath<EventForm, String>) -> Binding<Color> {
        Binding(get: { Color(hex: model.form[keyPath: part]) }, set: { new in
            let c = new.resolve(in: EnvironmentValues())
            func hex(_ value: Float) -> String { String(format: "%02x", Int((min(1, max(0, value)) * 255).rounded())) }
            model.form[keyPath: part] = "#" + hex(c.red) + hex(c.green) + hex(c.blue)
        })
    }
}
