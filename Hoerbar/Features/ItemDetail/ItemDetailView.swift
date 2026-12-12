import SwiftUI
import AppKit
import HoerbarKit

/// Detail view for a library item: cover, metadata, description, chapters.
struct ItemDetailView: View {
    let itemId: String
    let auth: AuthManager
    let coverLoader: CoverLoader
    let engine: PlaybackEngine

    @State private var item: ABSItem?
    @State private var error: String?
    @State private var progress: ABSMediaProgress?
    @State private var descriptionText: AttributedString = ""
    @State private var hoveredChapter: String?

    var body: some View {
        ScrollView {
            if let item {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 20) {
                        CoverImage(itemId: item.id, loader: coverLoader, serverURL: auth.serverURL, width: 600, mediaType: item.mediaType, aspect: item.mediaType == "book" ? 2 / 3 : 1)
                            .frame(width: 220)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.media?.metadata?.title ?? "—")
                                .font(.title.bold())
                            if let author = item.media?.metadata?.authorName {
                                Text(author).foregroundStyle(.secondary)
                            }
                            if let narrator = item.media?.metadata?.narratorName {
                                Text("Narrated by \(narrator)").foregroundStyle(.secondary)
                            }
                            if let duration = item.media?.duration {
                                Text("\(Int(duration / 3600))h \(Int(duration.truncatingRemainder(dividingBy: 3600) / 60))m")
                                    .foregroundStyle(.secondary)
                            }
                            Button {
                                Task { await engine.play(itemId: item.id, title: item.media?.metadata?.title ?? "—") }
                            } label: {
                                if let p = progress, !p.isFinished, p.currentTime > 0 {
                                    Label("Resume from \(formatTime(p.currentTime))", systemImage: "play.fill")
                                } else {
                                    Label("Play", systemImage: "play.fill")
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(engine.state == .loading)
                            if let p = progress, !p.isFinished {
                                ProgressView(value: p.progress)
                                    .frame(width: 180)
                            }
                        }
                    }
                    if !descriptionText.characters.isEmpty {
                        Text(descriptionText)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let chapters = item.media?.chapters, !chapters.isEmpty {
                        Text("Chapters").font(.headline)
                        ForEach(chapters) { ch in
                            HStack {
                                Text(ch.title).lineLimit(1)
                                Spacer()
                                Text(formatTime(ch.start)).foregroundStyle(.secondary)
                            }
                            .font(.caption)
                            .padding(.vertical, 3)
                            .padding(.horizontal, 6)
                            .background(hoveredChapter == ch.id ? Color.secondary.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 5))
                            .contentShape(Rectangle())
                            .onHover { hovering in hoveredChapter = hovering ? ch.id : nil }
                            .onTapGesture { engine.jumpToChapter(ch) }
                        }
                    }
                }
                .padding()
            } else if let error {
                ContentUnavailableView("Failed to load", systemImage: "exclamationmark.triangle", description: Text(error))
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Item")
        .task(id: itemId) {
            item = nil
            error = nil
            progress = nil
            descriptionText = ""
            do {
                item = try await auth.getItem(id: itemId)
                progress = try? await auth.getProgress(itemId: itemId)
                if let desc = item?.media?.description, !desc.isEmpty {
                    let clean = HTMLSanitizer.sanitize(desc)
                    if let data = clean.data(using: .utf8),
                       let attr = try? NSAttributedString(
                           data: data,
                           options: [.documentType: NSAttributedString.DocumentType.html],
                           documentAttributes: nil
                       ) {
                        descriptionText = AttributedString(attr)
                    } else {
                        descriptionText = AttributedString(clean)
                    }
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let h = Int(seconds) / 3600
        let m = (Int(seconds) % 3600) / 60
        let s = Int(seconds) % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
