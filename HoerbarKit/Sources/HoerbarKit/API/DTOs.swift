import Foundation

/// Protocol for the Audiobookshelf API client.
public protocol ABSClient: Sendable {
    func getServerStatus() async throws -> ServerStatus
    func login(username: String, password: String) async throws -> LoginResponse
    func getMe() async throws -> ABSUser
    func getLibraries() async throws -> [ABSLibrary]
    func getPersonalizedShelves(libraryId: String) async throws -> [ABSShelf]
    func getLibraryItems(libraryId: String, limit: Int) async throws -> ABSLibraryItemsPage
    func getItem(id: String) async throws -> ABSItem
    func startPlayback(itemId: String) async throws -> ABSPlaybackSession
    func syncSession(sessionId: String, currentTime: Double, timeListened: Double, duration: Double) async throws
    func closeSession(sessionId: String, currentTime: Double, timeListened: Double) async throws
    func getProgress(itemId: String) async throws -> ABSMediaProgress?
    func getEpisodeProgress(itemId: String, episodeId: String) async throws -> ABSMediaProgress?
    func updateProgress(itemId: String, episodeId: String?, isFinished: Bool?, currentTime: Double?) async throws
    func startPlaybackDirect(itemId: String, episodeId: String?) async throws -> ABSPlaybackSession
    func refreshTokens() async throws -> TokenPair
    func setTokens(access: String, refresh: String?) async
    func setTokenRotationHandler(_ handler: (@Sendable (String, String?) async -> Void)?) async
    func finishOIDCLogin(flow: OIDCFlow, redirect: URL) async throws -> LoginResponse
    func searchLibrary(libraryId: String, query: String, limit: Int) async throws -> ABSSearchResults
    func getSeries(libraryId: String, limit: Int) async throws -> ABSSeriesPage
    func getAuthors(libraryId: String, limit: Int) async throws -> ABSAuthorPage
    func accessTokenSnapshot() async -> String?
}

/// Media progress for the current user: `GET /api/me/progress/:itemId` (404 if none).
public struct ABSMediaProgress: Codable, Sendable, Equatable {
    public let id: String?
    public let libraryItemId: String?
    public let episodeId: String?
    public let duration: Double
    public let progress: Double
    public let currentTime: Double
    public let isFinished: Bool
    public let lastUpdate: Int64?

    enum CodingKeys: String, CodingKey {
        case id, libraryItemId, episodeId, duration, progress, currentTime, isFinished, lastUpdate
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id)
        libraryItemId = try c.decodeIfPresent(String.self, forKey: .libraryItemId)
        episodeId = try c.decodeIfPresent(String.self, forKey: .episodeId)
        duration = try c.decodeIfPresent(Double.self, forKey: .duration) ?? 0
        progress = try c.decodeIfPresent(Double.self, forKey: .progress) ?? 0
        currentTime = try c.decodeIfPresent(Double.self, forKey: .currentTime) ?? 0
        isFinished = try c.decodeIfPresent(Bool.self, forKey: .isFinished) ?? false
        lastUpdate = try c.decodeIfPresent(Int64.self, forKey: .lastUpdate)
    }

    public init(id: String?, libraryItemId: String?, episodeId: String? = nil, duration: Double, progress: Double, currentTime: Double, isFinished: Bool, lastUpdate: Int64?) {
        self.id = id
        self.libraryItemId = libraryItemId
        self.episodeId = episodeId
        self.duration = duration
        self.progress = progress
        self.currentTime = currentTime
        self.isFinished = isFinished
        self.lastUpdate = lastUpdate
    }
}

/// A fresh access/refresh token pair from `POST /auth/refresh`.
public struct TokenPair: Codable, Sendable, Equatable {
    public let accessToken: String
    public let refreshToken: String?
}

/// Search results from `GET /api/libraries/:id/search?q=...` — grouped by entity type.
/// Decoding is lenient per group: unknown/missing groups become empty arrays.
public struct ABSSearchResults: Codable, Sendable {
    public let book: [ABSItemMinified]
    public let series: [ABSSeries]
    public let author: [ABSAuthor]
    public let podcast: [ABSItemMinified]

