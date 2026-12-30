import Foundation
import MomentServices
import Observation

/// 요금제: the page in 설정 and the paywall sheet. Both show the same offers; the sheet marks the wanted function.
@MainActor @Observable public final class PlansModel {
    /// One row that can be bought.
    public struct Offer: Identifiable, Equatable {
        public enum Status: Equatable {
            case available
            /// This plan runs now: 이용 중
            case current
            /// A higher plan contains it
            case included
            /// Does not have the wanted function
            case tooSmall
            /// A website subscription runs; two would be charged
            case otherSubscription
            /// The App Store does not sell it (yet)
            case notForSale
        }
        public var id: ProductID
        public var name: String
        public var explanation: String
        /// "월 ₩9,900", from the App Store; nil until it answered
        public var price: String?
        /// "₩9,900", the same price without a word
        public var amount: String?
        /// "매달 자동 갱신 · 언제든 해지 · 기기 1대", or why it cannot be bought
        public var note: String
        public var status: Status
        /// The smallest plan for the wanted function
        public var isSuggested: Bool
        /// Badge "추천"
        public var isRecommended: Bool
        /// "구독하기", "구매", "이용 중" …
        public var button: String
    }
    /// The comparison table: one line, a value for each plan.
    public struct Row: Identifiable, Equatable {
        public enum Cell: Equatable { case yes, no, text(String) }
        public var id: String { name }
        public var name: String
        public var cells: [Plan: Cell]
    }
    public enum Prices: Equatable { case loading, ready, failed(String) }
    public enum Work: Equatable { case buying(ProductID), restoring }

    public let plans: Plans
    public private(set) var prices = Prices.loading
    /// A purchase or restore is running: every button except close is off.
    public private(set) var work: Work?
    /// Result or error of the last action, one line.
    public private(set) var message = ""
    /// Waits for a parent's or a bank's yes. The plan opens by itself when it comes.
    public private(set) var isWaitingForApproval = false

    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let closeDelay: Duration
    private var products: [String: StoreProduct] = [:]

    public init(plans: Plans, system: any SystemDevice, announcer: any Announcer, closeDelay: Duration = .milliseconds(700)) {
        self.plans = plans; self.system = system; self.announcer = announcer; self.closeDelay = closeDelay
    }

    /// Asks the App Store for prices. Call it when the page or the sheet appears, and for 다시 시도.
    public func load() async {
        message = ""
        if products.isEmpty { prices = .loading }
        do {
            let found = try await plans.store.products(ProductID.allCases.map(\.rawValue))
            products = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
            plans.framePrice = products[ProductID.frame.rawValue]?.price
            prices = found.isEmpty ? .failed(L("결제는 준비 중이에요.")) : .ready
        } catch { if products.isEmpty { prices = .failed(L("상품 정보를 불러오지 못했어요. 인터넷 연결을 확인해 주세요.")) } }
    }

    // MARK: What is shown

    private var wish: Feature? { if case .feature(let feature) = plans.asking { feature } else { nil } }
    /// The sheet sells one place for an own frame instead of plans.
    public var isFrameSale: Bool { plans.asking == .frame }
    public var title: String { isFrameSale ? L("내 프레임 만들기") : L("요금제") }
    public var lead: String {
        if isFrameSale { return price(.frame).map { L("기본 프레임은 무료, 직접 만든 프레임은 하나에 {0}이에요", $0) } ?? L("기본 프레임은 무료예요") }
        guard let wish else { return L("촬영과 꾸미기는 언제나 무료예요.") }
        let names = [Plan.basic, .event, .pro].filter { $0 >= wish.plan }.map(\.fullName)
        let list = names.count > 1 ? L("{0} 또는 {1}", names.dropLast().joined(separator: ", "), names.last!) : names[0]
        return L("‘{0}’은(는) {1}으로 쓸 수 있어요", wish.name, list)
    }
    /// The first line of the sheet: what the wanted function needs, else the title.
    public var headline: String { wish.map { L("{0}에는 {1} 요금제가 필요해요", $0.name, $0.plan.name) } ?? title }
    /// What a plan holds, in short lines.
    public static func contents(_ plan: Plan) -> [String] {
        switch plan {
        case .free: []
        case .basic: [L("워터마크 없음"), L("모든 프레임과 스티커")]
        case .event: [L("베이직의 모든 기능"), L("행사 모드와 손님 폰"), L("로고와 이름을 넣은 프레임")]
        case .pro: [L("베이직의 모든 기능"), L("친구와 찍기, 릴레이, 리모컨"), L("행사 모드와 손님 폰"), L("우리 앨범")]
        }
    }
    /// All functions; `wanted` marks the one that opened the sheet.
    public var features: [(feature: Feature, wanted: Bool)] { isFrameSale ? [] : Feature.allCases.map { ($0, $0 == wish) } }

