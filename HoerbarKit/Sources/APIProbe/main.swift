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
            FileHandle.standardError.write("Error: invalid serverURL\n".data(using: .utf8)!)
            exit(1)
        }

        let client = ABSClientImpl(serverURL: serverURL)

        print("\n== GET /status ==")
        do {
            let s = try await client.getServerStatus()
            print("serverVersion: \(s.serverVersion), authMethods: \(s.authMethods)")
        } catch { print("FAILED: \(error)") }

        print("\n== POST /login ==")
        do {
            let login = try await client.login(username: config.username, password: config.password)
            print("user: \(login.user.username), type: \(login.user.type), hasToken: \(login.user.accessToken != nil)")
        } catch { print("FAILED: \(error)"); exit(1) }

        print("\n== GET /api/me ==")
        do {
            let me = try await client.getMe()
            print("id: \(me.id), username: \(me.username), type: \(me.type)")
        } catch { print("FAILED: \(error)") }

        print("\n== GET /api/libraries ==")
        var libraries: [ABSLibrary] = []
        do {
            libraries = try await client.getLibraries()
            for lib in libraries {
                print("  library: \(lib.name) (\(lib.mediaType)) id=\(lib.id)")
            }
        } catch { print("FAILED: \(error)") }

        guard let firstLib = libraries.first else {
            print("\nNo libraries found — skipping library-dependent probes.")
            return
        }

        print("\n== GET /api/libraries/\(firstLib.id)/personalized ==")
        do {
            let shelves = try await client.getPersonalizedShelves(libraryId: firstLib.id)
            for shelf in shelves {
                print("  shelf: \"\(shelf.label)\" type=\(shelf.type) entities=\(shelf.entities.count)")
                for e in shelf.entities.prefix(3) {
                    print("    - \(e.media?.metadata?.title ?? "?") (\(e.id))")
                }
            }
        } catch { print("FAILED: \(error)") }

        print("\n== GET /api/libraries/\(firstLib.id)/items?limit=5 ==")
        var firstItemId: String?
        do {
            let page = try await client.getLibraryItems(libraryId: firstLib.id, limit: 5)
            print("  total=\(page.total), page=\(page.page), limit=\(page.limit)")
            for item in page.results {
                print("    - \(item.media?.metadata?.title ?? "?") (\(item.id))")
                if firstItemId == nil { firstItemId = item.id }
            }
        } catch { print("FAILED: \(error)") }

        if let podcastLib = libraries.first(where: { $0.mediaType == "podcast" }) {
            print("\n== Podcasts library: \(podcastLib.name) (\(podcastLib.id)) ==")
            do {
                let page = try await client.getLibraryItems(libraryId: podcastLib.id, limit: 10)
                print("  podcasts: total=\(page.total)")
                for item in page.results.prefix(5) {
                    print("    - \(item.media?.metadata?.title ?? "?") (\(item.id))")
                }
                if let pod = page.results.first {
                    print("\n== GET /api/items/\(pod.id) (podcast detail) ==")
                    await rawProbe(serverURL: serverURL, token: await client.accessTokenSnapshot(), path: "api/items/\(pod.id)")
                    print("\n== GET /api/items/\(pod.id)/episodes?limit=3 ==")
                    await rawProbe(serverURL: serverURL, token: await client.accessTokenSnapshot(), path: "api/items/\(pod.id)/episodes?limit=3")
                }
            } catch { print("FAILED: \(error)") }
        }

        if let itemId = firstItemId {
            print("\n== GET /api/items/\(itemId)?expanded=1 ==")
            do {
                let item = try await client.getItem(id: itemId)
                let m = item.media
                print("  title: \(m?.metadata?.title ?? "?")")
                print("  author: \(m?.metadata?.authorName ?? "?")")
                print("  duration: \(m?.duration.map { String(format: "%.1f", $0) } ?? "?")")
                print("  chapters: \(m?.chapters?.count ?? 0), audioTracks: \(m?.audioTracks?.count ?? 0)")
            } catch {
                print("FAILED (typed): \(error)")
                await rawProbe(serverURL: serverURL, token: await client.accessTokenSnapshot(), path: "api/items/\(itemId)")
            }

            print("\n== POST /api/items/\(itemId)/play ==")
            do {
                let session = try await client.startPlayback(itemId: itemId)
                print("  sessionId: \(session.id)")
                print("  mediaType: \(session.mediaType ?? "?"), duration: \(session.duration.map { String(format: "%.1f", $0) } ?? "?")")
                print("  audioTracks: \(session.audioTracks.count), chapters: \(session.chapters?.count ?? 0)")
                for track in session.audioTracks.prefix(3) {
                    print("    track \(track.index): \(track.mimeType ?? "?") \(track.contentUrl) (\(String(format: "%.1f", track.duration))s)")
                }
            } catch {
                print("FAILED (typed): \(error)")
                await rawProbe(serverURL: serverURL, token: await client.accessTokenSnapshot(), path: "api/items/\(itemId)/play", method: "POST")
            }

            print("\n== POST /api/items/\(itemId)/play (direct play, JSON body) ==")
            await rawProbe(serverURL: serverURL, token: await client.accessTokenSnapshot(), path: "api/items/\(itemId)/play", method: "POST", body: ["forceDirectPlay": true, "mediaPlayer": "hoerbar"])
        }
        print("\n== GET /api/libraries/\(firstLib.id)/search?q=aesop ==")
        do {
            let results = try await client.searchLibrary(libraryId: firstLib.id, query: "aesop", limit: 5)
            print("  books: \(results.book.count ?? 0), series: \(results.series.count ?? 0), authors: \(results.author.count ?? 0)")
            for b in (results.book).prefix(3) {
                print("    book: \(b.media?.metadata?.title ?? "?")")
            }
            for s in (results.series).prefix(3) {
                print("    series: \(s.name)")
            }
        } catch {
            print("FAILED (typed): \(error)")
            if let ns = error as NSError? {
                print("  debug: \(ns.userInfo)")
            }
            await rawProbe(serverURL: serverURL, token: await client.accessTokenSnapshot(), path: "api/libraries/\(firstLib.id)/search?q=aesop&limit=5")
        }

        // Print top-level keys of the search response.
        do {
            var req = URLRequest(url: serverURL.appendingPathComponent("api/libraries/\(firstLib.id)/search").appending(queryItems: [URLQueryItem(name: "q", value: "aesop"), URLQueryItem(name: "limit", value: "5")]))
            if let token = await client.accessTokenSnapshot() {
                req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }
            let (data, _) = try await URLSession.shared.data(for: req)
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                for (k, v) in obj.sorted(by: { $0.key < $1.key }) {
                    let count = (v as? [Any])?.count ?? -1
                    print("  key=\(k) arrayCount=\(count)")
                }
            }
        } catch { print("key dump FAILED: \(error)") }

        print("\n== GET /api/search?q=aesop (global) ==")
        await rawProbe(serverURL: serverURL, token: await client.accessTokenSnapshot(), path: "api/search?q=aesop")

        print("\n== GET /api/libraries/\(firstLib.id)/series?limit=5 ==")
        do {
            let page = try await client.getSeries(libraryId: firstLib.id, limit: 5)
            print("  total=\(page.total)")
            for s in page.results { print("    series: \(s.name)") }
        } catch { print("FAILED: \(error)") }

        print("\n== GET /api/libraries/\(firstLib.id)/authors?limit=5 ==")
        do {
            let page = try await client.getAuthors(libraryId: firstLib.id, limit: 5)
            print("  total=\(page.total)")
            for a in page.results { print("    author: \(a.name)") }
        } catch { print("FAILED: \(error)") }

        if let itemId = firstItemId {
            print("\n== GET /api/items/\(itemId)/cover?width=80 (headers only) ==")
            do {
                var req = URLRequest(url: serverURL.appendingPathComponent("api/items/\(itemId)/cover").appending(queryItems: [URLQueryItem(name: "width", value: "80")]))
                if let token = await client.accessTokenSnapshot() {
                    req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                }
                let (_, response) = try await URLSession.shared.data(for: req)
                if let http = response as? HTTPURLResponse {
                    print("  HTTP \(http.statusCode), content-type: \(http.value(forHTTPHeaderField: "Content-Type") ?? "?")")
                }
            } catch { print("FAILED: \(error)") }
        }
    }

    static func rawProbe(serverURL: URL, token: String?, path: String, method: String = "GET", body: [String: Any]? = nil) async {
        var components = URLComponents(url: serverURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if let idx = path.firstIndex(of: "?") {
            let base = String(path[..<idx])
            let query = String(path[path.index(after: idx)...])
            components = URLComponents(url: serverURL.appendingPathComponent(base), resolvingAgainstBaseURL: false)!
            components.query = query
        }
        var req = URLRequest(url: components.url!)
        req.httpMethod = method
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse { print("  raw HTTP \(http.statusCode)") }
            if let json = try? JSONSerialization.jsonObject(with: data),
               let pretty = try? JSONSerialization.data(withJSONObject: json, options: .prettyPrinted),
               let str = String(data: pretty, encoding: .utf8) {
                let lines = str.split(separator: "\n")
                for line in lines.prefix(4000) {
                    print("  | \(line)")
                }
                if lines.count > 4000 { print("  | ... (\(lines.count - 4000) more lines)") }
            } else {
                print("  raw: \(String(data: data, encoding: .utf8)?.prefix(500) ?? "<binary>")")
            }
        } catch {
            print("  raw FAILED: \(error)")
        }
    }
}
