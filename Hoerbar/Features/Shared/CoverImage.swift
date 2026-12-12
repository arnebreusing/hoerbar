import SwiftUI
import AppKit
import HoerbarKit

/// Cover image loaded via the authenticated CoverLoader.
/// Aspect ratio follows the media type: podcasts are square (1:1), books are 2:3 portrait.
struct CoverImage: View {
    let itemId: String
    let loader: CoverLoader
    let serverURL: URL
    let width: Int
    var mediaType: String? = nil
    /// Explicit aspect override (e.g. 1 for the square player-bar thumbnail).
    var aspect: CGFloat? = nil

    private var resolvedAspect: CGFloat {
        // Default is square (audio covers are mostly 1:1); book detail passes 2/3 explicitly.
        aspect ?? 1
    }

    private var placeholderIcon: String {
        mediaType == "podcast" ? "waveform" : "book.closed"
    }

    init(itemId: String, loader: CoverLoader, serverURL: URL, width: Int = 300, mediaType: String? = nil, aspect: CGFloat? = nil) {
        self.itemId = itemId
        self.loader = loader
        self.serverURL = serverURL
        self.width = width
        self.mediaType = mediaType
        self.aspect = aspect
    }

    var body: some View {
        Group {
            if let image, let nsImage = NSImage(data: image) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: placeholderIcon)
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .aspectRatio(resolvedAspect, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .task(id: itemId) {
            let url = serverURL.appendingPathComponent("api/items/\(itemId)/cover")
                .appending(queryItems: [URLQueryItem(name: "width", value: "\(width)")])
            image = await loader.imageData(for: url)
        }
    }

    @State private var image: Data?
}
