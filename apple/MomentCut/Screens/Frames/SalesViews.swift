import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

// 설정 › 계정 › 구매와 판매 opens these two pages in the section 프레임.

/// 판매: what the own frames in the market brought.
struct SalesView: View {
    let model: SalesModel
    @Environment(AppModel.self) private var app

    var body: some View {
        FrameHistoryPage(title: L("판매"), isLocked: model.isLocked, isEmpty: false, problem: problem, isLoading: model.state.isLoading,
                         signIn: { await model.signIn() }, load: { await model.load() }) {
            totals
            if let text = model.emptyText { Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2) }
            ForEach(model.listings) { listing in
                Button { Task { await model.open(listing) } } label: {
                    FrameHistoryRow(url: model.pictureURL(listing), frame: Show.frame(of: listing.id), name: listing.title, note: model.priceText(listing)) {
                        Text(model.resultText(listing)).type(.small).foregroundStyle(Tokens.Colors.ink2)
                    }
                }
                .buttonStyle(.plain)
            }
            if !model.recent.isEmpty {
                Text(L("최근 판매")).type(.headline).padding(.top, Tokens.Space.l).accessibilityAddTraits(.isHeader)
                ForEach(model.recent) { sale in recent(sale) }
            }
        }
        .modifier(MarketPages(market: app.market, isFront: app.path(.frame).last == .sales))
    }

    private var problem: String? { if case .failed(let text, _) = model.state { text } else { nil } }

    private var totals: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
            Line(name: L("판매 수익")) { Text(model.earnedText).type(.headline).monospacedDigit() }
            Line(name: L("판매 건수")) { Text(model.countText).monospacedDigit() }
            Line(name: L("수수료")) { Text(model.feeText).monospacedDigit() }
            Text(model.note).type(.small).foregroundStyle(Tokens.Colors.ink2)
        }
        .padding(.bottom, Tokens.Space.l)
    }

    private func recent(_ sale: MarketService.Sale) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(sale.title).type(.body)
                Text(model.detailText(sale)).type(.small).foregroundStyle(Tokens.Colors.ink2)
            }
            Spacer(minLength: Tokens.Space.s)
            VStack(alignment: .trailing, spacing: 1) {
                Text(model.shareText(sale)).type(.label).monospacedDigit()
                Text(model.date(sale), format: .dateTime.month().day()).type(.small).foregroundStyle(Tokens.Colors.ink2)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// 구매: the frames the account has, to put them into 내 프레임 again.
struct OwnedFramesView: View {
    let model: OwnedFramesModel

    var body: some View {
        FrameHistoryPage(title: L("받은 프레임"), isLocked: model.isLocked, isEmpty: model.emptyText != nil, problem: problem, isLoading: model.state.isLoading,
                         signIn: { await model.signIn() }, load: { await model.load() }) {
            Text(model.message.isEmpty ? model.note : model.message).type(.small).foregroundStyle(Tokens.Colors.ink2).padding(.bottom, Tokens.Space.s)
            ForEach(model.state.value ?? []) { item in
                FrameHistoryRow(url: model.pictureURL(item), frame: Show.frame(of: item.id), name: item.title, note: model.lineText(item)) {
                    if model.adding == item.id { ProgressView() } else {
                        Button(L("넣기")) { Task { await model.addToMine(item) } }.buttonStyle(.quiet).disabled(model.adding != nil).accessibilityLabel(L("{0}, 내 프레임에 넣기", item.title))
                    }
                }
            }
        }
    }

    private var problem: String? { if case .failed(let text, _) = model.state { text } else { nil } }
}

/// The states both pages have in common.
private struct FrameHistoryPage<Rows: View>: View {
    let title: String
    let isLocked: Bool
    let isEmpty: Bool
    let problem: String?
    let isLoading: Bool
    let signIn: () async -> Void
    let load: () async -> Void
    @ViewBuilder let rows: Rows
    @Environment(\.place) private var place

    var body: some View {
        content
            .toolbarTitleDisplayMode(.inline)
            #if os(iOS)
            .navigationTitle(place == .phone ? title : "")
            .toolbarVisibility(.visible, for: .navigationBar)
            #endif
            .task { await load() }
    }

    @ViewBuilder private var content: some View {
        if isLocked {
            Nothing(head: L("로그인하면 볼 수 있어요")) { Button(L("로그인")) { Task { await signIn() } }.buttonStyle(.main) }
        } else if let problem {
            Nothing(head: L("불러오지 못했어요"), text: problem) { Button(L("다시 시도")) { Task { await load() } }.buttonStyle(.main(.plain)) }
        } else if isLoading {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if isEmpty {
            Nothing(head: L("아직 받은 프레임이 없어요"), text: L("마켓에서 받은 프레임이 여기에 모여요.")) { EmptyView() }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.m) {
                    if place != .phone { Title(title).padding(.bottom, Tokens.Space.l) }
                    rows
                }
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, place.margin)
                .padding(.vertical, place == .phone ? Tokens.Space.l : 26)
            }
            .refreshable { await load() }
        }
    }
}

/// A small print, a name, a line and something at the right.
private struct FrameHistoryRow<Trail: View>: View {
    let url: URL?
    let frame: FrameConfig?
    let name: String
    let note: String
    @ViewBuilder let trail: Trail

    var body: some View {
        HStack(spacing: Tokens.Space.m) {
            MarketPicture(url: url, frame: frame).frame(width: 44, height: 64).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).type(.body)
                Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2)
            }
            Spacer(minLength: Tokens.Space.s)
            trail
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
    }
}
