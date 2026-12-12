import Foundation
import Security

/// Storage for auth tokens. Production impl uses the macOS Keychain; tests use an in-memory mock.
public protocol TokenStore: Sendable {
    func save(serverURL: URL, accessToken: String, refreshToken: String?) async throws
    func load() async throws -> StoredCredentials?
    func delete() async throws
}

public struct StoredCredentials: Sendable, Equatable {
    public let serverURL: URL
    public let accessToken: String
    public let refreshToken: String?
}

/// Keychain-backed `TokenStore`. Stores one credential set under a fixed service name.
/// Keychain APIs are thread-safe; a lock guards nothing mutable here, so a plain
/// Sendable class suffices (avoids actor-conformance isolation issues in Swift 6).
public final class KeychainTokenStore: TokenStore, @unchecked Sendable {
    private static let service = "com.arnebreusing.hoerbar.tokens"

    public init() {}

    public func save(serverURL: URL, accessToken: String, refreshToken: String?) async throws {
        let account = "abs-session"
        let data = try JSONEncoder().encode(CredentialPayload(
            serverURL: serverURL.absoluteString,
            accessToken: accessToken,
            refreshToken: refreshToken
        ))

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)

        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw ABSError.serverError(message: "Keychain write failed (OSStatus \(status))")
        }
    }

    public func load() async throws -> StoredCredentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: "abs-session",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status != errSecItemNotFound else { return nil }
        guard status == errSecSuccess, let data = result as? Data else {
            throw ABSError.serverError(message: "Keychain read failed (OSStatus \(status))")
        }
        let payload = try JSONDecoder().decode(CredentialPayload.self, from: data)
        guard let url = URL(string: payload.serverURL) else { return nil }
        return StoredCredentials(
            serverURL: url,
            accessToken: payload.accessToken,
            refreshToken: payload.refreshToken
        )
    }

    public func delete() async throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: "abs-session"
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw ABSError.serverError(message: "Keychain delete failed (OSStatus \(status))")
        }
    }

    private struct CredentialPayload: Codable, Sendable {
        let serverURL: String
        let accessToken: String
        let refreshToken: String?
    }
}
