import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 홈: the frame is the screen. Swipe to another one, or start.
struct HomeView: View {
    let model: ShootModel
    let home: HomeModel
    @State private var showsAll = Show.is("frames-all")
    @Environment(AppModel.self) private var app
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright

    var body: some View {
        Group {
            Arranged(width: nil) { phone } wide: { wide }
        }
        .background { Falling(ambience: app.ambience).ignoresSafeArea() }
        .sheet(isPresented: $showsAll) { FramesSheet(home: home) }
        .toolbar {
            if place != .phone, !isBelow {
                BarEnd { BarWords(friend) { app.open(.duo) } }
            }
        }
    }

    private var friend: String { L("멀리 있는 친구와 찍기") }
    /// On an upright iPad long words would go behind the five sections in the bar, so they stand under the main button as on iPhone.
    private var isBelow: Bool { place == .phone || isUpright && friend.count > 14 }

    private var phone: some View {
        VStack(spacing: 0) {
            HStack {
                Title(home.shown.name).animation(Tokens.Motion.fade, value: home.shown.id)
                Spacer(minLength: Tokens.Space.l)
                all
            }
            .padding(.horizontal, place.margin)
            .padding(.top, place == .phone ? 0 : 26)
            FrameCarousel(home: home).padding(.top, place == .phone ? 18 : Tokens.Space.l).padding(.bottom, place == .phone ? 14 : 0)
            VStack(spacing: Tokens.Space.m) {
                // Below each other where the words are long.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) { editions; Spacer(minLength: Tokens.Space.m); menus }
                    VStack(spacing: Tokens.Space.xs) { editions; menus }
                }
                start
                if isBelow { Button(friend) { app.open(.duo) }.buttonStyle(.quiet) }
            }
            .frame(maxWidth: 600)
            .frame(minHeight: place == .phone ? nil : UnderStrip.height - 40, alignment: .bottom)
            .padding(.horizontal, place.margin)
            .padding(.bottom, place == .phone ? Tokens.Space.s : 40)
        }
        #if os(iOS)
        .toolbarVisibility(place == .phone ? .hidden : .automatic, for: .navigationBar)
        #endif
    }

    private var wide: some View {
        Stage {
            VStack(alignment: .leading, spacing: 10) {
                Title(home.shown.name).animation(Tokens.Motion.fade, value: home.shown.id)
                Spacer(minLength: Tokens.Space.l)
                HStack { editions.layoutPriority(1); Spacer(minLength: Tokens.Space.s); all }
                FrameRow(home: home, height: place == .mac ? 84 : 102)
            }
        } middle: {
            StripView(frame: home.shownFrame, background: model.session.background as? Picture).paper()
        } trail: {
            VStack(alignment: .leading, spacing: Tokens.Space.s) {
                Spacer(minLength: 0)
                menus
                start
            }
        }
    }

    private var all: some View { Button(L("전체 보기")) { showsAll = true }.buttonStyle(.quiet) }
    private var start: some View {
        Button { Task { await model.start() } } label: {
            HStack(spacing: Tokens.Space.s) {
                if home.shown.isLocked { Image(systemName: "lock.fill").imageScale(.small) }
                Text(L("촬영 시작"))
            }
        }
        .buttonStyle(.main)
    }
    private var editions: some View {
        Segments(L("종류"), HomeModel.editions.map { ($0, HomeModel.name(edition: $0)) }, value: Binding(get: { home.edition }, set: { home.choose(edition: $0) }))
    }
    private var menus: some View {
        HStack(spacing: Tokens.Space.l) {
            ValueMenu(text: HomeModel.name(count: home.count)) {
                Picker(L("사진 수"), selection: Binding(get: { home.count }, set: { home.choose(count: $0) })) {
                    ForEach(HomeModel.counts, id: \.self) { Text(HomeModel.name(count: $0)).tag($0) }
                }
                .pickerStyle(.inline)
            }
            if home.shapes.count > 1 {
                ValueMenu(text: HomeModel.name(shape: home.shape)) {
                    Picker(L("모양"), selection: Binding(get: { home.shape.id }, set: { id in home.shapes.first { $0.id == id }.map(home.choose(shape:)) })) {
                        ForEach(home.shapes, id: \.id) { Text(HomeModel.name(shape: $0, spoken: true)).tag($0.id) }
                    }
                    .pickerStyle(.inline)
                }
            }
        }
    }
}

