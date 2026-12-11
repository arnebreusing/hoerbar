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
- Response shape (verified 2.38.0):
  ```json
  {
    "app": "audiobookshelf",
    "isInit": true,
    "language": "en-us",
    "serverVersion": "2.38.0",
    "authMethods": ["local"],
    "authFormData": { "authLoginCustomMessage": "..." }
  }
  ```
- Note: version field is `serverVersion`, NOT `version`.

### `POST /login`
- Body: `{ "username": "...", "password": "..." }`, HTTP 200 on success.
- Response (verified 2.38.0): top-level object with `user`, `serverSettings`,
  `userDefaultLibraryId`, `Source`, `ereaderDevices`.
  **Tokens are inside the `user` object**, not at the top level:
  ```json
  {
    "user": {
      "id": "b02c37e8-...",
      "username": "demo-66f09405-...",
      "type": "guest",
      "accessToken": "<JWT>",
      "refreshToken": null,
      "permissions": { ... }
    },
    "serverSettings": { "version": "2.38.0", ... }
  }
  ```
- Demo user is type `guest` with `refreshToken: null` — guest accounts may not get a
  refresh token. Root/normal users on ABS ≥ 2.26 should get both access + refresh JWT.

## Libraries & items
_tbd_

## Playback sessions
_tbd_

## Progress
_tbd_

## Podcasts
_tbd_

## Surprises / version differences
- ABS ≥ 2.18.0: web client under `/audiobookshelf`, API still at root paths.
- ABS ≥ 2.26.0: JWT access + refresh tokens. Tokens live inside the `user` object of the
  `/login` response (not top-level).
- `GET /status` uses `serverVersion` (not `version`).
- Demo server (audiobooks.dev) runs 2.38.0, demo account is `guest` type with null refreshToken.