    public init(book: [ABSItemMinified] = [], series: [ABSSeries] = [], author: [ABSAuthor] = [], podcast: [ABSItemMinified] = []) {
        self.book = book
        self.series = series
        self.author = author
        self.podcast = podcast
    }

    enum CodingKeys: String, CodingKey {
        case book, series, authors, podcast
    }

    /// Search wraps items: book/podcast entries are `{ "libraryItem": {...} }`,
    /// series entries are `{ "series": {...}, "books": [...] }` (verified in ABS source,
    /// libraryItemsBookFilters.search). Accept flat arrays too, just in case.
    private struct ItemWrapper: Codable {
        let libraryItem: ABSItemMinified?
    }

    private struct SeriesWrapper: Codable {
        let series: ABSSeries?
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        book = Self.decodeWrappedItems(c, .book)
        podcast = Self.decodeWrappedItems(c, .podcast)
        if let wrapped = try? c.decode([SeriesWrapper].self, forKey: .series), wrapped.contains(where: { $0.series != nil }) {
            series = wrapped.compactMap(\.series)
        } else {
            series = (try? c.decode([ABSSeries].self, forKey: .series)) ?? []
        }
        author = try c.decodeIfPresent([ABSAuthor].self, forKey: .authors) ?? []
    }

    private static func decodeWrappedItems(_ c: KeyedDecodingContainer<ABSSearchResults.CodingKeys>, _ key: ABSSearchResults.CodingKeys) -> [ABSItemMinified] {
        if let wrapped = try? c.decode([ItemWrapper].self, forKey: key), wrapped.contains(where: { $0.libraryItem != nil }) {
            return wrapped.compactMap(\.libraryItem)
        }
        return (try? c.decode([ABSItemMinified].self, forKey: key)) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(book, forKey: .book)
        try c.encode(series, forKey: .series)
        try c.encode(author, forKey: .authors)
        try c.encode(podcast, forKey: .podcast)
    }
}

/// A series from `GET /api/libraries/:id/series`.
public struct ABSSeries: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String

    enum CodingKeys: String, CodingKey { case id, name }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
    }
}

/// Paged series list.
public struct ABSSeriesPage: Codable, Sendable {
    public let results: [ABSSeries]
    public let total: Int

    public init(results: [ABSSeries] = [], total: Int = 0) {
        self.results = results
        self.total = total
    }

    enum CodingKeys: String, CodingKey { case results, total }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        results = try c.decodeIfPresent([ABSSeries].self, forKey: .results) ?? []
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
    }
}

/// An author from `GET /api/libraries/:id/authors`.
public struct ABSAuthor: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String

    enum CodingKeys: String, CodingKey { case id, name }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
    }
}

/// Paged author list.
public struct ABSAuthorPage: Codable, Sendable {
    public let results: [ABSAuthor]
    public let total: Int

    public init(results: [ABSAuthor] = [], total: Int = 0) {
        self.results = results
        self.total = total
    }

    enum CodingKeys: String, CodingKey { case results, total }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        results = try c.decodeIfPresent([ABSAuthor].self, forKey: .results) ?? []
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
    }
}

/// Server status response from `GET /status`.
/// Verified against audiobooks.dev (ABS 2.38.0):
/// `{ "app": "audiobookshelf", "isInit": true, "language": "en-us",
///    "serverVersion": "2.38.0", "authMethods": ["local"], "authFormData": {...} }`
public struct ServerStatus: Codable, Sendable, Equatable {
    public let app: String?
    public let isInit: Bool
    public let language: String?
    public let serverVersion: String
    public let authMethods: [String]
}

/// Login response from `POST /login`.
/// Verified against audiobooks.dev (ABS 2.38.0): tokens are inside the `user` object.
public struct LoginResponse: Codable, Sendable {
    public let user: ABSUser
}

