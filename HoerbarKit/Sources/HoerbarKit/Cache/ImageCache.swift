import Foundation

/// Simple in-memory image cache. Implemented fully in Phase 2.
public actor ImageCache {
    private var cache: [URL: Data] = [:]

    public init() {}

    public func data(for url: URL) -> Data? {
        cache[url]
    }

    public func set(_ data: Data, for url: URL) {
        cache[url] = data
    }
}
