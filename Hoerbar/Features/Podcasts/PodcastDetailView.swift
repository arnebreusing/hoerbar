import SwiftUI
import AppKit
import HoerbarKit

/// Podcast detail: episode list (newest first, unplayed filter) + show notes.
struct PodcastDetailView: View {
    let itemId: String
    let auth: AuthManager
    let coverLoader: CoverLoader
    let engine: PlaybackEngine

    @State private var item: ABSItem?
    @State private var showUnplayedOnly = false
    @State private var notesEpisode: ABSEpisode?
    @State private var progressByEpisode: [String: ABSMediaProgress] = [:]

    private var episodes: [ABSEpisode] {
        let all = item?.media?.episodes ?? []
        if showUnplayedOnly {
            return all.filter { !(progressByEpisode[$0.id]?.isFinished ?? false) }
        }
        return all
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                CoverImage(itemId: itemId, loader: coverLoader, serverURL: auth.serverURL, width: 600, mediaType: "podcast")
                    .frame(width: 140)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item?.media?.metadata?.title ?? "—").font(.title2.bold())
                    if let author = item?.media?.metadata?.authorName {
                        Text(author).foregroundStyle(.secondary)
                    }
                    Text("\(episodes.count) episodes").foregroundStyle(.secondary).font(.caption)
                }
                Spacer()
                Toggle("Unplayed only", isOn: $showUnplayedOnly)
            }
            .padding()

            List {
                ForEach(episodes) { ep in
                    EpisodeRow(itemId: itemId, episode: ep, engine: engine, progress: progressByEpisode[ep.id]) { notesEpisode = ep }
                }
            }
        }
        .navigationTitle("Podcast")
        .sheet(item: $notesEpisode) { ep in
            ShowNotesView(episode: ep)
        }
        .task(id: itemId) {
            item = nil
            notesEpisode = nil
            progressByEpisode = [:]
            item = try? await auth.getItem(id: itemId)
            // One request for all episode progress instead of one per episode row
            // (request bursts get the demo server's Crowdsec to block the client).
            if let me = try? await auth.getMe() {
                progressByEpisode = Dictionary(uniqueKeysWithValues: (me.mediaProgress ?? []).compactMap { p in
                    p.episodeId.map { ($0, p) }
                })
            }
        }
    }
}

private struct EpisodeRow: View {
    let itemId: String
    let episode: ABSEpisode
    let engine: PlaybackEngine
    let progress: ABSMediaProgress?
    let onShowNotes: () -> Void

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(episode.title).font(.subheadline.bold()).lineLimit(2)
                if let sub = episode.subtitle {
                    Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                HStack(spacing: 8) {
                    if let published = episode.publishedAt {
                        Text(published).font(.caption2).foregroundStyle(.secondary)
                    }
                    if let duration = episode.duration {
                        Text("\(Int(duration / 60)) min").font(.caption2).foregroundStyle(.secondary)
                    }
                    if let p = progress, p.currentTime > 0 {
                        Text("\(Int(p.progress * 100))%").font(.caption2).foregroundStyle(.orange)
                    }
                    if progress?.isFinished == true {
                        Text("Played").font(.caption2).foregroundStyle(.green)
                    }
                }
            }
            Spacer()
            Button { onShowNotes() } label: { Image(systemName: "doc.text") }
                .buttonStyle(.plain)
                .help("Show notes")
            Button {
                Task { await engine.playEpisode(itemId: itemId, episodeId: episode.id, title: episode.title) }
            } label: {
                Image(systemName: "play.fill")
                    .font(.caption)
                    .foregroundStyle(.tint)
                    .frame(width: 26, height: 26)
                    .overlay(Circle().stroke(.tint, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .help("Play episode")
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(hovering ? Color.secondary.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

/// Read-only show notes: sanitized HTML, links open in the default browser.
struct ShowNotesView: View {
    let episode: ABSEpisode

    @State private var attributed: NSAttributedString = NSAttributedString(string: "")

    var body: some View {
        ScrollView {
            Text(AttributedString(attributed))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .frame(minWidth: 420, minHeight: 320)
        .navigationTitle(episode.title)
        .task {
            let clean = HTMLSanitizer.sanitize(episode.description ?? "")
            if let data = clean.data(using: .utf8),
               let attr = try? NSAttributedString(
                   data: data,
                   options: [.documentType: NSAttributedString.DocumentType.html],
                   documentAttributes: nil
               ) {
                await MainActor.run { attributed = attr }
            }
        }
    }
}
