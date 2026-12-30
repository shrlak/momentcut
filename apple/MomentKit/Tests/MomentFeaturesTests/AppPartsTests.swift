import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices

/// Small functions of many screens, tried in the whole app with its stand-ins: what buttons open, which choices there are, what texts say.
@MainActor @Suite struct AppPartsTests {
    let app = AppModel(devices: .preview, makers: .preview)
    var system: PreviewSystem { app.devices.system as! PreviewSystem }
    func signIn() async { let run = Task { await app.account.start() }; await settle { app.account.account.isSignedIn && app.account.plans.isOpen(.event) }; run.cancel() }

    @Test func theLoginWindow() {
        let account = app.account.account
        #expect(account.providers == [.google, .kakao], "Apple login is off for now")
        #expect(account.providers.map(AccountModel.buttonText) == ["Google 계정으로 로그인", "카카오 로그인"])
        account.openTerms(); account.openPrivacy(); account.openSupport()
        #expect(system.opened.map(\.lastPathComponent) == ["terms.html", "privacy.html", "support.html"])
        #expect(AccountModel.doneText(complete: true).contains("Moments 기록을 지웠어요") && AccountModel.doneText(complete: false).contains("아직 자동으로 지우지 못했어요"))
    }
    @Test func theTopOfTheScreen() async {
        #expect(AppModel(devices: .preview(signedIn: false), makers: Makers(shooting: { _ in PreviewShooting() }, edit: { _ in PreviewWork() }, finish: { _ in PreviewWork() }, studio: { _, _ in PreviewWork() })).header.accountLabel == "로그인")
        #expect(app.header.accountLabel == "계정: 민지")
        await signIn(); await app.account.load()
        #expect(app.header.accountLabel == "계정: 민지" && app.header.photo == nil && app.header.initial == "민" && app.header.eventBadge == "행사 모드")
    }
    @Test func inviteAndSaleTexts() async {
        await signIn(); await app.account.load(); await app.account.invites.load()
        let invites = app.account.invites
        #expect(invites.shareText == "Moment Cut으로 같이 네컷 찍어요. 이 링크로 가입하면 5 Moments를 받아요." && invites.fullText == "5명을 모두 초대했어요. 고마워요.")
        #expect(app.account.profile.payoutText.contains("아직 준비 중이에요"))
    }
    @Test func anEventIsSetUp() async {
        await signIn()
        let mode = app.eventMode, kiosk = app.devices.kiosk as! PreviewKiosk
        #expect(mode.idleChoices == EventMode.idleChoices && mode.idleChoices.contains(EventMode().idle))
        #expect(mode.suggestsGuidedAccess)
        kiosk.isGuidedAccessOn = true; #expect(!mode.suggestsGuidedAccess)
        await mode.open(); #expect(mode.setup != nil)
        mode.cancelSetup(); #expect(mode.setup == nil && !mode.isOn && !kiosk.isKiosk)
        for kind in EventKind.allCases {
            app.eventKit.form.choose(kind)
            #expect(app.eventKit.phrases == kind.phrases && app.eventKit.swatches == kind.swatches && !kind.phrases.isEmpty && !kind.swatches.isEmpty)
        }
    }
    @Test func theMarketByCountry() {
        let market = app.market, all = market.official
        #expect(all.count == officialFrames.count)
        market.show(.kr); let korea = market.official
        #expect(market.country == .kr && !korea.isEmpty && korea.count < all.count && korea.allSatisfy { $0.country == "kr" })
        market.show(.us); #expect(market.official.count + korea.count == all.count)
        market.show(MarketModel.Country?.none); #expect(market.official.count == all.count)
        market.open(all[0]); #expect(market.officialItem!.note.hasPrefix("무료예요"))
    }
    @Test func guestsAndSaving() {
        #expect(app.guestsHost.photoCountText == "받은 사진 0장" && app.guestsHost.guestCountText == "연결된 손님 0명")
        #expect(Preferences.PoseHelp.allCases.map(SettingsModel.name) == ["끄기", "따라 하기", "미션"])
        #expect(SettingsModel.note(.png) == "선명하게" && SettingsModel.note(.jpg) == "용량이 작게")
    }
    /// One capsule opens itself; for several the list opens.
    @Test func openedCapsules() async {
        let time = ManualClock(), app = AppModel(devices: .preview, makers: .preview, clock: time.clock)
        func keep(_ title: String) async {
            let maker = app.capsules.maker(for: FinishedPhoto(image: StubImage("strip", 1200, 3600), frame: FrameConfig(), layout: "strip", edition: "basic", signature: title))
            maker.title = title; await maker.create()
        }
        app.openCapsuleNote(); #expect(app.cover == nil && app.section == .shoot)
        await keep("하나")
        app.openCapsuleNote(); #expect(app.cover == nil, "it opens after a year")
        await time.advance(370 * 86400); app.capsules.refresh()
        app.openCapsuleNote()
        guard case .capsule(let model) = app.cover else { Issue.record("no capsule"); return }
        #expect(model.title == "하나")
        await app.closeCover(); await keep("둘")
        await time.advance(370 * 86400); app.capsules.refresh()
        app.openCapsuleNote(); #expect(app.section == .gallery && app.path(.gallery) == [.gifts])
    }
}