/// Authenticated user from the ABS API.
/// Verified: `accessToken` (JWT) and `refreshToken` are fields on the user object.
public struct ABSUser: Codable, Sendable, Equatable {
    public let id: String
    public let username: String
    public let email: String?
    public let type: String
    public let accessToken: String?
    public let refreshToken: String?
    /// All media progress entries (books and podcast episodes) — one `/api/me` call
    /// instead of one request per episode.
    public let mediaProgress: [ABSMediaProgress]?

    enum CodingKeys: String, CodingKey {
        case id, username, email, type, accessToken, refreshToken, mediaProgress
    }

    public init(id: String, username: String, email: String?, type: String, accessToken: String?, refreshToken: String?, mediaProgress: [ABSMediaProgress]? = nil) {
        self.id = id
        self.username = username
        self.email = email
        self.type = type
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.mediaProgress = mediaProgress
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        username = try c.decode(String.self, forKey: .username)
        email = try c.decodeIfPresent(String.self, forKey: .email)
        type = try c.decode(String.self, forKey: .type)
        accessToken = try c.decodeIfPresent(String.self, forKey: .accessToken)
        refreshToken = try c.decodeIfPresent(String.self, forKey: .refreshToken)
        mediaProgress = try c.decodeIfPresent([ABSMediaProgress].self, forKey: .mediaProgress)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(username, forKey: .username)
        try c.encodeIfPresent(email, forKey: .email)
        try c.encode(type, forKey: .type)
        try c.encodeIfPresent(accessToken, forKey: .accessToken)
        try c.encodeIfPresent(refreshToken, forKey: .refreshToken)
    }
}

/// Library from `GET /api/libraries`.
public struct ABSLibrary: Codable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let mediaType: String

    enum CodingKeys: String, CodingKey {
        case id, name, mediaType
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        mediaType = try c.decode(String.self, forKey: .mediaType)
    }
}

/// A shelf from `GET /api/libraries/:id/personalized`.
public struct ABSShelf: Codable, Sendable, Identifiable {
    public let id: String
    public let label: String
    public let type: String
    public let entities: [ABSItemMinified]

    enum CodingKeys: String, CodingKey {
        case id, label, type, entities
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = try c.decode(String.self, forKey: .label)
        type = try c.decode(String.self, forKey: .type)
        entities = try c.decodeIfPresent([ABSItemMinified].self, forKey: .entities) ?? []
    }
}

/// Paged library items from `GET /api/libraries/:id/items`.
public struct ABSLibraryItemsPage: Codable, Sendable {
    public let results: [ABSItemMinified]
    public let total: Int
    public let limit: Int
    public let page: Int

    enum CodingKeys: String, CodingKey {
        case results, total, limit, page
    }

    public init(results: [ABSItemMinified], total: Int, limit: Int, page: Int) {
        self.results = results
        self.total = total
        self.limit = limit
        self.page = page
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        results = try c.decodeIfPresent([ABSItemMinified].self, forKey: .results) ?? []
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        limit = try c.decodeIfPresent(Int.self, forKey: .limit) ?? 0
        page = try c.decodeIfPresent(Int.self, forKey: .page) ?? 0
    }
}

/// Minified library item (list view).
public struct ABSItemMinified: Codable, Sendable, Identifiable {
    public let id: String
    public let mediaType: String?
    public let media: ABSMediaMinified?

    enum CodingKeys: String, CodingKey {
        case id, libraryItemId, mediaType, media
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let id = try? c.decode(String.self, forKey: .id) {
            self.id = id
        } else if let lii = try? c.decode(String.self, forKey: .libraryItemId) {
            self.id = lii
        } else {
            self.id = UUID().uuidString
        }
        mediaType = try c.decodeIfPresent(String.self, forKey: .mediaType)
        media = try c.decodeIfPresent(ABSMediaMinified.self, forKey: .media)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encodeIfPresent(mediaType, forKey: .mediaType)
        try c.encodeIfPresent(media, forKey: .media)
    }
}

/// Minified media metadata (title, author).
public struct ABSMediaMinified: Codable, Sendable {
    public let metadata: ABSMetadata?

    public struct ABSMetadata: Codable, Sendable {
        public let title: String?
        public let authorName: String?
        public let narratorName: String?
        public let seriesName: String?

