import MomentFeatures
import MomentServices
import SwiftUI

/// The frame of the app: five sections, and above them whatever covers the screen. It holds no state of its own; the app model does.
struct RootView: View {
    let app: AppModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var room = TabRoom()

    var body: some View {
        ZStack {
            Tokens.Colors.paper.ignoresSafeArea()
            #if os(macOS)
            window
            #else
            tabs
            if let cover = app.cover {
                CoverView(cover: cover)
                    .background(Tokens.Colors.paper.ignoresSafeArea())
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    .zIndex(1)
            }
            #endif
        }
        .overlay { EventCountdownView(model: app.eventMode) }
        .animation(Tokens.Motion.spring, value: app.cover?.id)
        .modifier(Windows(app: app))
        .modifier(PlaceReader())
        .modifier(Keys(app: app))
        .environment(app)
        .environment(\.tabRoom, room)
        .environment(\.locale, Localizer.shared.locale)
        .typesettingLanguage(Localizer.shared.locale.language)
        #if os(iOS)
        .onChange(of: app.preferences.language) { AppFonts.dressBars() }
        #endif
        #if os(macOS)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        #endif
        .foregroundStyle(Tokens.Colors.ink)
        .tint(Tokens.Colors.accent)
        .task { await app.start(); await app.run() }
        .onOpenURL { url in Task { await app.open(url.absoluteString) } }
        .onChange(of: phase) { _, now in
            if now == .active { Task { await app.cameToFront() } } else if now == .background { AppLife.goToBack(app) }
        }
        // The first touch lets the music begin, and in event mode every touch says that somebody is there. It takes nothing away from what was touched.
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in app.ambience.touched(); app.eventMode.touched() })
        .onChange(of: reduceMotion, initial: true) { app.ambience.reduceMotion = reduceMotion }
    }

    #if os(macOS)
    /// One window with one list at its side. The list goes away for the camera and for event mode, and the page beside it stays the same page.
    /// A cover takes the place of the page: the buttons of both would stand in the one bar of the window.
    private var window: some View {
        NavigationSplitView(columnVisibility: Binding(get: { app.showsSideBar ? .all : .detailOnly }, set: { _ in })) {
            SideBar(app: app).toolbar(removing: .sidebarToggle).navigationSplitViewColumnWidth(min: 208, ideal: 208, max: 208)
        } detail: {
            ZStack {
                if let cover = app.cover { CoverView(cover: cover).id(cover.id).transition(.opacity) } else { SectionView(section: app.section).id(app.section).transition(.opacity) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Tokens.Colors.paper.ignoresSafeArea())
            .toolbar { if app.cover == nil, app.showsSideBar { BarKeeper() } }
        }
        .navigationSplitViewStyle(.balanced)
        .animation(Tokens.Motion.fade, value: app.section)
        .animation(reduceMotion ? nil : Tokens.Motion.spring, value: app.showsSideBar)
    }
    #else
    @Environment(\.horizontalSizeClass) private var width
    /// On iPhone the photos to choose from take the place of the tabs, and so does the main button of a page.
    private var showsBar: Bool {
        guard app.showsTabs else { return false }
        return width == .regular || room.pages.isEmpty && (app.section != .shoot || app.shooting.place != .choose)
    }

    private var tabs: some View {
        TabView(selection: Binding(get: { app.section }, set: { app.select($0) })) {
            ForEach(AppSection.allCases) { section in
                Tab(value: section) {
                    SectionView(section: section).toolbarVisibility(showsBar ? .automatic : .hidden, for: .tabBar)
                } label: {
                    // Outlines, also for the chosen one: its colour is enough.
                    Label { Text(section.title) } icon: { section.icon.environment(\.symbolVariants, .none) }
                }
            }
        }
        .tabViewStyle(.tabBarOnly)
        .accessibilityLabel(AppSection.barLabel)
    }
    #endif
}

extension AppSection {
    @MainActor @ViewBuilder var icon: some View { if self == .frame { FilmStrip.icon } else { Image(systemName: symbol) } }
    var symbol: String {
        switch self {
        case .shoot: "camera"
        case .frame: "film"
        case .gallery: "photo.on.rectangle"
        case .together: "person.2"
        case .settings: "gearshape"
        }
    }
}

#if os(macOS)
/// The bar of the window is lower while nothing stands in it, and then the titles would jump from section to section. This stands in it, unseen.
private struct BarKeeper: ToolbarContent {
    var body: some ToolbarContent {
        if #available(macOS 26, *) { item.sharedBackgroundVisibility(.hidden) } else { item }
    }
    private var item: ToolbarItem<(), some View> {
        ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 28).accessibilityHidden(true) }
    }
}
#endif

/// One section with its pages.
struct SectionView: View {
    let section: AppSection
    @Environment(AppModel.self) private var app
    /// On a Mac the stack is made anew for each section, and then it passes over a page that is already in its path (a link or a reminder that opens
    /// an album, for example). So it begins empty there and takes the path a moment later.
    #if os(macOS)
    @State private var isReady = false
    #else
    private let isReady = true
    #endif

    var body: some View {
        NavigationStack(path: Binding(get: { isReady ? app.path(section) : [] }, set: { if isReady { app.setPath($0, of: section) } })) {
            root
                .background(Tokens.Colors.paper)
                .navigationDestination(for: AppPage.self) { PageView(page: $0).background(Tokens.Colors.paper) }
        }
        #if os(macOS)
        .task { isReady = true }
        #endif
    }

    @ViewBuilder private var root: some View {
        switch section {
        case .shoot: if let shoot = app.shooting as? ShootModel { ShootView(model: shoot) }
        case .frame: FramesView(model: app.frames)
        case .gallery: GalleryView(model: app.gallery)
        case .together: TogetherView(model: app.together)
        case .settings: SettingsView(model: app.settings)
        }
    }
}

/// A page inside a section.
struct PageView: View {
    let page: AppPage
    @Environment(AppModel.self) private var app

    var body: some View {
        switch page {
        case .sales: SalesView(model: app.sales)
        case .ownedFrames: OwnedFramesView(model: app.ownedFrames)
        case .album(let id): AlbumView(id: id)
        case .gifts: GiftsView(model: app.gifts)
        case .newRelay: NewRelayView(model: app.relays)
        case .passAround: PassAroundView(model: app.passAround)
        case .guests: GuestsView(model: app.guestsHost)
        case .eventKit: EventKitView(model: app.eventKit)
        case .eventAlbums: EventAlbumsView(model: app.eventAlbums)
        case .eventAlbum(let id): EventAlbumView(id: id)
        case .onlineAlbum(let id): OnlineAlbumView(id: id)
        case .setting(let page): SettingsPageView(page: page)
        }
    }
}

/// What covers the whole app: pages opened by a link, and the frame studio.
struct CoverView: View {
    let cover: AppCover

    var body: some View {
        switch cover {
        case .receive(let model): ReceiveView(model: model)
        case .remote(let model): RemoteView(model: model)
        case .relay(let model): RelayPageView(model: model)
        case .gift(let model): GiftOpenView(model: model)
        case .message(let model): MessageOpenView(model: model)
        case .capsule(let model): CapsuleView(model: model)
        case .sharedAlbum(let model): SharedAlbumView(model: model)
        case .studio(let work): if let model = work as? StudioModel { StudioView(model: model) }
        }
    }
}
