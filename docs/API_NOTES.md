# Audiobookshelf API — verified notes

Filled in during Phase 0 and kept up to date. Only write down behaviour that was verified
against a real server (note the server version) or in the server source code.

## Public demo server

- URL: `https://audiobooks.dev` (hosted by @Vito0912, linked from the official ABS docs/readme)
- Login: `demo` / `demo` (regular user account, type `guest`)
- Since ABS v2.18.0 the standard Docker/Debian builds serve the web client under the
  `/audiobookshelf` subfolder, but the API still answers at the root paths
  (`/status`, `/login`, `/api/...`) for mobile/third-party clients.
- Use this for CI and local probing — no private credentials needed:
  `swift run api-probe` (falls back to the demo automatically without TestConfig.local.json)

Server version tested: **2.38.0** (audiobooks.dev, verified 2026-12-11 via CI)

## Auth

### `GET /status`
- No auth required. HTTP 200.
- Response:
  ```json
  { "app": "audiobookshelf", "isInit": true, "language": "en-us",
    "serverVersion": "2.38.0", "authMethods": ["local"], "authFormData": {...} }
  ```
- Note: version field is `serverVersion`, NOT `version`.

### `POST /login`
- Body: `{ "username": "...", "password": "..." }`, Content-Type: application/json.
- Response: top-level object with `user`, `serverSettings`, `userDefaultLibraryId`, `Source`, `ereaderDevices`.
  **Tokens are inside the `user` object**:
  ```json
  { "user": { "id": "...", "username": "demo-...", "type": "guest",
              "accessToken": "<JWT>", "refreshToken": null, "permissions": {...} } }
  ```
- Demo user is type `guest` with `refreshToken: null` — guest accounts don't get a refresh token.
  Root/normal users on ABS ≥ 2.26 should get both access + refresh JWT.
- Auth for subsequent API calls: `Authorization: Bearer <accessToken>`.

### `POST /auth/refresh`
- ABS ≥ 2.26: refresh tokens are valid ONLY on this endpoint (CVE-2026-73085, fixed 2.36.0).
- Send the refresh token as `Authorization: Bearer <refreshToken>`, empty JSON body.
- Returns a new token pair `{ "accessToken": "...", "refreshToken": "..." }` (rotation).

### OIDC (native apps, PKCE)
- Authorization: `GET /auth/openid?client_id=Audiobookshelf-App&redirect_uri=hoerbar://oauth
  &response_type=code&code_challenge=…&code_challenge_method=S256&state=…` in a web session
  (ASWebAuthenticationSession shares the cookie store).
- IdP redirects to `hoerbar://oauth?code=…&state=…` — validate scheme, host and state strictly.
- Exchange: `GET /auth/openid/callback?state=…&code=…&code_verifier=…&x-return-tokens=true`
  with the same cookie session → returns the `/login`-shaped response (user incl. tokens).
- Admin must add `hoerbar://oauth` under Settings → Authentication → Allowed Mobile Redirect URIs.

## Libraries & items

### `GET /api/me`
- Bearer auth. Returns the full user object (same shape as login user), **including
  `mediaProgress`: an array of all progress entries** — podcast entries carry `episodeId`.
  Use this for episode progress lists: one request instead of one per episode
  (request bursts trip Crowdsec/rate limits on some servers).

### `GET /api/libraries`
- Bearer auth. Response: `{ "libraries": [{ "id": "...", "name": "Audiobooks", "mediaType": "book" }, ...] }`
- Demo has 4 libraries: Audiobooks (book), Podcasts (podcast), Books (book), Audio Test only (book).

### `GET /api/libraries/:id/personalized`
- Bearer auth. Returns array of shelves: `{ "id": "...", "label": "Continue Listening",
  "type": "book", "entities": [...] }`
- Shelf types seen: `book`, `series`, `authors`. Entity types differ (series/authors have
  `name` not `media.metadata.title`).

### `GET /api/libraries/:id/items?limit=N`
- Bearer auth. Paged: `{ "results": [...], "total": 13, "limit": 5, "page": 0 }`
- Each result: `{ "id": "...", "mediaType": "book", "media": { "metadata": { "title": "...",
  "authorName": "...", ... } } }`

### `GET /api/libraries/:id/search?q=...&limit=N`
- Bearer auth. HTTP 200. Top-level keys (verified 2.38.0 + ABS source `libraryItemsBookFilters.search`):
  `book`, `series`, `authors`, `podcast`, `tags`, `genres`, `narrators`.
- **Wrapped entries:** `book`/`podcast` are `[{ "libraryItem": { ...expanded item } }]`;
  `series` are `[{ "series": {...}, "books": [...] }]`. NOT flat item arrays.
- The embedded `media` is the **flat media object** (book: `title`, `authorName`, …), not
  `{ "metadata": {...} }` — decode both shapes.
- `authors` is PLURAL. Verified: q=aesop → 5 books, 1 series, 1 author.

### `GET /api/libraries/:id/series?limit=N` / `.../authors?limit=N`
- Bearer auth. Paged: `{ "results": [...], "total": N }`. Series/author have `id` + `name` here.

### `GET /api/items/:id`
- Bearer auth. HTTP 200. Returns the item directly (NOT wrapped).
- `?expanded=1` returns 404 on 2.38.0 — do NOT use it.
- Item shape: `{ "id": "...", "media": { "id": "...", "metadata": {...}, "coverPath": "...",
  "audioFiles": [...], "chapters": [...], "duration": 2770.0, "numTracks": 26 } }`