/// The frames beside each other; the one in the middle is chosen.
private struct FrameCarousel: View {
    let home: HomeModel
    @State private var middle: String?

    var body: some View {
        GeometryReader { space in
            let width = space.size.height * DrawingRoom.ratio(home.shownFrame)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 56) {
                    ForEach(home.choices) { choice in
                        StripView(frame: choice.frame)
                            .frame(width: min(width, space.size.width - 96), height: space.size.height)
                            .paper()
                            .overlay(alignment: .topTrailing) { if choice.isLocked { Lock() } }
                            .accessibilityElement()
                            .accessibilityLabel(choice.isLocked ? L("{0}, 잠김", choice.name) : choice.name)
                            .accessibilityAddTraits(choice.id == home.shown.id ? [.isButton, .isSelected] : .isButton)
                            .onTapGesture { withAnimation(Tokens.Motion.spring) { middle = choice.id } }
                            .id(choice.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, max(48, (space.size.width - width) / 2), for: .scrollContent)
            .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
            .scrollPosition(id: $middle, anchor: .center)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .onAppear { middle = home.shown.id }
        .onChange(of: middle) { if let new = home.choices.first(where: { $0.id == middle }), new.id != home.shown.id { Task { await home.show(new) } } }
        .onChange(of: home.shown.id) { if middle != home.shown.id { middle = home.shown.id } }
        .sensoryFeedback(.selection, trigger: middle) { old, _ in old != nil }
    }
}

/// A lock on a frame that belongs to a plan.
struct Lock: View {
    var body: some View {
        Image(systemName: "lock.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
            .frame(width: 30, height: 30).background(.black.opacity(0.45), in: Circle()).padding(8).accessibilityHidden(true)
    }
}

/// The frames as a row of small pictures. It scrolls when there are more than fit.
struct FrameRow: View {
    let home: HomeModel
    let height: CGFloat

    var body: some View {
        ScrollViewReader { row in
            ScrollView(.horizontal) {
                LazyHStack(spacing: Tokens.Space.s) {
                    ForEach(home.choices) { choice in FrameButton(home: home, choice: choice, height: height).id(choice.id) }
                }
            }
            .scrollIndicators(.never)
            .frame(height: height + 8)
            .onChange(of: home.shown.id) { withAnimation(Tokens.Motion.spring) { row.scrollTo(home.shown.id) } }
        }
    }
}

struct FrameButton: View {
    let home: HomeModel
    let choice: HomeModel.Choice
    let height: CGFloat

    var body: some View {
        Button { Task { await home.show(choice) } } label: {
            StripView(frame: choice.frame).frame(height: height).thumb(chosen: choice.id == home.shown.id).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(choice.name)
        .accessibilityLabel(choice.isLocked ? L("{0}, 잠김", choice.name) : choice.name)
        .accessibilityAddTraits(choice.id == home.shown.id ? .isSelected : [])
    }
}

/// Every frame of an edition.
private struct FramesSheet: View {
    let home: HomeModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.place) private var place
    @Environment(\.isUpright) private var isUpright
    /// Upright iPad: five in a row, and as high as the rows need, so that nothing has to be scrolled.
    private var height: CGFloat { isUpright ? 104 + CGFloat((home.choices.count + 4) / 5) * 270 : 650 }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: place == .phone ? 60 : isUpright ? 100 : 130), spacing: place == .phone ? 15 : 18)], spacing: 24) {
                    ForEach(home.choices) { choice in
                        Button { Task { await home.show(choice); dismiss() } } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                StripView(frame: choice.frame).frame(height: place == .phone ? 180 : 216)
                                    .overlay(alignment: .topTrailing) { if choice.isLocked { Lock().scaleEffect(0.8, anchor: .topTrailing) } }
                                    .thumb(chosen: choice.id == home.shown.id)
                                SteadyLine(choice.name, .small)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(choice.isLocked ? L("{0}, 잠김", choice.name) : choice.name)
                        .accessibilityAddTraits(choice.id == home.shown.id ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(place == .phone ? 20 : 28)
            }
            .sheetBar { dismiss() } lead: {
                Segments(L("종류"), HomeModel.editions.map { ($0, HomeModel.name(edition: $0)) }, value: Binding(get: { home.edition }, set: { home.choose(edition: $0) })).fixedSize()
            }
        }
        .modifier(SheetSize(width: 860, height: height))
    }
}
