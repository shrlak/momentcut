import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// One frame of the market: how it looks, who made it, and the button that gets it.
struct MarketItemView: View {
    private enum Window: String, Identifiable { case reviews, report; var id: Self { self } }
    let model: MarketItemModel
    let market: MarketModel
    @State private var window: Window?
    /// What waits until the sheet is gone.
    @State private var next: (@MainActor () async -> Void)?

    var body: some View {
        content
            .toolbar { BarEnd { if model.item != nil { more } } }
            .sheet(item: $window, onDismiss: goOn) { window in
                switch window {
                case .reviews: ReviewsSheet(model: model) { next = { await model.deleteReview() }; self.window = nil }
                case .report: ReportSheet(model: model)
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .loading: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let text, _):
            Nothing(head: L("프레임을 볼 수 없어요"), text: text) { Button(L("다시 시도")) { Task { await model.load() } }.buttonStyle(.main(.plain)) }
        case .ready(let detail):
            FramePage(title: detail.item.title) { picture(detail) } about: { about(detail.item) } action: { action }
        }
    }

    /// The seller's own picture shows logo and frame pictures; the other shapes are drawn here.
    @ViewBuilder private func picture(_ detail: MarketService.Detail) -> some View {
        if let raw = detail.previewCfg, model.shape != nil || detail.item.pictures == 0 {
            StripView(frame: drawn(raw, detail.item)).accessibilityElement().accessibilityLabel(detail.item.title).accessibilityAddTraits(.isImage)
        } else {
            MarketPicture(url: model.pictureURL, layout: detail.item.layout).accessibilityElement().accessibilityLabel(detail.item.title).accessibilityAddTraits(.isImage)
        }
    }
    private func drawn(_ raw: FrameConfig, _ item: MarketItem) -> FrameConfig {
        var cfg = raw.sanitized()
        cfg.layout = model.shape?.id ?? item.layout
        return cfg
    }

    // MARK: words

