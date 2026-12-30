import Foundation

/// The relays this device knows and the last used nickname. Same form as the website keeps them (`momentcut:relay:v1`).
public struct RelayMemory: Codable, Equatable, Sendable {
    public struct Known: Codable, Equatable, Sendable, Identifiable {
        public var id: String
        public var title: String
        public var host: Bool
        /// Milliseconds since 1970.
        public var ts: Double
    }
    public var name = ""
    /// Newest first.
    public var known: [Known] = []
    static let key = "momentcut:relay:v1", most = 30
    public init() {}

    public static func load(_ store: any KeyValueStore) -> RelayMemory { store.value(RelayMemory.self, key) ?? RelayMemory() }
    public func save(_ store: any KeyValueStore) { store.store(self, Self.key) }

    public mutating func remember(_ id: String, title: String, host: Bool, at now: Date) {
        let ts = (now.timeIntervalSince1970 * 1000).rounded()
        if let i = known.firstIndex(where: { $0.id == id }) {
            if !title.isEmpty { known[i].title = title }
            known[i].host = known[i].host || host
            known[i].ts = ts
        } else {
            known.insert(Known(id: id, title: title, host: host, ts: ts), at: 0)
            known = Array(known.prefix(Self.most))
        }
    }
    public mutating func forget(_ id: String) { known.removeAll { $0.id == id } }
}
