import SwiftUI
import AppKit
import HoerbarKit

@main
struct HoerbarApp: App {
    @State private var auth = AuthManager()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView(auth: auth)
                .task {
                    await auth.restoreSession()
                }
        }
        .commands {
            CommandMenu("Playback") {
                Button("Play/Pause") {
                    appDelegate.playerEngine?.togglePlayPause()
                }
                .keyboardShortcut(.space)
                Button("Back 15s") { appDelegate.playerEngine?.skip(by: -15) }
                    .keyboardShortcut(.leftArrow)
                Button("Forward 30s") { appDelegate.playerEngine?.skip(by: 30) }
                    .keyboardShortcut(.rightArrow)
                Button("Previous Chapter") { appDelegate.playerEngine?.previousChapter() }
                    .keyboardShortcut(.leftArrow, modifiers: .command)
                Button("Next Chapter") { appDelegate.playerEngine?.nextChapter() }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Slower") {
                    if let e = appDelegate.playerEngine { e.playbackSpeed = max(0.5, e.playbackSpeed - 0.25) }
                }
                .keyboardShortcut(.downArrow, modifiers: .command)
                Button("Faster") {
                    if let e = appDelegate.playerEngine { e.playbackSpeed = min(3.0, e.playbackSpeed + 0.25) }
                }
                .keyboardShortcut(.upArrow, modifiers: .command)
            }
        }
    }
}

/// Dock menu with playback controls.
final class AppDelegate: NSObject, NSApplicationDelegate {
    var playerEngine: PlaybackEngine?

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        guard let engine = playerEngine else { return menu }
        menu.addItem(withTitle: engine.isPlaying ? "Pause" : "Play", action: #selector(toggle), keyEquivalent: "")
        menu.addItem(withTitle: "Back 15s", action: #selector(back), keyEquivalent: "")
        menu.addItem(withTitle: "Forward 30s", action: #selector(fwd), keyEquivalent: "")
        menu.addItem(withTitle: "Previous Chapter", action: #selector(prevCh), keyEquivalent: "")
        menu.addItem(withTitle: "Next Chapter", action: #selector(nextCh), keyEquivalent: "")
        if engine.itemId != nil {
            menu.addItem(.separator())
            menu.addItem(withTitle: "Now playing: \(engine.itemTitle)", action: nil, keyEquivalent: "")
        }
        for item in menu.items { item.target = self }
        return menu
    }

    @objc private func toggle() { playerEngine?.togglePlayPause() }
    @objc private func back() { playerEngine?.skip(by: -15) }
    @objc private func fwd() { playerEngine?.skip(by: 30) }
    @objc private func prevCh() { playerEngine?.previousChapter() }
    @objc private func nextCh() { playerEngine?.nextChapter() }
}

struct ContentView: View {
    @Bindable var auth: AuthManager

    var body: some View {
        Group {
            if case .loggedIn = auth.state {
                AppShellView(auth: auth)
            } else {
                OnboardingView(auth: auth)
            }
        }
    }
}
