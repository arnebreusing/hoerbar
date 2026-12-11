# Audiobookshelf API — verified notes

Filled in during Phase 0 and kept up to date. Only write down behaviour that was verified
against a real server (note the server version) or in the server source code.

## Public demo server

- URL: `https://audiobooks.dev` (hosted by @Vito0912, linked from the official ABS docs/readme)
- Login: `demo` / `demo` (regular user account, not root)
- Since ABS v2.18.0 the standard Docker/Debian builds serve the web client under the
  `/audiobookshelf` subfolder, but the API still answers at the root paths
  (`/status`, `/login`, `/api/...`) for mobile/third-party clients.
- Use this for CI and local probing — no private credentials needed:
  `swift run api-probe` (falls back to the demo automatically without TestConfig.local.json)

Server version tested: _tbd — run `swift run api-probe`_

## Auth

### `GET /status`
- No auth required.
- Response: `{ "version": "x.y.z", "isInit": bool, "mediaType": "book"|"podcast" }`
- Verified: pending live probe against audiobooks.dev.

### `POST /login`
- Body: `{ "username": "...", "password": "..." }`
- Response (ABS ≥ 2.26): `{ "user": {...}, "accessToken": "...", "refreshToken": "..." }`
  (older versions return `userToken` instead of JWT pair — to be verified per server version)
- Verified: pending live probe against audiobooks.dev.

## Libraries & items
_tbd_

## Playback sessions
_tbd_

## Progress
_tbd_

## Podcasts
_tbd_

## Surprises / version differences
- ABS ≥ 2.18.0: web client served under `/audiobookshelf`, API still at root.
- ABS ≥ 2.26.0: JWT access + refresh tokens instead of single `userToken`.
