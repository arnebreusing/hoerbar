import SwiftUI
import AuthenticationServices
import HoerbarKit

struct OnboardingView: View {
    @Bindable var auth: AuthManager

    @State private var serverInput = "https://audiobooks.dev"
    @State private var username = "demo"
    @State private var password = ""
    @State private var showPassword = false
    @State private var oidcFlow: OIDCFlow?
    @State private var oidcError: String?

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "waveform")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("Hørbar")
                .font(.largeTitle.bold())

            switch auth.state {
            case .idle, .checkingServer, .failure:
                serverSection
            case .serverFound(let status, let url):
                serverSection
                loginSection
                Text("Server: \(url.absoluteString) — ABS \(status.serverVersion), auth: \(status.authMethods.joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if status.authMethods.contains("openid") {
                    oidcSection
                }
            case .loggingIn, .loggedIn:
                ProgressView()
            }

            if case .failure(let message) = auth.state {
                Text(message)
                    .foregroundStyle(.red)
                    .font(.caption)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(32)
        .frame(minWidth: 480, minHeight: 360)
    }

    private var serverSection: some View {
        VStack(spacing: 12) {
            TextField("Server URL", text: $serverInput)
                .textFieldStyle(.roundedBorder)
                .frame(width: 320)
                .submitLabel(.go)
                .onSubmit { Task { await auth.checkServer(serverInput) } }
            Button(auth.state == .checkingServer ? "Checking…" : "Connect") {
                Task { await auth.checkServer(serverInput) }
            }
            .disabled(auth.state == .checkingServer || serverInput.isEmpty)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var loginSection: some View {
        VStack(spacing: 12) {
            TextField("Username", text: $username)
                .textFieldStyle(.roundedBorder)
                .frame(width: 320)
                .submitLabel(.go)
                .onSubmit { submitLogin() }
            HStack {
                if showPassword {
                    TextField("Password", text: $password)
                        .submitLabel(.go)
                        .onSubmit { submitLogin() }
                } else {
                    SecureField("Password", text: $password)
                        .submitLabel(.go)
                        .onSubmit { submitLogin() }
                }
                Button { showPassword.toggle() } label: {
                    Image(systemName: showPassword ? "eye.slash" : "eye")
                }
                .buttonStyle(.plain)
            }
            .frame(width: 320)
            Button(auth.state == .loggingIn ? "Logging in…" : "Log in") {
                submitLogin()
            }
            .disabled(auth.state == .loggingIn || username.isEmpty || password.isEmpty)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var oidcSection: some View {
        VStack(spacing: 8) {
            Divider()
            Button("Log in with OpenID") {
                startOIDC()
            }
            .disabled(auth.state == .loggingIn)
            Text("The server admin must allow the redirect URI \(OIDCFlow.redirectURI) under Settings → Authentication.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(width: 320)
        }
    }

    private func submitLogin() {
        guard case .serverFound = auth.state, !username.isEmpty, !password.isEmpty else { return }
        Task { await auth.login(username: username, password: password) }
    }

    private func startOIDC() {
        let flow = OIDCFlow()
        oidcFlow = flow
        let url = flow.authorizationURL(serverURL: auth.serverURL)
        let session = ASWebAuthenticationSession(
            url: url,
            callbackURLScheme: "hoerbar"
        ) { callbackURL, error in
            Task {
                if let error {
                    oidcError = error.localizedDescription
                    return
                }
                guard let callbackURL else { return }
                await auth.finishOIDCLogin(flow: flow, redirect: callbackURL)
            }
        }
        session.presentationContextProvider = OIDCContextProvider()
        session.start()
    }
}

private final class OIDCContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        NSApplication.shared.windows.first ?? ASPresentationAnchor()
    }
}

#Preview {
    OnboardingView(auth: AuthManager())
}
