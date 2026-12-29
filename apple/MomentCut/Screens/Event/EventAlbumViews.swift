import MomentFeatures
import MomentServices
import SwiftUI

/// All events of this device, newest first.
struct EventAlbumsView: View {
    let model: EventHubModel
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        let kit = app.eventKit
        VStack(alignment: .leading, spacing: Tokens.Space.l) {
            if place != .phone { Title(L("행사")).padding(.horizontal, place.margin).padding(.top, place == .mac ? 12 : 26) }
            if kit.events.isEmpty {
                Nothing(head: L("아직 만든 행사가 없어요"), text: L("이름을 넣은 프레임을 만들면 그날의 사진이 앨범에 모여요.")) { new }
            } else {
                List(kit.events) { event in
                    EntryRow(symbol: event.collect ? "tray.and.arrow.down" : "photo.on.rectangle.angled", name: event.name, note: kit.line(event)) { app.show(.eventAlbum(event.id)) }
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: place.margin, bottom: 0, trailing: place.margin))
                        .swipeActions { Button(L("지우기"), systemImage: "trash", role: .destructive) { Task { await kit.delete(event) } } }
                        .contextMenu { EventActions(event: event) }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                new.frame(maxWidth: place == .phone ? .infinity : 260).padding(.horizontal, place.margin).padding(.bottom, Tokens.Space.l)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .navigationTitle(place == .phone ? L("행사") : "")
        .toolbarTitleDisplayMode(.inline)
    }

    private var new: some View { Button(L("새 행사 프레임")) { app.show(.eventKit) }.buttonStyle(.main) }
}

/// What can be done with an event, in every menu the same.
private struct EventActions: View {
    let event: EventRecord
    @Environment(AppModel.self) private var app

    var body: some View {
        let kit = app.eventKit
        Button(L("이 프레임으로 찍기"), systemImage: "camera") { Task { if await kit.use(event) { app.select(.shoot) } } }
        Button(L("행사 모드로 고정"), systemImage: "lock") { Task { await kit.lock(event) } }
        Button(event.collect ? L("모으기 멈추기") : L("이 앨범에 모으기"), systemImage: event.collect ? "pause" : "tray.and.arrow.down") { kit.toggleCollecting(event) }
        Divider()
        Button(L("행사 지우기"), systemImage: "trash", role: .destructive) { Task { await kit.delete(event) } }.disabled(kit.isDeleting)
    }
}

/// 행사 앨범: the strips of one event, those of the guests too.
struct EventAlbumView: View {
    let id: String
    @State private var model: EventAlbumModel?
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack {
            if let model {
                if let record = model.record { EventAlbumPage(model: model, record: record) } else { Nothing(head: L("지운 행사예요")) { Button(L("뒤로")) { app.back() }.buttonStyle(.main) } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { if model == nil { model = app.eventAlbum(id) } }
    }
}

private struct EventAlbumPage: View {
    let model: EventAlbumModel
    let record: EventRecord
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: Tokens.Space.l) {
                    Title(record.name)
                    Spacer(minLength: 0)
                    Button(place == .phone ? L("QR 보이기") : L("손님에게 QR 보이기"), systemImage: "qrcode") { app.show(.onlineAlbum(model.event)) }.buttonStyle(.quiet).fixedSize()
                }
                Text(line).type(.body).foregroundStyle(Tokens.Colors.ink2)
                if let notice = model.notice { Text(notice).type(.small).foregroundStyle(Tokens.Colors.danger) }
                if model.photos.isEmpty {
                    Nothing(head: L("아직 사진이 없어요"), text: model.emptyText) {
                        if !model.isCollecting { Button(L("이 앨범에 모으기")) { model.toggleCollecting() }.buttonStyle(.main) }
                    }
                    .frame(minHeight: 320)
                } else { grid }
            }
            .padding(.horizontal, place.margin)
            .padding(.top, place == .phone ? 0 : place == .mac ? 12 : 26)
            .padding(.bottom, place.margin)
        }
        .toolbar { BarEnd { Menu(L("더 보기"), systemImage: "ellipsis") { menu } } }
        .overlay { cover }
        .animation(Tokens.Motion.fade, value: model.viewer.current == nil)
        .animation(Tokens.Motion.fade, value: model.slideshow.current == nil)
        .animation(Tokens.Motion.spring, value: model.photos)
    }

    private var line: String { L("사진 {0}장", model.photos.count) + (model.isCollecting ? " · " + L("모으는 중") : "") }

    private var grid: some View {
        let smallest: CGFloat = place == .phone ? 66 : 92, space: CGFloat = place == .phone ? 20 : 34
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: smallest, maximum: 140), spacing: space, alignment: .top)], alignment: .leading, spacing: space) {
            ForEach(model.photos) { photo in
                Button { model.viewer.open(photo.id) } label: {
                    FilePicture(url: model.thumbnail(photo)).thumb()
                        .overlay(alignment: .bottomTrailing) {
                            if model.isOnline(photo) { Image(systemName: "checkmark.icloud.fill").type(.small).foregroundStyle(.white).shadow(radius: 3).padding(8).accessibilityHidden(true) }
                        }
                }
                .buttonStyle(.plain)
                .contextMenu { photoActions(photo) }
                .accessibilityLabel(model.label(photo))
                .accessibilityValue(model.isOnline(photo) ? L("온라인 앨범에 올림") : "")
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
    }

    @ViewBuilder private func photoActions(_ photo: EventPhoto) -> some View {
        Button(L("저장"), systemImage: "square.and.arrow.down") { Task { await model.save(photo) } }
        Button(L("지우기"), systemImage: "trash", role: .destructive) { Task { await model.delete(photo) } }
    }
    @ViewBuilder private var menu: some View {
        Button(L("슬라이드쇼"), systemImage: "play.rectangle") { model.slideshow.start() }.disabled(model.photos.isEmpty)
        Button(L("ZIP으로 모두 저장"), systemImage: "square.and.arrow.down.on.square") { Task { await model.saveZip() } }.disabled(model.photos.isEmpty || model.isZipping)
        Divider()
        EventActions(event: record)
    }

    @ViewBuilder private var cover: some View {
        let viewer: AlbumViewer = model.viewer, show: AlbumSlideshow = model.slideshow
        if let photo = model.photos.first(where: { $0.id == show.current }) {
            Slideshow(url: model.picture(photo), caption: "\(show.position) / \(show.total)") { show.stop() }
        } else if let photo = model.photos.first(where: { $0.id == viewer.current }) {
            PictureViewer(url: model.picture(photo), caption: viewer.caption, previous: viewer.hasPrevious ? { viewer.previous() } : nil, next: viewer.hasNext ? { viewer.next() } : nil, close: { viewer.close() }) {
                Menu { photoActions(photo) } label: { Image(systemName: "ellipsis").accessibilityLabel(L("더 보기")) }.menuStyle(.button).fixedSize()
            }
            .transition(.opacity)
        }
    }
}

