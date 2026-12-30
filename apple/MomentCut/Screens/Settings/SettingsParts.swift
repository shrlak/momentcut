import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

// What the pages of 설정 are built from. Space separates the groups; there are no lines and no boxes.

/// Pages that a page of 설정 opens.
enum SettingsSub: String, Hashable {
    case stamp, profile, moments, trade, invite, news, licences

    var parent: SettingsPage {
        switch self { case .stamp: .saving; case .licences: .info; default: .account }
    }

    /// The page the show room wants to see; always nil in the app.
    @MainActor static var shown: SettingsSub? {
        if Show.is("settings-stamp") { return .stamp }
        if Show.is("profile", "profile-new", "profile-lock") { return .profile }
        if Show.is("settings-licences") { return .licences }
        if Show.is("moments") { return .moments }
        if Show.is("trade") { return .trade }
        if Show.is("invite") { return .invite }
        return Show.is("news") ? .news : nil
    }
}

extension EnvironmentValues {
    /// Opens a page of a page: pushed on iPhone, in the place of the page on iPad and Mac.
    @Entry var openSub: (SettingsSub) -> Void = { _ in }
    /// Back to the page; nil where the system has a back button.
    @Entry var closeSub: (() -> Void)?
}

/// One page: title, then its groups.
struct SettingsBody<Content: View>: View {
    let title: String
    let content: Content
    @Environment(\.place) private var place
    @Environment(\.closeSub) private var close
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    /// Room for the shadow of the back button, which the edge of the scrolling part would cut.
    private let shade: CGFloat = 20

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                HStack(spacing: 14) {
                    if let close { Button(L("뒤로"), systemImage: "chevron.left", action: close).labelStyle(.iconOnly).buttonStyle(.floating) }
                    Title(title)
                }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, place == .phone ? place.margin : shade)
            .padding(.bottom, Tokens.Space.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .padding(.horizontal, place == .phone ? 0 : -shade)
    }
}

/// Rows that belong together, without a name. With a name: `OptionGroup`.
struct SettingsRows<Rows: View>: View {
    let rows: Rows
    init(@ViewBuilder rows: () -> Rows) { self.rows = rows() }
    var body: some View { VStack(alignment: .leading, spacing: 0) { rows } }
}

/// A row that opens or does something.
struct SettingsRow: View {
    let name: String
    var symbol: String?
    var note: String?
    var value = ""
    var opens = true
    var isRisk = false
    let action: () -> Void
    @Environment(\.place) private var place

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let symbol { Image(systemName: symbol).rowSymbol().accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).foregroundStyle(isRisk ? Tokens.Colors.danger : Tokens.Colors.ink)
                    if let note { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2) }
                }
                .padding(.vertical, 5)
                Spacer(minLength: Tokens.Space.m)
                if !value.isEmpty { Text(value).foregroundStyle(Tokens.Colors.ink2) }
                if opens { SettingsArrow().padding(.leading, -Tokens.Space.xs) }
            }
            .type(.body)
            .multilineTextAlignment(.leading)
            .frame(minHeight: place.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPress())
        .accessibilityElement(children: .combine)
    }
}

/// A row that only says a value.
struct SettingsValue: View {
    let name: String
    var note: String?
    let value: String
    @Environment(\.place) private var place

    var body: some View {
        Line(name: name, note: note) { Text(value).foregroundStyle(Tokens.Colors.ink2) }
            .frame(minHeight: place.row)
            .accessibilityElement(children: .combine)
    }
}

/// One of a few values; the chosen one has a check.
struct SettingsChoice: View {
    let name: String
    var note: String?
    let isChosen: Bool
    let choose: () -> Void
    @Environment(\.place) private var place

    var body: some View {
        Button(action: choose) {
            Line(name: name, note: note) {
                Image(systemName: "checkmark").opacity(isChosen ? 1 : 0).accessibilityHidden(true)
            }
            .frame(minHeight: place.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// A switch that is not one of `OptionSwitch`.
struct SettingsToggle: View {
    let name: String
    var note: String?
    @Binding var isOn: Bool
    @Environment(\.place) private var place

    var body: some View {
        Line(name: name, note: note) {
            Toggle(name, isOn: $isOn).labelsHidden().toggleStyle(.switch).accessibilityHint(note ?? "")
        }
        .frame(minHeight: place.row)
    }
}

struct SettingsArrow: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true)
    }
}

/// A row gets lighter while it is pressed.
struct SettingsPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.5 : 1).animation(Tokens.Motion.press, value: configuration.isPressed)
    }
}

