import Foundation
import MomentEngine

/// The frame a person used last, one for each edition, so that 일반 and 생일 open the way they were left.
public struct FrameMemory: Sendable {
    private let store: any KeyValueStore
    public init(store: any KeyValueStore) { self.store = store }
    private static func key(_ edition: String) -> String { "momentcut:cfg:" + edition }

    public func save(_ frame: FrameConfig, edition: String) { store.store(frame, Self.key(edition)) }

    /// The frame of an edition; the first time the edition's own first frame. Choices that no longer exist are replaced (`loadCfg`), and the
    /// default title and line are in the language of the app.
    public func frame(_ edition: String) -> FrameConfig {
        let data = store.data(Self.key(edition))
        guard var frame = loadCfg(edition, data) else { return cfgFromPreset(MomentEngine.edition(edition).first, edition) }
        // The background of an own frame ("studio") is in no list, so `loadCfg` would throw it away.
        if let kept = data.flatMap({ try? JSONDecoder().decode(FrameConfig.self, from: $0) }), kept.bg == "studio", kept.bgFx != nil { frame.bg = "studio" }
        relangDefaults(&frame, edition)
        return frame
    }
    /// Pictures of own frames that are still needed here (`FrameStore.picturesInUse`).
    public var pictures: Set<String> {
        Set(EDS.flatMap { store.value(FrameConfig.self, Self.key($0))?.pictureIDs ?? [] })
    }
}
