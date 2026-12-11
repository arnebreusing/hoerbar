import Foundation

/// Concrete `ABSClient` backed by `URLSession`.
public actor ABSClientImpl: ABSClient {
    public let serverURL: URL

    private let session: URLSession
    private var accessToken: String?
    private var refreshToken: String?

    public init(serverURL: URL, session: URLSession = .shared) {
        self.serverURL = serverURL
        self.session = session
    }

    public func getServerStatus() async throws -> ServerStatus {
        let url = serverURL.appendingPathComponent("status")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else {
            throw ABSError.networkError(underlying: "No HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw ABSError.httpError(statusCode: http.statusCode, message: nil)
        }
        do {
            return try JSONDecoder().decode(ServerStatus.self, from: data)
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func login(username: String, password: String) async throws -> LoginResponse {
        let url = serverURL.appendingPathComponent("login")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = ["username": username, "password": password]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ABSError.networkError(underlying: "No HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 {
                throw ABSError.authenticationFailed
            }
            throw ABSError.httpError(statusCode: http.statusCode, message: nil)
        }
        do {
            let loginResponse = try JSONDecoder().decode(LoginResponse.self, from: data)
            self.accessToken = loginResponse.user.accessToken
            self.refreshToken = loginResponse.user.refreshToken
            return loginResponse
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }
}
