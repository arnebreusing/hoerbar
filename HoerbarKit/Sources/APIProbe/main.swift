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

        let session = URLSession.shared

        // GET /status — print raw JSON
        print("\n== GET /status (raw) ==")
        do {
            let url = serverURL.appendingPathComponent("status")
            let (data, response) = try await session.data(from: url)
            if let http = response as? HTTPURLResponse { print("HTTP \(http.statusCode)") }
            if let json = try? JSONSerialization.jsonObject(with: data),
               let pretty = try? JSONSerialization.data(withJSONObject: json, options: .prettyPrinted),
               let str = String(data: pretty, encoding: .utf8) {
                print(str)
            } else {
                print(String(data: data, encoding: .utf8) ?? "<binary>")
            }
        } catch {
            print("FAILED: \(error)")
        }

        // POST /login — print raw JSON
        print("\n== POST /login (raw) ==")
        do {
            let url = serverURL.appendingPathComponent("login")
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["username": config.username, "password": config.password])
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse { print("HTTP \(http.statusCode)") }
            if let json = try? JSONSerialization.jsonObject(with: data),
               let pretty = try? JSONSerialization.data(withJSONObject: json, options: .prettyPrinted),
               let str = String(data: pretty, encoding: .utf8) {
                // Truncate tokens for safe logging
                print(str.replacingOccurrences(of: #"(eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)"#, with: "<JWT>", options: .regularExpression))
            } else {
                print(String(data: data, encoding: .utf8) ?? "<binary>")
            }
        } catch {
            print("FAILED: \(error)")
        }
    }
}
