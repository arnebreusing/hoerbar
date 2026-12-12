import SwiftUI
import HoerbarKit

/// Bottom player bar, visible while an item is loaded. Click expands to the full player.
struct PlayerBarView: View {
    @Bindable var engine: PlaybackEngine
    let coverLoader: CoverLoader
    let serverURL: URL

    var body: some View {
        HStack(spacing: 16) {
            if let itemId = engine.itemId {
                CoverImage(itemId: itemId, loader: coverLoader, serverURL: serverURL, width: 80, aspect: 1)
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(engine.itemTitle).font(.subheadline.bold()).lineLimit(1)
                Text(engine.currentChapter?.title ?? "")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(formatTime(engine.currentTime))
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            Slider(
                value: Binding(
                    get: { engine.currentTime },
                    set: { engine.seek(toGlobal: $0) }
                ),
                in: 0...max(engine.duration, 1)
            )
            .frame(width: 200)
            Text(formatTime(engine.duration))
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            Button { engine.previousChapter() } label: {
                Image(systemName: "backward.end").font(.title3)
            }
            .buttonStyle(.plain)
            Button { engine.skip(by: -15) } label: {
                Image(systemName: "gobackward.15").font(.title3)
            }
            .buttonStyle(.plain)
            Button { engine.togglePlayPause() } label: {
                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(.tint))
            }
            .buttonStyle(.plain)
            Button { engine.skip(by: 30) } label: {
                Image(systemName: "goforward.30").font(.title3)
            }
            .buttonStyle(.plain)
            Button { engine.nextChapter() } label: {
                Image(systemName: "forward.end").font(.title3)
            }
            .buttonStyle(.plain)
            Menu {
                ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0], id: \.self) { speed in
                    Button("\(speed, specifier: "%.2f")×") { engine.playbackSpeed = speed }
                }
            } label: {
                Text("\(engine.playbackSpeed, specifier: "%.2f")×").font(.caption)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func formatTime(_ seconds: Double) -> String {
        let s = Int(seconds)
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}
