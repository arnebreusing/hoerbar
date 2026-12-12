import SwiftUI
import HoerbarKit

/// Bottom player bar, visible while an item is loaded. Click expands to the full player.
struct PlayerBarView: View {
    @Bindable var engine: PlaybackEngine
    let coverLoader: CoverLoader
    let serverURL: URL
    @State private var showExpanded = false

    var body: some View {
        HStack(spacing: 16) {
            if let itemId = engine.itemId {
                CoverImage(itemId: itemId, loader: coverLoader, serverURL: serverURL, width: 80)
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
            Button { engine.previousChapter() } label: { Image(systemName: "backward.end") }
            Button { engine.skip(by: -15) } label: { Image(systemName: "gobackward.15") }
            Button { engine.togglePlayPause() } label: {
                Image(systemName: engine.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.title2)
            }
            Button { engine.skip(by: 30) } label: { Image(systemName: "goforward.30") }
            Button { engine.nextChapter() } label: { Image(systemName: "forward.end") }
            Menu {
                ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0], id: \.self) { speed in
                    Button("\(speed, specifier: "%.2f")×") { engine.playbackSpeed = speed }
                }
            } label: {
                Text("\(engine.playbackSpeed, specifier: "%.2f")×").font(.caption)
            }
            Button { showExpanded.toggle() } label: { Image(systemName: "chevron.up") }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
        .sheet(isPresented: $showExpanded) {
            PlayerExpandedView(engine: engine, coverLoader: coverLoader, serverURL: serverURL)
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let s = Int(seconds)
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}

struct PlayerExpandedView: View {
    @Bindable var engine: PlaybackEngine
    let coverLoader: CoverLoader
    let serverURL: URL

    var body: some View {
        VStack(spacing: 20) {
            if let itemId = engine.itemId {
                CoverImage(itemId: itemId, loader: coverLoader, serverURL: serverURL, width: 600)
                    .frame(width: 260, height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            Text(engine.itemTitle).font(.title.bold())
            Text(engine.currentChapter?.title ?? "").foregroundStyle(.secondary)
            Slider(
                value: Binding(get: { engine.currentTime }, set: { engine.seek(toGlobal: $0) }),
                in: 0...max(engine.duration, 1)
            )
            HStack {
                Text(formatTime(engine.currentTime)).font(.caption.monospacedDigit())
                Spacer()
                Text(formatTime(engine.duration)).font(.caption.monospacedDigit())
            }
            HStack(spacing: 32) {
                Button { engine.previousChapter() } label: { Image(systemName: "backward.end").font(.title) }
                Button { engine.skip(by: -15) } label: { Image(systemName: "gobackward.15").font(.title) }
                Button { engine.togglePlayPause() } label: {
                    Image(systemName: engine.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 56))
                }
                Button { engine.skip(by: 30) } label: { Image(systemName: "goforward.30").font(.title) }
                Button { engine.nextChapter() } label: { Image(systemName: "forward.end").font(.title) }
            }
            Picker("Speed", selection: $engine.playbackSpeed) {
                ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0], id: \.self) {
                    Text("\($0, specifier: "%.2f")×").tag($0)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 320)
        }
        .padding(40)
        .frame(minWidth: 480, minHeight: 560)
    }

    private func formatTime(_ seconds: Double) -> String {
        let s = Int(seconds)
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}
