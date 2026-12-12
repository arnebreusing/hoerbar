import Foundation
import MediaPlayer
import AppKit

/// Bridges PlaybackEngine state to macOS system integration:
/// Now Playing info (Control Center) and remote commands (media keys, AirPods).
@MainActor
public final class NowPlayingBridge {
    private var coverLoader: CoverLoader?
    private var serverURL: URL?
    private var itemId: String?
    private var registered = false
    private var coverLoadedForItem: String?

    public init() {}

    public func attach(engine: PlaybackEngine, coverLoader: CoverLoader, serverURL: URL) {
        self.coverLoader = coverLoader
        self.serverURL = serverURL
        registerCommands(engine: engine)
    }

    /// Push current state to Now Playing. Call on play/pause/seek/chapter/speed/item change.
    public func update(engine: PlaybackEngine) {
        guard let itemId = engine.itemId else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        self.itemId = itemId
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPMediaItemPropertyTitle] = engine.itemTitle
        info[MPMediaItemPropertyPlaybackDuration] = engine.duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = engine.currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = engine.isPlaying ? engine.playbackSpeed : 0
        if let chapter = engine.currentChapter?.title {
            info[MPMediaItemPropertyAlbumTitle] = chapter
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        // Cover (async, only when the item changed).
        if coverLoadedForItem != itemId {
            coverLoadedForItem = itemId
            Task {
                guard let coverLoader, let serverURL else { return }
                let url = serverURL.appendingPathComponent("api/items/\(itemId)/cover")
                    .appending(queryItems: [URLQueryItem(name: "width", value: "600")])
                if let data = await coverLoader.imageData(for: url), let nsImage = NSImage(data: data) {
                    var updated = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                    updated[MPMediaItemPropertyArtwork] = Self.makeArtwork(data: data, size: nsImage.size)
                    MPNowPlayingInfoCenter.default().nowPlayingInfo = updated
                }
            }
        }
    }

    /// Lightweight position tick while playing (no cover reload).
    public func tickPosition(engine: PlaybackEngine) {
        guard engine.itemId != nil else { return }
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = engine.currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = engine.isPlaying ? engine.playbackSpeed : 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// Builds the artwork off the main actor: MediaPlayer invokes the request
    /// handler on its own internal queue, so the closure must be nonisolated (D11).
    private nonisolated static func makeArtwork(data: Data, size: CGSize) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: size) { _ in
            NSImage(data: data) ?? NSImage()
        }
    }

    private func registerCommands(engine: PlaybackEngine) {
        guard !registered else { return }
        registered = true
        let center = MPRemoteCommandCenter.shared()

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { _ in engine.togglePlayPause(); return .success }
        center.playCommand.isEnabled = true
        center.playCommand.addTarget { _ in engine.resume(); return .success }
        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { _ in engine.pause(); return .success }

        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.isEnabled = true
        center.skipBackwardCommand.addTarget { _ in engine.skip(by: -15); return .success }
        center.skipForwardCommand.preferredIntervals = [30]
        center.skipForwardCommand.isEnabled = true
        center.skipForwardCommand.addTarget { _ in engine.skip(by: 30); return .success }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { _ in engine.nextChapter(); return .success }
        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { _ in engine.previousChapter(); return .success }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { event in
            guard let ev = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            engine.seek(toGlobal: ev.positionTime)
            return .success
        }
    }
}
