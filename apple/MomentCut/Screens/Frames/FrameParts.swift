import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

// Parts that the frame, market and studio screens share.

/// A field on the page: grey, without a line.
struct FrameField: View {
    let hint: String
    @Binding var text: String
    var symbol: String?
    var lines = 1
    /// Set to true: the cursor goes into the field, and it is false again.
    var wantsCursor: Binding<Bool>?
    @FocusState private var isFocused: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        HStack(spacing: Tokens.Space.s) {
            if let symbol { Image(systemName: symbol).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true) }
            TextField(hint, text: $text, axis: lines > 1 ? .vertical : .horizontal)
                .textFieldStyle(.plain)
                .lineLimit(1...lines)
                .focused($isFocused)
        }
        .type(.body)
        .padding(.horizontal, Tokens.Space.l)
        .padding(.vertical, Tokens.Space.s)
        .frame(minHeight: place == .mac ? 38 : 52)
        .background(Tokens.Colors.fill, in: RoundedRectangle(cornerRadius: Tokens.Radius.row))
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onChange(of: wantsCursor?.wrappedValue, initial: true) {
            guard wantsCursor?.wrappedValue == true else { return }
            Task { isFocused = true; wantsCursor?.wrappedValue = false }
        }
        // Space, delete and the arrows belong to the text while it is written.
        .onChange(of: isFocused) { app.isTyping = isFocused }
        .onDisappear { if isFocused { app.isTyping = false } }
    }
}

/// How wide a print is in a grid whose upright strips are `height` high. Every shape gets the same area.
func framePrintWidth(_ height: CGFloat, ratio: Double) -> CGFloat { (Double(height) * Double(height) / 3 * ratio).squareRoot() }

/// A print in a grid with its name and one short line below it.
struct FrameTile<Print: View>: View {
    let name: String
    let note: String
    let height: CGFloat
    @ViewBuilder let print: Print

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            print.frame(maxWidth: .infinity, alignment: .leading).frame(height: height, alignment: .bottomLeading).padding(.bottom, 6)
            Text(name).type(.label).lineLimit(1).minimumScaleFactor(0.8)
            Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(note.isEmpty ? name : name + ", " + note)
        .accessibilityAddTraits(.isButton)
    }
}

/// The picture of a frame in the market, as its seller's app made it.
struct MarketPicture: View {
    let url: URL?
    var layout = "strip"
    /// Drawn while there is no picture, where the app knows the frame.
    var frame: FrameConfig?

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            } else if let frame {
                StripView(frame: frame)
            } else {
                Rectangle().fill(Tokens.Colors.fill).aspectRatio(ratio, contentMode: .fit)
            }
        }
        .overlay(Rectangle().stroke(Tokens.Colors.line, lineWidth: 0.5))
    }

    private var ratio: CGFloat {
        var shape = FrameConfig()
        shape.layout = layout
        return DrawingRoom.ratio(shape)
    }
}

/// "마켓에 …" and other sheets that end in one button: the content scrolls when it has to, the button stays.
struct SheetPage<Content: View, Action: View>: View {
    let title: String
    var width: CGFloat = 440
    var height: CGFloat = 380
    @ViewBuilder let content: Content
    @ViewBuilder let action: Action
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            ScrollView { content.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Tokens.Space.xl).padding(.top, Tokens.Space.s) }
                .scrollBounceBehavior(.basedOnSize)
                .safeAreaInset(edge: .bottom) { action.padding(.horizontal, place == .phone ? 20 : 24).padding(.vertical, Tokens.Space.m) }
                .sheetBar(title) { dismiss() }
        }
        .modifier(SheetSize(width: width, height: height))
        #if os(iOS)
        .presentationDetents(place == .phone ? [.height(height), .large] : [.large])
        #endif
    }
}

/// Reads a file the person chose or dropped. Its place may lie outside the app, so it is only open while it is read.
func readChosenFile(_ url: URL) async -> Data? {
    await Task.detached {
        let isOpen = url.startAccessingSecurityScopedResource()
        defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
        return try? Data(contentsOf: url)
    }.value
}
