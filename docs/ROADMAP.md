# Hørbar — Roadmap

## Current status
_Update this section at the end of every session (max ~10 lines)._

### Known open issues (documented 2026-12-12 after reset to a3b1b83)
- Resume: playback briefly shows the right position, then restarts at 0 — seeking a freshly
  inserted AVPlayerItem while its status is .unknown is a no-op (needs seek-after-readyToPlay).
- Chapter jump via chapter list does not seek (same root cause as resume).
- Book covers render square-cropped in grids (should be 2:3); podcast covers 1:1 are fine.
- Player bar floats but its vertical position was unstable across layout experiments
  (ZStack/HStack); at a3b1b83 it sits at the window bottom.
- Detail panel: static third column at a3b1b83 (preferred); floating overlay variant was
  reverted — decide design before re-attempting.
- Keychain prompt on every local build (ad-hoc signing) — see DECISIONS D13.
- audiobooks.dev rate-limits/blocks (Crowdsec 403) after request bursts; use own server via
  TestConfig.local.json for probes.

- Phase 6 (podcasts) core done: podcast detail embeds episodes, play episode via /play/:episodeId
  (direct), episode progress (GET/PATCH /api/me/progress/:itemId/:episodeId), sanitized show
  notes. Subscription management TODO. CI green: 32/28+ tests.
- Bugfix 2026-12-12: playback was broken client-side — direct-play file URLs returned 401
  because AVPlayer sends no auth headers; access token is now appended as ?token= (StreamURL,
  unit-tested; verified live on audiobooks.dev: 401 without, 206 with). Added sidebar
  "Log out" button (AuthManager.logout existed but had no UI). Build green; 37 tests pass
  except KeychainTokenStore, which fails in this shell env on a clean tree too (CI green).
  Known: access tokens live ~1h on ABS 2.38.0; demo guest cannot refresh (see DECISIONS D12).
- Bugfixes 2026-12-12 (debug session): restored session no longer auto-plays (rate only applied
  while playing); detail views reload on item change (.task(id:)); logout moved to a toolbar
  icon; library search field added. Keychain prompt per build = ad-hoc signing, see DECISIONS D13.
- Bugfixes 2026-12-12 (debug session 2): podcast episodes/show notes failed to load because
  `publishedAt` arrives as epoch-millis number, not string (fixed + unit-tested, API_NOTES);
  login fields submit on Enter; podcast detail chosen by item mediaType, not sidebar selection;
  CoverLoader uses a dedicated URLSession (10 connections/host).
- Bugfix 2026-12-12 (debug session 3): search results decoded wrong — ABS wraps entries as
  { libraryItem } / { series, books } with flat media; fixed + unit-tested. Note: audiobooks.dev
  rate-limits (HTTP 403) after bursts of API probes — checkServer test fails while limited.
- Anti-Crowdsec 2026-12-12: podcast detail now loads all episode progress via one `/api/me`
  (mediaProgress[].episodeId) instead of one request per episode; CoverLoader caps parallel
  cover downloads at 4. Keeps request bursts low so the demo server's Crowdsec doesn't block.
- Bugfix 2026-12-12 (debug session 4): play/playEpisode now resume at the session's saved
  currentTime instead of 0; item detail shows description (sanitized HTML), progress bar and
  "Resume from …" button; sidebar has a server header.
- UI rework 2026-12-12 (design feedback): covers keep media-type aspect (podcast 1:1, book 2:3)
  incl. placeholder; player bar transport buttons restyled (play = filled tint circle);
  expanded player sheet removed; episode rows get a round tint play button; grid cells show
  author line. Inspired by Apple Music / Pocket Casts layouts.
  Next: finish Phase 6 (subscribe/check-new/download) or Phase 7 (silence trimming).

---

Each phase ends with a working, buildable app and a short manual test (☐ Test).
One phase may take several sessions; one session should not span more than one phase.

## Phase 0 — Setup & API verification
- [x] Create Xcode project `Hoerbar` (macOS App, SwiftUI, macOS 26, Swift 6, strict concurrency,
      folder-synchronized groups), display name "Hørbar", bundle ID `com.arnebreusing.hoerbar`
- [x] Create local Swift package `HoerbarKit` (library + test target) and link it to the app
- [x] `.gitignore`, `LICENSE` (MIT), `README.md` skeleton (initial repo setup)
- [x] Add `Localizable.xcstrings` (en source, de)
- [x] Small CLI or test helper that reads `TestConfig.local.json` (server URL, user, password)
      and calls the endpoints from CONCEPT.md §5 against the real server
- [x] Record server version, verified endpoints, request/response shapes and surprises in
      `docs/API_NOTES.md` (verified against audiobooks.dev 2.38.0 via CI api-probe)
- [ ] ☐ Test: app launches with an empty window; `swift test` passes (CI green; manual launch test via downloaded artifact pending — no local Xcode, see DECISIONS.md D7)

## Phase 1 — Connect & log in
- [x] Onboarding: enter server URL, normalize it, check `/status`, show server version and
      available auth methods
- [x] Username/password login, tokens in Keychain, logout
- [x] Session restore on launch (Keychain → `/api/me`)
- [x] Automatic token refresh on 401 (`POST /auth/refresh`, single-flight, rotated tokens
      persisted to Keychain)
