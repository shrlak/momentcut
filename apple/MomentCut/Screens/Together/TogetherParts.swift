import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

// What the pages and sheets of 함께 and 행사 share.

/// One step: a picture, a few choices, the main action. iPhone and sheets: below each other. Wide: title, picture and controls beside each other.
struct StepPage<Preview: View, Tray: View, Action: View>: View {
    let title: String
    var isSheet = false
    @ViewBuilder let preview: Preview
    @ViewBuilder let tray: Tray
    @ViewBuilder let action: Action
    @State private var controls: CGFloat = 240
    @Environment(\.place) private var place

    var body: some View {
        Group {
            if isSheet { narrow } else { Arranged(title: title) { narrow } wide: { wide } }
        }
        .coversTabs(!isSheet)
        .modifier(PageName(title: isSheet ? nil : place == .phone ? title : ""))
    }

    /// The picture takes what the controls leave; with large text or a keyboard the page scrolls.
    private var narrow: some View {
        GeometryReader { space in
            ScrollView {
                VStack(spacing: Tokens.Space.xl) {
                    preview
                        .frame(maxWidth: .infinity)
                        .frame(height: max(200, space.size.height - controls - 24 - 28))
                    VStack(spacing: Tokens.Space.l) {
                        tray
                        VStack(spacing: Tokens.Space.s) { action }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controls = $0 }
                }
                .padding(.horizontal, isSheet && place != .phone ? 28 : place.margin)
                .padding(.top, Tokens.Space.l)
                .padding(.bottom, Tokens.Space.m)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var wide: some View {
        Stage { Title(title) } middle: { preview } trail: {
            VStack(spacing: Tokens.Space.l) {
                ScrollView { VStack(alignment: .leading, spacing: Tokens.Space.l) { tray }.frame(maxWidth: .infinity, alignment: .leading) }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollClipDisabled()
                VStack(spacing: Tokens.Space.s) { action }
            }
        }
    }
}

/// A text field on a soft ground. Keys belong to it while the cursor is in it.
struct FormField: View {
    let name: String
    @Binding var text: String
    /// Four digits that nobody should read over the shoulder.
    var isPin = false
    @FocusState private var isFocused: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place
    init(_ name: String, text: Binding<String>, isPin: Bool = false) { self.name = name; _text = text; self.isPin = isPin }

    var body: some View {
        Group {
            if isPin { SecureField(name, text: $text) } else { TextField(name, text: $text) }
        }
        .textFieldStyle(.plain)
        #if os(iOS)
        .keyboardType(isPin ? .numberPad : .default)
        #endif
        .type(.body)
        .focused($isFocused)
        .padding(.horizontal, Tokens.Space.l)
        .frame(minHeight: place == .mac ? 40 : 50)
        .background(Tokens.Colors.fill, in: RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture { isFocused = true }
        .onChange(of: isFocused) { app.isTyping = isFocused }
        .onDisappear { if isFocused { app.isTyping = false } }
    }
}

/// A QR code, always dark on white with its quiet edge, so that every camera reads it.
struct QRPicture: View {
    let text: String
    private var code: QRCode? { QRCode(text, correction: .medium) }

    var body: some View {
        Canvas { context, size in
            guard let code else { return }
            let one = size.width / Double(code.count + 8)
            var dark = Path()
            for row in 0..<code.count {
                for column in 0..<code.count where code.isDark(row, column) {
                    dark.addRect(CGRect(x: Double(column + 4) * one, y: Double(row + 4) * one, width: one + 0.3, height: one + 0.3))
                }
            }
            context.fill(dark, with: .color(.black))
        }
        .background(.white)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(L("QR 코드"))
        .accessibilityAddTraits(.isImage)
    }
}

/// A picture the engine made.
struct EnginePicture: View {
    let image: (any CanvasImage)?
    var body: some View {
        if let picture = image as? Picture {
            Image(decorative: picture.cgImage, scale: 1).resizable().interpolation(.high).scaledToFit()
        } else {
            Rectangle().fill(Tokens.Colors.fill).aspectRatio(1 / 3, contentMode: .fit)
        }
    }
}

/// A picture from a file, read in the size it is shown.
struct FilePicture: View {
    let url: URL
    var side = 900
    @State private var picture: Picture?

    var body: some View {
        ZStack {
            if let picture {
                Image(decorative: picture.cgImage, scale: 1).resizable().interpolation(.high).scaledToFit().transition(.opacity)
            } else {
                Rectangle().fill(Tokens.Colors.fill).aspectRatio(1 / 3, contentMode: .fit)
            }
        }
        .task(id: url) {
            let url = url, side = side
            let read = await Task.detached { (try? Data(contentsOf: url)).flatMap { Picture(data: $0, side: side) } }.value
            withAnimation(Tokens.Motion.fade) { picture = read }
        }
    }
}

/// A drawn picture that comes with the app; it fills its place.
struct BundlePicture: View {
    let name: String
    var body: some View {
        if let url = Bundle.main.url(forResource: name, withExtension: "jpg") {
            Color.clear.overlay { Filled(url: url) }.clipped()
        } else { Tokens.Colors.fill }
    }

    private struct Filled: View {
        let url: URL
        @State private var picture: Picture?
        var body: some View {
            ZStack { if let picture { Image(decorative: picture.cgImage, scale: 1).resizable().interpolation(.high).scaledToFill() } }
                .task(id: url) { picture = (try? Data(contentsOf: url)).flatMap { Picture(data: $0, side: 1280) } }
        }
    }
}

/// The two people of 함께 in one picture.
struct TogetherPicture: View {
    /// Wider than the picture is: it loses something above and below.
    var ratio: CGFloat = 4 / 3
    var body: some View {
        Color.clear.aspectRatio(ratio, contentMode: .fit)
            .overlay { BundlePicture(name: "together-duo").aspectRatio(4 / 3, contentMode: .fill) }
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture)).accessibilityHidden(true)
    }
}

/// The name in the bar. A sheet has it from `sheetBar`.
private struct PageName: ViewModifier {
    let title: String?
    func body(content: Content) -> some View {
        if let title { content.navigationTitle(title).toolbarTitleDisplayMode(.inline) } else { content }
    }
}

/// One picture at a time over the whole page, with its neighbours and what can be done with it.
struct PictureViewer<Actions: View>: View {
    let url: URL
    let caption: String
    let previous: (() -> Void)?
    let next: (() -> Void)?
    let close: () -> Void
    @ViewBuilder let actions: Actions
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: Tokens.Space.l) {
            HStack {
                Button(L("닫기"), systemImage: "xmark", action: close).labelStyle(.iconOnly).buttonStyle(.floating).keyboardShortcut(.cancelAction)
                Spacer()
                Text(caption).type(.label).monospacedDigit().contentTransition(.numericText())
                Spacer()
                actions.buttonStyle(.floating)
            }
            FilePicture(url: url, side: 2400).id(url).paper().padding(.bottom, Tokens.Space.xl)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 30).onEnded { drag in
                    if drag.translation.width < -40 { next?() } else if drag.translation.width > 40 { previous?() }
                })
                .accessibilityElement().accessibilityLabel(caption).accessibilityAddTraits(.isImage)
                .accessibilityAdjustableAction { way in if way == .increment { next?() } else { previous?() } }
        }
        .overlay(alignment: .leading) { if place != .phone { arrow(L("이전"), "chevron.left", previous) } }
        .overlay(alignment: .trailing) { if place != .phone { arrow(L("다음"), "chevron.right", next) } }
        .padding(.horizontal, place.margin)
        .padding(.vertical, Tokens.Space.l)
        .background(Tokens.Colors.paper)
    }

    @ViewBuilder private func arrow(_ name: String, _ symbol: String, _ go: (() -> Void)?) -> some View {
        Button(name, systemImage: symbol) { go?() }.labelStyle(.iconOnly).buttonStyle(.floating).disabled(go == nil)
    }
}

/// The running slideshow: one picture after the other until someone taps.
struct Slideshow: View {
    let url: URL
    let caption: String
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: close) {
            ZStack {
                Tokens.Colors.film.ignoresSafeArea()
                FilePicture(url: url, side: 2400).id(url).padding(Tokens.Space.xxl).transition(.opacity)
            }
            .overlay(alignment: .bottom) { Text(caption).type(.small).foregroundStyle(Tokens.Colors.filmInk2).padding(Tokens.Space.m) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: url)
        .keyboardShortcut(.cancelAction)
        .accessibilityLabel(L("슬라이드쇼 닫기"))
    }
}
