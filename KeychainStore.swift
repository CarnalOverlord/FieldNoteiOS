import Foundation
import Security

enum KeychainStore {
    private static let service = "co.za.drkflm.fieldnote"
    private static let account = "access-token"

    private static let lock = NSLock()

    static func read() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return readUnlocked()
    }

    private static func readUnlocked() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ token: String) throws {
        lock.lock()
        defer { lock.unlock() }
        try saveUnlocked(token)
    }

    static func replace(_ token: String, ifMatching previousToken: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard readUnlocked() == previousToken else {
            throw APIError(message: "Your session changed. Please try again.")
        }
        try saveUnlocked(token)
    }

    private static func saveUnlocked(_ token: String) throws {
        let data = Data(token.utf8)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        let attributes: [String: Any] = [kSecValueData as String: data,
                                         kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var create = query
            attributes.forEach { create[$0.key] = $0.value }
            let added = SecItemAdd(create as CFDictionary, nil)
            guard added == errSecSuccess else { throw APIError(message: "Could not securely save your session.") }
        } else if status != errSecSuccess {
            throw APIError(message: "Could not securely save your session.")
        }
    }

    static func clear() {
        lock.lock()
        defer { lock.unlock() }
        clearUnlocked()
    }

    static func clear(ifMatching token: String?) {
        lock.lock()
        defer { lock.unlock() }
        guard let token, readUnlocked() == token else { return }
        clearUnlocked()
    }

    private static func clearUnlocked() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
    }
}