- Note: media uses `audioFiles` (not `audioTracks`) for the item endpoint.

### `GET /api/items/:id/cover?width=N`
- Bearer auth. HTTP 200, `Content-Type: image/webp`. Width bucket supported (80/300/600…).

## Playback sessions

### `POST /api/items/:id/play`
- Bearer auth. Without body → **HLS by default**: 1 audioTrack with
  `mimeType: "application/vnd.apple.mpegurl"`, `contentUrl: "/hls/<sessionId>/output.m3u8"`.
- **Direct play** via JSON body: `{ "forceDirectPlay": true, "mediaPlayer": "hoerbar" }` →
  HTTP 200 with one audioTrack per file:
  ```json
  { "audioTracks": [{ "index": 1, "startOffset": 0, "duration": 668.7,
                      "contentUrl": "/api/items/<itemId>/file/<ino>", "mimeType": "audio/mpeg" },
                    { "index": 2, "startOffset": 668.7, "duration": 46.55, ... }] }
  ```
- `forceDirectPlay` is a **POST body parameter** (Boolean), NOT a query param
  (`?forceDirectPlay=1` → 404).
- Direct-play `contentUrl` (`/api/items/:id/file/:ino`) **requires auth**: 401 without a token,
  206 `audio/mpeg` with `?token=<accessToken>` or a Bearer header (verified 2026-12-12).
  AVPlayer cannot send headers, so clients must put the token into the URL query.
- Access-token TTL on 2.38.0 is ~1 h (JWT `exp` ≈ `iat` + 3600 s). The demo guest account has a
  null refreshToken, so on audiobooks.dev the session cannot be refreshed and dies after ~1 h.
- Session top-level keys (after embedded `libraryItem`): `id`, `userId`, `libraryItemId`,
  `libraryId`, `mediaType`, `duration`, `currentTime`, `playMethod`, `audioTracks`,
  `chapters`, `startedAt`, `updatedAt`, `timeListening`, `deviceInfo`, `displayTitle`,
  `displayAuthor`, `coverPath`, `bookId`, `serverVersion`.
- Chapter `id` is an **Int** (0, 1, 2, ...), not a String.
- Session top-level `currentTime` = the user's saved progress for the item/episode —
  use it to resume (client passes no startAt → seek to session.currentTime).

### `POST /api/session/:id/sync`
- Bearer auth. Body: `{ "currentTime": <sec>, "timeListened": <sec>, "duration": <sec> }`.
- Call every ~15 s while playing, plus on pause/seek/close. `timeListened` = real wall-clock
  listening time since last sync (not affected by playback speed).

### `POST /api/session/:id/close`
- Bearer auth. Accepts an optional body with the same shape as sync (`currentTime`,
  `timeListened`) which the server applies as a final sync before closing.

## Progress

### `GET /api/me/progress/:itemId`
- Bearer auth. HTTP 200 with progress object or 404 if none.
- Shape: `{ "id": "...", "libraryItemId": "...", "duration": 2770.0, "progress": 0.42,
  "currentTime": 1160.0, "isFinished": false, "lastUpdate": 1797062918281 }`
- `lastUpdate` is epoch **millis**. Used for resume: server progress wins unless the local
  saved position is newer.

## Podcasts

### Podcast items
- Podcasts are library items with `mediaType: "podcast"`. `GET /api/items/:id` for a podcast
  embeds `media.episodes` directly (no separate episodes endpoint needed on 2.38.0).
- Episode shape: `{ "id", "title", "subtitle", "description" (HTML show notes), "duration",
  "publishedAt", "audioFile": { "duration", "mimeType", "ino", ... } }`.
  **Surprise (verified 2026-12-12):** `publishedAt` is epoch **millis as a number**, not an ISO
  string, and `audioFile` has **no `id`** key — strict String decoding throws and kills the whole
  `episodes` array. Decode `publishedAt` as String-or-number.
- Show notes `description` is HTML — sanitize before rendering (strip script/style,
  on* handlers, javascript: URLs).

### `POST /api/items/:id/play/:episodeId`
- Same as book play, plus episodeId in path. Direct-play body works here too.

### `GET /api/me/progress/:itemId/:episodeId`
- Episode progress, same shape as item progress (404 if none).

### `PATCH /api/me/progress/:itemId[/:episodeId]`
- Body e.g. `{ "isFinished": true }` or `{ "currentTime": 123.4 }` to mark played/unplayed
  or set position.

## Surprises / version differences
- ABS ≥ 2.18.0: web client under `/audiobookshelf`, API still at root paths.
- ABS ≥ 2.26.0: JWT access + refresh tokens inside the `user` object of `/login` response.
- `GET /status` uses `serverVersion` (not `version`).
- `GET /api/items/:id?expanded=1` → 404 on 2.38.0. Use `GET /api/items/:id` without params.
- `forceDirectPlay` must be in the POST body, not query string.
- Play session returns HLS by default; direct play gives per-file tracks with cumulative `startOffset`.
- Chapter IDs are Ints in play sessions.
- Demo server (audiobooks.dev) runs 2.38.0, demo account is `guest` type with null refreshToken.
