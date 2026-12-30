import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// A page of the list.
struct SettingsContent: View {
    let page: SettingsPage
    @Environment(AppModel.self) private var app

    var body: some View {
        let model = app.settings
        switch page {
        case .account: AccountPage(parts: app.account)
        case .plan: PlansPage(model: app.account.offers)
        case .shooting: ShootingPage()
        case .saving: SavingPage(model: model, stamp: app.stamp)
        case .sound: SoundPage(title: page.title(in: model), model: model)
        case .language: LanguagePage(preferences: model.preferences)
        case .storage: StoragePage(model: model)
        case .info: InfoPage(model: model)
        }
    }
}

/// A page that such a page opens.
struct SettingsSubContent: View {
    let sub: SettingsSub
    @Environment(AppModel.self) private var app

    var body: some View {
        switch sub {
        case .stamp: StampPage(model: app.stamp)
        case .profile: ProfilePage(parts: app.account)
        case .moments: MomentsPage(model: app.account.moments)
        case .trade: TradePage()
        case .invite: InvitePage(model: app.account.invites)
        case .news: NewsPage(model: app.account.news)
        case .licences: LicencesPage()
        }
    }
}

private struct ShootingPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        SettingsBody(SettingsPage.shooting.title) {
            if let shoot = app.shooting as? ShootModel { ShootingOptions(model: shoot) }
        }
    }
}

private struct SavingPage: View {
    let model: SettingsModel
    let stamp: StampModel
    @Environment(\.openSub) private var open
    @Environment(\.place) private var place

    var body: some View {
        SettingsBody(SettingsPage.saving.title) {
            OptionGroup(L("저장 형식")) {
                SettingsRows {
                    ForEach(Preferences.SaveFormat.allCases, id: \.self) { format in
                        SettingsChoice(name: SettingsModel.note(format), note: format == .png ? "PNG" : "JPG", isChosen: model.preferences.values.saveFormat == format) {
                            model.preferences.values.saveFormat = format
                        }
                    }
                }
            }
            SettingsRows {
                ForEach(model.switches(.saving)) { OptionToggle($0, showsNote: true).frame(minHeight: place.row) }
                SettingsRow(name: L("날짜·날씨 도장"), value: stamp.summary) { open(.stamp) }
            }
        }
    }
}

private struct SoundPage: View {
    let title: String
    let model: SettingsModel
    @Environment(\.place) private var place

    var body: some View {
        SettingsBody(title) {
            SettingsRows {
                ForEach(model.switches(.sound)) { OptionToggle($0, showsNote: true).frame(minHeight: place.row) }
            }
        }
    }
}

private struct LanguagePage: View {
    let preferences: Preferences
    @Environment(\.place) private var place

    var body: some View {
        SettingsBody(SettingsPage.language.title) {
            SettingsRows {
                Line(name: L("앱 언어")) {
                    ValueMenu(text: preferences.language.name) {
                        Picker(L("앱 언어"), selection: Binding(get: { preferences.language }, set: { preferences.language = $0 })) {
                            ForEach(AppLanguage.allCases, id: \.self) { Text(verbatim: $0.name).tag($0) }
                        }
                        .pickerStyle(.inline)
                    }
                }
                .frame(minHeight: place.row)
            }
            SettingsNote(SettingsModel.languageNote)
        }
    }
}

private struct StoragePage: View {
    let model: SettingsModel

    var body: some View {
        SettingsBody(SettingsPage.storage.title) {
            SettingsRows {
                SettingsValue(name: L("갤러리 사진"), value: model.photosText)
                SettingsValue(name: L("내 프레임"), value: model.framesText)
            }
            SettingsRows {
                SettingsRow(name: L("갤러리 비우기"), opens: false, isRisk: true) { Task { await model.clearGallery() } }
                    .disabled(model.photoCount == 0).opacity(model.photoCount == 0 ? 0.35 : 1)
                SettingsRow(name: L("내 프레임 모두 지우기"), opens: false, isRisk: true) { Task { await model.clearFrames() } }
                    .disabled(model.frameCount == 0).opacity(model.frameCount == 0 ? 0.35 : 1)
            }
        }
        .onAppear { model.refresh() }
    }
}

private struct InfoPage: View {
    let model: SettingsModel
    @Environment(\.openSub) private var open

    var body: some View {
        SettingsBody(SettingsPage.info.title) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Moment Cut").font(.custom(Tokens.Fonts.brand, size: 30, relativeTo: .title).weight(.semibold).italic())
                SettingsNote(L("버전 {0}", model.version))
            }
            .accessibilityElement(children: .combine)
            links([.support, .permissions, .about])
            links([.privacy, .terms])
            SettingsRows { SettingsRow(name: L("오픈소스 라이선스")) { open(.licences) } }
        }
    }

    private func links(_ all: [SettingsModel.InfoLink]) -> some View {
        SettingsRows {
            ForEach(all, id: \.self) { link in SettingsRow(name: link.name) { model.open(link) } }
        }
    }
}

/// Work of others in this app, with the words their licences ask for.
private struct LicencesPage: View {
    private struct Licence: Identifiable { let id: String, text: String }
    /// The files LICENSE-….txt and OFL-….txt of the app.
    private static let all: [Licence] = (Bundle.main.urls(forResourcesWithExtension: "txt", subdirectory: nil) ?? []).compactMap { url in
        let parts = url.deletingPathExtension().lastPathComponent.split(separator: "-", maxSplits: 1)
        guard parts.count == 2, ["LICENSE", "OFL"].contains(parts[0]), let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return Licence(id: names[String(parts[1])] ?? String(parts[1]), text: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }.sorted { $0.id < $1.id }
    private static let names = ["AstaSans": "Asta Sans", "DancingScript": "Dancing Script", "IBMPlexSansKR": "IBM Plex Sans KR", "MountainsofChristmas": "Mountains of Christmas",
                                "NanumBrushScript": "Nanum Brush Script", "PlayfairDisplay": "Playfair Display", "SongMyung": "Song Myung"]
    @State private var open: String?

    var body: some View {
        SettingsBody(L("오픈소스 라이선스")) {
            SettingsRows {
                ForEach(Self.all) { one in
                    SettingsRow(name: one.id, opens: false) { withAnimation(Tokens.Motion.fade) { open = open == one.id ? nil : one.id } }
                        .accessibilityValue(open == one.id ? L("펼침") : L("접힘"))
                    if open == one.id { Text(verbatim: one.text).type(.small).foregroundStyle(Tokens.Colors.ink2).textSelection(.enabled).padding(.bottom, Tokens.Space.m) }
                }
            }
        }
    }
}
