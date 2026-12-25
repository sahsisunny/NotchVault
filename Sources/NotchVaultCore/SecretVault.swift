import CryptoKit
import Foundation
import Security

public enum SecretVaultError: Error, Equatable, Sendable {
    case keychainAccessFailed(OSStatus)
    case invalidCiphertext
    case decryptionFailed
}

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
        guard case .success(let key) = loadOrCreateKey(),
              let data = plaintext.data(using: .utf8),
              let sealed = try? AES.GCM.seal(data, using: key),
              let combined = sealed.combined else {
            return nil
        }
        return combined.base64EncodedString()
    }

    public func open(_ sealedBase64: String) -> String? {
        if case .success(let plaintext) = openResult(sealedBase64) {
            return plaintext
        }
        return nil
    }

    public func openResult(_ sealedBase64: String) -> Result<String, SecretVaultError> {
        let keyResult = loadOrCreateKey()
        guard case .success(let key) = keyResult else {
            if case .failure(let err) = keyResult { return .failure(err) }
            return .failure(.decryptionFailed)
        }
        guard let combined = Data(base64Encoded: sealedBase64),
              let box = try? AES.GCM.SealedBox(combined: combined) else {
            return .failure(.invalidCiphertext)
        }
        guard let decrypted = try? AES.GCM.open(box, using: key),
              let text = String(data: decrypted, encoding: .utf8) else {
            return .failure(.decryptionFailed)
        }
        return .success(text)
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

    /// Clears the cached key and deletes the Keychain master key so a Factory Reset
    /// leaves no previous encryption key behind.
    public func resetKey() {
        lock.lock()
        defer { lock.unlock() }
        cachedKey = nil
        guard inMemoryKey == nil else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    private func loadOrCreateKey() -> Result<SymmetricKey, SecretVaultError> {
        lock.lock()
        defer { lock.unlock() }

        if let inMemoryKey { return .success(inMemoryKey) }
        if let cachedKey { return .success(cachedKey) }

        let (existing, status) = readKeyFromKeychain()
        if let existing {
            cachedKey = existing
            return .success(existing)
        }

        // CRITICAL: Only generate a new master key when no item exists in Keychain.
        // Never overwrite an existing key on transient lock or ACL/auth errors (e.g. after re-signing).
        guard status == errSecItemNotFound else {
            return .failure(.keychainAccessFailed(status))
        }

        let fresh = SymmetricKey(size: .bits256)
        let saveStatus = saveKeyToKeychain(fresh)
        guard saveStatus == errSecSuccess else {
            return .failure(.keychainAccessFailed(saveStatus))
        }
        cachedKey = fresh
        return .success(fresh)
    }

    private func readKeyFromKeychain() -> (SymmetricKey?, OSStatus) {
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
            return (nil, status)
        }
        return (SymmetricKey(data: data), status)
    }

    @discardableResult
    private func saveKeyToKeychain(_ key: SymmetricKey) -> OSStatus {
        let keyData = key.withUnsafeBytes { Data($0) }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrLabel as String: "NotchVault Vault Master Key",
            kSecAttrSynchronizable as String: false,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        SecItemDelete(query as CFDictionary)
        return SecItemAdd(query as CFDictionary, nil)
    }
}
