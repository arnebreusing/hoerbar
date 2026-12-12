import Foundation

/// Locally persisted "last played" item (NOT a token — UserDefaults is fine here).
public struct LastPlayed: Sendable, Equatable {
    public let itemId: String
    public let title: String
    public let position: Double
    public let savedAt: Date

    public init(itemId: String, title: String, position: Double, savedAt: Date) {
        self.itemId = itemId
        self.title = title
        self.position = position
        self.savedAt = savedAt
    }
}

/// UserDefaults-backed store for the last played item.
public actor LastPlayedStore {
    private static let key = "com.arnebreusing.hoerbar.lastPlayed"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> LastPlayed? {
        guard let dict = defaults.dictionary(forKey: Self.key) as? [String: Any],
              let itemId = dict["itemId"] as? String,
              let title = dict["title"] as? String,
              let position = dict["position"] as? Double,
              let interval = dict["savedAt"] as? TimeInterval else { return nil }
        return LastPlayed(itemId: itemId, title: title, position: position, savedAt: Date(timeIntervalSince1970: interval))
    }

    public func save(_ last: LastPlayed) {
        defaults.set([
            "itemId": last.itemId,
            "title": last.title,
            "position": last.position,
            "savedAt": last.savedAt.timeIntervalSince1970
        ], forKey: Self.key)
    }

    public func clear() {
        defaults.removeObject(forKey: Self.key)
    }
}
