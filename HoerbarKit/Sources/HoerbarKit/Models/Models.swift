import Foundation

/// Domain model for a library.
public struct Library: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let mediaType: MediaType

    public enum MediaType: String, Sendable, Codable {
        case book
        case podcast
    }
}

/// Domain model for a book item.
public struct Book: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let author: String?
    public let narrator: String?
    public let series: String?
    public let duration: TimeInterval?
    public let coverURL: URL?
}

/// Domain model for a podcast.
public struct Podcast: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let author: String?
    public let feedURL: String?
    public let coverURL: URL?
}

/// Domain model for a podcast episode.
public struct Episode: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let podcastId: String
    public let duration: TimeInterval?
    public let publishedAt: Date?
    public let played: Bool
}

/// Domain model for a chapter.
public struct Chapter: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let start: TimeInterval
    public let end: TimeInterval
}

/// Domain model for a series.
public struct Series: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let bookIds: [String]
}
