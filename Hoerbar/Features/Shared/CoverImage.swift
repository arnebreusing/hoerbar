import SwiftUI
import AppKit
import HoerbarKit

/// Cover image loaded via the authenticated CoverLoader.
struct CoverImage: View {
    let itemId: String
    let loader: CoverLoader
    let serverURL: URL
    let width: Int

    @State private var image: Data?

    init(itemId: String, loader: CoverLoader, serverURL: URL, width: Int = 300) {
        self.itemId = itemId
        self.loader = loader
        self.serverURL = serverURL
        self.width = width
    }

    var body: some View {
        Group {
            if let image, let nsImage = NSImage(data: image) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: "book.closed")
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .task(id: itemId) {
            let url = serverURL.appendingPathComponent("api/items/\(itemId)/cover")
                .appending(queryItems: [URLQueryItem(name: "width", value: "\(width)")])
            image = await loader.imageData(for: url)
        }
    }
}