        enum CodingKeys: String, CodingKey {
            case title, authorName, narratorName, seriesName
        }
    }

    enum CodingKeys: String, CodingKey {
        case metadata, title, authorName, narratorName
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let md = try? c.decode(ABSMetadata.self, forKey: .metadata) {
            metadata = md
        } else {
            // Search results embed the media object directly (flat title/authorName/...),
            // not under a "metadata" key.
            let title = try? c.decode(String.self, forKey: .title)
            let authorName = try? c.decode(String.self, forKey: .authorName)
            let narratorName = try? c.decode(String.self, forKey: .narratorName)
            metadata = (title ?? authorName ?? narratorName) != nil
                ? ABSMetadata(title: title, authorName: authorName, narratorName: narratorName, seriesName: nil)
                : nil
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(metadata, forKey: .metadata)
    }
}

/// Full item from `GET /api/items/:id?expanded=1`.
public struct ABSItem: Codable, Sendable, Identifiable {
    public let id: String
    public let mediaType: String?
    public let media: ABSMediaFull?

    enum CodingKeys: String, CodingKey {
        case id, libraryItemId, mediaType, media
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        mediaType = try c.decodeIfPresent(String.self, forKey: .mediaType)
        media = try c.decodeIfPresent(ABSMediaFull.self, forKey: .media)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encodeIfPresent(mediaType, forKey: .mediaType)
        try c.encodeIfPresent(media, forKey: .media)
    }
}

/// Full media object with chapters, audio tracks, episodes (podcasts), etc.
public struct ABSMediaFull: Codable, Sendable {
    public let metadata: ABSMediaMinified.ABSMetadata?
    public let chapters: [ABSChapter]?
    public let audioTracks: [ABSPlaybackTrack]?
    public let duration: Double?
    public let episodes: [ABSEpisode]?
    /// Book/podcast description (may contain HTML).
    public let description: String?

    enum CodingKeys: String, CodingKey {
        case metadata, chapters, audioTracks, duration, episodes, description
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        metadata = try c.decodeIfPresent(ABSMediaMinified.ABSMetadata.self, forKey: .metadata)
        chapters = try c.decodeIfPresent([ABSChapter].self, forKey: .chapters)
        audioTracks = try c.decodeIfPresent([ABSPlaybackTrack].self, forKey: .audioTracks)
        duration = try c.decodeIfPresent(Double.self, forKey: .duration)
        episodes = try c.decodeIfPresent([ABSEpisode].self, forKey: .episodes)
        description = try c.decodeIfPresent(String.self, forKey: .description)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(metadata, forKey: .metadata)
        try c.encodeIfPresent(chapters, forKey: .chapters)
        try c.encodeIfPresent(audioTracks, forKey: .audioTracks)
        try c.encodeIfPresent(duration, forKey: .duration)
        try c.encodeIfPresent(episodes, forKey: .episodes)
        try c.encodeIfPresent(description, forKey: .description)
    }
}

/// A podcast episode embedded in a podcast item's media.
public struct ABSEpisode: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let description: String?
    public let duration: Double?
    public let publishedAt: String?
    public let audioFile: ABSEpisodeAudioFile?

    public struct ABSEpisodeAudioFile: Codable, Sendable, Equatable {
        public let id: String?
        public let duration: Double?
        public let mimeType: String?
    }

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, description, duration, publishedAt, audioFile
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        duration = try c.decodeIfPresent(Double.self, forKey: .duration)
        // ABS sends publishedAt as epoch millis (number), not an ISO string.
        if let s = try? c.decode(String.self, forKey: .publishedAt) {
            publishedAt = s
        } else if let n = try? c.decode(Double.self, forKey: .publishedAt) {
            publishedAt = Date(timeIntervalSince1970: n / 1000).formatted(.iso8601)
        } else {
            publishedAt = nil
        }
        audioFile = try c.decodeIfPresent(ABSEpisodeAudioFile.self, forKey: .audioFile)
    }

    public init(id: String, title: String, subtitle: String? = nil, description: String? = nil, duration: Double? = nil, publishedAt: String? = nil, audioFile: ABSEpisodeAudioFile? = nil) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.description = description
        self.duration = duration
        self.publishedAt = publishedAt
        self.audioFile = audioFile
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encodeIfPresent(subtitle, forKey: .subtitle)
        try c.encodeIfPresent(description, forKey: .description)
        try c.encodeIfPresent(duration, forKey: .duration)
        try c.encodeIfPresent(publishedAt, forKey: .publishedAt)
        try c.encodeIfPresent(audioFile, forKey: .audioFile)
    }
}

