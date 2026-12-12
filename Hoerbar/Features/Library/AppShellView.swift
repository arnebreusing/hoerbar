import SwiftUI
import HoerbarKit

/// Main app shell: sidebar (Home, libraries, series, authors) + content.
struct AppShellView: View {
    let auth: AuthManager
    @State private var libraryManager: LibraryManager
    @State private var coverLoader: CoverLoader
    @State private var playerEngine: PlaybackEngine
    private let nowPlaying = NowPlayingBridge()
    @State private var selection: SidebarItem? = .home
    @State private var selectedItemId: String?

    init(auth: AuthManager) {
        self.auth = auth
        _libraryManager = State(initialValue: auth.makeLibraryManager())
        _coverLoader = State(initialValue: auth.makeCoverLoader())
        _playerEngine = State(initialValue: auth.makePlaybackEngine())
        let engine = auth.makePlaybackEngine()
        _playerEngine = State(initialValue: engine)
        nowPlaying.attach(engine: engine, coverLoader: auth.makeCoverLoader(), serverURL: auth.serverURL)
        engine.nowPlayingBridge = nowPlaying
        Task { @MainActor in PlayerAccess.engine = engine }
    }

    enum SidebarItem: Hashable, Identifiable {
        case home
        case library(id: String)
        case series
        case authors

        var id: String {
            switch self {
            case .home: return "home"
            case .library(let id): return "lib-\(id)"
            case .series: return "series"
            case .authors: return "authors"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hørbar").font(.title3.bold())
                        Text(auth.serverURL.host ?? auth.serverURL.absoluteString)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(.vertical, 4)
                }
                Section("Home") {
                    Label("Home", systemImage: "house").tag(SidebarItem.home)
                }
                Section("Libraries") {
                    ForEach(libraryManager.libraries) { lib in
                        Label(lib.name, systemImage: lib.mediaType == "podcast" ? "waveform" : "books.vertical")
                            .tag(SidebarItem.library(id: lib.id))
                    }
                }
                Section("Browse") {
                    Label("Series", systemImage: "list.bullet").tag(SidebarItem.series)
                    Label("Authors", systemImage: "person").tag(SidebarItem.authors)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 220)
            .task {
                await libraryManager.loadLibraries()
                await libraryManager.loadHome()
                await playerEngine.restoreLastPlayed()
            }
        } content: {
            Group {
                switch selection {
                case .home, .none:
                    HomeShelvesView(manager: libraryManager, coverLoader: coverLoader, serverURL: auth.serverURL) { itemId in
                        selectedItemId = itemId
                    }
                case .library(let id):
                    LibraryItemsView(manager: libraryManager, libraryId: id, coverLoader: coverLoader, serverURL: auth.serverURL) { itemId in
                        selectedItemId = itemId
                    }
                case .series:
                    SeriesListView(manager: libraryManager)
                case .authors:
                    AuthorsListView(manager: libraryManager)
                }
            }
        } detail: {
            if let selectedItemId {
                let isPodcast = libraryManager.mediaType(of: selectedItemId) == "podcast"
                if isPodcast {
                    PodcastDetailView(itemId: selectedItemId, auth: auth, coverLoader: coverLoader, engine: playerEngine)
                } else {
                    ItemDetailView(itemId: selectedItemId, auth: auth, coverLoader: coverLoader, engine: playerEngine)
                }
            } else {
                Text("Select an item")
                    .foregroundStyle(.secondary)
            }
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    Task { await logout() }
                } label: {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                }
                .help(String(localized: "app.logout"))
            }
        }
            if playerEngine.itemId != nil {
                PlayerBarView(engine: playerEngine, coverLoader: coverLoader, serverURL: auth.serverURL)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
            }
        }
    }

    private func logout() async {
        await playerEngine.stop()
        PlayerAccess.engine = nil
        await LastPlayedStore().clear()
        await auth.logout()
    }
}
