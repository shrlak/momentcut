import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// The two people in one picture, 4:3. Each can be dragged to the left or right and made larger with two fingers.
struct DuoStageView: View {
    let model: DuoModel
    /// Draws both people into one picture.
    let stage: LiveStage?
    /// Rises with every shot; the picture flashes.
    let flashes: Int
    @State private var held: (person: DuoPerson, start: DuoPlace)?
    @State private var snaps = 0
    @State private var flash = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { space in
            // After a lost connection the last picture stays, dimmer, until the person has chosen how to go on.
            FeedView(isTogether || model.lostAs != nil ? stage?.feed : model.myCamera)
                .opacity(model.lostAs == nil ? 1 : 0.45)
                .animation(Tokens.Motion.fade, value: model.lostAs == nil)
                .overlay { if isTogether { names(space.size) } }
                .overlay { Color.white.opacity(flash).allowsHitTesting(false) }
                .contentShape(Rectangle())
                .gesture(moving(space.size.width), including: isTogether ? .all : .subviews)
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .background(Tokens.Colors.filmCell)
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture))
        .onChange(of: reduceMotion, initial: true) { stage?.moves = !reduceMotion }
        .sensoryFeedback(.alignment, trigger: snaps)
        .sensoryFeedback(.selection, trigger: model.arrangement.mode)
        .onChange(of: flashes) {
            guard !reduceMotion else { return }
            flash = 1
            withAnimation(.easeOut(duration: 0.45)) { flash = 0 }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("카메라 화면"))
    }

    private var isTogether: Bool { stage?.isOn == true && model.friendCamera != nil }

    // MARK: names

    private func names(_ size: CGSize) -> some View {
        ZStack {
            ForEach(DuoPerson.allCases, id: \.self) { person in
                Text(model.name(person))
                    .type(.small)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minWidth: 56, minHeight: 28)
                    .background(.black.opacity(0.46), in: Capsule())
                    .fixedSize()
                    .position(x: CGFloat(x(person)) * size.width, y: size.height - 28)
                    .accessibilityHint(model.canMove(person) ? L("위아래로 쓸어 자리를 옮겨요") : "")
                    .accessibilityValue(L("왼쪽에서 {0}%", Int((x(person) * 100).rounded())))
                    .accessibilityAdjustableAction { way in
                        model.move(person, from: model.place(person), dx: way == .increment ? 0.1 : -0.1, width: 1)
                    }
            }
        }
        .animation(reduceMotion || held != nil ? nil : Tokens.Motion.spring, value: model.shownArrangement)
    }
    /// Where a person stands. Side by side everyone has the middle of a half.
    private func x(_ person: DuoPerson) -> Double {
        let all = model.shownArrangement
        let own = person == .host ? all.host.x : all.guest.x, other = person == .host ? all.guest.x : all.host.x
        guard all.mode == .split else { return min(0.92, max(0.08, own)) }
        return own < other || own == other && person == .host ? 0.25 : 0.75
    }

    // MARK: moving

    private func moving(_ width: Double) -> some Gesture {
        DragGesture(minimumDistance: 4).simultaneously(with: MagnifyGesture())
            .onChanged { value in
                guard let from = value.first?.startLocation ?? value.second?.startLocation, let held = held ?? grab(Double(from.x) / max(1, width)) else { return }
                self.held = held
                if model.move(held.person, from: held.start, dx: Double(value.first?.translation.width ?? 0), zoom: Double(value.second?.magnification ?? 1), width: width) { snaps += 1 }
            }
            .onEnded { _ in held = nil }
    }
    /// The nearest person that may be moved from here.
    private func grab(_ at: Double) -> (person: DuoPerson, start: DuoPlace)? {
        DuoPerson.allCases.filter { model.canMove($0) }.min { abs(x($0) - at) < abs(x($1) - at) }.map { (person: $0, start: model.place($0)) }
    }
}

extension DuoMode {
    var name: String {
        switch self {
        case .one: L("한 배경")
        case .blend: L("이어지게")
        case .split: L("나란히")
        }
    }
}
