import Foundation
import MomentServices
import Observation

/// What was done with a finished photo when the gallery kept it.
public enum KeepReason: String, Sendable { case save, share, qr, copy, print, capsule, compare, receive, relay, duo }

/// Keeps every finished photo in the gallery by itself: whoever saves, shares, copies, prints or sends a photo finds it there later.
@MainActor @Observable public final class GalleryKeeper {
    /// The gallery is full. The finish screen can say so for as long as it lasts.
    public private(set) var isFull = false
    @ObservationIgnored public var delay: Duration = .milliseconds(700)
    @ObservationIgnored private let library: Library
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let talk: any Announcer
    @ObservationIgnored private let isEvent: () -> Bool
    @ObservationIgnored private var kept: (signature: String, id: String)?
    @ObservationIgnored private var waiting: (photo: FinishedPhoto, reason: KeepReason, task: Task<Void, Never>)?
    @ObservationIgnored private var saidFull = false

    /// `isEvent`: 행사 모드 is on. Photos of guests never go into the host's gallery.
    public init(library: Library, images: any ImageTools, announcer: any Announcer, isEvent: @escaping () -> Bool = { false }) {
        self.library = library; self.images = images; talk = announcer; self.isEvent = isEvent
    }

    /// Call it after every save, share, QR, copy and print. It waits a moment, so that the share sheet opens without a delay.
    public func used(_ photo: FinishedPhoto, _ reason: KeepReason) {
        if let waiting, waiting.photo.signature != photo.signature { flush() }
        waiting?.task.cancel()
        let delay = delay
        waiting = (photo, reason, Task { [weak self] in
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { self?.flush() }
        })
    }
    /// Keeps a waiting photo now. Also call it when the app goes to the background.
    public func flush() {
        guard let next = waiting else { return }
        waiting = nil
        next.task.cancel()
        keep(next.photo, next.reason)
    }
    /// A new shoot: the next photo is a new one even when it looks the same.
    public func startSession() { flush(); kept = nil }

    /// Keeps the photo once and answers its place in the gallery; nil when it could not be kept.
    @discardableResult public func keep(_ photo: FinishedPhoto, _ reason: KeepReason) -> GalleryPhoto? {
        guard !isEvent() else { return nil }
        if let kept, kept.signature == photo.signature, let there = library.photo(kept.id), there.owner == library.owner { return there }
        guard let copy = images.galleryCopy(photo.image) else { talk.say(L("갤러리에 담지 못했어요. 사진첩에도 저장해 주세요")); return nil }
        do {
            let made = try library.add(copy.photo, thumbnail: copy.thumbnail, width: photo.width, height: photo.height, layout: photo.layout, edition: photo.edition, via: reason.rawValue)
            kept = (photo.signature, made.id); isFull = false
            return made
        } catch LibraryError.full {
            isFull = true
            if !saidFull { saidFull = true; talk.say(L("갤러리는 {0}장까지 담겨요. 안 쓰는 사진을 지워 주세요", AppConfig.maxGalleryPhotos)) }
        } catch LibraryError.noSpace {
            talk.say(L("기기 저장 공간이 부족해서 갤러리에 담지 못했어요. 갤러리에서 안 쓰는 사진을 지워 주세요"))
        } catch { talk.say(L("갤러리에 담지 못했어요. 사진첩에도 저장해 주세요")) }
        return nil
    }

    /// Keeps a finished picture file that came from somewhere else, for example by QR. The bytes stay as they are.
    @discardableResult public func keep(received data: Data, type: String, layout: String = "", edition: String = "", _ reason: KeepReason = .receive) -> GalleryPhoto? {
        guard !isEvent(), let image = images.decode(data), let small = images.galleryCopy(image)?.thumbnail else { return nil }
        do { return try library.add(data, thumbnail: small, width: Int(image.pixelWidth), height: Int(image.pixelHeight), type: type, layout: layout, edition: edition, via: reason.rawValue) } catch {
            talk.say(error as? LibraryError == .full ? L("갤러리는 {0}장까지 담겨요. 안 쓰는 사진을 지워 주세요", AppConfig.maxGalleryPhotos) : L("갤러리에 담지 못했어요. 사진첩에도 저장해 주세요"))
            return nil
        }
    }
}

/// Saves to Photos, into the album "Moment Cut". Every save button of the app uses it, so permission and texts are the same everywhere.
@MainActor @Observable public final class PhotoSaver {
    /// Exactly this name: the app before this one used it too.
    public static let album = "Moment Cut"
    public enum Result: Equatable, Sendable { case saved(inAlbum: Bool), denied, failed }
    public private(set) var access: PhotosAccess
    public private(set) var isSaving = false
    @ObservationIgnored private let photos: any PhotosDevice
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let talk: any Announcer

    public init(photos: any PhotosDevice, sharing: any SharingDevice, announcer: any Announcer) {
        self.photos = photos; self.sharing = sharing; talk = announcer; access = photos.access
    }
    /// Permissions may have been changed in the system settings.
    public func refresh() { access = photos.access }

    /// Saves the files and says how it went. When access is off it offers the way to the settings.
    @discardableResult public func save(_ files: [OutgoingFile]) async -> Result {
        guard !files.isEmpty, !isSaving else { return .failed }
        isSaving = true
        defer { isSaving = false }
        access = photos.access
        if access == .notAsked { access = await photos.requestAccess() }
        guard access == .allowed || access == .limited else {
            if await talk.ask(Question(L("사진 접근이 꺼져 있어요"), message: L("설정 › Moment Cut에서 사진 권한을 켜 주세요."), action: L("설정 열기"), destructive: false)) { sharing.openAppSettings() }
            return .denied
        }
        do {
            let inAlbum = try await photos.add(files, album: access == .allowed ? Self.album : nil)
            let video = files.allSatisfy { $0.type.hasPrefix("video/") }
            switch (inAlbum, video) {
            case (true, false): talk.say(L("사진을 ‘Moment Cut’ 앨범에 저장했어요"))
            case (true, true): talk.say(L("영상을 ‘Moment Cut’ 앨범에 저장했어요"))
            case (false, false): talk.say(L("사진을 사진첩에 저장했어요"))
            case (false, true): talk.say(L("영상을 사진첩에 저장했어요"))
            }
            return .saved(inAlbum: inAlbum)
        } catch {
            talk.say(L("사진첩에 저장하지 못했어요. 다시 시도해 주세요"))
            return .failed
        }
    }
}
