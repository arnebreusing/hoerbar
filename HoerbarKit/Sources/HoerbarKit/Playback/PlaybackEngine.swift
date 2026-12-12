import Foundation
import AVFoundation

/// Single source of truth for playback. Owns the AVQueuePlayer, the multi-file
/// timeline, chapters, speed and progress sync. Views observe this; nothing else
/// touches AVPlayer.
@MainActor
@Observable
public final class PlaybackEngine {
    public enum State: Equatable {
        case idle
        case loading
        case playing
        case paused
        case failed(String)
    }

    public private(set) var state: State = .idle
    public private(set) var itemId: String?
    public private(set) var itemTitle: String = ""
    public private(set) var timeline: Timeline?
    public private(set) var chapters: [ABSChapter] = []
    public private(set) var currentTime: Double = 0
    public private(set) var duration: Double = 0
    public var playbackSpeed: Double = 1.0 {
        didSet { applySpeed(); notifySystem() }
    }

    /// System-integration bridge (Now Playing / media keys). Set by the app shell.
    public var nowPlayingBridge: NowPlayingBridge?

    public var isPlaying: Bool { state == .playing }
    public var currentChapter: ABSChapter? {
        guard let timeline else { return nil }
        return timeline.chapter(at: currentTime, chapters: chapters)
    }

    private let client: any ABSClient
    private let serverURL: URL
    private let lastPlayedStore: LastPlayedStore
    private var player: AVQueuePlayer?
    private var timeObserver: Any?
    private var syncTask: Task<Void, Never>?
    private var sessionId: String?
    private var lastSyncWallTime: Date?
    private var unsyncedListened: Double = 0

    public init(client: any ABSClient, serverURL: URL, lastPlayedStore: LastPlayedStore = LastPlayedStore()) {
        self.client = client
        self.serverURL = serverURL
        self.lastPlayedStore = lastPlayedStore
    }

    // MARK: - Transport

    /// Start (or resume) playback of an item via a direct-play session.
    /// `startAt == 0` resumes at the saved server position (session.currentTime).
    public func play(itemId: String, title: String, startAt: Double = 0) async {
        await loadSession(itemId: itemId, episodeId: nil, title: title, startAt: startAt > 0 ? startAt : nil, autoplay: true)
    }

    /// Play a podcast episode via `POST /api/items/:id/play/:episodeId` (direct play).
    /// `startAt == 0` resumes at the saved episode position.
    public func playEpisode(itemId: String, episodeId: String, title: String, startAt: Double = 0) async {
        await loadSession(itemId: itemId, episodeId: episodeId, title: title, startAt: startAt > 0 ? startAt : nil, autoplay: true)
    }

    /// Load the last played item paused at the best-known position.
    /// Server progress wins unless the local state is newer (per CONCEPT §6.2).
    public func restoreLastPlayed() async {
        guard let last = await lastPlayedStore.load() else { return }
        let serverProgress = try? await client.getProgress(itemId: last.itemId)
        var startAt = last.position
        if let sp = serverProgress, !sp.isFinished {
            let serverDate = Date(timeIntervalSince1970: Double(sp.lastUpdate ?? 0) / 1000)
            if serverDate > last.savedAt {
                startAt = sp.currentTime
            }
        }
        await loadSession(itemId: last.itemId, title: last.title, startAt: startAt, autoplay: false)
    }

