import MomentFeatures
import MomentServices
import SwiftUI

/// 완성: the strip stays where it was, around it is what can be done with it. What is made from it opens in the same place.
struct FinishView: View {
    let shoot: ShootModel
    let model: FinishModel
    @State private var showsMore = Show.is("finish-more")
    /// What a window asked for. It starts when the window has gone, because it may ask a question of its own.
    @State private var next: (@MainActor () async -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let sheet = model.sheet, sheet.isPage {
                MakerView(sheet: sheet, finish: model).transition(.opacity)
            } else {
                FinishStart(model: model) { showsMore = true }.transition(.opacity)
            }
        }
        .animation(Tokens.Motion.fade, value: pageID)
        .sheet(isPresented: $showsMore, onDismiss: goOn) { FinishMoreSheet(model: model) { next = $0 } }
        .sheet(item: window, onDismiss: goOn) { sheet in
            switch sheet {
            case .save: FinishSaveSheet(model: model) { next = $0 }
            case .qr(let send): FinishQRSheet(model: send)
            default: EmptyView()
            }
        }
        .alert(L("저장하지 않은 사진이에요"), isPresented: asksToStartOver) {
            Button(L("저장하고 새로 찍기")) { Task { await model.saveAndStartOver() } }
            Button(L("저장하지 않고 새로 찍기"), role: .destructive) { model.startOverWithoutSaving() }
            Button(L("취소"), role: .cancel) {}
        } message: {
            Text(L("새로 찍으면 이 사진은 사라져요."))
        }
        .onChange(of: reduceMotion, initial: true) { model.reduceMotion = reduceMotion }
    }

    private var pageID: String { model.sheet.map { $0.isPage ? $0.id : "" } ?? "" }

    private var window: Binding<FinishModel.Sheet?> {
        Binding(get: { model.sheet.flatMap { $0.isWindow ? $0 : nil } }, set: { if $0 == nil, model.sheet?.isWindow == true { model.closeSheet() } })
    }
    private var asksToStartOver: Binding<Bool> {
        Binding(get: { model.sheet?.id == "startOver" }, set: { if !$0, model.sheet?.id == "startOver" { model.closeSheet() } })
    }
    private func goOn() {
        guard let action = next else { return }
        next = nil
        Task { await action() }
    }
}

private extension FinishModel.Sheet {
    var isWindow: Bool { switch self { case .save, .qr: true; default: false } }
    var isPage: Bool { switch self { case .save, .qr, .startOver: false; default: true } }
}

extension FinishModel.Extra {
    var symbol: String {
        switch self {
        case .motion: "film"
        case .flipbook: "book"
        case .card: "envelope"
        case .message: "mic"
        case .gift: "gift"
        case .capsule: "hourglass"
        case .tilt: "move.3d"
        case .outfit: "paintpalette"
        }
    }
}

/// The finished strip and the ways out of the app.
private struct FinishStart: View {
    let model: FinishModel
    let showMore: () -> Void
    /// Counts the times the picture left the app.
    @State private var drops = 0
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Arranged(title: L("완성")) { phone } wide: { wide }
            #if os(iOS)
            .navigationTitle(place == .phone ? L("완성") : "")
            #endif
            .toolbar {
                BarStart {
                    Button(L("꾸미기로"), systemImage: "chevron.left") { model.backToEditing() }.labelStyle(.iconOnly)
                }
                BarEnd { BarWords(L("새로 찍기")) { model.startOver() }.disabled(model.isBusy) }
            }
            .onChange(of: model.isKept) { if model.isKept { drops += 1 } }
            .sensoryFeedback(.success, trigger: drops)
    }

    private var phone: some View {
        VStack(spacing: Tokens.Space.xl) {
            strip.frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: Tokens.Space.xs) {
                ways
                save
                Button(action: showMore) {
                    HStack(spacing: Tokens.Space.s) {
                        Text(L("더 만들기"))
                        Image(systemName: "chevron.right").imageScale(.small).accessibilityHidden(true)
                    }
                }
                .buttonStyle(.quiet)
            }
            .frame(minHeight: isUpright ? UnderStrip.height - 32 : nil, alignment: .bottom)
        }
        .padding(.horizontal, place.margin)
        .padding(.top, Tokens.Space.l)
        .padding(.bottom, Tokens.Space.s)
    }

    private var wide: some View {
        Stage {
            VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                Title(L("완성"))
                Spacer(minLength: Tokens.Space.l)
                more
            }
        } middle: { strip } trail: {
            VStack(spacing: Tokens.Space.s) {
                Spacer(minLength: 0)
                ways
                save
            }
        }
    }

    private var strip: some View {
        FinishedStrip(model: model)
            .paper()
            .contextMenu { FinishFiles(model: model) }
            .phaseAnimator([0.0, 10.0, 0.0], trigger: drops) { [reduceMotion] view, y in view.offset(y: CGFloat(reduceMotion ? 0 : y)) } animation: { _ in Tokens.Motion.spring }
    }

    private var ways: some View {
        Ways {
            Button(L("공유"), systemImage: "square.and.arrow.up") { Task { await model.share() } }
            Button(L("QR로 보내기"), systemImage: "qrcode") { Task { await model.openQR() } }
            Button(L("인쇄"), systemImage: "printer") { Task { await model.print() } }
        }
        // Three beside each other: larger words would not fit any more.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .disabled(model.isBusy)
    }

    @ViewBuilder private var save: some View {
        if let guest = model.guest {
            VStack(spacing: Tokens.Space.s) {
                Text(guest.sendingText).type(.small).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center).contentTransition(.numericText()).accessibilityAddTraits(.updatesFrequently)
                Button(guest.sendButton) { Task { await model.sendToHost() } }.buttonStyle(.main).disabled(model.isBusy || guest.isBusy)
                Button(L("사진 저장")) { model.openSaving() }.buttonStyle(.main(.plain)).disabled(model.isBusy)
            }
        } else {
            Button(L("사진 저장")) { model.openSaving() }.buttonStyle(.main).disabled(model.isBusy)
        }
    }

    /// The first six; all of them are behind the words above.
    @ViewBuilder private var more: some View {
        Button(action: showMore) {
            HStack(spacing: Tokens.Space.xs) {
                Text(L("더 만들기"))
                Image(systemName: "chevron.right").imageScale(.small).accessibilityHidden(true)
            }
            .foregroundStyle(Tokens.Colors.ink2)
        }
        .buttonStyle(.quiet)
        EvenColumns(most: 3) {
            ForEach(model.extras.prefix(6)) { extra in
                Button(extra.name, systemImage: extra.symbol) { Task { await model.open(extra) } }.minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.quiet)
        .disabled(model.isBusy)
    }
}

/// The other files of a shoot, in the menu of the strip.
private struct FinishFiles: View {
    let model: FinishModel

    var body: some View {
        Button(L("복사하기"), systemImage: "doc.on.doc") { Task { await model.copy() } }
        if model.canSaveOriginals { Button(model.originalsName, systemImage: "photo.on.rectangle") { Task { await model.saveOriginals() } } }
        if model.filmReason == nil { Button(L("촬영 영상 저장"), systemImage: "film") { Task { await model.saveFilm() } } }
    }
}