/// A sentence under a group. Nothing is shown for "".
struct SettingsNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        if !text.isEmpty {
            Text(AppText.flowing(text)).type(.small).foregroundStyle(Tokens.Colors.ink2).fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity).animation(Tokens.Motion.fade, value: text)
        }
    }
}

/// Waiting, not reached, or here.
struct SettingsLoad<Value, Content: View>: View {
    let state: Loadable<Value>
    let retry: () async -> Void
    let content: (Value) -> Content
    init(_ state: Loadable<Value>, retry: @escaping () async -> Void, @ViewBuilder content: @escaping (Value) -> Content) {
        self.state = state; self.retry = retry; self.content = content
    }

    var body: some View {
        switch state {
        case .loading: ProgressView().frame(maxWidth: .infinity, minHeight: 160)
        case .ready(let value): content(value)
        case .failed(let text, _):
            Nothing(head: text) { Button(L("다시 시도")) { Task { await retry() } }.buttonStyle(.main) }.padding(.top, 80)
        }
    }
}

/// The profile photo, else the login's picture, else the first letter, else a person.
struct AccountFace: View {
    let parts: AccountParts
    let size: CGFloat
    @State private var picture: Picture?

    var body: some View {
        ZStack {
            Circle().fill(Tokens.Colors.fill)
            if let picture {
                Image(decorative: picture.cgImage, scale: 1).resizable().scaledToFill()
            } else if let address = parts.account.user?.photo, let url = URL(string: address) {
                AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { letter }
            } else {
                letter
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .task(id: parts.photo) { picture = parts.photo.flatMap { Picture(data: $0) } }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var letter: some View {
        if parts.initial.isEmpty {
            Image(systemName: "person").font(.system(size: size * 0.36))
        } else {
            Text(parts.initial).font(.system(size: size * 0.4, weight: .semibold))
        }
    }
}

// MARK: - Typing

enum SettingsKeys { case words, name, mail, phone, number }

/// A short value to type at the end of a row. Its name stays in view, unlike that of a field, which goes away with the first letter.
struct SettingsEntry: View {
    let name: String
    @Binding var text: String
    var keys = SettingsKeys.words
    @Environment(\.place) private var place

    var body: some View {
        Line(name: name) { SettingsField(name: name, text: $text, keys: keys, isShort: true).frame(maxWidth: 180) }.frame(minHeight: place.row)
    }
}

/// A field to type in. While the cursor stands in it, the keys belong to the text and not to the app.
struct SettingsField: View {
    let name: String
    @Binding var text: String
    var keys = SettingsKeys.words
    /// At the end of a row: without its ground, and with the value at the edge.
    var isShort = false
    @FocusState private var isFocused: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        Group {
            if isShort {
                TextField("", text: $text, prompt: Text(verbatim: "–")).multilineTextAlignment(.trailing).foregroundStyle(Tokens.Colors.ink2).type(.body)
                    .modifier(Keyboard(keys: keys)).accessibilityLabel(name)
            } else { TextField(name, text: $text).modifier(Keyboard(keys: keys)).modifier(SettingsBox()) }
        }
            .textFieldStyle(.plain)
            .focused($isFocused)
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .onChange(of: isFocused) { app.isTyping = isFocused }
            .onDisappear { if isFocused { app.isTyping = false } }
    }

    private struct Keyboard: ViewModifier {
        let keys: SettingsKeys

        func body(content: Content) -> some View {
            #if os(iOS)
            content
                .keyboardType(board)
                .textContentType(kind)
                .textInputAutocapitalization(keys == .mail ? .never : .words)
                .autocorrectionDisabled()
            #else
            content.autocorrectionDisabled()
            #endif
        }

        #if os(iOS)
        private var board: UIKeyboardType {
            switch keys { case .words, .name: .default; case .mail: .emailAddress; case .phone: .phonePad; case .number: .numbersAndPunctuation }
        }
        private var kind: UITextContentType? {
            switch keys { case .words, .number: nil; case .name: .name; case .mail: .emailAddress; case .phone: .telephoneNumber }
        }
        #endif
    }
}

/// The ground of a field.
struct SettingsBox: ViewModifier {
    @Environment(\.place) private var place

    func body(content: Content) -> some View {
        content
            .type(.body)
            .padding(.horizontal, place == .mac ? Tokens.Space.m : Tokens.Space.l)
            .frame(maxWidth: .infinity, minHeight: place == .mac ? 38 : 50, alignment: .leading)
            .background(Tokens.Colors.fill, in: RoundedRectangle(cornerRadius: 14))
    }
}
