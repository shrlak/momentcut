import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import SwiftUI

/// 포즈 미션: a small task for every shot. Here one of them is shown; the camera deals the others.
struct MissionView: View {
    let shoot: ShootModel
    @State private var place = 0
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let missions = shoot.poses.missions
        StepPage(title: L("포즈 미션")) {
            if missions.indices.contains(place) { picture(missions[place]) }
        } tray: {
            Line(name: L("다른 미션 보기")) {
                Button(L("바꾸기"), systemImage: "shuffle") { withAnimation(reduceMotion ? Tokens.Motion.fade : Tokens.Motion.spring) { place = (place + 1) % max(1, missions.count) } }.buttonStyle(.quiet)
            }
            Line(name: L("사진에 미션 이름 넣기")) {
                Toggle(L("사진에 미션 이름 넣기"), isOn: Bindable(shoot.poses).showsNames).labelsHidden().toggleStyle(.switch)
            }
        } action: {
            Button(L("미션 시작")) { shoot.startMissions(); app.openCamera() }.buttonStyle(.main)
        }
    }

    private func picture(_ item: PoseModel.Item) -> some View {
        VStack(spacing: 22) {
            ZStack {
                Tokens.Colors.fill
                if let figure = item.figure { PoseFigure(id: figure).padding(Tokens.Space.xl) } else { Image(systemName: "sparkles").font(.system(size: 72, weight: .light)) }
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture))
            VStack(spacing: 6) {
                Text(item.name).type(.title).minimumScaleFactor(0.6).lineLimit(1)
                if !item.text.isEmpty { Text(item.text).type(.body).foregroundStyle(Tokens.Colors.ink2) }
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: 460)
        .id(item.id)
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }
}

/// 반려동물과 찍기: a sound just before each shot.
struct PetView: View {
    let shoot: ShootModel
    @Environment(AppModel.self) private var app

    var body: some View {
        let pets = shoot.pets
        StepPage(title: L("반려동물과 찍기")) {
            VStack(spacing: 26) {
                Image(systemName: "pawprint").font(.system(size: 62, weight: .light)).frame(width: 150, height: 150).background(Tokens.Colors.fill, in: Circle()).accessibilityHidden(true)
                ValueMenu(text: PetModel.name(pets.sound)) {
                    Picker(L("부르는 소리"), selection: Binding(get: { pets.sound }, set: { pets.choose($0) })) {
                        ForEach(PetSound.allCases, id: \.self) { Text(PetModel.name($0)).tag($0) }
                    }
                    .pickerStyle(.inline)
                }
                .accessibilityLabel(L("부르는 소리"))
            }
            .frame(width: 300)
            .padding(.top, 20)
        } tray: {
            Text(pets.timing).type(.body).foregroundStyle(Tokens.Colors.ink2).frame(maxWidth: .infinity, alignment: .leading)
            ValueSlider(name: L("소리 크기"), value: Binding(get: { Double(pets.volume) }, set: { pets.volume = Int($0) }), range: 20...100)
            Line(name: L("소리 들어 보기")) { Button(L("듣기"), systemImage: "speaker.wave.2") { pets.test() }.buttonStyle(.quiet) }
        } action: {
            Button(L("카메라 열기")) { pets.isOn = true; app.openCamera() }.buttonStyle(.main)
        }
    }
}
