# Hørbar — Concept

## 1. Vision
A fast, native, good-looking macOS app for listening to audiobooks and podcasts from a
self-hosted Audiobookshelf (ABS) server. It should feel like a first-class Mac app:
Dock icon, real window, keyboard shortcuts, media keys, Now Playing — no menu bar icon.

The name: *hørbar* is Danish/Norwegian for "audible".
Technical/ASCII form of the name (bundle ID, targets, URL scheme, repo): `hoerbar`.

## 2. Key decisions
| Topic | Decision |
|---|---|
| Platform | macOS only, deployment target **macOS 26**; backport to 14/15 possible later |
| UI | SwiftUI, window-based, Dock icon, Dock menu, no menu bar extra |
| Language | Swift 6, strict concurrency, `@Observable` |
| UI languages | English (source) + German, via String Catalog |
| Distribution | Open source on GitHub |
| License | MIT |
| Bundle ID | `com.arnebreusing.hoerbar` |
| Repository | https://github.com/arnebreusing/hoerbar |
| OIDC redirect URI | `hoerbar://oauth` |
| Dependencies | None planned (Apple frameworks only) |
| Playback | AVFoundation (`AVPlayer`), direct play of original files preferred |

## 3. Scope

### Version 1.0
- Connect to an ABS server: URL check, username/password login, **OpenID Connect (OIDC)** login
- Browse libraries: home shelves, books, authors, series, search, item detail
- Playback: streaming, chapters, seek, skip back/forward, **variable speed** (pitch-corrected,
  remembered per item), progress sync with the server, resume where you left off
- **Continue series**: shelf of series in progress, "next in series" after finishing a book
- **Podcasts**: podcast libraries, episode lists, **show notes**, episode progress, played state
- **Podcast subscription management**: search & subscribe, check for new episodes,
  trigger episode downloads on the server, unsubscribe (requires matching ABS permissions)
- **Silence trimming** for podcasts (experimental, see 6.4)
- System integration: Now Playing / Control Center, media keys, AirPods controls,
  Dock menu, keyboard shortcuts, menu commands
- Localization: English + German

### Later (explicitly not in 1.0)
Offline downloads · multiple servers/accounts · sleep timer · bookmarks · e-books ·
backport to macOS 14/15 · signed & notarized builds (needs a paid Apple Developer account).

## 4. Architecture

```
Hoerbar/                      App target (SwiftUI views, platform glue)
  App/                        HoerbarApp, AppDelegate (Dock menu), commands
  Features/
    Onboarding/               Server URL + login (password, OIDC)
    Home/                     Personalized shelves
    Library/                  Grid/list, filters, search
    ItemDetail/               Book / podcast detail, chapters, episodes, show notes
    Player/                   Player bar + full player view
    Podcasts/                 Subscription management
    Settings/
  Resources/                  Assets, Localizable.xcstrings
HoerbarKit/                   Local Swift package — all logic, unit-tested
  API/                        ABSClient (async/await, URLSession), endpoints, DTOs
  Auth/                       Login, OIDC (PKCE), token refresh, Keychain storage
  Models/                     Domain models (Library, Book, Podcast, Episode, Chapter, Series…)
  Playback/                   PlaybackEngine, Timeline (multi-file mapping), SessionSync,
                              SilenceTrimmer
  NowPlaying/                 MPNowPlayingInfoCenter + MPRemoteCommandCenter bridge
  Cache/                      Image cache, small JSON cache for fast launch
  Tests/                      Unit tests with recorded JSON fixtures
```

Principles:
- DTOs (exact server JSON) are separate from domain models; mapping happens in one place.
  This keeps ABS version differences contained.
- `ABSClient` is a protocol, so tests and SwiftUI previews can use a mock.
- One `PlaybackEngine` (`@MainActor @Observable`) is the single source of truth for playback
  state. Views observe it; nothing else touches `AVPlayer`.
- Errors are typed (`ABSError`) and shown with localized, human-readable messages.

## 5. Audiobookshelf API — what we rely on
The official docs are a work in progress. **Phase 0 verifies every endpoint below against the
maintainer's server and records the result in `docs/API_NOTES.md`.** Paths here are the
expected ones, not guaranteed.

- Server status / available auth methods: `GET /status`
- Login: `POST /login` (username/password). Since ABS 2.26 the server uses JWT access +
  refresh tokens; check how a native client requests and refreshes them.
- OIDC for native apps: authorization code flow with PKCE via `/auth/openid`, custom redirect
  URI `hoerbar://oauth`. The URI must be added by the server admin under
  *Settings → Authentication → Allowed Mobile Redirect URIs*. Use `ASWebAuthenticationSession`.
