import Foundation
import HoerbarKit

// MARK: - TestConfig

struct TestConfig: Codable {
    let serverURL: String
    let username: String
    let password: String
}

// MARK: - API Probe

/// CLI helper that reads TestConfig.local.json (or falls back to the public demo server)
/// and calls ABS endpoints to verify the API surface.
/// Run with: swift run api-probe
@main
struct APIProbe {
    static let publicDemo = TestConfig(
        serverURL: "https://audiobooks.dev",
        username: "demo",
        password: "demo"
    )

    static func main() async throws {
        let configPath = "TestConfig.local.json"
        let config: TestConfig
        if FileManager.default.fileExists(atPath: configPath) {
            let data = try Data(contentsOf: URL(fileURLWithPath: configPath))
            config = try JSONDecoder().decode(TestConfig.self, from: data)
            print("Using config from \(configPath)")
        } else {
            config = publicDemo
            print("No \(configPath) found — using public demo server \(config.serverURL) (demo/demo)")
        }

        guard let serverURL = URL(string: config.serverURL) else {
            FileHandle.standardError.write("Error: invalid serverURL in config\n".data(using: .utf8)!)
            exit(1)
        }

        let client = ABSClientImpl(serverURL: serverURL)

        print("\n== GET /status (typed) ==")
        do {
            let status = try await client.getServerStatus()
            print("serverVersion: \(status.serverVersion), isInit: \(status.isInit), authMethods: \(status.authMethods)")
        } catch {
            print("FAILED: \(error)")
        }

        print("\n== POST /login (typed) ==")
        do {
            let login = try await client.login(username: config.username, password: config.password)
            print("user: \(login.user.username), type: \(login.user.type)")
            print("has accessToken: \(login.user.accessToken != nil), has refreshToken: \(login.user.refreshToken != nil)")
        } catch {
            print("FAILED: \(error)")
        }
    }
}
