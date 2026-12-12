import SwiftUI
import HoerbarKit

/// Home screen with personalized shelves (Continue Listening, Recently Added, …).
struct HomeShelvesView: View {
    @Bindable var manager: LibraryManager
    let coverLoader: CoverLoader
    let serverURL: URL
    let onSelectItem: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ForEach(manager.homeShelves) { shelf in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(shelf.label)
                            .font(.title2.bold())
                            .padding(.horizontal)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(shelf.entities) { item in
                                    Button {
                                        onSelectItem(item.id)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            CoverImage(itemId: item.id, loader: coverLoader, serverURL: serverURL, width: 300)
                                                .frame(width: 140, height: 210)
                                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                            Text(item.media?.metadata?.title ?? "—")
                                                .font(.caption)
                                                .lineLimit(2)
                                                .frame(width: 140, alignment: .leading)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }
                if manager.homeShelves.isEmpty {
                    ContentUnavailableView("No shelves", systemImage: "books.vertical")
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Home")
    }
}
