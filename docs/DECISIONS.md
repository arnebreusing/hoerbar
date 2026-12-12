# Hørbar — Decisions Log

Lightweight record of concrete decisions made during implementation, beyond the big
architectural choices already listed in `CONCEPT.md` §2. Newest last.

Format per entry: **Date · Decision · Why**

---

## 2026-12-11

### D1 — Public demo server for API verification and CI
Use `https://audiobooks.dev` (login `demo`/`demo`, ABS 2.38.0) as the default target for
`api-probe` and CI. Private server credentials stay in `TestConfig.local.json` (gitignored).
*Why:* no secrets in the repo or CI logs; reproducible API verification for everyone.

### D2 — Direct play via POST body, not query string
`POST /api/items/:id/play` with JSON body `{ "forceDirectPlay": true, "mediaPlayer": "hoerbar" }`.
`?forceDirectPlay=1` as a query parameter returns 404 on ABS 2.38.0.
*Why:* direct play gives per-file tracks with cumulative `startOffset` — required for the
multi-file timeline. HLS is the server default but cannot be silence-trimmed.

### D3 — No `expanded=1` on `GET /api/items/:id`
On ABS 2.38.0, `?expanded=1` returns 404. Plain `GET /api/items/:id` returns the full item.
*Why:* verified against the demo server; avoids a dead parameter.

### D4 — DTOs decode leniently
Custom `Codable` implementations that accept flexible types (e.g. chapter `id` as Int or
String) and skip unknown fields. ABS responses contain many fields we don't need.
*Why:* forward-compatible with server version differences; avoids decode failures on
fields like `permissions` (nested object, not `[String: Bool]`).

### D5 — CI on `macos-26` runner with three steps
`swift test` → `swift run api-probe` (live, demo server) → `xcodebuild`.
*Why:* catches package regressions, live API drift, and app build breakage in one run.

### D6 — Folder-synchronized Xcode groups, hand-maintained `project.pbxproj`
Files are added by creating them in `Hoerbar/`; the `pbxproj` is committed and edited only
when Xcode is unavailable. Package product dependency lives in the Frameworks build phase
only — not as a child of the Products group (causes `unrecognized selector` in xcodebuild).
*Why:* AGENTS.md rule; the Products-group pitfall was verified via CI failure logs.

### D7 — Maintainer tests via CI artifacts, no local Xcode
The maintainer's environment has no Xcode. App testing happens by downloading the
ad-hoc-signed `Hoerbar.zip` artifact from GitHub Actions runs (retention 7 days).
Local `xcodebuild`/Xcode steps in the ROADMAP are therefore verified by CI only.
*Why:* recorded so future sessions don't assume a local Mac build is possible here.

### D8 — Auth tokens in Keychain only; session restore via `/api/me`
Tokens are stored with `SecItem*` under a fixed service name (accessible after first unlock).
On launch, the stored access token is verified with `GET /api/me`; on failure the stored
credentials are dropped and the user lands on onboarding.
*Why:* AGENTS.md rule (Keychain only, never UserDefaults/files); `/api/me` is the cheapest
validity check.

### D9 — Single-flight token refresh on 401, rotated tokens persisted
On any 401 (except login), the client does one `POST /auth/refresh` (concurrent callers
share the same task), retries the request once, and reports rotated tokens via a handler
that writes them back to the Keychain.
*Why:* ABS ≥ 2.26 rotates refresh tokens; losing the rotated pair would log the user out.

### D10 — Lenient DTO decoding everywhere; search results lack plain `id`
ABS responses vary by endpoint and version (search entries use `libraryItemId` or omit `id`;
`authors` is plural in search but the authors endpoint also uses `authors`; chapter ids are Int).
All DTOs decode with fallbacks and never throw on unknown/missing fields.
*Why:* verified against audiobooks.dev 2.38.0 — strict decoding broke on real responses.

### D11 — Now Playing artwork via `MPMediaItemArtwork(image:)`, never a provider closure
`MPMediaItemArtwork(boundsSize:imageProvider:)` invokes the closure on MediaPlayer's internal
queue (`*/accessQueue`); a closure inferred `@MainActor` there crashes with
`dispatch_assert_queue` / `EXC_BREAKPOINT` (observed in crash reports on macOS 26.7.2).
On macOS the SDK only offers `init(boundsSize:requestHandler:)` (`init(image:)` does not exist),
so the artwork is built in a `nonisolated static` helper whose closure captures only `Data`
and is therefore safe to call on MediaPlayer's queue.
*Why:* crash repro 2026-12-12, fixed via nonisolated artwork helper.

### D12 — Stream auth via `?token=` query param on direct-play track URLs
`AVPlayerItem` loads track URLs without HTTP headers, and ABS file endpoints return 401 without
auth, so the access token is appended as `?token=` when a session's `contentUrl` is resolved
(`StreamURL.authenticated`, unit-tested). Known limitation: the token is snapshotted at session
load and on 2.38.0 access tokens live ~1 h, so very long playback without a seek can stall once
the token expires (the demo guest account cannot refresh at all). A resource-loader delegate
with live token refresh is the follow-up if this bites in practice.
*Why:* verified against audiobooks.dev 2.38.0 — file URL returns 401 without token, 206 with `?token=`.

### D13 — Keychain prompt on every launch with ad-hoc signed builds
macOS keys the "Always allow" Keychain trust on the app's designated requirement (code signature).
`xcodebuild` ad-hoc signs every build, so each rebuild has a new hash and the Keychain access
prompt returns even after "Always allow". Additionally, the demo server (audiobooks.dev) issues
~1 h access tokens and the guest account has a null refreshToken, so a failed `restoreSession`
deletes the stored credentials — the next launch creates a fresh Keychain item, which prompts
again even with an unchanged signature.
*Fix for local dev:* sign with a stable identity (Xcode: Signing & Capabilities → "Sign to Run
Locally" with an Apple ID, or a self-signed code-signing certificate via Keychain Access →
Certificate Assistant), then "Always allow" sticks across rebuilds. Against your own server
the refresh token keeps the Keychain entry alive, so there is no repeated prompt. Release
builds stay unsigned per the release plan (see README).
