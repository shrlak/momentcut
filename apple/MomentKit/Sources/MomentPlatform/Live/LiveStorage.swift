#if canImport(Security) && canImport(Network)
import Foundation
import MomentFeatures
import MomentServices
import Network
import Security

/// Login data in the keychain. It stays on this device.
public final class Keychain: SecretStore, @unchecked Sendable {
    public init() {}
    private func query(_ key: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.shrlak.momentcut", kSecAttrAccount: key]
    }
    public func secret(_ key: String) -> Data? {
        var found: CFTypeRef?
        let wanted = query(key).merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        return SecItemCopyMatching(wanted as CFDictionary, &found) == errSecSuccess ? found as? Data : nil
    }
    public func setSecret(_ data: Data?, for key: String) {
        guard let data else { SecItemDelete(query(key) as CFDictionary); return }
        let values: [CFString: Any] = [kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        if SecItemUpdate(query(key) as CFDictionary, values as CFDictionary) == errSecItemNotFound {
            SecItemAdd(query(key).merging(values) { $1 } as CFDictionary, nil)
        }
    }
    public func removeSecrets() {
        var all: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.shrlak.momentcut"]
        #if os(macOS)
        // Without this the file-based keychain of the Mac deletes only the first entry.
        all[kSecMatchLimit] = kSecMatchLimitAll
        #endif
        SecItemDelete(all as CFDictionary)
    }
}

@MainActor public final class LiveConnection: ConnectionDevice {
    public private(set) var isOnline = true
    public var onChange: (() -> Void)?
    private let monitor = NWPathMonitor()
    public init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status != .unsatisfied
            Task { @MainActor in
                guard let self, self.isOnline != online else { return }
                self.isOnline = online; self.onChange?()
            }
        }
        monitor.start(queue: .global(qos: .utility))
    }
}
#endif
