import SwiftUI
import WebKit
import UniformTypeIdentifiers

/// The welcome screen for signed-out users: a full window of drifting cover art
/// behind one clear choice, the way Apple Music and Spotify greet you.
struct SignInPrompt: View {
    @EnvironmentObject var model: AppModel
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.look) private var look

    var body: some View {
        if look.isClassic { classic } else {
            ThemedWelcome(signIn: { model.showSignIn = true }, later: { withAnimation(.easeIn(duration: 0.2)) { model.signedIn = nil } })
                .contentShape(Rectangle()).transition(.opacity.animation(.easeIn(duration: 0.2)))
        }
    }

    private var classic: some View {
        GeometryReader { geo in
            let narrow = geo.size.width < 620
            ZStack(alignment: .bottomLeading) {
                // An overlay, so the (oversized) wall never takes part in layout.
                Color.black
                    .overlay(alignment: .topLeading) {
                        ArtWall(urls: model.welcomeArt, drifting: shown && !reduceMotion)
                            .opacity(shown ? 1 : 0)
                    }
                    .clipped()
                // Darkest where the words are, so they read over any artwork.
                LinearGradient(colors: [.black.opacity(0.25), .black.opacity(0.7), .black.opacity(0.96)],
                               startPoint: .top, endPoint: .bottom)
                LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 12) {
                        AppMark(size: 48)
                        Text("Encore").font(.system(size: 24, weight: .bold, design: .rounded))
                    }
                    .padding(.bottom, 22).rise(shown, 0)
                    Text("Welcome to Encore.")
                        .font(.system(size: narrow ? 30 : 40, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)
                        .rise(shown, 1)
                    Text("YouTube Music, made for the Mac. Sign in to bring your library, playlists, likes and mixes.")
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.system(size: 14.5)).foregroundStyle(.white.opacity(0.7))
                        .padding(.top, 10).padding(.bottom, 26)
                        .rise(shown, 2)
                    HStack(spacing: 10) {
                        Button { model.showSignIn = true } label: {
                            Text("Continue with Google").padding(.horizontal, 8)
                        }
                        .buttonStyle(WelcomeButtonStyle(primary: true))
                        .keyboardShortcut(.defaultAction)
                        Button { withAnimation(.easeIn(duration: 0.2)) { model.signedIn = nil } } label: {
                            Text("Not Now")
                        }
                        .buttonStyle(WelcomeButtonStyle(primary: false))
                        .keyboardShortcut(.cancelAction)
                    }
                    .rise(shown, 3)
                    Label("You sign in on Google's own page. Encore never sees your password.", systemImage: "lock.fill")
                        .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.45))
                        .padding(.top, 18)
                        .rise(shown, 4)
                }
                .frame(maxWidth: 480, alignment: .leading)
                .padding(narrow ? 28 : 52)
                .padding(.bottom, narrow ? 8 : 20)
            }
            .environment(\.colorScheme, .dark)
            .foregroundStyle(.white)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .background(WindowDragArea())
        .transition(.opacity.animation(.easeIn(duration: 0.2)))
        .onAppear { withAnimation(.easeOut(duration: 0.5)) { shown = true } }
    }
}

/// Columns of cover art, tilted, drifting slowly in opposite directions.
/// One fixed size (big enough for any window), so resizing the window only
/// crops it: no tiles are added, removed or moved while you drag.
private struct ArtWall: View {
    let urls: [URL]
    let drifting: Bool
    private let tile: CGFloat = 150, gap: CGFloat = 14
    private let columns = 16, perColumn = 12

    var body: some View {
        HStack(alignment: .top, spacing: gap) {
            ForEach(0..<columns, id: \.self) { c in
                LoopingLayer(id: drifting, animation: drifting ? drift(column: c) : nil) {
                    VStack(spacing: gap) {
                        ForEach(0..<perColumn, id: \.self) { r in
                            let url = urls.isEmpty ? nil : urls[(c * 7 + r * 3) % urls.count]
                            Artwork(url: url, cornerRadius: 12, size: tile)
                                .frame(width: tile, height: tile)
                        }
                    }
                }
                .frame(width: tile, height: CGFloat(perColumn) * (tile + gap) - gap)
                .offset(y: c.isMultiple(of: 2) ? 0 : -(tile / 2))
            }
        }
        .fixedSize()
        .rotationEffect(.degrees(-10))
        .offset(x: -260, y: -420)
        .allowsHitTesting(false)
    }

