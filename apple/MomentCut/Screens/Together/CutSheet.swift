import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import PhotosUI
import SwiftUI

/// The camera for one cut of a relay: one to three tries, the best one is used.
struct CutSheet: View {
    let cut: CutModel
    /// Who takes it; the friends see the name.
    var name: Binding<String>?
    @State private var item: PhotosPickerItem?
    @State private var flash = 0.0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            StepPage(title: cut.title, isSheet: true) { picture } tray: { tries } action: { actions }
                .sheetBar(cut.title) { cut.close() } end: {
                    Button(L("카메라 바꾸기"), systemImage: "arrow.triangle.2.circlepath.camera") { Task { await cut.flip() } }.labelStyle(.iconOnly).disabled(cut.isBusy)
                }
        }
        .modifier(SheetSize(width: 520, height: 680))
        .interactiveDismissDisabled(cut.isBusy)
        .task { await cut.start() }
        .onChange(of: cut.isDone) { if cut.isDone { dismiss() } }
        .onChange(of: cut.flashes) {
            guard !reduceMotion else { return }
            flash = 1
            withAnimation(.easeOut(duration: 0.45)) { flash = 0 }
        }
        .onChange(of: item) {
            guard let item else { return }
            self.item = nil
            Task { if let data = try? await item.loadTransferable(type: Data.self) { cut.pick(data) } }
        }
    }

    private var picture: some View {
        ZStack {
            if cut.showsTry, let chosen = cut.chosen, cut.tries.indices.contains(chosen) { PhotoView(image: cut.tries[chosen]).transition(.opacity) } else { FeedView(cut.feed) }
            if cut.count > 0 {
                Text(verbatim: "\(cut.count)").font(.custom(Tokens.Fonts.family, fixedSize: 96).weight(.bold)).foregroundStyle(.white).shadow(radius: 12)
                    .contentTransition(.numericText(countsDown: true))
            }
            Color.white.opacity(flash).allowsHitTesting(false)
        }
        .background(Tokens.Colors.filmCell)
        .aspectRatio(4 / 3, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture))
        .animation(Tokens.Motion.spring, value: cut.count)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("카메라 화면"))
    }

    private var tries: some View {
        VStack(spacing: Tokens.Space.l) {
            Text(cut.message.isEmpty ? cut.hint : cut.message).type(.body).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center)
            if !cut.tries.isEmpty {
                HStack(spacing: Tokens.Space.s) {
                    ForEach(cut.tries.indices, id: \.self) { index in
                        Button { cut.choose(index) } label: {
                            PhotoView(image: cut.tries[index]).frame(width: 88, height: 66).clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.cell))
                                .padding(3).overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(cut.chosen == index ? Tokens.Colors.accent : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("{0}번째로 찍은 사진", index + 1))
                        .accessibilityAddTraits(cut.chosen == index ? .isSelected : [])
                    }
                }
            }
            if let name { FormField(L("이름 (안 써도 돼요)"), text: name) }
        }
    }

    @ViewBuilder private var actions: some View {
        if cut.chosen == nil {
            Button(cut.shootText) { Task { await cut.shoot() } }.buttonStyle(.main).disabled(!cut.canShoot || !cut.isCameraOn)
        } else {
            Button(cut.useText) { Task { await cut.useChosen() } }.buttonStyle(.main).disabled(!cut.canUse)
            Button(cut.shootText) { Task { await cut.shoot() } }.buttonStyle(.main(.plain)).disabled(!cut.canShoot || !cut.isCameraOn)
        }
        PhotosPicker(selection: $item, matching: .images) { Label(L("사진 고르기"), systemImage: "photo") }.buttonStyle(.quiet).disabled(cut.isBusy)
    }
}
