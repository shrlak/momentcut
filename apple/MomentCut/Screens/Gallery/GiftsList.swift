import MomentFeatures
import MomentServices
import SwiftUI

/// 갤러리 › 선물: gift links, messages and time capsules, the newest first.
struct GiftsList: View {
    let model: GiftsModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        Group {
            if model.isEmpty {
                Nothing(head: L("아직 만든 선물이 없어요"), text: L("사진을 완성한 뒤 선물 링크, 메시지, 타임캡슐을 만들 수 있어요.")) {
                    Button(L("촬영 시작")) { app.select(.shoot) }.buttonStyle(.main)
                }
            } else { list }
        }
        .task(id: model.person) { await model.load() }
    }

    private var list: some View {
        List {
            Group {
                ForEach(model.items) { GiftRow(model: model, item: $0) }
                switch model.online {
                case .ready: EmptyView()
                case .loading: ProgressView().frame(maxWidth: .infinity, minHeight: place.row)
                case .failed(let text, _): problem(text)
                }
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: place.margin, bottom: 0, trailing: place.margin))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await model.reload() }
        .frame(maxWidth: place == .phone ? .infinity : 720 + 2 * place.margin)
        .animation(Tokens.Motion.fade, value: model.items)
    }

    private func problem(_ text: String) -> some View {
        HStack(spacing: Tokens.Space.l) {
            Text(text).type(.body).foregroundStyle(Tokens.Colors.ink2)
            Spacer(minLength: 0)
            Button(L("다시 시도")) { Task { await model.reload() } }.buttonStyle(.quiet)
        }
        .frame(minHeight: place.row)
    }
}

private struct GiftRow: View {
    let model: GiftsModel
    let item: GiftsModel.Item
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        HStack(spacing: Tokens.Space.s) {
            Button(action: open) {
                HStack(spacing: Tokens.Space.l) {
                    Image(systemName: symbol).rowSymbol().accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(model.title(item)).type(.body).lineLimit(2)
                        Text(model.detail(item)).type(.small).foregroundStyle(Tokens.Colors.ink2)
                    }
                    Spacer(minLength: 0)
                }
                .multilineTextAlignment(.leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            if model.deleting == item.id {
                ProgressView().controlSize(.small).frame(width: 44, height: 44)
            } else {
                Menu { actions } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    .accessibilityLabel(L("더 보기"))
            }
        }
        .padding(.vertical, Tokens.Space.xs)
        .frame(minHeight: place.row)
        .contextMenu { actions }
        .swipeActions { Button(L("지우기"), systemImage: "trash", role: .destructive, action: delete) }
    }

    private var symbol: String {
        switch item {
        case .gift: "gift"
        case .message(let message): message.kind == .video ? "video" : "mic"
        case .capsule: "hourglass"
        }
    }

    @ViewBuilder private var actions: some View {
        Button(L("열어 보기"), systemImage: "eye", action: open)
        if item.link != nil {
            Button(L("링크 복사"), systemImage: "link") { model.copyLink(item) }
            Button(L("공유"), systemImage: "square.and.arrow.up") { Task { await model.share(item) } }
        }
        if case .message(let message) = item {
            Button(L("다음 사진에 넣기"), systemImage: "qrcode") { Task { await model.use(message) } }
        }
        Button(L("지우기"), systemImage: "trash", role: .destructive, action: delete)
    }

    private func open() {
        if case .capsule(let capsule) = item { app.open(capsule: capsule.id) } else if let link = item.link { Task { await app.open(link.absoluteString) } }
    }
    private func delete() { Task { await model.delete(item) } }
}
