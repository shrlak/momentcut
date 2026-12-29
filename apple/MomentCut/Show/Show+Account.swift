#if DEBUG
import Foundation
import MomentFeatures
import MomentServices

extension ShowRoom {
    @MainActor static var account: [Scene] {
        [
            Scene("login", signedIn: false) { $0.account.account.openLogin(reason: L("갤러리와 이용권을 다른 기기에서도 써요")) },
            Scene("signed-out", signedIn: false) { app in
                await runs(app, plan: .free)
                app.select(.settings)
            },
            Scene("news-ask") { app in
                await runs(app, plan: .pro)
                PreviewServer.changed["consent-get"] = #"{"sms":{"on":false,"at":null},"email":{"on":false,"at":null},"asked":false}"#
                await app.account.news.askOnce { false }
            },
            Scene("account") { await open($0) },
            Scene("profile") { app in
                await open(app, answers: ["profile-get": lockedProfile])
            },
            Scene("profile-new") { await open($0) },
            Scene("profile-lock") { app in
                await open(app)
                await app.account.profile.load()
                app.account.profile.name = "민지"
                app.account.profile.birthday = Day.calendar.date(from: DateComponents(year: 2004, month: 5, day: 14))
                app.account.profile.contactEmail = "test@example.com"
                app.account.profile.phone = PhoneNumber(country: "KR", number: "10-1234-5678")
                Task { await app.account.profile.save() }
            },
            Scene("moments") { await open($0, answers: ["wallet-get": wallet]) },
            Scene("trade", rest: 2) { await open($0) },
            Scene("invite") { await open($0) },
            Scene("news") { await open($0) },
            Scene("account-delete") { app in
                await open(app)
                app.account.account.startDeletion()
            },
            Scene("paywall", signedIn: false) { app in
                await runs(app, plan: .free)
                Task { _ = await app.account.plans.require(.duo) }
            },
            Scene("plan") { app in
                await runs(app, plan: .pro)
                app.show(.setting(.plan))
            },
            Scene("plan-free") { app in
                await runs(app, plan: .free)
                app.show(.setting(.plan))
            },
        ]
    }

    @MainActor private static func open(_ app: AppModel, answers: [String: String] = [:]) async {
        await runs(app, plan: .pro)
        PreviewServer.changed.merge(answers) { $1 }
        await app.account.load()
        app.show(.setting(.account))
    }

    private static let lockedProfile = #"{"profile":{"name":"민지","photo":"","phone":"+821012345678","contactEmail":"test@example.com","birthday":"2004-05-14","sellerName":"민지네 사진관","sellerAgreedAt":null,"locked":{"name":true,"birthday":true,"contactEmail":true}},"login":{"provider":"google","email":"minji@example.com"},"wallet":{"balance":12,"earned":0}}"#

    private static var wallet: String {
        func line(_ id: Int, _ kind: String, _ amount: Int, _ memo: String, daysAgo: Double) -> String {
            let at = Int(Sample.now.addingTimeInterval(-daysAgo * 86_400).timeIntervalSince1970 * 1000)
            return #"{"id":"\#(id)","kind":"\#(kind)","bucket":"balance","amount":\#(amount),"balanceAfter":null,"test":false,"memo":"\#(memo)","at":\#(at)}"#
        }
        let lines = [line(8, "purchase", -1, "벚꽃길", daysAgo: 5), line(7, "invite", 5, "invite", daysAgo: 18), line(6, "sale", 1, "봄 소풍", daysAgo: 27),
                     line(5, "purchase", -1, "둘이서", daysAgo: 41), line(4, "invite", 5, "invite", daysAgo: 60), line(3, "purchase", -1, "와인", daysAgo: 88),
                     line(2, "purchase", -1, "생일 케이크", daysAgo: 228), line(1, "birthday", 5, "birthday", daysAgo: 229)]
        return #"{"balance":12,"earned":0,"history":[\#(lines.joined(separator: ","))],"next":null,"mode":"live"}"#
    }
}
#endif
