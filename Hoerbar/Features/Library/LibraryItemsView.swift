import SwiftUI
import HoerbarKit

/// Cover grid of a library's items with paging on scroll, plus library search.
struct LibraryItemsView: View {
    @Bindable var manager: LibraryManager
    let libraryId: String
    let coverLoader: CoverLoader
    let serverURL: URL
    let onSelectItem: (String) -> Void

    @State private var searchText = ""

    private let columns = [GridItem(.adaptive(minimum: 120, maximum: 160), spacing: 16)]

    var body: some View {
        Group {
            if let results = manager.searchResults {
                searchResultsView(results)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(manager.items) { item in
                            Button { onSelectItem(item.id) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    CoverImage(itemId: item.id, loader: coverLoader, serverURL: serverURL, width: 300, mediaType: item.mediaType)
                                    Text(item.media?.metadata?.title ?? "—")
                                        .font(.caption)
                                        .lineLimit(2)
                                    if let author = item.media?.metadata?.authorName {
                                        Text(author)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .onAppear {
                                if item.id == manager.items.last?.id, manager.hasMoreItems, !manager.isLoading {
                                    Task { await manager.loadItems(reset: false) }
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .searchable(text: $searchText, prompt: String(localized: "search.prompt"))
        .onChange(of: searchText) { _, query in
            Task {
                try? await Task.sleep(for: .milliseconds(300)) // debounce
                if !Task.isCancelled { await manager.search(query) }
            }
        }
        .navigationTitle(manager.libraries.first(where: { $0.id == libraryId })?.name ?? "Library")
        .task(id: libraryId) {
            manager.selectedLibraryId = libraryId
            await manager.loadItems(reset: true)
        }
    }

    private func searchResultsView(_ results: ABSSearchResults) -> some View {
        List {
            if !results.book.isEmpty {
                Section(String(localized: "search.books")) {
                    ForEach(results.book) { item in
                        Button { onSelectItem(item.id) } label: { resultRow(item) }
                            .buttonStyle(.plain)
                    }
                }
            }
            if !results.podcast.isEmpty {
                Section(String(localized: "search.podcasts")) {
                    ForEach(results.podcast) { item in
                        Button { onSelectItem(item.id) } label: { resultRow(item) }
                            .buttonStyle(.plain)
                    }
                }
            }
            if !results.series.isEmpty {
                Section(String(localized: "search.series")) {
                    ForEach(results.series) { series in
                        Text(series.name)
                    }
                }
            }
            if !results.author.isEmpty {
                Section(String(localized: "search.authors")) {
                    ForEach(results.author) { author in
                        Text(author.name)
                    }
                }
            }
        }
    }

    private func resultRow(_ item: ABSItemMinified) -> some View {
        HStack(spacing: 12) {
            CoverImage(itemId: item.id, loader: coverLoader, serverURL: serverURL, width: 100, mediaType: item.mediaType, aspect: 1)
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.media?.metadata?.title ?? "—").lineLimit(1)
                if let author = item.media?.metadata?.authorName {
                    Text(author).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}