    /// Two tiles up (even columns) or down (odd columns) in a minute, then back.
    private func drift(column: Int) -> CAAnimation {
        let slide = CABasicAnimation(keyPath: "transform.translation.y")
        slide.fromValue = 0
        slide.toValue = (column.isMultiple(of: 2) ? -1 : 1) * (tile + gap) * 2
        slide.duration = 60
        slide.autoreverses = true
        return slide
    }
}

/// Large pill buttons for the welcome screen: solid white for the main choice, glass for the other.
private struct WelcomeButtonStyle: ButtonStyle {
    let primary: Bool
    func makeBody(configuration: Configuration) -> some View { WelcomeButton(configuration: configuration, primary: primary) }
}

private struct WelcomeButton: View {
        let configuration: ButtonStyleConfiguration
        let primary: Bool
        @State private var hover = false
        var body: some View {
            configuration.label
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(primary ? Color.black : Color.white)
                .padding(.horizontal, 22).frame(height: 42)
                .background {
                    if primary { Capsule().fill(Color.white.opacity(hover ? 1 : 0.92)) }
                    else { Capsule().fill(.ultraThinMaterial).overlay(Capsule().strokeBorder(.white.opacity(hover ? 0.3 : 0.15), lineWidth: 0.8)) }
                }
                .contentShape(Capsule())
                .scaleEffect(configuration.isPressed ? 0.96 : 1)
                .animation(.spring(duration: 0.25, bounce: 0), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: hover)
                .onHover { hover = $0 }
        }
}

private extension View {
    /// The welcome screen's parts come in one after another.
    func rise(_ shown: Bool, _ i: Int) -> some View {
        opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 12)
            .animation(.spring(duration: 0.55, bounce: 0).delay(0.15 + Double(i) * 0.06), value: shown)
    }
}

/// Google sign-in in a visible web view that shares the hidden player's cookie store.
struct SignInView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) var dismiss
    @State private var loadError: String?
    @State private var attempt = 0
    @State private var finishing = false
    @State private var pageLoaded = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Sign in with Google").font(.headline)
                Spacer()
                Button { Self.openPasswords() } label: { Label("Passwords", systemImage: "key.fill") }
                    .help("Open the Passwords app to copy your Google password")
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding(12)
            // Apple only allows passkeys and Passwords AutoFill for a site inside the
            // site's own apps and in web browsers, so Google's passkey prompt can't work
            // here; the page is told passkeys aren't available, and Google offers your
            // password or a prompt on your phone instead.
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "info.circle").foregroundStyle(.secondary)
                Text("Use your password or the prompt on your phone. Passkeys and Passwords AutoFill only work in web browsers; the Passwords button opens the app so you can copy your password.")
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12).padding(.bottom, 10)
            Divider()
            SignInWebView(onSignedIn: { finish() },
                          onLoaded: { withAnimation(.easeOut(duration: 0.25)) { pageLoaded = true } },
                          onFailed: { if !pageLoaded { loadError = $0 } })
                .id(attempt)   // Try Again starts with a fresh page
                .opacity(pageLoaded ? 1 : 0)
                .overlay {
                    if let loadError, !finishing {
                        ErrorView(message: loadError) { self.loadError = nil; attempt += 1 }
                    } else if !pageLoaded && !finishing {
                        VStack(spacing: 12) {
                            ProgressView().controlSize(.regular)
                            Text("Opening Google…").font(.system(size: 12.5)).foregroundStyle(.secondary)
                        }
                        .transition(.opacity)
                    }
                    if finishing {
                        VStack(spacing: 12) {
                            ProgressView().controlSize(.large)
                            Text("Finishing sign-in…").font(.system(size: 14, weight: .medium))
                            Text("Loading your library").font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.regularMaterial)
                        .transition(.opacity)
                    }
                }
        }
        .frame(width: 520, height: 680)
    }

    /// Opens Apple's Passwords app (macOS 15+), or Passwords in System Settings before that.
    static func openPasswords() {
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Passwords") {
            NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
        } else if let url = URL(string: "x-apple.systempreferences:com.apple.Passwords-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Signed in: reload the player with the new session, wait until the account
    /// is really loaded (not a fixed pause), then close and say who's signed in.
    private func finish() {
        withAnimation(.easeOut(duration: 0.2)) { finishing = true }
        WebBridge.shared.reload()
        Task {
            for _ in 0..<12 {
                try? await Task.sleep(nanoseconds: 700_000_000)
                await model.refreshAccount()
                if model.account != nil { break }
            }
            dismiss()
            if let name = model.account?.name { model.flash("Signed in as \(name)") }
        }
    }
}

