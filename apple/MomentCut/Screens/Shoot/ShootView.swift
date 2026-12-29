import MomentEngine
import MomentFeatures
import MomentPlatform
import SwiftUI

/// 촬영: home, camera, choosing. The strip keeps its place when one step follows the other.
struct ShootView: View {
    let model: ShootModel
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack {
            switch model.place {
            case .start:
                if app.guest.isGuest { GuestView(shoot: model, model: app.guest) } else if app.eventMode.isOn { EventStartView(shoot: model, model: app.eventMode) } else { HomeView(model: model, home: model.home) }
            case .camera: CameraView(model: model, camera: model.camera)
            case .choose: PickView(model: model, pick: model.pick)
            case .edit:
                ZStack { if let edit = model.work as? EditModel { EditView(shoot: model, model: edit) } }.onAppear { _ = app.editModel() }
            case .finish:
                ZStack { if let finish = model.work as? FinishModel { FinishView(shoot: model, model: finish) } }.onAppear { _ = app.finishModel() }
            }
        }
        .transition(.opacity)
        .animation(Tokens.Motion.fade, value: model.place)
        .toolbarTitleDisplayMode(.inline)
    }
}

extension ShootSession {
    /// The strip of the photos in work, drawn away from the main thread.
    @MainActor func view(_ shots: [Shot?]) -> StripView {
        StripView(frame: frame, photos: shots.map { $0?.image as? Picture }, photosKey: shots.map { $0?.id.uuidString ?? "-" }.joined(separator: ","), stickers: stickers, background: background as? Picture)
    }
    /// The chosen photos in their places, the rest empty.
    @MainActor var chosenShots: [Shot?] { (0..<needed).map { chosen.indices.contains($0) ? shots[chosen[$0]] : nil } }
}
