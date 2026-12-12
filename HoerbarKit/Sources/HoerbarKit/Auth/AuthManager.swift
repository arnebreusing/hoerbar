import Foundation

/// Authentication state machine for the app.
@MainActor
@Observable
public final class AuthManager {
    public enum State: Equatable {
        case idle
        case checkingServer
        case serverFound(ServerStatus, serverURL: URL)
        case loggingIn
        case loggedIn(user: ABSUser, serverURL: URL)
        case failure(String)
    }

    public private(set) var state: State = .idle

    /// Factory so tests can inject a mock client per server URL.
    private let clientFactory: (URL) -> any ABSClient
    private let tokenStore: TokenStore
    private var client: any ABSClient
    private(set) var currentServerURL: URL

    public var serverURL: URL { currentServerURL }

    public init(
        clientFactory: @escaping (URL) -> any ABSClient = { ABSClientImpl(serverURL: $0) },
        tokenStore: TokenStore = KeychainTokenStore(),
        initialServerURL: URL = URL(string: "https://audiobooks.dev")!
    ) {
        self.clientFactory = clientFactory
        self.tokenStore = tokenStore
        self.currentServerURL = initialServerURL
        self.client = clientFactory(initialServerURL)
    }

    /// Normalize a user-entered server URL and check `/status`.
    public func checkServer(_ input: String) async {
        state = .checkingServer
        var trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.contains("://") { trimmed = "https://" + trimmed }
        guard var components = URLComponents(string: trimmed), let host = components.host else {
            state = .failure("Invalid URL.")
            return
        }
        if components.scheme == nil { components.scheme = "https" }
        guard let url = components.url else {
            state = .failure("Invalid URL.")
            return
        }
        let newClient = clientFactory(url)
        do {
            let status = try await newClient.getServerStatus()
            await useClient(newClient, url: url)
            state = .serverFound(status, serverURL: url)
        } catch {
            state = .failure(error.localizedDescription)
        }
    }

    /// Password login against the currently selected server.
    public func login(username: String, password: String) async {
        state = .loggingIn
        do {
            let response = try await client.login(username: username, password: password)
            await persistTokens(access: response.user.accessToken ?? "", refresh: response.user.refreshToken)
            state = .loggedIn(user: response.user, serverURL: currentServerURL)
        } catch {
            state = .failure(error.localizedDescription)
        }
    }

    /// Complete an OIDC login after the web session redirected to `hoerbar://oauth`.
    public func finishOIDCLogin(flow: OIDCFlow, redirect: URL) async {
        state = .loggingIn
        do {
            let response = try await client.finishOIDCLogin(flow: flow, redirect: redirect)
            await persistTokens(access: response.user.accessToken ?? "", refresh: response.user.refreshToken)
            state = .loggedIn(user: response.user, serverURL: currentServerURL)
        } catch {
            state = .failure(error.localizedDescription)
        }
    }

    /// Restore a saved session from the token store (called on app launch).
    public func restoreSession() async {
        guard let creds = try? await tokenStore.load() else {
            state = .idle
            return
        }
        let newClient = clientFactory(creds.serverURL)
        await newClient.setTokens(access: creds.accessToken, refresh: creds.refreshToken)
        do {
            let me = try await newClient.getMe()
            await useClient(newClient, url: creds.serverURL)
            state = .loggedIn(user: me, serverURL: creds.serverURL)
        } catch {
            try? await tokenStore.delete()
            state = .idle
        }
    }

    public func logout() async {
        try? await tokenStore.delete()
        state = .idle
    }

    // MARK: - Services

    /// Library browsing manager bound to the current client.
    public func makeLibraryManager() -> LibraryManager {
        LibraryManager(client: client)
    }

    /// Cover image loader that uses the current access token.
    public func makeCoverLoader() -> CoverLoader {
        CoverLoader(tokenProvider: { [client] in await client.accessTokenSnapshot() })
    }

    /// Item detail fetcher bound to the current client.
    public func getItem(id: String) async throws -> ABSItem {
        try await client.getItem(id: id)
    }

    /// Current user incl. all media progress (one request instead of one per episode).
    public func getMe() async throws -> ABSUser {
        try await client.getMe()
    }

    /// Saved progress for an item (nil on 404).
    public func getProgress(itemId: String) async throws -> ABSMediaProgress? {
        try await client.getProgress(itemId: itemId)
    }

    /// Episode progress for a podcast episode (nil on 404).
    public func getEpisodeProgress(itemId: String, episodeId: String) async throws -> ABSMediaProgress? {
        try await client.getEpisodeProgress(itemId: itemId, episodeId: episodeId)
    }

    /// Mark an episode played/unplayed.
    public func setEpisodeFinished(itemId: String, episodeId: String, finished: Bool) async throws {
        try await client.updateProgress(itemId: itemId, episodeId: episodeId, isFinished: finished, currentTime: nil)
    }

    /// Playback engine bound to the current client/server.
    public func makePlaybackEngine() -> PlaybackEngine {
        PlaybackEngine(client: client, serverURL: currentServerURL)
    }

    // MARK: - Private

    private func useClient(_ newClient: any ABSClient, url: URL) async {
        client = newClient
        currentServerURL = url
        let store = tokenStore
        await newClient.setTokenRotationHandler { access, refresh in
            try? await store.save(serverURL: url, accessToken: access, refreshToken: refresh)
        }
    }

    private func persistTokens(access: String, refresh: String?) async {
        try? await tokenStore.save(serverURL: currentServerURL, accessToken: access, refreshToken: refresh)
    }
}