- Current user + permissions: `GET /api/me` (or `GET /api/authorize`)
- Libraries: `GET /api/libraries`, `GET /api/libraries/:id/items` (paging, sort, filter),
  `GET /api/libraries/:id/personalized` (home shelves incl. continue listening / continue series),
  `GET /api/libraries/:id/series`, `GET /api/libraries/:id/authors`, search
- Item: `GET /api/items/:id?expanded=1`, cover `GET /api/items/:id/cover`
- Playback: `POST /api/items/:id/play` (and `/play/:episodeId` for podcasts) → playback session
  with audio tracks (content URLs, offsets, durations) and chapters.
  `POST /api/session/:id/sync` periodically, `POST /api/session/:id/close` on stop.
- Progress: `GET/PATCH /api/me/progress/:id` (mark finished, etc.)
- Podcasts: search, create podcast from feed, check new episodes, download episodes,
  update auto-download settings, delete — exact endpoints to be verified in Phase 0.

## 6. Key technical topics

### 6.1 Multi-file timeline
Many books consist of several files. The engine maps a global book time
(0…totalDuration) to (trackIndex, timeInTrack) and back. Chapters, the scrubber, sync and
Now Playing always use global time. Use `AVQueuePlayer` or swap items on track boundaries;
seeking across files must work in both directions. This mapping gets thorough unit tests.

### 6.2 Progress sync
- Sync every ~15 s while playing, plus on pause, seek, chapter change, quit and sleep.
- `timeListened` = real listening time since the last sync (not affected by playback speed).
- If the network fails, keep the last unsynced state and retry; never lose progress on quit.
- On launch, the server's progress wins unless the local state is newer and unsynced.

### 6.3 Playback speed
`AVPlayer.rate` plus `audioTimePitchAlgorithm = .timeDomain` (keeps the pitch for speech).
0.5×–3.0× in 0.05 steps, presets in the UI. Remembered per item locally; separate default
values for books and podcasts.

### 6.4 Silence trimming (experimental)
Goal: shorten pauses in podcasts, similar to Overcast's "Smart Speed".
Approach: attach an `MTAudioProcessingTap` to the `AVPlayerItem` via `AVAudioMix`, measure RMS
level per buffer, and when the level stays below a threshold for longer than ~300 ms, temporarily
raise the playback rate (e.g. 3×) until speech resumes, then return to the user's rate.
- Works only for progressive files, **not for HLS** → request direct play from the server.
- Toggle per podcast plus a global default; show "time saved" in settings.
- If the tap cannot be attached, the feature switches itself off without error.
- Built last; it must not destabilize normal playback.

### 6.5 Show notes
Episode descriptions are HTML. Render them sanitized (no scripts, no remote tracking pixels;
images optional) in a read-only view. Links open in the default browser. Timestamps like
`12:34` in the notes become clickable and seek within the episode.

### 6.6 Podcast management & permissions
Subscribing to a podcast and downloading episodes happens **on the server**. Hørbar only sends
the commands. Check the user's ABS permissions and hide or disable actions the user is not
allowed to perform, with a short explanation.

### 6.7 System integration
- `MPNowPlayingInfoCenter`: title, author/podcast, cover, chapter, position, rate
- `MPRemoteCommandCenter`: play/pause/toggle, skip ±(configurable, default 15 s back / 30 s forward),
  change position, next/previous chapter
- Dock menu (`applicationDockMenu`): play/pause, skip, next chapter, the item currently playing
- Menu bar *commands* (app menu, not a status item) + keyboard shortcuts:
  Space = play/pause, ←/→ = skip, ⌘←/⌘→ = chapter, ⌘↑/⌘↓ = speed
- Restore the last item and position on launch (paused)

## 7. UI outline
- **Sidebar**: Home · libraries (books/podcasts, with icons) · Series · Authors · Podcasts management
- **Content**: cover grid (resizable) or list, toolbar search, sort & filter
- **Detail**: large cover, metadata, description, chapters/episodes, play/continue button,
  series context ("Book 3 of 7")
- **Player bar** at the bottom of the window (always visible while something plays):
  cover, title, chapter, scrubber, controls, speed. Click to expand to a full player view.
- Visual style: native macOS 26 (Liquid Glass where it fits), covers as the main visual element.

## 8. Quality
- Unit tests for API decoding (fixtures from the real server), timeline mapping, sync logic,
  silence detection thresholds
- Manual test checklist per phase in ROADMAP.md
- Accessibility: VoiceOver labels on all controls, full keyboard navigation
- No crashes on a lost network connection; clear offline state