- [x] OIDC login with PKCE via `ASWebAuthenticationSession`, redirect `hoerbar://oauth`
      (URL scheme in Info.plist); in-app hint that the admin must allow the redirect URI
- [x] ☐ Test: login with password via CI artifact; restart → still logged in (Keychain);
      logout works. OIDC needs a server with OIDC configured (manual).

## Phase 2 — Browse the library
- [x] Sidebar with libraries (book and podcast libraries marked differently)
- [x] Home: personalized shelves (continue listening, continue series, recently added, …)
- [x] Library grid with paging; image cache for covers (CoverLoader, in-memory)
- [x] Search endpoint wired (`/api/libraries/:id/search`) + `.searchable` field in the library
      view (debounced; shows books/podcasts/series/authors)
- [x] Book detail: metadata, chapters
- [x] Series and authors views (list)
- [ ] ☐ Test: large library scrolls smoothly; search finds books, authors, series (manual via CI artifact)

## Phase 3 — Playback engine
- [x] `PlaybackEngine` with play session (`/play`), direct play preferred (`forceDirectPlay` body)
- [x] Multi-file timeline mapping + unit tests (seek across file boundaries both ways, roundtrip)
- [x] Chapters: current chapter, jump to chapter, next/previous
- [x] Skip back/forward (15s/30s), scrubber with global time
- [x] Variable speed (pitch-corrected `.timeDomain`, presets 0.5–3.0×)
- [x] Progress sync (15s interval, pause, seek, close), session close, unsynced time kept on failure
- [x] Resume last played on launch: local position vs server progress (`/api/me/progress/:id`),
      newer wins; loaded paused. Position persisted to UserDefaults on every sync.
- [x] Player bar + expanded player view
- [ ] ☐ Test: play a multi-file book, seek across files, change speed, quit and relaunch → resumes
      at the right position; progress visible in the ABS web UI (manual via CI artifact)

## Phase 4 — System integration
- [x] Now Playing info incl. cover and chapter (MPNowPlayingInfoCenter, position ticks ~1/s)
- [x] Remote commands: media keys, AirPods, Control Center (play/pause, skip ±15/30s,
      next/prev chapter, changePlaybackPosition)
- [x] Dock menu with playback controls + current item (applicationDockMenu)
- [x] App menu commands + keyboard shortcuts (Space, ←/→ skip, ⌘←/⌘→ chapter, ⌘↑/⌘↓ speed)
- [x] Restore last item on launch (paused) — done in Phase 3
- [ ] ☐ Test: control playback only via media keys, AirPods and Dock menu (manual via CI artifact)

## Phase 5 — Series
_Skipped for now (maintainer decision, 2026-12-12). Revisit before 1.0._
- [ ] "Continue series" shelf on Home
- [ ] Series detail with reading order and progress per book
- [ ] When a book finishes: mark finished, offer "next in series" (or play it automatically,
      setting)
- [ ] ☐ Test: finish the last minute of a series book → next book is offered and starts correctly

## Phase 6 — Podcasts
- [x] Podcast library: podcasts as items; podcast detail embeds `media.episodes`
      (no separate episodes endpoint needed on 2.38.0)
- [x] Play episodes (`POST /api/items/:id/play/:episodeId`, direct play body works too)
- [x] Episode progress: `GET /api/me/progress/:itemId/:episodeId` (404 → none),
      update via `PATCH /api/me/progress/:itemId[/:episodeId]` (`{ isFinished, currentTime }`)
- [x] Show notes: sanitized HTML (scripts/handlers/javascript: stripped, unit-tested),
      rendered read-only via NSAttributedString HTML
- [ ] Clickable timestamps in show notes (seek) — TODO
- [ ] Subscription management: search, subscribe, check new episodes, download episodes on
      the server, auto-download settings, unsubscribe — with permission checks
- [ ] ☐ Test: play a podcast episode, mark played, progress visible in ABS web UI

## Phase 7 — Silence trimming (experimental)
- [ ] Spike: `MTAudioProcessingTap` on a direct-play item; log RMS levels
- [ ] Silence detection (threshold + minimum duration) with unit-tested logic
- [ ] Rate boost during silence; restore user rate; works together with sync (`timeListened`)
- [ ] Toggle per podcast + global default; "time saved" statistic
- [ ] Auto-disable if the tap is unavailable (e.g. HLS)
- [ ] ☐ Test: talk-heavy podcast with pauses sounds natural; no glitches at chapter/track edges

## Phase 8 — Polish & release 1.0
- [ ] Settings window (skip intervals, default speeds, silence trimming, auto-play next in series)
- [ ] Error and offline states everywhere; empty states
- [ ] Complete German translation; VoiceOver pass; keyboard navigation pass
- [ ] App icon
- [ ] README with screenshots, build instructions, OIDC setup note for server admins
- [ ] GitHub release (unsigned build; README explains how to open it on macOS)
- [ ] ☐ Test: fresh install on a second Mac/user account from the release build

## Later
Offline downloads · multiple servers/accounts · sleep timer · bookmarks · e-books ·
backport to macOS 14/15 (search for `// macOS26:`) · signing & notarization