    /// "베이직 월 구독 이용 중 · 1월 26일에 갱신"; "" on the free plan. For frames: how many places are bought and free.
    public var status: String {
        if isFrameSale { return L("구매한 프레임 {0}개 · 남은 자리 {1}개", plans.framesBought, plans.framesLeft) }
        let now = plans.now(), state = plans.state, plan = plans.plan
        if state.lifetime { return L("프로 평생 이용 중") }
        var parts: [String] = []
        if plan != .free, let end = state.ends[plan] {
            let renews = state.subscription(at: now)?.renews == true
            parts.append(renews ? L("{0} 이용 중 · {1}에 갱신", plan.fullName, monthDay(end)) : L("{0} 이용 중 · {1}까지", plan.fullName, monthDay(end)))
        }
        if plan != .pro, state.hasPlus(at: now), let end = state.plusEnd { parts.append(L("이전 플러스 구독 · {0}까지", monthDay(end))) }
        return parts.joined(separator: " · ")
    }
    /// Short name of what runs, for the account card and the 요금제 row: "프로 월 구독", "무료".
    public var currentName: String {
        if plans.state.lifetime { return L("프로 평생 이용") }
        return plans.plan == .free && plans.isActive ? L("이전 플러스 구독") : plans.plan.fullName
    }
    /// The line under the plan's name.
    public var currentNote: String {
        let now = plans.now(), state = plans.state
        if state.lifetime { return L("끝나는 날이 없어요.") }
        guard let end = plans.plan == .free ? (state.hasPlus(at: now) ? state.plusEnd : nil) : state.ends[plans.plan] else { return L("워터마크가 작게 들어가요.") }
        return state.subscription(at: now)?.renews == true ? L("{0}에 자동 갱신돼요.", monthDay(end)) : L("{0}까지 쓸 수 있어요.", monthDay(end))
    }

    /// 베이직, 행사, 프로; in the frame sale the one place for a frame.
    public var offers: [Offer] { isFrameSale ? [frameOffer] : [ProductID.basic, .eventPass, .pro].map(offer) }
    public var frameOffer: Offer {
        Offer(id: .frame, name: L("내 프레임 1개"), explanation: L("직접 만든 프레임 하나를 저장해요"), price: price(.frame), amount: price(.frame), note: L("한 번 결제 · 계속 써요"),
              status: canSell(.frame) ? .available : .notForSale, isSuggested: isFrameSale, isRecommended: false, button: L("프레임 1개 구매"))
    }
    /// "저장할 수 있는 새 프레임 2개"
    public var framesLeftText: String { L("저장할 수 있는 새 프레임 {0}개", plans.framesLeft) }

    private func offer(_ id: ProductID) -> Offer {
        let plan = id.plan, now = plans.now()
        let status: Offer.Status = wish.map { plan < $0.plan } == true ? .tooSmall
            : plans.plan == plan ? .current : plans.plan > plan ? .included
            : id.isSubscription && plans.state.websiteSubscription(at: now) != nil ? .otherSubscription
            : canSell(id) ? .available : .notForSale
        let terms = id.isSubscription ? L("매달 자동 갱신 · 언제든 해지") : L("{0}일 · 자동 갱신 없음", AppConfig.passDays)
        let verb = id.isSubscription ? L("구독하기") : L("구매")
        let words: (note: String, button: String) = switch status {
        case .available, .notForSale: (terms + " · " + L("기기 {0}대", plan.devices), verb)
        case .current: (L("이용 중"), L("이용 중"))
        case .included: (L("포함돼 있어요"), L("포함돼 있어요"))
        case .tooSmall: (L("‘{0}’ 없음", wish?.name ?? ""), verb)
        case .otherSubscription: (L("지금 구독을 해지한 뒤 바꿀 수 있어요"), verb)
        }
        let explanation = switch id {
        case .basic: L("워터마크 없이, 모든 프레임·스티커")
        case .eventPass: L("베이직 + 로고 프레임·행사 모드·손님 폰 갤러리")
        default: L("모든 기능 + 친구와 같이 찍기·릴레이·리모컨·우리 앨범")
        }
        return Offer(id: id, name: plan.fullName, explanation: explanation, price: price(id), amount: products[id.rawValue]?.price ?? price(id), note: words.note, status: status,
                     isSuggested: wish?.plan == plan, isRecommended: id == .eventPass, button: words.button)
    }
    private func canSell(_ id: ProductID) -> Bool { products[id.rawValue] != nil }
    /// The App Store's price text; "준비 중" when it does not sell the product; nil while loading.
    private func price(_ id: ProductID) -> String? {
        guard let text = products[id.rawValue]?.price else { return prices == .loading ? nil : L("준비 중") }
        return id.isSubscription ? L("월 {0}", text) : text
    }

