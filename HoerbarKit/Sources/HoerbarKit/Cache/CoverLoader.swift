import Foundation

#if canImport(AppKit)
import AppKit
#endif

/// Loads cover images with Bearer auth and caches them in memory.
public actor CoverLoader {
    private let cache = ImageCache()
    private let tokenProvider: @Sendable () async -> String?
    private let session: URLSession
    private var inFlight: [URL: Task<Data?, Never>] = [:]

    /// Max parallel cover downloads. A grid fires one request per visible cover;
    /// unbounded bursts trip rate limits / Crowdsec on some servers.
    private static let maxConcurrentLoads = 4
    private var activeLoads = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    private func acquireLoadSlot() async {
        if activeLoads < Self.maxConcurrentLoads {
            activeLoads += 1
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    private func releaseLoadSlot() {
        if let next = waiters.first {
            waiters.removeFirst()
            next.resume() // slot is transferred to the waiter
        } else {
            activeLoads -= 1
        }
    }

    public init(tokenProvider: @Sendable @escaping () async -> String?, session: URLSession? = nil) {
        self.tokenProvider = tokenProvider
        // Dedicated session with more parallel connections so a grid of covers
        // does not queue behind API calls on URLSession.shared (6 connections/host).
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.httpMaximumConnectionsPerHost = 10
            config.timeoutIntervalForRequest = 20
            self.session = URLSession(configuration: config)
        }
    }

    public func imageData(for url: URL) async -> Data? {
        if let cached = await cache.data(for: url) { return cached }
        if let task = inFlight[url] { return await task.value }
        await acquireLoadSlot()
        defer { releaseLoadSlot() }
        let task = Task<Data?, Never> {
            var req = URLRequest(url: url)
            if let token = await tokenProvider() {
                req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }
            guard let (data, response) = try? await session.data(for: req),
                  let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            await cache.set(data, for: url)
            return data
        }
        inFlight[url] = task
        defer { inFlight[url] = nil }
        return await task.value
    }
}
