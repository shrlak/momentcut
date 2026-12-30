import MomentFeatures
import MomentServices
import SwiftUI

/// 설정 › 계정
struct AccountPage: View {
    let parts: AccountParts
    @Environment(\.openSub) private var open

    var body: some View {
        if parts.account.isSignedIn {
            SettingsBody(SettingsPage.account.title) {
                person
                pages
                SettingsRows {
                    SettingsRow(name: L("로그아웃"), opens: false) { Task { await parts.account.signOut() } }
                    SettingsRow(name: L("계정 삭제"), opens: false, isRisk: true) { parts.account.startDeletion() }
                }
            }
            .task {
                await parts.load()
                await parts.invites.load()
                await parts.news.load()
            }
        } else {
            Nothing(head: L("로그인하면 이어서 쓸 수 있어요"), text: L("갤러리와 이용권을 다른 기기에서도 써요")) {
                Button(L("로그인")) { parts.account.openLogin() }.buttonStyle(.main)
            }
        }
    }

    private var person: some View {
        HStack(spacing: 18) {
            AccountFace(parts: parts, size: 84)
            VStack(alignment: .leading, spacing: 2) {
                Text(parts.displayName).type(.headline)
                Text(plan).type(.body).foregroundStyle(Tokens.Colors.ink2)
            }
        }
        .accessibilityElement(children: .combine)
    }
    private var plan: String { parts.offers.status.isEmpty ? parts.offers.currentName : parts.offers.status }

    private var pages: some View {
        SettingsRows {
            SettingsRow(name: L("프로필"), symbol: "person") { open(.profile) }
            SettingsRow(name: AppConfig.moneyName, symbol: "sparkles", value: parts.moments.balance?.formatted() ?? "") { open(.moments) }
            SettingsRow(name: L("구매와 판매"), symbol: "storefront") { open(.trade) }
            SettingsRow(name: L("친구 초대"), symbol: "gift", value: parts.invites.state.value.map { L("{0}명", $0.invited) } ?? "") { open(.invite) }
            SettingsRow(name: L("소식 받기"), symbol: "bell", value: news) { open(.news) }
        }
    }
    private var news: String {
        guard parts.news.state.value != nil else { return "" }
        let on = [parts.news.isOn(.sms) ? L("문자") : nil, parts.news.isOn(.email) ? L("이메일") : nil].compactMap { $0 }
        return on.isEmpty ? L("끔") : on.joined(separator: ", ")
    }
}

/// 설정 › 계정 › Moments
struct MomentsPage: View {
    let model: MomentsModel
    @Environment(\.place) private var place

    var body: some View {
        SettingsBody(AppConfig.moneyName) {
            SettingsLoad(model.state, retry: model.load) { wallet in
                VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.balanceText).type(.title).tracking(-1).contentTransition(.numericText())
                        Text(L("마켓에서 프레임을 받을 때 써요")).type(.body).foregroundStyle(Tokens.Colors.ink2)
                    }
                    .accessibilityElement(children: .combine)
                    if wallet.earned > 0 { SettingsValue(name: L("판매 수익"), value: model.earnedText) }
                    history
                }
            }
        }
        .task { await model.load(); await model.checkBirthday() }
    }

    private var history: some View {
        OptionGroup(L("내역")) {
            LazyVStack(alignment: .leading, spacing: 0) {
                if model.lines.isEmpty { SettingsNote(L("아직 내역이 없어요.")) }
                ForEach(model.lines) { SettingsValue(name: $0.title, note: note($0), value: $0.amount) }
                if model.hasMore {
                    Button(L("더 보기")) { Task { await model.loadMore() } }.buttonStyle(.quiet).disabled(model.isLoadingMore)
                }
                SettingsNote(model.moreError)
            }
        }
    }
    private func note(_ line: MomentsModel.Line) -> String {
        [line.note, line.isEarning ? L("판매 수익") : "", line.isTest ? L("테스트") : ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// 설정 › 계정 › 친구 초대
struct InvitePage: View {
    let model: InviteModel

    var body: some View {
        SettingsBody(L("친구 초대")) {
            SettingsLoad(model.state, retry: model.load) { info in
                if model.isOff {
                    Nothing(head: L("지금은 친구를 초대할 수 없어요")) { EmptyView() }.padding(.top, 80)
                } else {
                    VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                        words(info)
                        SettingsRows {
                            SettingsValue(name: L("초대한 친구"), note: info.earned > 0 ? model.received : nil, value: L("{0}명 중 {1}명", info.max, info.invited))
                        }
                        actions
                        SettingsNote(model.hint)
                    }
                }
            }
        }
        .task { await model.load() }
    }

    private func words(_ info: InviteInfo) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
            Text(L("친구가 오면 둘 다 {0} Moments", info.perInvite)).type(.headline).accessibilityAddTraits(.isHeader)
            Text(model.isFull ? model.fullText : L("{0}명까지 초대할 수 있어요.", info.max)).type(.body).foregroundStyle(Tokens.Colors.ink2)
        }
    }

    @ViewBuilder private var actions: some View {
        if let link = model.link {
            VStack(spacing: Tokens.Space.s) {
                ShareLink(item: link, message: Text(model.shareText)) { Text(L("초대 링크 보내기")) }.buttonStyle(.main)
                Button(L("링크 복사")) { model.copyLink() }.buttonStyle(.quiet)
                SettingsNote(model.message)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// 설정 › 계정 › 소식 받기
struct NewsPage: View {
    let model: NewsModel

    var body: some View {
        SettingsBody(L("소식 받기")) {
            SettingsLoad(model.state, retry: model.load) { _ in
                VStack(alignment: .leading, spacing: Tokens.Space.l) {
                    SettingsRows {
                        ForEach(NewsModel.Channel.allCases, id: \.self) { channel in
                            SettingsToggle(name: NewsWords.name(channel), note: note(channel), isOn: Binding(get: { model.isOn(channel) }, set: { on in Task { await model.set(channel, on) } }))
                                .disabled(model.saving != nil)
                        }
                    }
                    SettingsNote(L("새 프레임과 혜택을 알려 드려요. 언제든 끌 수 있어요."))
                    SettingsNote(model.hint)
                    SettingsNote(model.message)
                }
            }
        }
        .task { await model.load() }
    }

    /// The day of the last answer, else what a yes means.
    private func note(_ channel: NewsModel.Channel) -> String {
        let answer = model.note(channel)
        return answer.isEmpty ? NewsModel.name(channel) : answer
    }
}

enum NewsWords {
    static func name(_ channel: NewsModel.Channel) -> String { channel == .sms ? L("문자로 받기") : L("이메일로 받기") }
}
