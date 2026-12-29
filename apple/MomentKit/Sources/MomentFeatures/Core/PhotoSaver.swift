import Foundation
import MomentServices
import Observation

/// Saves to Photos, into the album "Moment Cut". Every save button of the app uses it, so permission and texts are the same everywhere.
@MainActor @Observable public final class PhotoSaver {
    /// Exactly this name: the app before this one used it too.
    public static let album = "Moment Cut"
    public enum Result: Equatable, Sendable { case saved(inAlbum: Bool), denied, failed }
    public private(set) var access: PhotosAccess
    public private(set) var isSaving = false
    @ObservationIgnored private let photos: any PhotosDevice
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let talk: any Announcer

    public init(photos: any PhotosDevice, system: any SystemDevice, announcer: any Announcer) {
        self.photos = photos; self.system = system; talk = announcer; access = photos.access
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
            if await talk.ask(Question(L("사진 접근이 꺼져 있어요"), message: L("설정 › Moment Cut에서 사진 권한을 켜 주세요."), action: L("설정 열기"), destructive: false)) { system.openAppSettings() }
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
