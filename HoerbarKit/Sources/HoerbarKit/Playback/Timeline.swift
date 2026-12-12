import Foundation

/// Maps a global book time (0…totalDuration) to (trackIndex, timeInTrack) and back.
/// Tracks come from a direct-play session: each has a cumulative `startOffset` and `duration`.
public struct Timeline: Sendable, Equatable {
    public struct Track: Sendable, Equatable {
        public let index: Int
        public let startOffset: Double
        public let duration: Double
        public let contentURL: URL

        public init(index: Int, startOffset: Double, duration: Double, contentURL: URL) {
            self.index = index
            self.startOffset = startOffset
            self.duration = duration
            self.contentURL = contentURL
        }
    }

    public let tracks: [Track]
    public var totalDuration: Double {
        guard let last = tracks.last else { return 0 }
        return last.startOffset + last.duration
    }

    public init(tracks: [Track]) {
        self.tracks = tracks
    }

    /// Global time → (trackIndex, timeInTrack). Clamps to [0, totalDuration].
    public func locate(globalTime: Double) -> (trackIndex: Int, timeInTrack: Double) {
        guard !tracks.isEmpty else { return (0, 0) }
        let t = min(max(globalTime, 0), totalDuration)
        for (i, track) in tracks.enumerated() {
            let end = track.startOffset + track.duration
            if t < end || i == tracks.count - 1 {
                return (i, min(max(t - track.startOffset, 0), track.duration))
            }
        }
        let last = tracks[tracks.count - 1]
        return (tracks.count - 1, last.duration)
    }

    /// (trackIndex, timeInTrack) → global time. Clamps into the track's range.
    public func globalTime(trackIndex: Int, timeInTrack: Double) -> Double {
        guard !tracks.isEmpty, trackIndex >= 0, trackIndex < tracks.count else { return 0 }
        let track = tracks[trackIndex]
        return track.startOffset + min(max(timeInTrack, 0), track.duration)
    }

    /// The chapter containing a global time, if chapters overlap the timeline.
    public func chapter(at globalTime: Double, chapters: [ABSChapter]) -> ABSChapter? {
        chapters.first { globalTime >= $0.start && globalTime < $0.end }
        ?? chapters.last(where: { globalTime >= $0.start })
    }
}
