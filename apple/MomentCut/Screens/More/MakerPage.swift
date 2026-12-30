import MomentFeatures
import MomentServices
import SwiftUI

/// Something that is made from the finished strip, in the place of 완성.
struct MakerView: View {
    let sheet: FinishModel.Sheet
    let finish: FinishModel

    var body: some View {
        Group {
            switch sheet {
            case .motion(let model): MotionMakerPage(model: model, finish: finish)
            case .flipbook(let model): FlipbookMakerPage(model: model, finish: finish)
            case .card(let model): CardMakerPage(model: model, finish: finish)
            case .message(let model): MessageMakerPage(model: model, finish: finish)
            case .gift(let model): GiftMakerPage(model: model, finish: finish)
            case .capsule(let model): CapsuleMakerPage(model: model, finish: finish).id(ObjectIdentifier(model))
            case .tilt(let model): TiltMakerPage(model: model, finish: finish)
            case .outfit(let model): OutfitMakerPage(model: model, finish: finish)
            case .compare(let model): CompareMakerPage(model: model, finish: finish)
            case .save, .qr, .startOver: EmptyView()
            }
        }
        .toolbar {
            BarStart {
                Button(L("완성으로"), systemImage: "chevron.left") { finish.closeSheet() }.labelStyle(.iconOnly)
            }
        }
        .coversTabs()
    }
}

/// The frame of such a page: the picture, what can be set, and the one main button.
struct MakerPage<Preview: View, Tray: View, Action: View>: View {
    let head: String
    /// A picture that is wider than a strip
    var isBroad = false
    @ViewBuilder let preview: Preview
    @ViewBuilder let tray: Tray
    @ViewBuilder let action: Action
    @State private var width: CGFloat = 0
    @Environment(\.place) private var place

    var body: some View {
        Arranged(title: head) { phone } wide: { wide }
            #if os(iOS)
            .navigationTitle(place == .phone ? head : "")
            #endif
    }

    private var phone: some View {
        VStack(spacing: Tokens.Space.l) {
            preview.frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity)
            MakerTray { settings }.layoutPriority(1)
            action
        }
        .padding(.horizontal, place.margin)
        .padding(.top, Tokens.Space.l)
        .padding(.bottom, Tokens.Space.m)
    }

    private var wide: some View {
        Stage(least: isBroad ? broad + 2 * Tokens.Space.l : 270) { Title(head) } middle: {
            preview.frame(width: isBroad ? broad : nil).padding(.top, isBroad ? 80 : 0).padding(.horizontal, isBroad ? Tokens.Space.l : 0)
        } trail: {
            VStack(spacing: Tokens.Space.xl) {
                MakerTray { settings }
                Spacer(minLength: 0)
                action
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.m) { tray }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var broad: CGFloat { min(400, max(270, (width - 2 * place.margin) * 0.37)) }
}

/// As high as its content, and scrolls only when there is less room than that.
private struct MakerTray<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var height: CGFloat?

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: height)
    }
}

/// A text field without a border.
struct MakerField: View {
    let name: String
    var prompt: String?
    var lines = 1
    @Binding var text: String
    @Environment(\.place) private var place

    var body: some View {
        TextField(name, text: $text, prompt: Text(prompt ?? name).foregroundStyle(Tokens.Colors.ink2), axis: lines > 1 ? .vertical : .horizontal)
            .textFieldStyle(.plain)
            .lineLimit(1...lines)
            .type(.body)
            .padding(.horizontal, Tokens.Space.l)
            .padding(.vertical, Tokens.Space.s)
            .frame(minHeight: place == .mac ? 40 : 48)
            .background(Tokens.Colors.fill, in: RoundedRectangle(cornerRadius: Tokens.Radius.row))
            .accessibilityLabel(name)
    }
}

/// A quiet sentence, or what went wrong.
struct MakerNote: View {
    let text: String
    var isProblem = false

    var body: some View {
        Text(AppText.flowing(text)).type(.small).monospacedDigit().foregroundStyle(isProblem ? Tokens.Colors.danger : Tokens.Colors.ink2)
            .fixedSize(horizontal: false, vertical: true).contentTransition(.opacity)
    }
}

/// 영상 or GIF
enum MadeFile: Hashable { case film, gif }

struct MadeFileLine: View {
    @Binding var file: MadeFile
    var body: some View {
        Line(name: L("형식")) { Segments(L("형식"), [(.film, L("영상")), (.gif, "GIF")], value: $file) }
    }
}

/// 영상 저장 or GIF 저장, with the percent while the file is made.
struct MadeFileButton: View {
    let file: MadeFile
    let film: FileMaker, gif: FileMaker
    let save: () async -> Void

    var body: some View {
        let maker = file == .film ? film : gif
        Button { Task { await save() } } label: {
            HStack(spacing: Tokens.Space.s) {
                if maker.isMaking { ProgressView().controlSize(.small) }
                Text(file == .film ? L("영상 저장") : L("GIF 저장"))
            }
        }
        .buttonStyle(.main)
        .disabled(maker.isMaking)
    }
}

/// The line under the settings while a file is made, when it is ready and when it failed.
struct MadeFileStatus: View {
    let text: String?
    let film: FileMaker, gif: FileMaker?

    var body: some View {
        if let text { MakerNote(text: text, isProblem: failed(film) || gif.map(failed) ?? false) }
    }
    private func failed(_ maker: FileMaker) -> Bool { if case .failed = maker.state { true } else { false } }
}

struct PauseButton: View {
    let isPlaying: Bool
    let toggle: () -> Void
    var body: some View {
        Button(isPlaying ? L("멈추기") : L("재생"), systemImage: isPlaying ? "pause" : "play", action: toggle).labelStyle(.iconOnly).contentTransition(.symbolEffect(.replace))
    }
}
