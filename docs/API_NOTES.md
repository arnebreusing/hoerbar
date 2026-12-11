# Audiobookshelf API — verified notes

Filled in during Phase 0 and kept up to date. Only write down behaviour that was verified
against a real server (note the server version) or in the server source code.

Server version tested: _tbd — run `swift run api-probe` with a TestConfig.local.json_

## Auth

### `GET /status`
- No auth required.
- Response: `{ "version": "x.y.z", "isInit": bool, "mediaType": "book"|"podcast" }`
- Verified: pending real-server test.

### `POST /login`
- Body: `{ "username": "...", "password": "..." }`
- Response (ABS ≥ 2.26): `{ "user": {...}, "accessToken": "...", "refreshToken": "..." }`
  (older versions return `userToken` instead of JWT pair — to be verified per server version)
- Verified: pending real-server test.

## Libraries & items
_tbd_

## Playback sessions
_tbd_

## Progress
_tbd_

## Podcasts
_tbd_

## Surprises / version differences
_tbd_
