import MomentFeatures
import MomentServices
import SwiftUI

/// 설정. iPhone: the system's list, each page is pushed. iPad and Mac: the list and the open page side by side.
struct SettingsView: View {
    let model: SettingsModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        Group {
            if place == .phone { phone } else { SettingsSplit(model: model) }
        }
        .onChange(of: place, initial: true) { model.isBesideList = place != .phone }
        .onAppear { model.refresh() }
        .task(id: app.account.account.user?.id) { await app.account.load() }
    }

    private var phone: some View {
        List {
            Group {
                Title(L("설정")).padding(.bottom, Tokens.Space.s)
                card.padding(.bottom, Tokens.Space.m)
                ForEach(SettingsPage.rows) { page in
                    NavigationLink(value: AppPage.setting(page)) { SettingsListLabel(model: model, page: page) }
                }
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: place.margin, bottom: 0, trailing: place.margin))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        #if os(iOS)
        .toolbarVisibility(.hidden, for: .navigationBar)
        #endif
    }

    @ViewBuilder private var card: some View {
        if app.account.account.isSignedIn {
            NavigationLink(value: AppPage.setting(.account)) { AccountCard(parts: app.account) }
        } else {
            SettingsLoginCard(parts: app.account)
        }
    }
}

/// A page of 설정 that was pushed on iPhone.
struct SettingsPageView: View {
    let page: SettingsPage
    @State private var sub: SettingsSub?
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        if place == .phone {
            SettingsContent(page: page)
                .environment(\.openSub, { sub = $0 })
                .navigationDestination(item: $sub) { SettingsSubContent(sub: $0).background(Tokens.Colors.paper) }
                .onAppear { if let shown = SettingsSub.shown, shown.parent == page { sub = shown } }
        } else {
            SettingsSplit(model: app.settings)
        }
    }
}

/// List left, page right.
private struct SettingsSplit: View {
    let model: SettingsModel
    @State private var sub: SettingsSub?
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    private var page: SettingsPage { model.page ?? .account }

    var body: some View {
        HStack(alignment: .top, spacing: 56) {
            list.frame(minWidth: 240, maxWidth: place == .mac ? 320 : 380)
            detail
                .frame(minWidth: 320, maxWidth: 620, maxHeight: .infinity, alignment: .topLeading)
                .layoutPriority(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, place.margin)
        .padding(.top, place == .mac ? 12 : 26)
        .onChange(of: model.page) { sub = nil }
        .onAppear { if let shown = SettingsSub.shown { sub = shown } }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                Title(L("설정")).padding(.bottom, Tokens.Space.s)
                card.padding(.bottom, Tokens.Space.m)
                ForEach(SettingsPage.rows) { row in
                    pick(row) { SettingsListLabel(model: model, page: row, isChosen: page == row).frame(minHeight: place.row) }
                }
            }
            .padding(.horizontal, inset)
        }
        .scrollBounceBehavior(.basedOnSize)
        .padding(.horizontal, -inset)
    }

    /// The chosen row is wider than its words, so that the words stand under the title.
    private var inset: CGFloat { 14 }

    @ViewBuilder private var card: some View {
        if app.account.account.isSignedIn {
            pick(.account) { AccountCard(parts: app.account).padding(.vertical, 2) }
        } else {
            SettingsLoginCard(parts: app.account)
        }
    }

    private func pick(_ row: SettingsPage, @ViewBuilder label: () -> some View) -> some View {
        let isChosen = page == row
        return Button { withAnimation(Tokens.Motion.fade) { model.page = row; sub = nil } } label: {
            label()
                .padding(.horizontal, inset)
                .background(isChosen ? Tokens.Colors.fill : .clear, in: RoundedRectangle(cornerRadius: Tokens.Radius.row))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -inset)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var detail: some View {
        ZStack(alignment: .topLeading) {
            if let sub {
                SettingsSubContent(sub: sub).environment(\.closeSub, { show(nil) }).id(sub).transition(.opacity)
            } else {
                SettingsContent(page: page).environment(\.openSub, { show($0) }).id(page).transition(.opacity)
            }
        }
    }
    private func show(_ new: SettingsSub?) { withAnimation(Tokens.Motion.fade) { sub = new } }
}

// MARK: - Parts of the list

extension SettingsPage {
    /// Every page but 계정, which is the card above them.
    static var rows: [SettingsPage] { allCases.filter { $0 != .account } }

    var symbol: String {
        switch self {
        case .account: "person"
        case .plan: "ticket"
        case .shooting: "camera"
        case .saving: "square.and.arrow.down"
        case .sound: "speaker.wave.2"
        case .language: "globe"
        case .storage: "internaldrive"
        case .info: "info.circle"
        }
    }
    /// Where nothing vibrates the page is only about sound.
    @MainActor func title(in model: SettingsModel) -> String {
        self == .sound && !model.switches(.sound).contains(.haptics) ? L("소리") : title
    }
}

private struct SettingsListLabel: View {
    let model: SettingsModel
    let page: SettingsPage
    var isChosen = false
    @Environment(\.place) private var place

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: page.symbol).frame(width: 24).accessibilityHidden(true)
            Text(page.title(in: model)).fontWeight(isChosen ? .semibold : nil)
            Spacer(minLength: Tokens.Space.m)
            Text(model.value(page)).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.trailing)
        }
        .type(.body)
        .frame(minHeight: place.row)
        .accessibilityElement(children: .combine)
    }
}

/// Photo, name, plan and Moments of the person.
private struct AccountCard: View {
    let parts: AccountParts
    @Environment(\.place) private var place

    var body: some View {
        HStack(spacing: Tokens.Space.l) {
            AccountFace(parts: parts, size: place == .mac ? 48 : 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(parts.displayName).type(.headline)
                Text(parts.cardNote).type(.small).foregroundStyle(Tokens.Colors.ink2)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SettingsLoginCard: View {
    let parts: AccountParts

    var body: some View {
        Button { parts.account.openLogin() } label: {
            HStack(spacing: Tokens.Space.m) {
                AccountCard(parts: parts)
                SettingsArrow()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPress())
    }
}

#Preview("설정") {
    let app = AppModel.preview
    NavigationStack { SettingsView(model: app.settings) }.modifier(PlaceReader()).environment(app)
}
