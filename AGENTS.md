# AGENTS.md — Hørbar

Instructions for AI coding agents (Claude Code, Mistral Vibe, etc.) working on this repo.
Read this file fully at the start of every session. Keep it short; details live in `docs/`.

## What this is
Hørbar is a native macOS client (SwiftUI, Dock app with a window — **not** a menu bar app)
for self-hosted [Audiobookshelf](https://www.audiobookshelf.org) servers: audiobooks and podcasts.

- Product & architecture: `docs/CONCEPT.md`
- Step-by-step plan with status: `docs/ROADMAP.md`
- Verified API notes (you maintain this): `docs/API_NOTES.md`
- Implementation decisions log: `docs/DECISIONS.md`

## Session workflow (important — saves tokens and keeps context small)
1. Read `docs/ROADMAP.md` → section "Current status". Work only on the next open step(s).
2. Read only the files you need for that step. Do not explore the whole repo.
3. Finish a step completely: code + tests + build passing.
4. At the end of the session: tick the checkboxes in `docs/ROADMAP.md`, update "Current status"
   (max ~10 lines: what is done, what is next, known issues), and commit.
5. If a step turns out bigger than expected, split it in ROADMAP.md instead of doing it halfway.

## Build & test
- Core logic: `swift test --package-path HoerbarKit`
- App: `xcodebuild -project Hoerbar.xcodeproj -scheme Hoerbar -destination 'platform=macOS' build 2>&1 | grep -E "error:|warning:" | head -40`
- Always filter build output as above; never dump full xcodebuild logs into the context.
- If the same build error survives 3 fix attempts, stop and describe the problem instead of looping.

## CI workflow
- Run `swift test --package-path HoerbarKit` and the `xcodebuild` above **locally first**;
  push only when a roadmap step is complete and green locally.
- CI (`.github/workflows/ci.yml`) runs on push to `main` and on pull requests only.
  Doc-only changes (`docs/**`, `**.md`, `LICENSE`) are ignored via `paths-ignore`.
  The live `api-probe` runs only on `workflow_dispatch` or when files under
  `HoerbarKit/Sources/**/API/**` change (detected in the `changes` job).
- Wait for CI with `gh run watch --exit-status` (add `--repo arnebreusing/hoerbar` when needed).
- On failure read only the tail: `gh run view <run-id> --log-failed | tail -60`.

## Rules
- Language: all code, comments, commit messages, README and docs in **English**.
  UI strings are localized (English source, German translation) via `Localizable.xcstrings`.
  Never hard-code user-facing strings.
- Swift 6, strict concurrency, SwiftUI, `@Observable`. Deployment target: macOS 26.
- Any API that requires macOS 26 (e.g. Liquid Glass styling) gets a `// macOS26:` comment
  so it can be found later for backporting to macOS 14/15. Prefer APIs available on macOS 14
  when they are equally good.
- Business logic goes into the `HoerbarKit` Swift package (testable without UI).
  The app target contains views and platform glue only.
- The Xcode project uses folder-synchronized groups: add files by creating them in the folder.
  Do not hand-edit `project.pbxproj` unless there is no other way.
- No third-party dependencies without asking the maintainer first.
- No analytics, no tracking, no network calls except to the user's Audiobookshelf server
  (and links the user opens explicitly).
- Never commit server URLs, usernames, tokens or test credentials. Local test config goes into
  `TestConfig.local.json` (gitignored).
- Tokens are stored in the Keychain only, never in UserDefaults or files.
- The Audiobookshelf API docs (api.audiobookshelf.org) are incomplete. When unsure, check the
  server source (github.com/advplyr/audiobookshelf) and record verified behaviour in
  `docs/API_NOTES.md`. Do not guess endpoints. Record implementation decisions in
  `docs/DECISIONS.md`.
- Open-source clients (e.g. the official app, ShelfPlayer) may be read for understanding;
  do not copy code unless the license is compatible and attribution is added.

## Commits
Conventional, short, English: `feat(player): map multi-file tracks to a global timeline`.
One logical change per commit.
