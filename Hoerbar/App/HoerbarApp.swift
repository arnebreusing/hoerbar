import SwiftUI
import HoerbarKit

@main
struct HoerbarApp: App {
    @State private var auth = AuthManager()

    var body: some Scene {
        WindowGroup {
            ContentView(auth: auth)
                .task {
                    await auth.restoreSession()
                }
        }
    }
}

struct ContentView: View {
    @Bindable var auth: AuthManager

    var body: some View {
        Group {
            if case .loggedIn = auth.state {
                AppShellView(auth: auth)
            } else {
                OnboardingView(auth: auth)
            }
        }
    }
}
