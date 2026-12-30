import Foundation

/// Small values that survive a restart (UserDefaults in the app, memory in tests).
public protocol KeyValueStore: AnyObject, Sendable {
    func data(_ key: String) -> Data?
    func set(_ data: Data?, for key: String)
}
extension KeyValueStore {
    public func value<T: Decodable>(_ type: T.Type = T.self, _ key: String) -> T? { data(key).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    public func store<T: Encodable>(_ value: T?, _ key: String) { set(value.flatMap { try? JSONEncoder().encode($0) }, for: key) }
}

/// Login tokens (Keychain in the app).
public protocol SecretStore: AnyObject, Sendable {
    func secret(_ key: String) -> Data?
    func setSecret(_ data: Data?, for key: String)
    func removeSecrets()
}
extension SecretStore {
    /// The keychain keeps its entries when the app is deleted, `store` does not. So the first start after an installation removes the login
    /// that an earlier copy of the app has left: who deletes the app has deleted everything on the device.
    public func forgetEarlierInstallation(_ store: any KeyValueStore) {
        let key = "momentcut:installed"
        guard store.data(key) == nil else { return }
        removeSecrets(); store.set(Data([1]), for: key)
    }
}

public final class MemoryStore: KeyValueStore, SecretStore, @unchecked Sendable {
    private var values: [String: Data] = [:]
    private let lock = NSLock()
    public init() {}
    public func data(_ key: String) -> Data? { lock.withLock { values[key] } }
    public func set(_ data: Data?, for key: String) { lock.withLock { values[key] = data } }
    public func secret(_ key: String) -> Data? { data(key) }
    public func setSecret(_ data: Data?, for key: String) { set(data, for: key) }
    public func removeSecrets() { lock.withLock { values = [:] } }
}

public final class DefaultsStore: KeyValueStore, @unchecked Sendable {
    private let defaults: UserDefaults
    public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func data(_ key: String) -> Data? { defaults.data(forKey: key) }
    public func set(_ data: Data?, for key: String) { if let data { defaults.set(data, forKey: key) } else { defaults.removeObject(forKey: key) } }
}

/// Files of the app (photos, clips, frame pictures) inside one folder, addressed by a relative name such as "gallery/abc.jpg".
public final class FileStore: Sendable {
    public let root: URL
    public init(root: URL) { self.root = root }
    public func url(_ name: String) -> URL { root.appendingPathComponent(name) }
    public func read(_ name: String) -> Data? { try? Data(contentsOf: url(name)) }
    public func exists(_ name: String) -> Bool { FileManager.default.fileExists(atPath: url(name).path) }
    public func write(_ data: Data, _ name: String) throws {
        let target = url(name)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: target, options: .atomic)
    }
    public func remove(_ name: String) { try? FileManager.default.removeItem(at: url(name)) }
    public func names(in folder: String) -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: url(folder).path)) ?? []).sorted() }
    /// Bytes used by a folder and everything in it.
    public func size(of folder: String = "") -> Int {
        let base = folder.isEmpty ? root : url(folder)
        guard let walker = FileManager.default.enumerator(at: base, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        return walker.reduce(0) { $0 + ((($1 as? URL).flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }) ?? 0) }
    }
}
