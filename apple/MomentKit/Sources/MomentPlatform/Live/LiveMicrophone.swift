#if canImport(AVFoundation)
import AVFoundation
import MomentFeatures

/// The permission for the microphone and the app's audio session while it listens.
@MainActor enum Microphone {
    static func isAllowed() async -> Bool { await allowed(.audio) }
    static func allowed(_ media: AVMediaType) async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: media) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: media)
        default: false
        }
    }
    /// `isTalk`: echo and noise removal for a message. Otherwise the app's own sounds go on while it listens.
    static func open(isTalk: Bool) throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        let options: AVAudioSession.CategoryOptions = isTalk ? [.defaultToSpeaker] : [.defaultToSpeaker, .mixWithOthers]
        try session.setCategory(.playAndRecord, mode: isTalk ? .voiceChat : .default, options: options)
        try session.setActive(true)
        #endif
    }
    /// Back to the session of the short sounds; other apps' music may go on.
    static func close() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.ambient, mode: .default, options: .mixWithOthers)
        #endif
    }
}
#endif
