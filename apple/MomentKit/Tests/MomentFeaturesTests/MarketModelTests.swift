import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices

@MainActor @Suite struct MarketModelTests {
    let t = MarketStage()
    typealias S = MarketStage

    @Test func loadsPageByPage() async {
        t.server.on("market-list", S.page([S.item("a"), S.item("b", price: 1)], next: 24))
        t.server.on("market-list", S.page([S.item("b", price: 1), S.item("c", owned: true)], next: 504))
        #expect(t.market.state.isLoading)
        await t.market.load()
        #expect(t.market.cards.map(\.id) == ["a", "b"] && t.market.hasMore)
        await t.market.loadMore()
        // The frame that came twice is there once, and there is nothing behind the server's last page.
        #expect(t.market.cards.map(\.id) == ["a", "b", "c"] && !t.market.hasMore)
        await t.market.loadMore()
        #expect(t.server.bodies("market-list").map { $0["offset"] as? Int } == [0, 24])
        #expect(t.market.cards.map(\.tagText) == ["무료 나눔", "1 Moments", "받음"])
        #expect(t.market.cards[0].cardText == "민지 · 생일 · ♥ 2 · ★ 4.5")
    }

    @Test func saysWhyThereIsNothing() async {
        t.server.on("market-list", "", 0)
        await t.market.load()
        guard case .failed(let text, true) = t.market.state else { Issue.record("not failed"); return }
        #expect(text == "인터넷 연결을 확인해 주세요.")
        t.server.reset("market-list")
        t.server.on("market-list", S.page([]))
        await t.market.load()
        #expect(t.market.emptyText == "아직 올라온 프레임이 없어요. 첫 프레임을 올려 보세요.")
        t.market.search("곰"); await settle { t.market.search == "곰" && t.market.emptyText != nil }
        #expect(t.market.emptyText == "찾는 프레임이 없어요. 다른 말로 찾아보세요.")
        await t.market.show(.owned)
        #expect(t.market.emptyText == "아직 받은 프레임이 없어요.")
        // A failed refresh keeps the list.
        t.server.reset("market-list"); t.server.on("market-list", #"{"error":"rate_limited"}"#, 429)
        await t.market.refresh()
        #expect(t.market.state.value != nil && t.lastSaid == "요청이 많아요. 잠시 뒤 다시 해 주세요.")
        t.server.reset("market-list"); t.server.on("market-list", #"{"error":"not_configured"}"#, 503)
        await t.market.load()
        guard case .failed(let closed, false) = t.market.state else { Issue.record("not failed"); return }
        #expect(closed.hasPrefix("다른 사람이 만든 프레임을 나누는 마켓은 준비 중이에요."))
    }
    func settle(_ done: () -> Bool) async { for _ in 0..<200 where !done() { try? await Task.sleep(for: .milliseconds(5)) } }

    @Test func aFailedNextPageCanBeTriedAgain() async {
        t.server.on("market-list", S.page([S.item("a")], next: 24))
        t.server.on("market-list", "", 0)
        t.server.on("market-list", S.page([S.item("b")]))
        await t.market.load(); await t.market.loadMore()
        #expect(t.market.moreError == "인터넷 연결을 확인해 주세요." && t.market.cards.count == 1 && !t.market.isLoadingMore)
        await t.market.loadMore()
        #expect(t.market.moreError == nil && t.market.cards.count == 2)
    }

    @Test func searchesWhenTypingStops() async {
        t.server.on("market-list", S.page([]))
        t.market.search("겨"); t.market.search("겨울 ")
        await settle { !t.market.state.isLoading }
        #expect(t.server.bodies("market-list").count == 1 && t.server.bodies("market-list")[0]["q"] as? String == "겨울")
        await t.market.show(.bday)
        await t.market.show(.popular)
        let last = t.server.bodies("market-list").last!
        #expect(last["edition"] as? String == "bday" && last["sort"] as? String == "popular")
    }

    @Test func gotFramesNeedALogin() async {
        t.server.on("market-list", S.page([]))
        t.signedIn = false; t.signsIn = false
        await t.market.show(.owned)
        #expect(t.market.sort == .new && t.asked == ["로그인하면 프레임을 받고 올릴 수 있어요"] && t.server.calls.isEmpty)
        #expect(t.market.balanceText == "Moments")
        await t.market.openWallet()
        #expect(t.wallet == 0)
        t.signsIn = true
        await t.market.show(.owned)
        #expect(t.market.sort == .owned && t.market.balanceText == "5 Moments")
        await t.market.openWallet()
        #expect(t.wallet == 1)
        t.signedIn = false
        await t.market.accountChanged()
        #expect(t.market.sort == .new)
    }

    @Test func hidesSellers() async {
        t.memory.hide(seller: "bad")
        t.server.on("market-list", S.page([S.item("a", seller: "bad")], next: 24))
        t.server.on("market-list", S.page([S.item("b"), S.item("c", seller: "bad", mine: true)]))
        await t.market.load()
        // The next page comes by itself when everything on the first one is hidden.
        #expect(t.market.cards.map(\.id) == ["b", "c"] && t.market.hiddenSellersText == "숨긴 판매자 1명 다시 보기")
        t.market.showHiddenSellers()
        #expect(t.market.cards.count == 3 && t.market.hiddenSellersText == nil)
        t.server.on("market-item", S.detail(S.item("b")))
        await t.market.open("b")
        t.market.item?.hideSeller()
        #expect(t.market.item == nil && t.market.cards.map(\.id) == ["a", "c"] && t.lastSaid == "이 기기에서 이 판매자의 프레임을 숨겼어요")
    }

    @Test func showsOfficialFrames() async throws {
        let m = t.market
        #expect(m.official.count == 20 && officialFrames.allSatisfy { $0.id.count == 16 })
        m.show(.us); #expect(m.official.count == 10)
        m.show(.kr); await m.show(.grad)
        #expect(m.showsOfficial == !m.official.isEmpty)
        m.show(nil as MarketModel.Country?); await m.show(nil as FrameEdition?)
        t.server.on("market-list", S.page([S.item("mc-kr-seollal___"), S.item("a")]))
        m.search("복주머니"); await settle { m.search == "복주머니" && m.state.value != nil }
        #expect(m.official.map(\.id) == ["mc-kr-seollal___"] && m.cards.map(\.id) == ["a"])
        let frame = m.official[0]
        #expect(m.officialTag(frame) == "무료" && m.preview(of: frame) != nil)
        t.signedIn = false
        m.open(frame)
        let sheet = try #require(m.officialItem)
        #expect(sheet.byText == "Moment Cut 공식 · 음력 1월 1일 · 설날 에디션" && sheet.getTitle == "무료로 받기")
        sheet.shape = .of("grid9")
        #expect((sheet.preview(scale: 0.3) as? StubImage)?.name == "preview:grid9")
        m.frames.show(.market)
        await sheet.get()
        #expect(m.officialItem == nil && m.frames.section == .mine && t.lastSaid == "\"설날 · 복주머니\"을 내 프레임에 넣었어요" && t.asked.isEmpty)
        #expect(t.store.frames[0].cfg == frame.config && m.officialTag(frame) == "받음")
        m.open(frame)
        #expect(m.officialItem?.getTitle == "내 프레임에 한 번 더 넣기")
    }

    /// The frames of the app are the ones the website offers.
    @Test func officialFramesAreTheWebsites() throws {
        var root = URL(fileURLWithPath: #filePath)
        while root.path != "/", !FileManager.default.fileExists(atPath: root.appendingPathComponent("frames/official.json").path) { root.deleteLastPathComponent() }
        // Outside the repository there is nothing to compare with.
        guard let index = try? Data(contentsOf: root.appendingPathComponent("frames/official.json")) else { return }
        let items = try #require((try JSONSerialization.jsonObject(with: index) as? [String: Any])?["items"] as? [[String: Any]])
        #expect(items.count == officialFrames.count)
        for item in items {
            let frame = try #require(officialFrames.first { $0.id == item["id"] as? String })
            let file = try #require(FrameFile(json: try String(contentsOf: root.appendingPathComponent(item["file"] as! String), encoding: .utf8)))
            #expect(file.cfg == frame.config && file.name == frame.name)
            #expect(frame.nameEn == item["nameEn"] as? String && frame.when == item["when"] as? String && frame.desc == item["desc"] as? String && frame.tags == item["tags"] as? [String])
        }
    }
}

@MainActor @Suite struct MarketItemTests {
    let t = MarketStage()
    typealias S = MarketStage
    func open(_ item: String, reviews: String = "", admin: Bool = false) async -> MarketItemModel {
        t.server.on("market-item", S.detail(item, reviews: reviews, admin: admin))
        await t.market.open("a")
        return t.market.item!
    }

    @Test func showsAFrame() async {
        let m = await open(S.item("a", pictures: 1), reviews: #"{"rating":4,"body":"좋아요","author":"구매자","at":1,"mine":false}"#)
        #expect(m.byText == "민지 · 생일 · 세로 · 3명이 받았어요" && m.picturesNote != nil && m.statusText == nil)
        #expect(m.reviewsTitle == "후기 2개 · ★ 4.5" && m.reviews.count == 1 && m.reviewsEmptyText == nil && !m.canReview)
        #expect(m.action == .free && m.actionTitle == "무료로 받기" && m.buyNote == nil && m.shapes.map(\.id) == ["strip", "wide", "square"])
        #expect((m.preview(scale: 0.2) as? StubImage)?.name == "preview:strip")
        m.shape = .of("wide")
        #expect((m.preview(scale: 0.2) as? StubImage)?.name == "preview:wide")
    }

    @Test func saysWhenAFrameIsGone() async {
        t.server.on("market-item", #"{"error":"not_found"}"#, 404)
        await t.market.open("a")
        guard case .failed(let text, false) = t.market.item!.state else { Issue.record("not failed"); return }
        #expect(text == "프레임을 찾지 못했어요." && t.market.item!.action == .none)
        for (status, words) in [("hidden", "검토 중"), ("blocked", "운영 정책")] {
            t.server.reset("market-item")
            let m = await open(S.item("a", status: status))
            #expect(m.action == .none && m.statusText?.contains(words) == true)
        }
    }

    @Test func getsAFreeFrame() async throws {
        let m = await open(S.item("a"))
        t.server.on("market-buy", #"{"ok":true,"owned":true}"#)
        t.server.on("market-download", try S.download())
        t.market.frames.show(.market)
        await m.get()
        #expect(t.talk.asked.isEmpty && t.store.frames[0].name == "겨울 프레임" && t.memory.got["a"]?.v == 2 && t.memory.got["a"]?.price == 0)
        #expect(t.market.item == nil && t.market.frames.section == .mine && t.lastSaid == "\"겨울 프레임\"을 내 프레임에 넣었어요" && !m.isBusy && m.message.isEmpty)
        #expect(m.action == .addAgain && m.actionTitle == "내 프레임에 넣기")
        await m.get()
        #expect(t.store.frames.count == 2 && t.server.bodies("market-buy").count == 1)
    }

    @Test func paysOnceEvenWhenTheAnswerIsLost() async throws {
        let m = await open(S.item("a", price: 1))
        #expect(m.actionTitle == "1 Moments로 사기" && m.buyNote != nil)
        t.talk.answer = false
        await m.get()
        #expect(t.server.bodies("market-buy").isEmpty)
        #expect(t.talk.asked[0].title == "1 Moments로 살까요?" && t.talk.asked[0].message.hasPrefix("내 Moments 5 Moments → 4 Moments\n") && !t.talk.asked[0].destructive)
        t.talk.answer = true
        t.server.on("market-buy", "", 0)
        t.server.on("market-buy", #"{"ok":true,"owned":true,"already":true}"#)
        t.server.on("market-download", try S.download())
        await m.get()
        #expect(m.message == "인터넷 연결을 확인해 주세요." && m.action == .buy)
        await m.get()
        let sent = t.server.bodies("market-buy")
        let names = Set(sent.map { $0["idem"] as! String })
        #expect(sent.count == 2 && names.count == 1 && names.first!.wholeMatch(of: #/[A-Za-z0-9_-]{8,64}/#) != nil && sent[0]["price"] as? Int == 1)
        #expect(t.store.frames.count == 1 && t.memory.got["a"]?.price == 1)
    }

    @Test func saysWhatIsMissing() async {
        let m = await open(S.item("a", price: 1))
        t.balance = 0
        await m.get()
        #expect(m.message == "Moments가 모자라요. 1 Moments가 더 필요해요." && t.talk.asked.isEmpty && t.server.bodies("market-buy").isEmpty)
        t.balance = nil
        t.server.on("market-buy", #"{"error":"insufficient_credits","need":1}"#, 402)
        await m.get()
        #expect(t.talk.asked[0].message.hasPrefix("1 Moments가 빠져요.") && m.message == "Moments가 모자라요. 1 Moments가 더 필요해요.")
    }

    @Test func showsANewPrice() async {
        let m = await open(S.item("a"))
        t.server.reset("market-item"); t.server.on("market-item", S.detail(S.item("a", price: 1)))
        t.server.on("market-buy", #"{"error":"price_changed","limit":1}"#, 409)
        await m.get()
        #expect(m.message == "가격이 바뀌었어요. 다시 확인해 주세요." && m.action == .buy && t.store.frames.isEmpty)
    }

    @Test func aFrameThatDidNotArriveStaysMine() async {
        let m = await open(S.item("a"))
        t.server.on("market-buy", #"{"ok":true}"#)
        t.server.on("market-download", #"{"file":"nonsense","version":1}"#)
        await m.get()
        #expect(m.message == "내 프레임에 넣지 못했어요." && m.action == .addAgain && t.market.item != nil)
        t.server.reset("market-download"); t.server.on("market-download", #"{"error":"blocked"}"#, 451)
        await m.get()
        #expect(m.message == "운영 정책에 따라 내려간 프레임이에요.")
    }

    @Test func signsInFirst() async {
        let m = await open(S.item("a", price: 1))
        t.signedIn = false; t.signsIn = false
        await m.get(); await m.like()
        #expect(await !m.startReport() && t.asked.count == 3 && t.server.calls.count == 1)
        // After the login it turns out that the account has the frame: nothing is bought.
        t.signsIn = true
        t.server.reset("market-item"); t.server.on("market-item", S.detail(S.item("a", price: 1, owned: true)))
        await m.get()
        #expect(t.server.bodies("market-buy").isEmpty && t.server.bodies("market-download").count == 1)
    }

    @Test func likes() async {
        t.server.on("market-list", S.page([S.item("a")]))
        await t.market.load()
        let m = await open(S.item("a"))
        t.server.on("market-like", #"{"liked":true,"likes":9}"#)
        await m.like()
        #expect(m.item?.isLiked == true && m.item?.likes == 9 && t.market.cards[0].likes == 9 && t.server.bodies("market-like")[0]["on"] as? Bool == true)
        await m.like()
        #expect(t.server.bodies("market-like")[1]["on"] as? Bool == false)
    }

    @Test func reviews() async {
        let mine = #"{"rating":3,"body":"괜찮아요","author":"구매자","at":1,"mine":true}"#
        let m = await open(S.item("a", owned: true))
        #expect(m.canReview && m.reviewTitle == "후기 남기기" && m.stars == 5 && m.reviewsEmptyText == "아직 후기가 없어요.")
        m.stars = 3; m.reviewText = String(repeating: "가", count: 310)
        #expect(m.reviewText.count == 300)
        m.reviewText = "괜찮아요"
        t.server.on("market-review", #"{"ok":true}"#)
        t.server.reset("market-item"); t.server.on("market-item", S.detail(S.item("a", owned: true), reviews: mine))
        await m.sendReview()
        #expect(m.message == "후기를 남겼어요." && m.reviewTitle == "후기 고치기" && t.server.bodies("market-review")[0]["rating"] as? Int == 3)
        await m.load()
        await t.market.open("a")
        #expect(t.market.item?.stars == 3 && t.market.item?.reviewText == "괜찮아요")
        await m.deleteReview()
        #expect(m.message == "후기를 지웠어요" && t.server.bodies("market-review").last?["remove"] as? Bool == true)
        let own = MarketStage()
        own.server.on("market-item", S.detail(S.item("a", mine: true, owned: true)))
        await own.market.open("a")
        #expect(own.market.item?.canReview == false)
    }

    @Test func reports() async {
        let m = await open(S.item("a"))
        t.server.on("market-report", #"{"error":"rate_limited"}"#, 429)
        t.server.on("market-report", #"{"ok":true}"#)
        #expect(await !m.report(.spam, note: "") && m.message == "요청이 많아요. 잠시 뒤 다시 해 주세요.")
        #expect(await m.report(.spam, note: " 광고 ") && t.lastSaid == "신고를 받았어요. 확인할게요." && t.server.bodies("market-report")[1]["note"] as? String == "광고")
    }

    @Test func takesAnOwnFrameDown() async {
        t.server.on("market-list", S.page([]))
        let m = await open(S.item("a", mine: true))
        #expect(m.isMine && m.action == .addAgain)
        m.hideSeller()
        #expect(t.memory.hiddenSellers.isEmpty)
        t.server.on("market-delete", #"{"error":"forbidden"}"#, 403)
        t.server.on("market-delete", #"{"ok":true}"#)
        await m.takeDown()
        #expect(m.message == "권한이 없어요." && t.market.item != nil)
        await m.takeDown()
        #expect(t.market.item == nil && t.lastSaid == "마켓에서 내렸어요")
    }

    @Test func runsTheMarket() async {
        t.server.on("market-list", S.page([])); t.server.on("market-admin", #"{"ok":true}"#)
        let plain = await open(S.item("a"))
        await plain.admin(.hide)
        #expect(!plain.isAdmin && t.server.bodies("market-admin").isEmpty)
        t.server.reset("market-item")
        let m = await open(S.item("a"), admin: true)
        await m.admin(.hide)
        #expect(m.message == "숨기기 완료" && t.server.bodies("market-admin")[0]["action"] as? String == "hide")
    }

    @Test func saysEveryServerError() {
        let texts = [
            "bad_frame": "이 프레임은 올릴 수 없어요. 글자에 링크나 기호(<, >)가 있으면 빼 주세요.", "bad_title": "제목을 2글자 이상 적어 주세요.", "bad_price": "가격을 다시 골라 주세요.",
            "bad_image": "미리보기를 만들지 못했어요.", "own_item": "내가 올린 프레임이에요.", "seller_required": "판매자 이름과 판매자 약관 동의가 먼저 필요해요.", "forbidden": "권한이 없어요.",
            "license_required": "먼저 받거나 사야 해요.", "not_found": "프레임을 찾지 못했어요.", "not_available": "지금은 받을 수 없는 프레임이에요.", "price_changed": "가격이 바뀌었어요. 다시 확인해 주세요.",
            "too_many_items": "올릴 수 있는 프레임 수를 다 썼어요. 안 쓰는 프레임을 내려 주세요.", "too_large": "프레임 파일이 너무 커요. 그림이나 로고를 더 작은 이미지로 바꿔 주세요.",
            "daily_cap": "오늘은 더 올릴 수 없어요. 내일 다시 해 주세요.", "rate_limited": "요청이 많아요. 잠시 뒤 다시 해 주세요.", "blocked": "운영 정책에 따라 내려간 프레임이에요.",
            "storage_full": "마켓 저장 공간이 가득 찼어요.", "not_configured": "아직 준비 중이에요.", "login_required": "로그인이 필요해요.", "auth": "로그인이 필요해요.",
            "network": "인터넷 연결을 확인해 주세요.", "timeout": "인터넷 연결을 확인해 주세요.", "conflict": "잠시 뒤 다시 해 주세요.", "bad_request": "잠시 뒤 다시 해 주세요.",
            "insufficient_credits": "Moments가 모자라요.", "bad_seller_name": "판매자 이름은 2글자 이상이에요.",
        ]
        for (code, text) in texts { #expect(MarketTexts.error(APIError(code)) == text) }
    }
}

@MainActor @Suite struct MarketUploadTests {
    let t = MarketStage()
    typealias S = MarketStage
    static let ready = #"{"profile":{"sellerName":"민지","sellerAgreedAt":5}}"#
    func open() async -> MarketUploadModel {
        t.server.on("market-list", S.page([]))
        await t.market.startUpload()
        return t.market.upload!
    }

    @Test func sendsAFrame() async throws {
        let second = t.save("둘"); let first = try t.saveWithPicture("하나", ["strip", "grid6"])
        t.server.on("profile-get", Self.ready)
        t.server.on("market-upload", #"{"item":\#(S.item("n", title: "하나", mine: true))}"#)
        let m = await open()
        #expect(m.picked == first.id && m.title == "하나" && m.price == 0 && m.prices == [0, 1] && m.priceTitle(0) == "무료 나눔 (0 Moments)" && m.priceTitle(1) == "1 Moments")
        #expect(!m.needsSeller && !m.needsTerms && m.pictureNote != nil)
        m.pick(second); #expect(m.title == "둘" && m.pictureNote == nil)
        m.title = "내 제목"; m.pick(first); #expect(m.title == "내 제목")
        m.pick(nil); #expect(m.picked == first.id)
        m.tags = "#겨울 #가족"; m.about = String(repeating: "a", count: 500)
        await m.send()
        #expect(m.message == "직접 만든 프레임인지 확인해 주세요." && t.server.bodies("market-upload").isEmpty)
        m.madeItMyself = true
        await m.send()
        let sent = try #require(t.server.bodies("market-upload").first)
        #expect(sent["title"] as? String == "내 제목" && (sent["description"] as? String)?.count == 400 && sent["price"] as? Int == 0 && sent["id"] == nil)
        // The first quality that fits 115 KB: 180 px wide × 1000 × 0.58 in this stand-in.
        #expect(Data(base64Encoded: sent["thumb"] as! String)!.count == Int(600 * 0.3 * 1000 * 0.58))
        let file = try #require(try JSONSerialization.jsonObject(with: Data((sent["file"] as! String).utf8)) as? [String: Any])
        #expect(Set(file.keys) == ["kind", "v", "name", "edition", "created", "cfg", "images"] && file["v"] as? Int == 2)
        #expect(Set(((file["cfg"] as! [String: Any])["overlay"] as! [String: Any]).keys) == ["pos", "strip"] && (file["images"] as! [String: Any]).count == 1)
        #expect(t.market.upload == nil && t.market.sort == .new && t.market.frames.section == .market && t.lastSaid == "\"하나\"을 마켓에 올렸어요")
    }

    @Test func asksForTheSellerOnce() async {
        t.save("하나")
        t.server.on("profile-get", #"{"profile":{"sellerName":"","sellerAgreedAt":null}}"#)
        t.server.on("profile-get", Self.ready)
        t.server.on("profile-update", #"{"profile":{}}"#)
        t.server.on("market-upload", #"{"error":"bad_frame"}"#, 400)
        let m = await open()
        m.madeItMyself = true
        #expect(m.needsSeller && m.needsTerms && m.termsURL.absoluteString == "https://shrlak.github.io/momentcut/terms.html#market")
        await m.send(); #expect(m.message == "판매자 이름은 2글자 이상이에요.")
        m.sellerName = "민지"
        await m.send(); #expect(m.message == "판매자 약관 동의가 필요해요.")
        m.agreesToTerms = true
        await m.send()
        #expect(m.message.hasPrefix("이 프레임은 올릴 수 없어요.") && !m.needsSeller && t.market.upload != nil && !m.isBusy)
        await m.send()
        let sent = t.server.bodies("profile-update")
        #expect(sent.count == 1 && sent[0]["sellerName"] as? String == "민지" && sent[0]["sellerAgree"] as? Bool == true && t.server.bodies("market-upload").count == 2)
    }

    @Test func changesAnItem() async throws {
        t.save("하나")
        t.server.on("profile-get", Self.ready)
        t.server.on("market-list", S.page([])); t.server.on("market-item", S.detail(S.item("a", title: "겨울", mine: true)))
        t.server.on("market-upload", #"{"item":\#(S.item("a"))}"#)
        await t.market.open("a")
        await t.market.item?.edit()
        #expect(t.market.item == nil)
        let m = try #require(t.market.upload)
        #expect(m.picked == nil && m.title == "겨울" && m.about == "눈" && m.tags == "#겨울 #가족" && m.heading == "마켓 프레임 고치기" && !m.isEmpty)
        m.madeItMyself = true
        await m.send()
        let sent = t.server.bodies("market-upload")[0]
        #expect(sent["id"] as? String == "a" && sent["file"] == nil && sent["thumb"] == nil && t.lastSaid == "고쳤어요" && t.market.upload == nil)
    }

    @Test func stopsBeforeSendingABrokenOrTooLargeFrame() async throws {
        let gone = try t.saveWithPicture("하나")
        for id in gone.cfg.pictureIDs { t.files.remove("frames/pictures/" + id) }
        t.server.on("profile-get", Self.ready)
        let m = await open()
        m.madeItMyself = true
        await m.send()
        #expect(m.message == "프레임 그림을 찾을 수 없어요. 프레임을 고친 뒤 다시 올려 주세요.")
        m.pick(t.save("로고") { $0.logo = .init(src: "data:image/png;base64," + String(repeating: "A", count: 900 * 1024)) })
        await m.send()
        #expect(m.message.hasPrefix("프레임 파일이 너무 커요.") && t.server.bodies("market-upload").isEmpty)
        m.title = "가"
        await m.send()
        #expect(m.message == "제목을 2글자 이상 적어 주세요.")
    }

    @Test func offersToMakeAFrame() async {
        t.server.on("profile-get", "", 0)
        let m = await open()
        guard case .failed(_, true) = m.state else { Issue.record("not failed"); return }
        #expect(m.isEmpty && m.emptyText == "올릴 내 프레임이 없어요. 내 프레임에서 먼저 만들어 주세요.")
        await m.makeFrame()
        #expect(t.market.upload == nil && t.market.frames.studio != nil && t.market.frames.section == .mine)
        t.signedIn = false; t.signsIn = false
        await t.market.startUpload()
        #expect(t.market.upload == nil)
    }
}

@MainActor @Suite struct MarketAccountTests {
    let t = MarketStage()
    typealias S = MarketStage

    @Test func showsSales() async {
        t.signedIn = false
        let m = SalesModel(market: t.market)
        await m.load()
        #expect(m.isLocked && t.server.calls.isEmpty)
        t.server.on("market-sales", #"{"items":[{"id":"i","title":"겨울","price":0,"status":"hidden","sales":12,"likes":0,"rating":null,"earned":3,"createdAt":1}],"sales":[{"id":"s","itemId":"i","title":"겨울","price":1,"fee":0,"share":1,"commissionBps":0,"test":false,"at":1000}],"earned":1234,"commissionBps":0,"payouts":false,"test":false}"#)
        await m.signIn()
        #expect(!m.isLocked && m.earnedText == "1,234" && m.countText == "1" && m.feeText == "0%" && m.emptyText == nil && m.note.hasPrefix("판매 금액의 0%는"))
        #expect(m.priceText(m.listings[0]) == "무료 · 숨김(검토 중)" && m.resultText(m.listings[0]) == "12회 · 수익 3")
        #expect(m.detailText(m.recent[0]) == "1 Moments − 수수료 0" && m.shareText(m.recent[0]) == "+1" && m.date(m.recent[0]) == Date(timeIntervalSince1970: 1))
        t.server.on("market-item", S.detail(S.item("i", mine: true)))
        await m.open(m.listings[0])
        #expect(t.market.item?.isMine == true)
        t.server.reset("market-sales"); t.server.on("market-sales", #"{"items":[],"sales":[],"earned":0,"commissionBps":0,"test":false}"#)
        await m.load()
        #expect(m.emptyText?.hasPrefix("아직 올린 프레임이 없어요.") == true)
    }

    @Test func listsEverythingThatWasBought() async throws {
        let m = OwnedFramesModel(market: t.market)
        t.server.on("market-list", S.page([S.item("a", status: "deleted", owned: true)], next: 24))
        t.server.on("market-list", S.page([S.item("b", price: 1, owned: true)]))
        t.server.on("market-download", try S.download())
        await m.load()
        #expect(m.state.value?.map(\.id) == ["a", "b"] && t.server.bodies("market-list").allSatisfy { $0["sort"] as? String == "owned" })
        #expect(m.lineText(m.state.value![0]) == "민지 · 무료 · 내려감" && m.lineText(m.state.value![1]) == "민지 · 1 Moments")
        await m.addToMine(m.state.value![0])
        #expect(t.store.frames.count == 1 && m.message.isEmpty && m.adding == nil)
        t.signedIn = false; t.signsIn = false
        await m.load()
        #expect(m.isLocked)
    }
}
