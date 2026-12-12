import Testing
import Foundation
@testable import HoerbarKit

// MARK: - Mock TokenStore

actor MockTokenStore: TokenStore {
    var stored: StoredCredentials?
    func save(serverURL: URL, accessToken: String, refreshToken: String?) async throws {
        stored = StoredCredentials(serverURL: serverURL, accessToken: accessToken, refreshToken: refreshToken)
    }
    func load() async throws -> StoredCredentials? { stored }
    func delete() async throws { stored = nil }
}

// MARK: - Mock ABSClient

actor MockABSClient: ABSClient {
    var statusToReturn: ServerStatus?
    var loginResult: Result<LoginResponse, Error>?
    var meResult: Result<ABSUser, Error>?
    var setTokensCalledWith: (access: String, refresh: String?)?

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
    func setTokens(access: String, refresh: String?) async {
        setTokensCalledWith = (access, refresh)
    }
    func setTokenRotationHandler(_ handler: (@Sendable (String, String?) async -> Void)?) async {}
    func finishOIDCLogin(flow: OIDCFlow, redirect: URL) async throws -> LoginResponse {
        throw ABSError.serverError(message: "n/a")
    }
    func searchLibrary(libraryId: String, query: String, limit: Int) async throws -> ABSSearchResults {
        ABSSearchResults()
    }
    func getSeries(libraryId: String, limit: Int) async throws -> ABSSeriesPage { ABSSeriesPage() }
    func getAuthors(libraryId: String, limit: Int) async throws -> ABSAuthorPage { ABSAuthorPage() }
    func accessTokenSnapshot() async -> String? { nil }
    func getLibraries() async throws -> [ABSLibrary] { [] }
    func getPersonalizedShelves(libraryId: String) async throws -> [ABSShelf] { [] }
    func getLibraryItems(libraryId: String, limit: Int) async throws -> ABSLibraryItemsPage {
        ABSLibraryItemsPage(results: [], total: 0, limit: limit, page: 0)
    }
    func getItem(id: String) async throws -> ABSItem { throw ABSError.serverError(message: "n/a") }
    func startPlayback(itemId: String) async throws -> ABSPlaybackSession { throw ABSError.serverError(message: "n/a") }
    func startPlaybackDirect(itemId: String) async throws -> ABSPlaybackSession { throw ABSError.serverError(message: "n/a") }
    func syncSession(sessionId: String, currentTime: Double, timeListened: Double, duration: Double) async throws {}
    func closeSession(sessionId: String, currentTime: Double, timeListened: Double) async throws {}
    func getProgress(itemId: String) async throws -> ABSMediaProgress? { nil }
    func getEpisodeProgress(itemId: String, episodeId: String) async throws -> ABSMediaProgress? { nil }
    func updateProgress(itemId: String, episodeId: String?, isFinished: Bool?, currentTime: Double?) async throws {}
    func startPlaybackDirect(itemId: String, episodeId: String?) async throws -> ABSPlaybackSession { throw ABSError.serverError(message: "n/a") }
    func refreshTokens() async throws -> TokenPair { throw ABSError.notAuthenticated }
}

// MARK: - AuthManager tests

@MainActor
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
    @Test func saveLoadDeleteRoundtrip() async throws {
        let store = KeychainTokenStore()
        try? await store.delete()
        let url = URL(string: "https://test.example.com")!
        try await store.save(serverURL: url, accessToken: "access-123", refreshToken: "refresh-456")
        let loaded = try await store.load()
        #expect(loaded?.serverURL == url)
        #expect(loaded?.accessToken == "access-123")
        #expect(loaded?.refreshToken == "refresh-456")
        try await store.delete()
        #expect(try await store.load() == nil)
    }
}
#endif
