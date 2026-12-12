import SwiftUI
import HoerbarKit

struct HomeView: View {
    let user: ABSUser
    let serverURL: URL
    let onLogout: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
            Text("Logged in as \(user.username)")
                .font(.title2.bold())
            Text("\(user.type) · \(serverURL.absoluteString)")
                .foregroundStyle(.secondary)
            Button("Log out") { onLogout() }
        }
        .frame(minWidth: 600, minHeight: 400)
    }
}

#Preview {
    HomeView(
        user: ABSUser(id: "1", username: "demo", email: nil, type: "guest", accessToken: nil, refreshToken: nil),
        serverURL: URL(string: "https://audiobooks.dev")!,
        onLogout: {}
    )
}
