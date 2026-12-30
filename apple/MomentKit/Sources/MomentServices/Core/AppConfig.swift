import Foundation

/// Fixed values of the app. Only public ones: a Firebase web key identifies the project, it is not a secret.
/// The web app keeps the same values in js/config.js and js/backend-config.js.
public enum AppConfig {
    public static let firebaseKey = "AIzaSyBKC5DSprbo_emTEYU-cz2IEewFc9bwSC0"
    public static let apiBase = URL(string: "https://moment-cut-api.spencerkim1235.workers.dev")!
    public static let website = URL(string: "https://shrlak.github.io/momentcut/")!
    public static let callbackScheme = "momentcut"
    public static let callbackURL = "momentcut://auth/callback"
    public static let loginProviders: [LoginProvider] = [.google, .kakao]
    public static let requestTimeout: TimeInterval = 12
    /// For photos and recordings on a slow connection.
    public static let uploadTimeout: TimeInterval = 60

    /// Share of the frames and stickers that are free, rounded up.
    public static let freeShare = 0.5
    public static let freeWatermark = true
    public static let passDays = 7
    public static let moneyName = "Moments"
    public static let marketPrices = [0, 1]
    public static let inviteMoments = 5
    public static let inviteFriends = 5
    /// Buying Moments is hidden for now.
    public static let topUpVisible = false

    public static let maxGalleryPhotos = 600
    public static let maxSavedFrames = 20

    public static func page(_ name: String) -> URL { URL(string: name, relativeTo: website)!.absoluteURL }
}

public enum LoginProvider: String, Codable, Sendable, CaseIterable { case google, kakao, apple }