    /// The comparison of all plans.
    public var table: [Row] {
        func row(_ name: String, _ cell: (Plan) -> Row.Cell) -> Row { Row(name: name, cells: Dictionary(uniqueKeysWithValues: Plan.allCases.map { ($0, cell($0)) })) }
        return [
            row(L("촬영·꾸미기·QR로 받기")) { _ in .yes },
            row(L("워터마크")) { .text($0 == .free ? L("작게 들어가요") : L("없음")) },
            row(L("기본 프레임·스티커")) { .text($0 == .free ? L("절반") : L("모두")) },
        ] + [Feature.studio, .event, .gallery, .duo, .relay, .remote, .album].map { feature in row(feature.name) { $0 >= feature.plan ? .yes : .no } } + [
            row(L("기기 수")) { .text(L("{0}대", $0.devices)) },
            row(L("결제")) { .text($0 == .free ? L("계속 무료") : $0 == .event ? L("한 번 · {0}일", AppConfig.passDays) : L("매달 자동 갱신")) },
            row(L("가격")) { plan in .text(plan == .free ? L("무료") : ProductID.allCases.first { $0.plan == plan }.flatMap(price) ?? "…") },
        ]
    }
    /// What the App Store wants next to the buttons.
    public var legal: String {
        let charge = L("결제는 구매 확인 시 Apple ID로 청구돼요.")
        if isFrameSale { return charge + " " + L("한 번 결제하면 프레임 하나를 계속 쓰고 고칠 수 있어요. 지우면 그 자리에 새 프레임을 저장할 수 있어요.") }
        return [charge, L("베이직·프로 월 구독은 해지할 때까지 매달 자동으로 갱신되고 결제돼요. 구독 관리에서 언제든 해지할 수 있고, 해지해도 결제한 달 끝까지 쓸 수 있어요."),
                L("해지는 다음 갱신 24시간 전까지 {0} 구독 설정에서 해요.", "Apple ID"), L("행사 이용권은 한 번만 결제하고 {0}일 동안 써요. 자동으로 갱신되지 않아요.", AppConfig.passDays)].joined(separator: " ")
    }

    // MARK: Actions

    public func buy(_ id: ProductID) async {
        guard work == nil else { return }
        guard canSell(id) else { message = L("이 상품은 아직 준비 중이에요."); return }
        work = .buying(id); message = L("결제 창을 여는 중이에요…")
        defer { work = nil }
        do {
            // The purchase belongs to an account; without a network the store would not open either.
            switch try await plans.store.purchase(id.rawValue) {
            case .bought(let one):
                isWaitingForApproval = false
                await plans.take(one)
                message = L("구매가 완료됐어요. 고마워요")
                announcer.say(id == .frame ? L("프레임 1개를 저장할 수 있어요") : id.isSubscription ? L("구독이 시작됐어요") : L("이용권이 열렸어요"))
                await closeWhenFulfilled()
            case .pending: isWaitingForApproval = true; message = L("승인을 기다리고 있어요. 승인되면 바로 열려요.")
            case .cancelled: message = ""
            }
        } catch is CancellationError { message = "" } catch {
            message = (error as? APIError)?.code == "no_product" ? L("이 상품은 아직 준비 중이에요.") : L("결제를 마치지 못했어요. 잠시 뒤 다시 시도해 주세요.")
        }
    }
    /// 구매 복원, required next to every purchase.
    public func restore() async {
        guard work == nil else { return }
        work = .restoring; message = L("구매 내역을 확인하는 중이에요…")
        defer { work = nil }
        do {
            try await plans.restore()
            let found = plans.isActive || plans.framesBought > 0
            message = found ? L("구매를 복원했어요.") : L("복원할 구매 내역이 없어요.")
            if found { await closeWhenFulfilled() }
        } catch is CancellationError { message = "" } catch { message = L("구매 내역을 확인하지 못했어요. 잠시 뒤 다시 시도해 주세요.") }
    }
    /// Leaves the result visible for a moment, then the function that asked goes on by itself.
    private func closeWhenFulfilled() async {
        guard plans.isFulfilled else { return }
        try? await Task.sleep(for: closeDelay)
        if plans.isFulfilled { plans.close() }
    }
    public func close() { plans.close(); message = "" }

    /// There is a subscription to manage.
    public var canManage: Bool { plans.state.storeSubscription(at: plans.now()) != nil || plans.state.websitePayments }
    /// Opens Apple's page. A subscription from the website is not on that page, so the person is told where to find it.
    public func manage() async {
        if plans.state.storeSubscription(at: plans.now()) != nil { await plans.store.manageSubscriptions() } else {
            _ = await announcer.ask(Question(L("웹사이트에서 시작한 구독이에요"), message: L("이 구독은 Moment Cut 웹사이트에 로그인해서 바꾸거나 해지할 수 있어요."), action: L("확인"), destructive: false))
        }
    }
    public func openTerms() { system.open(AppConfig.page("terms.html")) }
    public func openPrivacy() { system.open(AppConfig.page("privacy.html")) }
}
