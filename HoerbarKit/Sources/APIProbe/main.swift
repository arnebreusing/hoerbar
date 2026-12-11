import Foundation
import HoerbarKit

// MARK: - TestConfig

struct TestConfig: Codable {
    let serverURL: String
    let username: String
    let password: String
}

// MARK: - API Probe

/// CLI helper that reads TestConfig.local.json and calls ABS endpoints
/// to verify the API surface. Run with: swift run api-probe
@main
struct APIProbe {
    static func main() async throws {
        let configPath = "TestConfig.local.json"
        guard FileManager.default.fileExists(atPath: configPath) else {
            FileHandle.standardError.write("Error: \(configPath) not found. Create it with serverURL, username, password.\n".data(using: .utf8)!)
            exit(1)
        }

        let data = try Data(contentsOf: URL(fileURLWithPath: configPath))
        let config = try JSONDecoder().decode(TestConfig.self, from: data)

        guard let serverURL = URL(string: config.serverURL) else {
            FileHandle.standardError.write("Error: invalid serverURL in config\n".data(using: .utf8)!)
            exit(1)
        }

        let client = ABSClientImpl(serverURL: serverURL)

        print("== GET /status ==")
        do {
            let status = try await client.getServerStatus()
            print("version: \(status.version), isInit: \(status.isInit), mediaType: \(status.mediaType ?? "n/a")")
        } catch {
            print("FAILED: \(error)")
        }

        print("\n== POST /login ==")
        do {
            let login = try await client.login(username: config.username, password: config.password)
            print("user: \(login.user.username), type: \(login.user.type)")
            print("has accessToken: \(login.accessToken != nil), has refreshToken: \(login.refreshToken != nil)")
        } catch {
            print("FAILED: \(error)")
        }
    }
}