/// The album on the internet: a QR code for the guests, who need neither the app nor a login.
struct OnlineAlbumView: View {
    let id: String
    @State private var model: OnlineAlbumModel?
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack { if let model { OnlineAlbumPage(model: model) } }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { if model == nil { model = app.onlineAlbum(id) } }
    }
}

private struct OnlineAlbumPage: View {
    let model: OnlineAlbumModel

    var body: some View {
        StepPage(title: L("온라인 앨범")) { picture } tray: { tray } action: { actions }
            .animation(Tokens.Motion.fade, value: model.state)
            .task { await model.loadMine() }
            .toolbar {
                BarEnd {
                    if hasMenu { Menu(L("더 보기"), systemImage: "ellipsis") { menu } }
                }
            }
    }

    private var isReady: Bool { if case .ready = model.state { true } else { false } }
    /// Albums of the account that belong to no event here.
    private var others: [OnlineAlbumService.Album] { (model.mine?.value ?? []).filter { !model.link.contains($0.id) } }
    private var hasMenu: Bool { isReady || !others.isEmpty }

    @ViewBuilder private var picture: some View {
        if isReady {
            VStack(spacing: Tokens.Space.l) {
                QRPicture(text: model.link).frame(maxWidth: 300)
                Text(L("손님이 비추면 앨범이 열려요")).type(.body).foregroundStyle(Tokens.Colors.ink2)
            }
        } else {
            Image(systemName: "qrcode").font(.system(size: 110, weight: .ultraLight)).frame(maxHeight: .infinity).accessibilityHidden(true)
        }
    }

    @ViewBuilder private var tray: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.s) {
            if isReady {
                Text(model.progressText).type(.body)
                if model.isUploading { ProgressView(value: Double(model.done), total: Double(max(1, model.total))) }
                if let error = model.uploadError { Text(error).type(.small).foregroundStyle(Tokens.Colors.danger) }
                Line(name: L("새 사진 자동으로 올리기")) {
                    Toggle(L("새 사진 자동으로 올리기"), isOn: Binding(get: { model.autoUpload }, set: { on in Task { await model.setAutoUpload(on) } })).labelsHidden().toggleStyle(.switch)
                }
            } else {
                Text(L("사진을 인터넷 앨범에 올리고 손님에게 QR로 보여 줘요. 링크를 가진 사람은 누구나 볼 수 있고, 90일 뒤에 지워져요."))
                    .type(.body)
                if let error = model.createError { Text(error).type(.small).foregroundStyle(Tokens.Colors.danger) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var actions: some View {
        switch model.state {
        case .needsLogin: Button(L("로그인하고 만들기")) { Task { await model.login() } }.buttonStyle(.main)
        case .none: Button(L("온라인 앨범 만들기")) { Task { await model.create() } }.buttonStyle(.main)
        case .creating: Button(L("만드는 중…")) {}.buttonStyle(.main).disabled(true)
        case .ready:
            if let link = URL(string: model.link) { ShareLink(item: link) { Text(L("링크 보내기")) }.buttonStyle(.main) }
            if model.canUpload { Button(L("새 사진 올리기")) { Task { await model.upload() } }.buttonStyle(.main(.plain)) }
        }
    }

    @ViewBuilder private var menu: some View {
        if isReady {
            Button(L("링크 복사"), systemImage: "doc.on.doc") { model.copyLink() }
            Button(L("온라인 앨범 지우기"), systemImage: "trash", role: .destructive) { Task { await model.delete() } }.disabled(model.isDeleting)
        }
        if !others.isEmpty {
            Section(L("다른 온라인 앨범 지우기")) {
                ForEach(others) { album in Button(album.title, role: .destructive) { Task { await model.delete(album) } } }
            }
        }
    }
}
