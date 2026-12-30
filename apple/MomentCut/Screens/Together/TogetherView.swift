import MomentFeatures
import MomentServices
import SwiftUI

/// 함께: everything that is done with other people, and two games for the camera.
struct TogetherView: View {
    let model: TogetherModel
    @State private var game: Game? = Show.is("mission") ? .mission : Show.is("pet") ? .pet : nil
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright

    enum Game: String, Hashable, Identifiable { case mission, pet; var id: String { rawValue } }

    var body: some View {
        ScrollView { if place == .phone { phone } else if isUpright { upright } else { wide } }
            .scrollBounceBehavior(.basedOnSize)
            .navigationDestination(item: $game) { game in
                if let shoot = app.shooting as? ShootModel {
                    switch game {
                    case .mission: MissionView(shoot: shoot).background(Tokens.Colors.paper)
                    case .pet: PetView(shoot: shoot).background(Tokens.Colors.paper)
                    }
                }
            }
            // The plan may have to be bought first, so the model says when the window can open.
            .onChange(of: app.remoteHost.isShown) { if app.remoteHost.isShown { app.open(AppSheet.remoteHost) } }
        #if os(iOS)
            .toolbarVisibility(place == .phone ? .hidden : .automatic, for: .navigationBar)
        #endif
    }

    private var phone: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xl) {
            Title(L("함께"))
            friends(all: true)
            event
            games
        }
        .padding(.horizontal, place.margin)
        .padding(.bottom, Tokens.Space.l)
    }

    private var wide: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xl) {
            Title(L("함께"))
            HStack(alignment: .top, spacing: 56) {
                far.frame(maxWidth: 640).layoutPriority(1)
                VStack(alignment: .leading, spacing: 22) { friends(all: false); event; games }.frame(minWidth: 280, maxWidth: .infinity)
            }
        }
        .padding(.horizontal, place.margin)
        .padding(.top, place == .mac ? 12 : 26)
        .padding(.bottom, place.margin)
    }

    /// iPad: the picture has the whole width, and the rows stand in two columns under it.
    private var upright: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xl) {
            Title(L("함께"))
            far
            HStack(alignment: .top, spacing: 48) {
                VStack(alignment: .leading, spacing: Tokens.Space.xl) { friends(all: false); games }
                event
            }
            .padding(.top, Tokens.Space.m)
        }
        .padding(.horizontal, place.margin)
        .padding(.top, 26)
        .padding(.bottom, place.margin)
    }

    /// Two people in two places: what this page is for.
    private var far: some View {
        VStack(spacing: 20) {
            TogetherPicture(ratio: isUpright ? 2 : 4 / 3)
            HStack(spacing: Tokens.Space.l) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("멀리 있는 친구와 찍기")).type(.headline).accessibilityAddTraits(.isHeader)
                    Text(L("서로 다른 곳에 있어도 한 배경에 나란히 서요")).type(.body).foregroundStyle(Tokens.Colors.ink2)
                }
                Spacer(minLength: 0)
                Button(L("방 만들기")) { app.open(AppSheet.duo) }.buttonStyle(.main).frame(width: L("방 만들기").count > 12 ? 200 : 150)
            }
        }
    }

    private func friends(all: Bool) -> some View {
        group(L("친구와")) {
            if all { row(.duo, "person.2.crop.square.stack", L("한 배경에 나란히 서요")) { app.open(AppSheet.duo) } }
            row(.relay, "link", L("친구들이 한 컷씩 채워요")) { Task { await app.open(TogetherCard.relay) } }
            row(.remote, "iphone", L("다른 폰으로 셔터를 눌러요")) { Task { await app.remoteHost.open() } }
        }
    }
    private var event: some View {
        group(L("행사")) {
            row(.guests, "qrcode", model.isRunning(.guests) ? model.text(.guests) : L("손님 사진이 이 화면에 모여요")) { Task { await app.open(TogetherCard.guests) } }
            EntryRow(symbol: "party.popper", name: L("행사 모드"), note: L("손님이 차례로 혼자 찍어요")) { Task { await app.eventMode.open() } }
            EntryRow(symbol: "photo.on.rectangle.angled", name: L("행사 프레임과 앨범"), note: L("이름을 넣고 사진을 모아요")) { app.show(app.eventAlbums.album == nil ? .eventKit : .eventAlbums) }
        }
    }
    private var games: some View {
        group(L("놀이")) {
            EntryRow(symbol: "shuffle", name: L("포즈 미션"), note: L("컷마다 미션이 나와요")) { game = .mission }
            EntryRow(symbol: "pawprint", name: L("반려동물과 찍기"), note: L("소리로 시선을 끌어요")) { game = .pet }
        }
    }

    private func group(_ name: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
            Text(name).type(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityAddTraits(.isHeader)
            rows()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func row(_ card: TogetherCard, _ symbol: String, _ note: String, open: @escaping () -> Void) -> some View {
        EntryRow(symbol: symbol, name: model.title(card), note: note, isLocked: model.needsPlan(card), open: open)
    }
}

/// A way to somewhere: a symbol, a name and what it is.
struct EntryRow: View {
    let symbol: String
    let name: String
    let note: String
    var isLocked = false
    let open: () -> Void
    @Environment(\.place) private var place

    var body: some View {
        Button(action: open) {
            HStack(spacing: Tokens.Space.l) {
                Image(systemName: symbol).imageScale(.large).rowSymbol().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).type(.body)
                    Text(note).type(.small).foregroundStyle(Tokens.Colors.ink2)
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 5)
                Spacer(minLength: Tokens.Space.s)
                if isLocked { Image(systemName: "lock.fill").imageScale(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityLabel(L("요금제가 필요해요")) }
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Tokens.Colors.ink2).accessibilityHidden(true)
            }
            .frame(minHeight: place.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
