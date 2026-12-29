import Foundation
import MomentServices

/// The five sections, in the order of the tab bar.
public enum AppSection: String, CaseIterable, Identifiable, Sendable {
    case shoot, frame, gallery, together, settings
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .shoot: L("촬영")
        case .frame: L("프레임")
        case .gallery: L("갤러리")
        case .together: L("함께")
        case .settings: L("설정")
        }
    }
    /// The name of the tab bar for VoiceOver.
    public static var barLabel: String { L("주 메뉴") }
}

/// A screen inside a section, pushed onto its list or page.
public enum AppPage: Hashable, Sendable {
    // 프레임
    case sales, ownedFrames
    // 갤러리
    case album(String), gifts
    // 함께
    case newRelay, passAround, guests
    case eventKit, eventAlbums, eventAlbum(String), onlineAlbum(String)
    // 설정
    case setting(SettingsPage)

    public var section: AppSection {
        switch self {
        case .sales, .ownedFrames: .frame
        case .album, .gifts: .gallery
        case .newRelay, .passAround, .guests, .eventKit, .eventAlbums, .eventAlbum, .onlineAlbum: .together
        case .setting: .settings
        }
    }
}

/// A sheet the person opened. Windows that a function needs before it can go on are an `AppPrompt`.
public enum AppSheet: String, Identifiable, Sendable {
    /// Code and link of 멀리 있는 친구와 찍기, or the field for the friend's code
    case duo
    /// QR and code for 폰을 리모컨으로 on the device with the camera
    case remoteHost
    /// Scans a QR code of Moment Cut
    case scanner
    public var id: String { rawValue }
}

/// A window that has to be answered. Only one shows at a time: `AppModel.prompt` is the most urgent one.
public enum AppPrompt: String, Identifiable, Sendable {
    case eventPin, login, accountDeletion, plans, eventSetup, recovery, news
    public var id: String { rawValue }
}

/// Something that fills the whole screen: what a link opened, or 프레임 스튜디오.
public enum AppCover: Identifiable {
    case receive(ReceiveModel)
    case remote(RemoteModel)
    case relay(RelayPageModel)
    case gift(GiftOpenModel)
    case message(MessageOpenModel)
    case capsule(CapsuleModel)
    case sharedAlbum(SharedAlbumModel)
    case studio(any WorkModel)

    var model: AnyObject {
        switch self {
        case .receive(let m): m
        case .remote(let m): m
        case .relay(let m): m
        case .gift(let m): m
        case .message(let m): m
        case .capsule(let m): m
        case .sharedAlbum(let m): m
        case .studio(let m): m
        }
    }
    public var id: ObjectIdentifier { ObjectIdentifier(model) }
}
