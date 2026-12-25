import CryptoKit
import Foundation
import Security

/// Real AES-256-GCM Secrets Vault backed by a 256-bit master key stored in the macOS Keychain
/// (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). Never writes plaintext secrets to disk.
public final class SecretVault: @unchecked Sendable {
    public static let shared = SecretVault()

    private let service = "com.notchvault.clipboard.vault"
    private let account = "master-key-v1"
    private let inMemoryKey: SymmetricKey?
    private let lock = NSLock()
    private var cachedKey: SymmetricKey?

    public init(inMemoryKey: SymmetricKey? = nil) {
        self.inMemoryKey = inMemoryKey
    }

    public func seal(_ plaintext: String) -> String? {
        guard let key = loadOrCreateKey(),
              let data = plaintext.data(using: .utf8),
              let sealed = try? AES.GCM.seal(data, using: key),
              let combined = sealed.combined else {
            return nil
        }
        return combined.base64EncodedString()
    }

    public func open(_ sealedBase64: String) -> String? {
        guard let key = loadOrCreateKey(),
              let combined = Data(base64Encoded: sealedBase64),
              let box = try? AES.GCM.SealedBox(combined: combined),
              let decrypted = try? AES.GCM.open(box, using: key),
              let text = String(data: decrypted, encoding: .utf8) else {
            return nil
        }
        return text
    }

    /// Produces a safe shoulder-surfing-resistant masked preview (e.g. `sk-••••••••••cdef`).
    public static func mask(_ secret: String) -> String {
        let trimmed = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 8 else {
            return String(repeating: "•", count: max(8, trimmed.count))
        }
        let prefix = String(trimmed.prefix(3))
        let suffix = String(trimmed.suffix(4))
        let maskLen = min(12, max(6, trimmed.count - 7))
        return prefix + String(repeating: "•", count: maskLen) + suffix
    }

    private func loadOrCreateKey() -> SymmetricKey? {
        lock.lock()
        defer { lock.unlock() }

        if let inMemoryKey { return inMemoryKey }
        if let cachedKey { return cachedKey }

        if let existing = readKeyFromKeychain() {
            cachedKey = existing
            return existing
        }

        let fresh = SymmetricKey(size: .bits256)
        saveKeyToKeychain(fresh)
        cachedKey = fresh
        return fresh
    }

    private func readKeyFromKeychain() -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data, data.count == 32 else {
            return nil
        }
        return SymmetricKey(data: data)
    }

    private func saveKeyToKeychain(_ key: SymmetricKey) {
        let keyData = key.withUnsafeBytes { Data($0) }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }
}
