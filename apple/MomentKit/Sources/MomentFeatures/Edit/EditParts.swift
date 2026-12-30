import Foundation
import MomentEngine
import MomentServices

/// Makes 꾸미기 and 완성, both around the same strip, and connects them with the app. `Makers` keeps one.
@MainActor public final class EditParts {
    private let devices: EditDevices
    private let clock: TogetherClock, now: () -> Date, sleep: EventSleep
    /// The models live as long as the app: history, made files and the QR code outlast going back and forth.
    private var made: (app: ObjectIdentifier, edit: EditModel, finish: FinishModel)?
    private var stamps: (app: ObjectIdentifier, model: StampModel)?

    public init(devices: EditDevices, clock: TogetherClock = .real, now: @escaping () -> Date = Date.init, sleep: @escaping EventSleep = eventSleep) { self.devices = devices; self.clock = clock; self.now = now; self.sleep = sleep }

    /// 날짜·날씨 도장, for 꾸미기 › 글자 and for 설정 › 사진과 저장
    public func stamp(_ app: AppModel) -> StampModel {
        if let stamps, stamps.app == ObjectIdentifier(app) { return stamps.model }
        let model = StampModel(store: app.devices.store, service: StampWeatherService(transport: app.devices.transport), location: devices.location, system: app.devices.system, now: now)
        stamps = (ObjectIdentifier(app), model)
        return model
    }
    /// For `Makers.edit`
    public func edit(_ app: AppModel) -> any WorkModel {
        guard let (shoot, edit, _) = models(app) else { return PreviewWork() }
        shoot.work = edit
        edit.opened()
        Task { await app.collector.editorOpened() }
        return edit
    }
    /// For `Makers.finish`
    public func finish(_ app: AppModel) -> any WorkModel {
        guard let (shoot, _, finish) = models(app) else { return PreviewWork() }
        shoot.work = finish
        finish.opened()
        return finish
    }

    private func models(_ app: AppModel) -> (ShootModel, EditModel, FinishModel)? {
        guard let shoot = app.shooting as? ShootModel else { return nil }
        if let made, made.app == ObjectIdentifier(app) { return (shoot, made.edit, made.finish) }
        let stamp = stamp(app), work = StripWork(session: shoot.session, images: app.devices.images, plans: app.account.plans, person: devices.person, stamp: stamp, now: now, sleep: sleep)
        work.plate = { [unowned app] in app.maker.plate(width: $0.W, height: $0.H) }
        work.missionLayer = { [unowned shoot] in shoot.poses.layer }
        work.framePicture = { [unowned app] in app.frameStore.picture($0)?.bytes }
        work.onRest = { [unowned app, unowned shoot, unowned work] in
            guard shoot.place == .edit || shoot.place == .finish, work.session.isComplete else { return }
            shoot.finishedStrip = work.render(scale: 0.25)
            shoot.session.decoration = work.decoration
            shoot.keepForLater()
            if work.keptBackdrop != work.backdrop { work.keptBackdrop = work.backdrop; app.recovery.save(backdrop: work.backdrop?.image) }
            app.collector.changed()
        }
        stamp.onChange = { [weak work] in work?.rest() }
        app.collector.strip = { [unowned work] in
            guard work.session.isComplete else { return nil }
            return EventStrip(shots: work.session.photos.map(\.id), look: work.signature.hashValue, layout: work.session.frame.layout, edition: work.session.edition, picture: { [unowned work] in work.finished()?.image })
        }
        let edit = EditModel(work: work, shoot: shoot, frames: { [unowned app] in app.frames }, plans: app.account.plans, announcer: app.announcements, store: app.devices.store, art: devices.stickers, now: now)
        let finish = FinishModel(app, shoot: shoot, work: work, devices: devices, clock: clock, now: now)
        edit.hand = { [unowned finish] in finish.perform($0) }
        made = (ObjectIdentifier(app), edit, finish)
        return (shoot, edit, finish)
    }
}
