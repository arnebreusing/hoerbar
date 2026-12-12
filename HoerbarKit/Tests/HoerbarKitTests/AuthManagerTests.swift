import Testing
import Foundation
@testable import HoerbarKit

// MARK: - Mock TokenStore

actor MockTokenStore: TokenStore {
    var stored: StoredCredentials?
    func save(serverURL: URL, accessToken: String, refreshToken: String?) throws {
        stored = StoredCredentials(serverURL: serverURL, accessToken: accessToken, refreshToken: refreshToken)
    }
    func load() throws -> StoredCredentials? { stored }
    func delete() throws { stored = nil }
}

// MARK: - Mock ABSClient

actor MockABSClient: ABSClient {
    let serverURL: URL
    var statusToReturn: ServerStatus?
    var loginResult: Result<LoginResponse, Error>?
    var meResult: Result<ABSUser, Error>?
    var setTokensCalledWith: (access: String, refresh: String?)?

    init(serverURL: URL) { self.serverURL = serverURL }

    func getServerStatus() async throws -> ServerStatus {
        guard let s = statusToReturn else { throw ABSError.serverError(message: "no status") }
        return s
    }
    func login(username: String, password: String) async throws -> LoginResponse {
        guard let r = loginResult else { throw ABSError.serverError(message: "no login") }
        return try r.get()
    }
    func getMe() async throws -> ABSUser {
        guard let r = meResult else { throw ABSError.notAuthenticated }
        return try r.get()
    }
    func setTokens(access: String, refresh: String?) {
        setTokensCalledWith = (access, refresh)
    }
    func getLibraries() async throws -> [ABSLibrary] { [] }
    func getPersonalizedShelves(libraryId: String) async throws -> [ABSShelf] { [] }
    func getLibraryItems(libraryId: String, limit: Int) async throws -> ABSLibraryItemsPage {
        ABSLibraryItemsPage(results: [], total: 0, limit: limit, page: 0)
    }
    func getItem(id: String) async throws -> ABSItem { throw ABSError.serverError(message: "n/a") }
    func startPlayback(itemId: String) async throws -> ABSPlaybackSession { throw ABSError.serverError(message: "n/a") }
    func refreshTokens() async throws -> TokenPair { throw ABSError.notAuthenticated }
}

// MARK: - AuthManager tests

struct AuthManagerTests {
    private func makeManager(
        client: MockABSClient,
        store: MockTokenStore
    ) -> AuthManager {
        AuthManager(
            clientFactory: { _ in client },
            tokenStore: store
        )
    }

    @Test func initialStateIsIdle() {
        let manager = AuthManager(tokenStore: MockTokenStore())
        #expect(manager.state == .idle)
    }

    @Test func checkServerNormalizesURL() async throws {
        // Use real ABSClientImpl against the public demo server.
        let manager = AuthManager(tokenStore: MockTokenStore())
        await manager.checkServer("audiobooks.dev")
        if case .serverFound(let status, let url) = manager.state {
            #expect(url.scheme == "https")
            #expect(url.host == "audiobooks.dev")
            #expect(status.serverVersion.isEmpty == false)
        } else {
            Issue.record("Expected .serverFound, got \(manager.state)")
        }
    }

    @Test func checkServerInvalidURL() async {
        let manager = AuthManager(tokenStore: MockTokenStore())
        await manager.checkServer("not a url at all :::")
        if case .failure = manager.state {
            // ok
        } else {
            Issue.record("Expected .failure, got \(manager.state)")
        }
    }

    @Test func restoreSessionWithoutStoredCredsStaysIdle() async {
        let store = MockTokenStore()
        let manager = AuthManager(tokenStore: store)
        await manager.restoreSession()
        #expect(manager.state == .idle)
    }

    @Test func logoutClearsStateAndStore() async throws {
        let store = MockTokenStore()
        try await store.save(
            serverURL: URL(string: "https://example.com")!,
            accessToken: "a", refreshToken: "r"
        )
        let manager = AuthManager(tokenStore: store)
        await manager.logout()
        #expect(manager.state == .idle)
        #expect(await store.stored == nil)
    }
}

// MARK: - TokenStore roundtrip (Keychain, macOS only)

#if os(macOS)
struct KeychainTokenStoreTests {
    @Test func saveLoadDeleteRoundtrip() throws {
        let store = KeychainTokenStore()
        try? store.delete()
        let url = URL(string: "https://test.example.com")!
        try store.save(serverURL: url, accessToken: "access-123", refreshToken: "refresh-456")
        let loaded = try store.load()
        #expect(loaded?.serverURL == url)
        #expect(loaded?.accessToken == "access-123")
        #expect(loaded?.refreshToken == "refresh-456")
        try store.delete()
        #expect(try store.load() == nil)
    }
}
#endif