/// Chapter from an item or playback session.
/// Note: `id` can be an Int (0, 1, ...) or a String depending on endpoint.
public struct ABSChapter: Codable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let start: Double
    public let end: Double

    enum CodingKeys: String, CodingKey {
        case id, title, start, end
    }

    public init(id: String, title: String, start: Double, end: Double) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        start = try c.decodeIfPresent(Double.self, forKey: .start) ?? 0
        end = try c.decodeIfPresent(Double.self, forKey: .end) ?? 0
        if let s = try? c.decode(String.self, forKey: .id) {
            id = s
        } else if let i = try? c.decode(Int.self, forKey: .id) {
            id = String(i)
        } else {
            id = UUID().uuidString
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(start, forKey: .start)
        try c.encode(end, forKey: .end)
    }
}

/// Audio track in a playback session.
public struct ABSPlaybackTrack: Codable, Sendable, Identifiable {
    public let id: String
    public let index: Int
    public let startOffset: Double
    public let duration: Double
    public let contentUrl: String
    public let mimeType: String?

    enum CodingKeys: String, CodingKey {
        case id, index, startOffset, duration, contentUrl, mimeType
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let s = try? c.decode(String.self, forKey: .id) {
            id = s
        } else if let i = try? c.decode(Int.self, forKey: .id) {
            id = String(i)
        } else {
            id = UUID().uuidString
        }
        index = try c.decodeIfPresent(Int.self, forKey: .index) ?? 0
        startOffset = try c.decodeIfPresent(Double.self, forKey: .startOffset) ?? 0
        duration = try c.decodeIfPresent(Double.self, forKey: .duration) ?? 0
        contentUrl = try c.decodeIfPresent(String.self, forKey: .contentUrl) ?? ""
        mimeType = try c.decodeIfPresent(String.self, forKey: .mimeType)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(index, forKey: .index)
        try c.encode(startOffset, forKey: .startOffset)
        try c.encode(duration, forKey: .duration)
        try c.encode(contentUrl, forKey: .contentUrl)
        try c.encodeIfPresent(mimeType, forKey: .mimeType)
    }
}

/// Playback session from `POST /api/items/:id/play`.
public struct ABSPlaybackSession: Codable, Sendable, Identifiable {
    public let id: String
    public let userId: String?
    public let libraryItemId: String?
    public let mediaType: String?
    public let audioTracks: [ABSPlaybackTrack]
    public let chapters: [ABSChapter]?
    public let duration: Double?
    public let playMethod: Int?
    /// Saved progress (seconds) for this item/episode — the resume position.
    public let currentTime: Double?

    enum CodingKeys: String, CodingKey {
        case id, userId, libraryItemId, mediaType, audioTracks, chapters, duration, playMethod, currentTime
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        userId = try c.decodeIfPresent(String.self, forKey: .userId)
        libraryItemId = try c.decodeIfPresent(String.self, forKey: .libraryItemId)
        mediaType = try c.decodeIfPresent(String.self, forKey: .mediaType)
        audioTracks = try c.decodeIfPresent([ABSPlaybackTrack].self, forKey: .audioTracks) ?? []
        chapters = try c.decodeIfPresent([ABSChapter].self, forKey: .chapters)
        duration = try c.decodeIfPresent(Double.self, forKey: .duration)
        playMethod = try c.decodeIfPresent(Int.self, forKey: .playMethod)
        currentTime = try c.decodeIfPresent(Double.self, forKey: .currentTime)
    }
}