    @ViewBuilder private func about(_ item: MarketItem) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.sellerName).type(.label)
                if item.sales > 0 { Text(L("{0}명이 받았어요", item.sales)).type(.small).foregroundStyle(Tokens.Colors.ink2) }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: Tokens.Space.s)
            Button { window = .reviews } label: { rating(item) }.buttonStyle(.quiet).accessibilityLabel(model.reviewsTitle)
        }
        if let text = model.statusText { Text(text).type(.body) }
        if !item.description.isEmpty { Text(item.description).type(.body) }
        if model.shape != nil, let note = model.picturesNote { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2) }
    }
    @ViewBuilder private func rating(_ item: MarketItem) -> some View {
        if let rating = item.rating, item.ratingN > 0 {
            HStack(spacing: 4) {
                Image(systemName: "star")
                Text(verbatim: "\(rating.formatted(.number.precision(.fractionLength(0...1)))) (\(item.ratingN))").monospacedDigit()
            }
        } else { Text(L("후기")) }
    }

    private var action: some View {
        VStack(spacing: Tokens.Space.s) {
            if !model.message.isEmpty { Text(model.message).type(.small).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
            else if let note = model.buyNote { Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2).frame(maxWidth: .infinity, alignment: .leading) }
            if model.action != .none {
                Button(model.actionTitle) { Task { await model.get() } }.buttonStyle(.main).disabled(model.isBusy)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .animation(Tokens.Motion.fade, value: model.message)
    }

    // MARK: 더 보기

    private var more: some View {
        Menu(L("더 보기"), systemImage: "ellipsis") {
            if let item = model.item {
                Button(item.isLiked ? L("좋아요 취소") : L("좋아요"), systemImage: item.isLiked ? "heart.fill" : "heart") { Task { await model.like() } }
                Button(L("후기"), systemImage: "star") { window = .reviews }
                if item.pictures == 0 || model.state.value?.previewCfg != nil { shapes }
                Button(market.balanceText, systemImage: "circle.hexagongrid") { Task { await market.openWallet() } }
                if item.mine { mine } else { others }
                if model.isAdmin { admin }
            }
        }
        .disabled(model.isBusy)
    }
    private var shapes: some View {
        Picker(L("모양"), selection: Binding(get: { model.shape?.id ?? "" }, set: { id in withAnimation(Tokens.Motion.fade) { model.shape = model.shapes.first { $0.id == id } } })) {
            Text(L("대표 이미지")).tag("")
            ForEach(model.shapes) { Text($0.name).tag($0.id) }
        }
        .pickerStyle(.menu)
    }
    @ViewBuilder private var mine: some View {
        Button(L("고치기"), systemImage: "pencil") { Task { await model.edit() } }
        Button(L("마켓에서 내리기"), systemImage: "trash", role: .destructive) { Task { await model.takeDown() } }
    }
    @ViewBuilder private var others: some View {
        Button(L("이 판매자 숨기기"), systemImage: "eye.slash") { model.hideSeller() }
        Button(L("신고하기"), systemImage: "exclamationmark.bubble") { Task { if await model.startReport() { window = .report } } }
    }
    private var admin: some View {
        Menu(L("마켓 관리")) {
            ForEach(MarketService.AdminAction.allCases, id: \.self) { action in Button(action.title) { Task { await model.admin(action) } } }
        }
    }

    private func goOn() {
        guard let work = next else { return }
        next = nil
        Task { await work() }
    }
}

/// 후기: what people wrote, and the own one for who has the frame.
private struct ReviewsSheet: View {
    @Bindable var model: MarketItemModel
    let delete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if model.canReview { own.listRowSeparator(.hidden) }
                if let text = model.reviewsEmptyText { Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2).listRowSeparator(.hidden) }
                ForEach(model.reviews.indices, id: \.self) { index in line(model.reviews[index]).listRowSeparator(.hidden) }
            }
            .listStyle(.plain)
            .sheetBar(model.reviewsTitle) { dismiss() }
        }
        .modifier(SheetSize(width: 460, height: 520))
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #endif
    }

    private var own: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.m) {
            Text(model.reviewTitle).type(.headline)
            HStack(spacing: 0) {
                ForEach(1...5, id: \.self) { count in
                    Button { model.stars = count } label: { Image(systemName: count <= model.stars ? "star.fill" : "star").frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .foregroundStyle(count <= model.stars ? Tokens.Colors.accent : Tokens.Colors.ink2)
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement()
            .accessibilityLabel(L("별점"))
            .accessibilityValue(L("{0}점", model.stars))
            .accessibilityAdjustableAction { model.stars = min(5, max(1, model.stars + ($0 == .increment ? 1 : -1))) }
            FrameField(hint: L("어떤 점이 좋았나요"), text: $model.reviewText, lines: 4)
            HStack(spacing: Tokens.Space.l) {
                if model.myReview != nil { Button(L("지우기"), role: .destructive, action: delete).foregroundStyle(Tokens.Colors.danger) }
                Text(model.message).type(.small).foregroundStyle(Tokens.Colors.ink2)
                Spacer(minLength: 0)
                Button(L("남기기")) { Task { await model.sendReview() } }.disabled(model.isBusy)
            }
            .buttonStyle(.quiet)
        }
        .padding(.bottom, Tokens.Space.l)
    }

    private func line(_ review: MarketReview) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(review.author).type(.label)
                Spacer(minLength: Tokens.Space.s)
                Label("\(review.rating)", systemImage: "star").type(.small).monospacedDigit().foregroundStyle(Tokens.Colors.ink2)
            }
            if !review.body.isEmpty { Text(review.body).type(.body) }
            Text(Date(timeIntervalSince1970: review.at / 1000), format: .dateTime.year().month().day()).type(.small).foregroundStyle(Tokens.Colors.ink2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 신고하기
private struct ReportSheet: View {
    let model: MarketItemModel
    @State private var reason = MarketReportReason.copyright
    @State private var note = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetPage(title: L("신고하기"), width: 460, height: 460) {
            VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                ForEach(MarketReportReason.allCases, id: \.self) { one in
                    Button { reason = one } label: {
                        HStack {
                            Text(one.title).type(.body).multilineTextAlignment(.leading)
                            Spacer(minLength: Tokens.Space.s)
                            if one == reason { Image(systemName: "checkmark").foregroundStyle(Tokens.Colors.accent) }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(one == reason ? .isSelected : [])
                }
                FrameField(hint: L("더 알려 주실 내용 (안 적어도 돼요)"), text: $note, lines: 3)
                if !model.message.isEmpty { Text(model.message).type(.small) }
            }
        } action: {
            Button(L("신고 보내기")) { Task { if await model.report(reason, note: note) { dismiss() } } }.buttonStyle(.main).disabled(model.isBusy)
        }
    }
}

/// An official frame: free, from the app itself.
struct OfficialItemView: View {
    @Bindable var model: OfficialItemModel

    var body: some View {
        FramePage(title: model.frame.title) {
            StripView(frame: drawn).accessibilityElement().accessibilityLabel(model.frame.title).accessibilityAddTraits(.isImage)
        } about: {
            Text(model.byText).type(.label)
            Text(model.frame.about).type(.body)
            Text(model.note).type(.small).foregroundStyle(Tokens.Colors.ink2)
        } action: {
            VStack(spacing: Tokens.Space.s) {
                if !model.message.isEmpty { Text(model.message).type(.small) }
                Button(model.getTitle) { Task { await model.get() } }.buttonStyle(.main).disabled(model.isBusy)
            }
        }
        .toolbar {
            BarEnd {
                Menu(L("모양"), systemImage: "rectangle.portrait.on.rectangle.portrait") {
                    Picker(L("모양"), selection: Binding(get: { model.shape.id }, set: { model.shape = .of($0) })) {
                        ForEach(FrameShape.all) { Text($0.fullName).tag($0.id) }
                    }
                    .pickerStyle(.inline)
                }
            }
        }
    }

    private var drawn: FrameConfig {
        var cfg = model.frame.config.sanitized()
        cfg.layout = model.shape.id
        return cfg
    }
}
