import MomentFeatures
import MomentServices
import SwiftUI

/// 설정 › 요금제: what runs now, or the plans to choose from.
struct PlansPage: View {
    let model: PlansModel

    var body: some View {
        SettingsBody(SettingsPage.plan.title) {
            if model.plans.isActive { current } else { free }
            if model.plans.framesBought > 0 { SettingsNote(model.framesLeftText) }
        }
        .task { await model.load(); await model.plans.refresh() }
    }

    @ViewBuilder private var current: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(model.currentName).type(.title).tracking(-1)
            Text(model.currentNote).type(.body).foregroundStyle(Tokens.Colors.ink2)
        }
        .accessibilityElement(children: .combine)
        SettingsRows {
            ForEach(PlansModel.contents(model.plans.plan), id: \.self) { PlanPoint(text: $0) }
        }
        SettingsRows {
            SettingsRow(name: L("다른 요금제 보기")) { Task { await model.plans.showPlans() } }
            if model.canManage { SettingsRow(name: L("구독 관리")) { Task { await model.manage() } } }
            SettingsRow(name: L("구매 복원"), opens: false) { Task { await model.restore() } }.disabled(model.work != nil)
            SettingsNote(model.message)
        }
    }

    private var free: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(L("지금은 무료로 쓰고 있어요")).type(.body).foregroundStyle(Tokens.Colors.ink2)
            PlanShop(model: model, isPage: true)
        }
    }
}

private struct PlanPoint: View {
    let text: String
    @Environment(\.place) private var place

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark").rowSymbol().accessibilityHidden(true)
            Text(text)
        }
        .type(.body)
        .frame(minHeight: place.row)
    }
}

/// The paywall. It opens where something locked was tapped, and closes by itself when that is open.
struct PlansSheet: View {
    let model: PlansModel
    @Environment(\.place) private var place

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                    head
                    PlanShop(model: model, isPage: false)
                }
                .padding(.horizontal, place == .phone ? place.margin : Tokens.Space.xl)
                .padding(.bottom, Tokens.Space.l)
                .fitsSheet()
            }
            .scrollBounceBehavior(.basedOnSize)
            .sheetBar("") { model.close() }
        }
        .modifier(SheetSize(width: model.isFrameSale ? 480 : 860, height: 640))
        .task { await model.load() }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(model.headline).type(.title).tracking(-1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
            if model.headline == model.title { Text(model.lead).type(.body).foregroundStyle(Tokens.Colors.ink2) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The offers, the button and what the App Store wants beside it.
private struct PlanShop: View {
    let model: PlansModel
    let isPage: Bool
    @State private var picked: ProductID?
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright

    var body: some View {
        VStack(spacing: 18) {
            if isBelow {
                VStack(spacing: Tokens.Space.m) { cards }
            } else {
                HStack(alignment: .top, spacing: 14) { cards }.fixedSize(horizontal: false, vertical: true)
            }
            if case .failed(let text) = model.prices { retry(text) }
            VStack(spacing: 10) {
                buy
                SettingsNote(model.message)
                SettingsNote(model.legal)
                links
            }
        }
        .multilineTextAlignment(.center)
        .disabled(model.work != nil)
    }

    /// The cards stand below each other; one card alone has nothing beside it.
    private var isBelow: Bool { place == .phone || isPage || isUpright || model.isFrameSale }
    private var offers: [PlansModel.Offer] {
        let all = model.offers
        // As drawn: the two subscriptions, then the pass.
        return all.filter { $0.id != .eventPass } + all.filter { $0.id == .eventPass }
    }
    /// The one the person tapped, else the smallest that has what they wanted, else 프로.
    private var chosen: PlansModel.Offer? {
        let all = offers
        return all.first { $0.id == picked } ?? all.first { $0.isSuggested } ?? all.first { $0.id == .pro }
    }

    private var cards: some View {
        ForEach(offers) { offer in
            PlanCard(offer: offer, isWide: !isBelow, isChosen: offer.id == chosen?.id) {
                withAnimation(Tokens.Motion.fade) { picked = offer.id }
            }
        }
    }

    @ViewBuilder private var buy: some View {
        if let offer = chosen {
            Button { Task { await model.buy(offer.id) } } label: {
                if model.work == .buying(offer.id) { ProgressView() } else { Text(offer.action) }
            }
            .buttonStyle(.main)
            .disabled(offer.status != .available)
        }
    }

    private var links: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) { restore; papers }
            VStack(spacing: 0) { restore; HStack(spacing: 20) { papers } }
            VStack(spacing: 0) { restore; papers }
        }
        .buttonStyle(.quiet)
    }
    private var restore: some View { Button(L("구매 복원")) { Task { await model.restore() } } }
    @ViewBuilder private var papers: some View {
        Button(L("이용약관")) { model.openTerms() }
        Button(L("개인정보처리방침")) { model.openPrivacy() }
    }

    private func retry(_ text: String) -> some View {
        VStack(spacing: 0) {
            Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2)
            Button(L("다시 시도")) { Task { await model.load() } }.buttonStyle(.quiet)
        }
    }
}

@MainActor extension PlansModel.Offer {
    /// "베이직", "프로"; the pass and the place for a frame keep their whole name.
    var short: String { id.isSubscription ? id.plan.name : name }
    var points: [String] { id == .frame ? [explanation] : PlansModel.contents(id.plan) }
    /// How it is paid, or why it cannot be bought now.
    var terms: String {
        switch status {
        case .available, .notForSale: id.isSubscription ? L("매달") : L("한 번 결제")
        case .current, .included, .tooSmall, .otherSubscription: note
        }
    }
    var action: String { status == .available && id.isSubscription ? L("{0} 시작하기", short) : button }
}

private struct PlanCard: View {
    let offer: PlansModel.Offer
    let isWide: Bool
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            Group { if isWide { column } else { row } }
                .multilineTextAlignment(.leading)
                .background { shape.strokeBorder(isChosen ? Tokens.Colors.accent : Tokens.Colors.fill, lineWidth: isChosen ? 2 : 1) }
                .contentShape(shape)
        }
        .buttonStyle(SettingsPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: isWide ? 24 : 20) }

    private var row: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(offer.short.keepingCounts).type(.headline)
                Text(offer.points.joined(separator: " · ")).type(.small).foregroundStyle(Tokens.Colors.ink2)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                price.type(.headline)
                Text(offer.terms).type(.small).foregroundStyle(Tokens.Colors.ink2)
            }
            .multilineTextAlignment(.trailing)
        }
        .padding(Tokens.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
            Text(offer.short.keepingCounts).type(.headline)
            price.type(.title).tracking(-1).minimumScaleFactor(0.5)
            Text(offer.terms).type(.small).foregroundStyle(Tokens.Colors.ink2)
            VStack(alignment: .leading, spacing: Tokens.Space.s) {
                ForEach(offer.points, id: \.self) { point in
                    HStack(alignment: .firstTextBaseline, spacing: Tokens.Space.s) {
                        Image(systemName: "checkmark").imageScale(.small).accessibilityHidden(true)
                        Text(point)
                    }
                    .type(.label)
                }
            }
            .padding(.top, Tokens.Space.l)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The App Store's own text; a grey place while it is asked.
    private var price: some View {
        Text(offer.amount ?? "₩00,000").lineLimit(1).redacted(reason: offer.amount == nil ? .placeholder : [])
    }
}
