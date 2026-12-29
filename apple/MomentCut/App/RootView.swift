import MomentFeatures
import MomentServices
import SwiftUI

/// The frame of the app: five sections, and above them whatever covers the screen. It holds no state of its own; the app model does.
struct RootView: View {
    let app: AppModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Tokens.Colors.paper.ignoresSafeArea()
            sections
            if let cover = app.cover {
                CoverView(cover: cover)
                    .background(Tokens.Colors.paper.ignoresSafeArea())
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    .zIndex(1)
            }
        }
        .animation(Tokens.Motion.spring, value: app.cover?.id)
        .modifier(PlaceReader())
        .modifier(Windows(app: app))
        .modifier(Keys(app: app))
        .environment(app)
        .foregroundStyle(Tokens.Colors.ink)
        .tint(Tokens.Colors.accent)
        .task { await app.start(); await app.run() }
        .onOpenURL { url in Task { await app.open(url.absoluteString) } }
        .onChange(of: phase) { _, now in
            Task { if now == .active { await app.cameToFront() } else if now == .background { await app.wentToBack() } }
        }
        .onChange(of: reduceMotion, initial: true) { app.ambience.reduceMotion = reduceMotion }
    }

    @ViewBuilder private var sections: some View {
        #if os(macOS)
        // Without tabs the section has the whole window: camera, editor, event mode.
        if app.showsTabs || app.cover != nil { tabs } else { SectionView(section: app.section).transition(.opacity) }
        #else
        tabs
        #endif
    }

    private var tabs: some View {
        TabView(selection: Binding(get: { app.section }, set: { app.select($0) })) {
            ForEach(AppSection.allCases) { section in
                Tab(section.title, systemImage: section.symbol, value: section) {
                    SectionView(section: section)
                        #if os(iOS)
                        .toolbarVisibility(app.showsTabs ? .automatic : .hidden, for: .tabBar)
                        #endif
                }
            }
        }
        #if os(macOS)
        .tabViewStyle(.sidebarAdaptable)
        #else
        .tabViewStyle(.tabBarOnly)
        #endif
        .accessibilityLabel(AppSection.barLabel)
    }
}

extension AppSection {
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

/// One section with its pages.
struct SectionView: View {
    let section: AppSection
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack(path: Binding(get: { app.path(section) }, set: { app.setPath($0, of: section) })) {
            root
                .background(Tokens.Colors.paper)
                .navigationDestination(for: AppPage.self) { PageView(page: $0).background(Tokens.Colors.paper) }
        }
    }

    @ViewBuilder private var root: some View {
        switch section {
        case .shoot: if let shoot = app.shooting as? ShootModel { ShootView(model: shoot) }
        case .frame, .gallery, .together, .settings: Nothing(head: section.title) { EmptyView() }
        }
    }
}

/// A page inside a section.
struct PageView: View {
    let page: AppPage
    var body: some View { Nothing(head: page.section.title) { EmptyView() } }
}

/// What covers the whole app: pages opened by a link, and the frame studio.
struct CoverView: View {
    let cover: AppCover
    var body: some View { Nothing(head: "") { EmptyView() } }
}
