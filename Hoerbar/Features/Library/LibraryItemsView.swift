import SwiftUI
import HoerbarKit

/// Cover grid of a library's items with paging on scroll.
struct LibraryItemsView: View {
    @Bindable var manager: LibraryManager
    let libraryId: String
    let coverLoader: CoverLoader
    let serverURL: URL
    let onSelectItem: (String) -> Void

    private let columns = [GridItem(.adaptive(minimum: 120, maximum: 160), spacing: 16)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(manager.items) { item in
                    Button { onSelectItem(item.id) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            CoverImage(itemId: item.id, loader: coverLoader, serverURL: serverURL, width: 300)
                                .frame(height: 180)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            Text(item.media?.metadata?.title ?? "—")
                                .font(.caption)
                                .lineLimit(2)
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
        .navigationTitle(manager.libraries.first(where: { $0.id == libraryId })?.name ?? "Library")
        .task(id: libraryId) {
            manager.selectedLibraryId = libraryId
            await manager.loadItems(reset: true)
        }
    }
}