struct SignInWebView: NSViewRepresentable {
    let onSignedIn: () -> Void
    var onLoaded: () -> Void = {}
    var onFailed: (String) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(onSignedIn: onSignedIn, onLoaded: onLoaded, onFailed: onFailed) }

    /// Google's standard YouTube Music sign-in entry point.
    static var signInURL: URL {
        var next = URLComponents(string: "https://www.youtube.com/signin")!
        next.queryItems = [URLQueryItem(name: "action_handle_signin", value: "true"),
                           URLQueryItem(name: "app", value: "desktop"),
                           URLQueryItem(name: "next", value: "https://music.youtube.com/")]
        var c = URLComponents(string: "https://accounts.google.com/ServiceLogin")!
        c.queryItems = [URLQueryItem(name: "service", value: "youtube"),
                        URLQueryItem(name: "ltmpl", value: "music"),
                        URLQueryItem(name: "passive", value: "true"),
                        URLQueryItem(name: "continue", value: next.url!.absoluteString)]
        return c.url!
    }

    /// Hosts the sign-in flow may load. Anything else opens in the default browser.
    static func isAllowedHost(_ host: String) -> Bool {
        let allowed = ["google.com", "youtube.com", "gstatic.com", "googleusercontent.com", "ggpht.com",
                       "googleapis.com", "youtube-nocookie.com", "ytimg.com", "recaptcha.net"]
        return allowed.contains { host == $0 || host.hasSuffix("." + $0) }
            || host.range(of: #"^(www\.|accounts\.)?google\.[a-z.]+$"#, options: .regularExpression) != nil
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        // Passkeys can't work in an app's web view for google.com (Apple allows them
        // only in browsers and in a site's own apps), so Google's passkey step would
        // just fail ("Something went wrong"). Report WebAuthn as unavailable so Google
        // goes straight to the password or the phone prompt.
        config.userContentController.addUserScript(WKUserScript(source: """
            (() => { try {
              Object.defineProperty(window, 'PublicKeyCredential', { value: undefined, configurable: true });
              if (navigator.credentials) Object.defineProperty(Navigator.prototype, 'credentials', { get: () => undefined, configurable: true });
            } catch (e) {} })();
            """, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        let web = WKWebView(frame: .zero, configuration: config)
        web.customUserAgent = WebBridge.userAgent
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        context.coordinator.attach(web)
        web.load(URLRequest(url: Self.signInURL))
        return web
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) { coordinator.detach() }

    /// Finishes sign-in as soon as YouTube's session cookies exist, no matter
    /// which page Google lands on (youtube.com, music.youtube.com, a
    /// "Continue" interstitial…), so the user never ends up browsing the website here.
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKHTTPCookieStoreObserver {
        let onSignedIn: () -> Void
        let onLoaded: () -> Void
        let onFailed: (String) -> Void
        private var loaded = false
        private var done = false
        private weak var web: WKWebView?
        private var timer: Timer?

        init(onSignedIn: @escaping () -> Void, onLoaded: @escaping () -> Void, onFailed: @escaping (String) -> Void) {
            self.onSignedIn = onSignedIn
            self.onLoaded = onLoaded
            self.onFailed = onFailed
        }

        func attach(_ web: WKWebView) {
            self.web = web
            web.configuration.websiteDataStore.httpCookieStore.add(self)
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.check() }
        }

        func detach() {
            timer?.invalidate()
            web?.configuration.websiteDataStore.httpCookieStore.remove(self)
        }

        func cookiesDidChange(in cookieStore: WKHTTPCookieStore) { check() }

        private var handoffs = 0
        private var lastHandoff = Date.distantPast

        private func check() {
            guard !done, let web else { return }
            let url = web.url
            let host = url?.host ?? ""
            let leftGoogle = host.hasSuffix("youtube.com")
            web.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
                guard let self, !self.done else { return }
                let yt = cookies.filter { $0.domain.hasSuffix("youtube.com") }
                let hasSession = yt.contains { $0.name == "SAPISID" || $0.name == "__Secure-3PAPISID" }
                let hasSID = yt.contains { $0.name == "SID" || $0.name == "__Secure-3PSID" }
                if hasSession && hasSID && (leftGoogle || yt.contains { $0.name == "LOGIN_INFO" }) {
                    self.finish()
                    return
                }
                // Signed in to Google, but Google parked us on one of its own pages
                // (Security Checkup, account settings, "Continue to YouTube"…)
                // instead of returning to YouTube. Hand the session to YouTube ourselves.
                let googleSignedIn = cookies.contains {
                    $0.domain.hasSuffix("google.com") && ($0.name == "SID" || $0.name == "__Secure-3PSID")
                }
                let inLoginFlow = host == "accounts.google.com" && self.isActiveLoginStep(url)
                if googleSignedIn, !leftGoogle, !inLoginFlow, self.handoffs < 3,
                   Date().timeIntervalSince(self.lastHandoff) > 4 {
                    self.handoffs += 1
                    self.lastHandoff = Date()
                    DispatchQueue.main.async { self.web?.load(URLRequest(url: SignInWebView.signInURL)) }
                }
            }
        }

        /// Pages on accounts.google.com where the user still has to do something
        /// (enter password, 2-step code, choose account). Never interrupt these.
        private func isActiveLoginStep(_ url: URL?) -> Bool {
            let path = url?.path ?? ""
            let interrupting = ["/signin", "/v3/signin", "/ServiceLogin", "/AccountChooser", "/challenge",
                                "/speedbump", "/InteractiveLogin", "/CheckCookie", "/ServiceLoginAuth", "/SetSID",
                                "/accounts/SetSID", "/o/oauth2"]
            return interrupting.contains { path.hasPrefix($0) || path.contains($0) }
        }

        private func finish() {
            guard !done else { return }
            done = true
            timer?.invalidate()
            DispatchQueue.main.async {
                self.web?.stopLoading()
                self.onSignedIn()
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { decisionHandler(.cancel); return }
            // Blank and in-memory pages are fine; everything else must be secure.
            if ["about", "blob", "data"].contains(url.scheme ?? "") { decisionHandler(.allow); return }
            guard url.scheme == "https", let host = url.host else { decisionHandler(.cancel); return }
            if !SignInWebView.isAllowedHost(host) {
                if action.targetFrame?.isMainFrame != false { NSWorkspace.shared.open(url) }
                decisionHandler(.cancel); return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if !loaded { loaded = true; onLoaded() }
            check()
        }
        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { check() }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let e = error as NSError
            // Cancelled, or a link opened in the browser instead: not a failure.
            if e.domain == NSURLErrorDomain, e.code != NSURLErrorCancelled { onFailed(error.localizedDescription) }
        }

        /// Google sometimes opens "Continue" in a new window: keep it in this sheet.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url { webView.load(URLRequest(url: url)) }
            return nil
        }
    }
}