    private func loadSession(itemId: String, episodeId: String? = nil, title: String, startAt: Double?, autoplay: Bool) async {
        state = .loading
        do {
            let session = try await client.startPlaybackDirect(itemId: itemId, episodeId: episodeId)
            // nil startAt = resume: the session carries the saved position in currentTime.
            let effectiveStart = startAt ?? session.currentTime ?? 0
            // AVPlayer cannot send Authorization headers: the access token goes into the URL
            // as ?token= (verified: file endpoints return 401 without it).
            let accessToken = await client.accessTokenSnapshot()
            let tracks = session.audioTracks.map { t in
                Timeline.Track(
                    index: t.index,
                    startOffset: t.startOffset,
                    duration: t.duration,
                    contentURL: StreamURL.authenticated(serverURL: serverURL, contentUrl: t.contentUrl, accessToken: accessToken)
                )
            }.sorted { $0.startOffset < $1.startOffset }
            guard !tracks.isEmpty else {
                state = .failed("No audio tracks in session.")
                return
            }
            self.timeline = Timeline(tracks: tracks)
            self.chapters = session.chapters ?? []
            self.itemId = itemId
            self.itemTitle = title
            self.sessionId = session.id
            self.duration = session.duration ?? timeline?.totalDuration ?? 0

            let queue = AVQueuePlayer()
            self.player = queue
            observeTime()
            loadTracks(from: 0)
            seek(toGlobal: effectiveStart)
            if autoplay {
                state = .playing
                applySpeed() // rate = playbackSpeed starts playback
                startSyncLoop()
            } else {
                state = .paused
                applySpeed() // rate = 0 keeps it paused
            }
            notifySystem()
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private func notifySystem() {
        nowPlayingBridge?.update(engine: self)
    }

    public func pause() {
        if state == .playing { state = .paused }
        applySpeed()
        syncNow()
        notifySystem()
    }

    public func resume() {
        if state == .paused { state = .playing }
        applySpeed()
        lastSyncWallTime = Date()
        notifySystem()
    }

    public func togglePlayPause() {
        switch state {
        case .playing: pause()
        case .paused: resume()
        default: break
        }
    }

    public func stop() async {
        syncTask?.cancel()
        syncTask = nil
        if let sessionId {
            try? await client.closeSession(
                sessionId: sessionId,
                currentTime: currentTime,
                timeListened: unsyncedListened
            )
        }
        player?.pause()
        if let obs = timeObserver { player?.removeTimeObserver(obs) }
        timeObserver = nil
        player = nil
        state = .idle
        sessionId = nil
        unsyncedListened = 0
    }

    /// Seek to a global book time, across file boundaries if needed.
    public func seek(toGlobal time: Double) {
        guard let timeline, let player else { return }
        let clamped = min(max(time, 0), timeline.totalDuration)
        let (trackIndex, local) = timeline.locate(globalTime: clamped)
        let wasPlaying = isPlaying
        player.pause()
        player.removeAllItems()
        loadTracks(from: trackIndex)
        let item = player.currentItem
        let cmTime = CMTime(seconds: local, preferredTimescale: 600)
        item?.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
        if wasPlaying { applySpeed() } // re-apply rate = playbackSpeed
        syncNow()
        notifySystem()
    }

    public func skip(by seconds: Double) {
        seek(toGlobal: currentTime + seconds)
    }

    public func jumpToChapter(_ chapter: ABSChapter) {
        seek(toGlobal: chapter.start)
    }

    public func nextChapter() {
        guard let current = currentChapter,
              let idx = chapters.firstIndex(where: { $0.id == current.id }),
              idx + 1 < chapters.count else { return }
        jumpToChapter(chapters[idx + 1])
    }

    public func previousChapter() {
        guard let current = currentChapter,
              let idx = chapters.firstIndex(where: { $0.id == current.id }),
              idx > 0 else { return }
        jumpToChapter(chapters[idx - 1])
    }

    // MARK: - Private

    private func loadTracks(from index: Int) {
        guard let timeline, let player else { return }
        let items = timeline.tracks[index...].map { track -> AVPlayerItem in
            let item = AVPlayerItem(url: track.contentURL)
            item.audioTimePitchAlgorithm = .timeDomain
            return item
        }
        for item in items { player.insert(item, after: nil) }
    }

    private func observeTime() {
        guard let player else { return }
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in self?.updateCurrentTime(time) }
        }
    }

    private func updateCurrentTime(_ cmTime: CMTime) {
        guard let timeline, let player, let item = player.currentItem else { return }
        let local = cmTime.seconds
        guard local.isFinite else { return }
        let trackIndex = player.items().firstIndex(of: item) ?? 0
        currentTime = timeline.globalTime(trackIndex: trackIndex, timeInTrack: local)
        // Throttle Now Playing position ticks to ~1/s.
        if currentTime - lastPositionTick >= 1 {
            lastPositionTick = currentTime
            nowPlayingBridge?.tickPosition(engine: self)
        }
    }

    private var lastPositionTick: Double = 0

    private func applySpeed() {
        // Setting rate to a non-zero value starts playback; only do that while playing,
        // otherwise a paused/restored player would start on its own.
        player?.rate = isPlaying ? Float(playbackSpeed) : 0
    }

    // MARK: - Progress sync

    private func startSyncLoop() {
        syncTask?.cancel()
        lastSyncWallTime = Date()
        syncTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                await self?.syncNow()
            }
        }
    }

    private func syncNow() {
        guard let sessionId, let timeline else { return }
        let now = Date()
        if isPlaying, let last = lastSyncWallTime {
            unsyncedListened += now.timeIntervalSince(last)
        }
        lastSyncWallTime = now
        let current = currentTime
        let listened = unsyncedListened
        let total = duration
        let item = itemId
        let title = itemTitle
        Task {
            do {
                try await client.syncSession(
                    sessionId: sessionId,
                    currentTime: current,
                    timeListened: listened,
                    duration: total
                )
                await MainActor.run { self.unsyncedListened = 0 }
            } catch {
                // keep unsyncedListened for the next retry
            }
            if let item {
                await lastPlayedStore.save(LastPlayed(
                    itemId: item,
                    title: title,
                    position: current,
                    savedAt: Date()
                ))
            }
        }
    }
}
