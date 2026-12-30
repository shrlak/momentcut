import Foundation
import MomentEngine
import Testing
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Paths, bodies and answers as in server/src/market.js.
@Suite struct MarketServiceTests {
    static let item = #"{"id":"AAAAAAAAAAAAAAAA","title":"겨울","description":"눈","tags":["겨울","가족"],"edition":"xmas","layout":"strip","price":1,"free":false,"sellerName":"민지","sellerKey":"0123456789ab","sales":3,"likes":2,"rating":4.5,"ratingN":2,"pictures":1,"status":"live","createdAt":1,"updatedAt":2,"version":2,"mine":false,"thumb":"/market/AAAAAAAAAAAAAAAA/thumb.jpg?v=2","owned":false,"liked":true}"#
    let server = FakeServer()
    let service: MarketService
    init() {
        server.on("accounts:signUp", 200, #"{"idToken":"T","refreshToken":"R","expiresIn":"3600","localId":"u"}"#)
        service = MarketService(api: APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore())))
    }
    /// The body of the last request, as sorted JSON.
    func sent() -> String {
        guard let body = server.requests.last?.httpBody, let json = try? JSONSerialization.jsonObject(with: body),
              let sorted = try? JSONSerialization.data(withJSONObject: json, options: [.sortedKeys, .withoutEscapingSlashes]) else { return "" }
        return String(decoding: sorted, as: UTF8.self)
    }
    func path() -> String { server.requests.last?.url?.path ?? "" }

    @Test func lists() async throws {
        server.on("/v1/market-list", 200, #"{"items":[\#(Self.item)],"next":24,"commissionBps":0,"test":false}"#)
        let page = try await service.list(.new)
        #expect(path() == "/v1/market-list" && sent() == #"{"offset":0,"sort":"new"}"#)
        #expect(page.next == 24 && !page.isTest)
        let item = page.items[0]
        #expect(item.title == "겨울" && item.rating == 4.5 && item.isLiked && !item.isOwned && item.status == .live)
        #expect(service.pictureURL(item)?.absoluteString == "https://moment-cut-api.spencerkim1235.workers.dev/market/AAAAAAAAAAAAAAAA/thumb.jpg?v=2")
        _ = try await service.list(.owned, edition: "bday", search: String(repeating: "가", count: 50), offset: 24)
        #expect(sent() == #"{"edition":"bday","offset":24,"q":"\#(String(repeating: "가", count: 40))","sort":"owned"}"#)
    }

    @Test func readsAnItem() async throws {
        server.on("/v1/market-item", 200, #"{"item":\#(Self.item),"previewCfg":{"layout":"strip","edition":"xmas","titleText":"안녕"},"reviews":[{"rating":5,"body":"좋아요","author":"구매자","at":1700000000000,"mine":true}],"commissionBps":0,"test":false,"admin":false}"#)
        let detail = try await service.item("AAAAAAAAAAAAAAAA")
        #expect(sent() == #"{"id":"AAAAAAAAAAAAAAAA"}"#)
        #expect(detail.previewCfg?.titleText == "안녕" && detail.reviews[0].mine && !detail.admin)
    }

    @Test func buysAndDownloads() async throws {
        server.on("/v1/market-buy", 200, #"{"ok":true,"owned":true,"already":true,"balance":4}"#)
        server.on("/v1/market-download", 200, #"{"id":"a","name":"겨울","file":"{}","version":2}"#)
        try await service.buy("a", price: 1, attempt: "b12345678")
        #expect(path() == "/v1/market-buy" && sent() == #"{"id":"a","idem":"b12345678","price":1}"#)
        #expect(try await service.download("a").version == 2)
        #expect(path() == "/v1/market-download" && sent() == #"{"id":"a"}"#)
    }

    @Test func likesReviewsAndReports() async throws {
        server.on("/v1/market-like", 200, #"{"liked":true,"likes":3}"#)
        server.on("/v1/market-re", 200, #"{"ok":true}"#)
        #expect(try await service.like("a", true).likes == 3)
        #expect(sent() == #"{"id":"a","on":true}"#)
        try await service.review("a", rating: 4, text: String(repeating: "x", count: 400))
        #expect(path() == "/v1/market-review" && sent() == #"{"body":"\#(String(repeating: "x", count: 300))","id":"a","rating":4}"#)
        try await service.removeReview("a")
        #expect(sent() == #"{"id":"a","remove":true}"#)
        try await service.report("a", .copyright, note: "n")
        #expect(path() == "/v1/market-report" && sent() == #"{"id":"a","note":"n","reason":"copyright"}"#)
        #expect(Set(MarketReportReason.allCases.map(\.rawValue)) == ["copyright", "offensive", "spam", "personal", "other"])
    }

    @Test func sells() async throws {
        server.on("/v1/market-upload", 200, #"{"item":\#(Self.item)}"#)
        server.on("/v1/market-delete", 200, #"{"ok":true}"#)
        server.on("/v1/market-admin", 200, #"{"ok":true,"status":"hidden"}"#)
        server.on("/v1/market-sales", 200, #"{"items":[{"id":"i","title":"겨울","price":1,"status":"hidden","sales":2,"likes":0,"rating":null,"earned":2,"createdAt":1}],"sales":[{"id":"s","itemId":"i","title":"","price":1,"fee":0,"share":1,"commissionBps":0,"test":false,"at":5}],"earned":2,"commissionBps":0,"payouts":false,"test":false}"#)
        #expect(try await service.upload(.init(title: "겨울", description: "", tags: "#겨울", price: 0, file: "F", thumb: "T")).title == "겨울")
        #expect(path() == "/v1/market-upload" && sent() == ##"{"description":"","file":"F","price":0,"tags":"#겨울","thumb":"T","title":"겨울"}"##)
        // Without a new file neither key is sent: the server keeps the old one.
        _ = try await service.upload(.init(id: "a", title: "겨울", description: "d", tags: "", price: 1))
        #expect(sent() == #"{"description":"d","id":"a","price":1,"tags":"","title":"겨울"}"#)
        try await service.delete("a")
        #expect(path() == "/v1/market-delete" && sent() == #"{"id":"a"}"#)
        try await service.admin(.block, "a")
        #expect(path() == "/v1/market-admin" && sent() == #"{"action":"block","id":"a"}"#)
        let sales = try await service.sales()
        #expect(sent() == "{}" && sales.earned == 2 && sales.items[0].status == .hidden && sales.sales[0].share == 1)
        #expect(service.pictureURL(sales.items[0])?.path == "/market/i/thumb.jpg")
    }

    @Test func readsAndSavesTheSeller() async throws {
        server.on("/v1/profile-get", 200, #"{"profile":{"name":"김","sellerName":"","sellerAgreedAt":null},"login":{}}"#)
        server.on("/v1/profile-update", 200, #"{"profile":{}}"#)
        #expect(try await !service.seller().isReady)
        try await service.becomeSeller(name: "민지", agree: true)
        #expect(path() == "/v1/profile-update" && sent() == #"{"sellerAgree":true,"sellerName":"민지"}"#)
        try await service.becomeSeller(name: nil, agree: true)
        #expect(sent() == #"{"sellerAgree":true}"#)
    }

    @Test func passesErrorsOn() async {
        server.on("/v1/market-buy", 402, #"{"error":"insufficient_credits","need":2}"#)
        await #expect { try await service.buy("a", price: 1, attempt: "b12345678") } throws: { ($0 as? APIError)?.code == "insufficient_credits" && ($0 as? APIError)?.need == 2 }
    }
}
