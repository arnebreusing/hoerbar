# Hørbar

A native macOS client for [Audiobookshelf](https://www.audiobookshelf.org) — listen to the
audiobooks and podcasts on your self-hosted server with a real Mac app.

> **Status: early development — not usable yet.**

*Hørbar* is Danish/Norwegian for "audible".

## Planned features (1.0)
- Sign in with username/password or OpenID Connect
- Browse libraries, series, authors; search
- Streaming playback with chapters, variable speed and progress sync
- Continue series
- Podcasts: episodes, show notes, subscription management, silence trimming
- Media keys, Now Playing, Dock menu, keyboard shortcuts
- English and German UI

## Requirements
- macOS 26 or later
- An Audiobookshelf server

## Development
See [`docs/CONCEPT.md`](docs/CONCEPT.md), [`docs/ROADMAP.md`](docs/ROADMAP.md),
[`docs/API_NOTES.md`](docs/API_NOTES.md) and [`docs/DECISIONS.md`](docs/DECISIONS.md).

### Local builds and the Keychain prompt
`xcodebuild` ad-hoc signs every build; macOS ties the Keychain "Always allow" dialog to the code
signature, so each rebuild asks again (and on the demo server the ~1 h token expiry plus the
guest account's missing refresh token deletes the stored credentials, prompting on next launch
too). For a stable, prompt-free dev loop, sign with a fixed identity — in Xcode: Signing &
Capabilities → "Sign to Run Locally" (Apple ID), or a self-signed code-signing certificate from
Keychain Access → Certificate Assistant → "Code Signing". Details: `docs/DECISIONS.md` D13.

## Download
Pre-built apps (unsigned, ad-hoc signed) are attached as an artifact to every CI run on a
branch — see the **Actions** tab, download `Hoerbar.zip`, unzip.
Tagged releases (`v*`) additionally publish the zip as a GitHub Release.

> **macOS Gatekeeper:** the build is not notarized (needs a paid Apple Developer account).
> On first launch macOS may block it. Right-click the app → **Open**, or run:
> `xattr -d com.apple.quarantine ~/Downloads/Hoerbar.app`


## License
[MIT](LICENSE). Hørbar is an independent project and not affiliated with Audiobookshelf.
