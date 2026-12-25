import Foundation
import WebKit
import Combine
import QuartzCore

/// Owns the hidden WKWebViews that run music.youtube.com.
///
/// Playback is delegated to YouTube's own player inside the page, which means
/// stream deciphering, PoTokens, Premium quality and DRM are all handled by
/// Google's code. Native code only sends simple commands (load / play / seek)
/// and receives state events. If Google changes the page, the worst case is
/// that one command needs a tweak here; the stream itself keeps working.
///
/// Normally there is one page. While Crossfade is on there are two: the next song
/// starts on the other page and the two overlap, then that page becomes "the
/// player". Everything outside talks to whichever page is playing (`active`).
@MainActor
final class WebBridge: NSObject, ObservableObject {
    static let shared = WebBridge()

    static let origin = "https://music.youtube.com"
    /// A current Safari UA: Google refuses sign-in from UAs it doesn't recognise.
    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Safari/605.1.15"

    struct PlayerSnapshot: Equatable {
        var ready = false
        var state = -1        // -1 unstarted, 0 ended, 1 playing, 2 paused, 3 buffering, 5 cued
        var time: Double = 0
        var duration: Double = 0
        var videoId: String?
        var volume: Double = 100
        var muted = false
        var rate: Double = 1
        var hasVideo = false
        /// YouTube is playing an ad (free accounts); time and duration are the ad's.
        var ad = false
        /// When `time` was measured (midpoint of the JS round trip).
        var measuredAt = Date()
    }

    struct ClientInfo {
        var clientVersion: String = "1.20251117.01.00"
        var visitorData: String?
        var hl: String = Locale.current.language.languageCode?.identifier ?? "en"
        var gl: String = Locale.current.region?.identifier ?? "US"
        var loggedIn = false
        var pageId: String?
    }

    private var pages: [PlayerPage] = []
    private var activeIndex = 0
    private var active: PlayerPage { pages[activeIndex] }
    private var standby: PlayerPage? { pages.count > 1 ? pages[1 - activeIndex] : nil }

    /// The page that's playing now (the one shown in video mode).
    var webView: WKWebView { active.webView }
    /// Every player page (two while Crossfade is on).
    var allWebViews: [WKWebView] { pages.map(\.webView) }

    @Published private(set) var pageLoaded = false
    @Published private(set) var snapshot = PlayerSnapshot()
    /// The second page is up and can start the next song.
    @Published private(set) var standbyReady = false
    /// A crossfade is starting or running.
    @Published private(set) var isCrossfading = false
    private(set) var client = ClientInfo()

    /// Called for discrete events: "ended", "playing", "pause", "videochange", "error".
    var onEvent: ((String, [String: Any]) -> Void)?

    private var pollTimer: Timer?

    override init() {
        super.init()
        pages = [PlayerPage(bridge: self)]
    }

    /// Lets WebKit use the page's Media Session for the Now Playing entry, so it
    /// shows the app's track info and previous/next buttons (instead of generic
    /// ±15 s skips). WebKit option, applied only when present.
    static func enableMediaSession(_ prefs: WKPreferences) {
        setPrivatePref(prefs, "_setMediaSessionEnabled:", true)
    }

    /// The player pages are never on screen, so WebKit would throttle their timers
    /// (to about once a second) whenever the app is in the background, slowing
    /// YouTube's player down there. They're music players: keep them running.
    static func disableBackgroundThrottling(_ prefs: WKPreferences) {
        setPrivatePref(prefs, "_setHiddenPageDOMTimerThrottlingEnabled:", false)
        setPrivatePref(prefs, "_setHiddenPageDOMTimerThrottlingAutoIncreases:", false)
        setPrivatePref(prefs, "_setPageVisibilityBasedProcessSuppressionEnabled:", false)
    }

    private static func setPrivatePref(_ prefs: WKPreferences, _ name: String, _ value: Bool) {
        let sel = NSSelectorFromString(name)
        guard prefs.responds(to: sel), let m = class_getInstanceMethod(type(of: prefs), sel) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(method_getImplementation(m), to: Setter.self)(prefs, sel, value)
    }

    func start() {
        guard active.webView.url == nil else { return }
        active.load()
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
    }

    /// Starts the page over. The player is told, so it loads its song again
    /// (`resume`: and keeps playing, if it was).
    func reload(resume: Bool = true) {
        pageLoaded = false
        snapshot = PlayerSnapshot()
        active.loaded = false
        active.load()
        onEvent?("reloading", ["resume": resume])
    }

    /// Waits until the YTM app has booted (ytcfg + player present), up to `timeout`.
    func waitUntilReady(timeout: TimeInterval = 20) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !pageLoaded && Date() < deadline {
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
    }

    // MARK: - Cookies / auth

    func cookies() async -> [HTTPCookie] {
        await active.webView.configuration.websiteDataStore.httpCookieStore.allCookies()
            .filter { $0.domain.hasSuffix("youtube.com") }
    }

    var isSignedIn: Bool { client.loggedIn }

    func hasAuthCookies() async -> Bool {
        let names = Set(await cookies().map(\.name))
        return names.contains("SAPISID") || names.contains("__Secure-3PAPISID")
    }

    func signOut() async {
        let store = active.webView.configuration.websiteDataStore
        let records = await store.dataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes())
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), for: records)
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        HTTPCookieStorage.shared.removeCookies(since: .distantPast)
        URLCache.shared.removeAllCachedResponses()
        UserDefaults.standard.removeObject(forKey: "savedQueue")
        client = ClientInfo()
        reload(resume: false)
        if let s = standby { s.loaded = false; standbyReady = false; s.load() }
    }

    // MARK: - Player commands (to the page that's playing)

    @discardableResult
    func js(_ code: String) async -> Any? {
        guard pageLoaded else { return nil }
        return await active.js(code)
    }

    /// Loads a song once the page is ready. Returns false if the page never came up.
    /// `isCurrent` is asked right before loading, so an older request that had to wait
    /// can't replace a newer one.
    func load(videoId: String, start: Double = 0, isCurrent: () -> Bool) async -> Bool {
        await waitUntilReady()
        guard pageLoaded else { return false }
        for _ in 0..<40 {
            guard isCurrent() else { return true }
            if (await js("!!(document.querySelector('#movie_player') && document.querySelector('#movie_player').loadVideoById)")) as? Bool == true { break }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        guard isCurrent() else { return true }
        _ = await js("window.__ytmac && window.__ytmac.load('\(videoId.jsEscaped)', null, \(start))")
        return true
    }
    func play() { Task { await js("window.__ytmac && window.__ytmac.play()") } }
    func pause() { Task { await js("window.__ytmac && window.__ytmac.pause()") } }
    func seek(to t: Double) {
        snapshot.time = t
        Task { await js("window.__ytmac && window.__ytmac.seek(\(t))") }
    }
    func setVolume(_ v: Double) {
        cancelSingleFade()
        Task { await js("window.__ytmac && window.__ytmac.volume(\(Int(v.rounded())))") }
    }
    func setRate(_ r: Double) { Task { await js("window.__ytmac && window.__ytmac.rate(\(r))") } }
    func setVideoMode(_ on: Bool) { Task { await js("window.__ytmac && window.__ytmac.videoMode(\(on))") } }
    func setLoop(_ on: Bool) { Task { await js("window.__ytmac && window.__ytmac.setLoop(\(on))") } }
    func requestHD() { Task { await js("window.__ytmac && window.__ytmac.hd()") } }

    // MARK: - Volume fades (stepped from here, not by page timers)

    private var singleFade: DispatchSourceTimer?

    /// Moves the playing page's volume to `target` over `ms`, from `from` (or where it
    /// is now). Stepped by the app about 30 times a second, so it keeps its timing
    /// when the app is in the background (a page timer would be slowed to a crawl).
    func fade(from: Double? = nil, to target: Double, ms: Int) async {
        cancelSingleFade()
        let page = active
        let start = from ?? (snapshot.muted ? 0 : snapshot.volume)
        let length = Double(max(ms, 1)) / 1000
        let began = CACurrentMediaTime()
        var last = -1
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(33), leeway: .milliseconds(4))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                let p = min(1, (CACurrentMediaTime() - began) / length)
                let v = Int((start + (target - start) * p).rounded())
                if v != last { last = v; page.run("window.__ytmac && window.__ytmac.volume(\(v))") }
                if p >= 1 {
                    timer.cancel()
                    if self?.singleFade === timer { self?.singleFade = nil }
                }
            }
        }
        singleFade = timer
        timer.resume()
    }

    private func cancelSingleFade() {
        singleFade?.cancel()
        singleFade = nil
    }

    // MARK: - Crossfade (the second page)

    private var crossfadeGeneration = 0
    private var crossfadeRamp: DispatchSourceTimer?

    /// Creates the second page while Crossfade is on, and closes it when it's off
    /// (it holds a whole second YouTube Music page in memory).
    func setStandbyWanted(_ wanted: Bool) {
        if wanted, pages.count == 1 {
            let page = PlayerPage(bridge: self)
            pages.append(page)
            page.load()
            NotificationCenter.default.post(name: .playerPagesChanged, object: nil)
        } else if !wanted, let s = standby, !isCrossfading {
            let playing = active
            pages.removeAll { $0 === s }
            activeIndex = pages.firstIndex { $0 === playing } ?? 0
            s.close()
            standbyReady = false
            NotificationCenter.default.post(name: .playerPagesChanged, object: nil)
        }
    }

    /// Starts `videoId` on the second page and crossfades into it over `length` seconds
    /// (equal-power curves, so the overall loudness stays even). The moment the new
    /// song is really playing, its page becomes the player and `onSwap` runs; if it
    /// can't start, `onFail` runs and the current song carries on alone.
    func crossfade(to videoId: String, length: Double, target: @escaping () -> Double,
                   onSwap: @escaping () -> Void, onFail: @escaping () -> Void) {
        guard let next = standby, next.loaded, !isCrossfading else { onFail(); return }
        let old = active
        isCrossfading = true
        crossfadeGeneration += 1
        let gen = crossfadeGeneration
        let oldVolume = snapshot.muted ? 0 : snapshot.volume
        cancelSingleFade()
        Task {
            // Start silent (muted before any sound), then wait until it really plays.
            _ = await next.js("""
                (function(){ const p = document.querySelector('#movie_player');
                  window.__ytmac.setLoop(false);
                  try { p.mute(); p.setVolume(0); } catch (e) {}
                  window.__ytmac.load('\(videoId.jsEscaped)', null, 0);
                  try { p.mute(); p.setVolume(0); } catch (e) {}
                  return 0; })()
                """)
            var started = false
            let deadline = Date().addingTimeInterval(8)
            while Date() < deadline, gen == crossfadeGeneration {
                if let d = await next.js("window.__ytmac.state()") as? [String: Any],
                   (d["videoId"] as? String) == videoId,
                   (d["state"] as? NSNumber)?.intValue == 1,
                   ((d["time"] as? NSNumber)?.doubleValue ?? 0) > 0.02 {
                    started = true
                    break
                }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            guard gen == crossfadeGeneration else { return }       // cancelled meanwhile
            guard started else {
                isCrossfading = false
                next.run("window.__ytmac.pause()")
                onFail()
                return
            }
            PerfMonitor.note("crossfade: new song playing on the other player; swapping")
            // The new song is playing (silently): its page becomes the player.
            old.run("window.__ytmac.setLoop(false); window.__ytmacNP && window.__ytmacNP({ meta: null, state: 'none' })")
            activeIndex = pages.firstIndex { $0 === next } ?? activeIndex
            NotificationCenter.default.post(name: .playerPageSwapped, object: nil)
            onSwap()
            poll()
            runCrossfadeRamp(gen: gen, old: old, new: next, oldFrom: oldVolume, length: length, target: target)
        }
    }

    private func runCrossfadeRamp(gen: Int, old: PlayerPage, new: PlayerPage, oldFrom: Double,
                                  length: Double, target: @escaping () -> Double) {
        let began = CACurrentMediaTime()
        var lastOld = -1, lastNew = -1, step = 0
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(33), leeway: .milliseconds(4))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, gen == self.crossfadeGeneration else { timer.cancel(); return }
                let p = min(1, (CACurrentMediaTime() - began) / max(length, 0.05))
                let a = p * Double.pi / 2
                let nv = Int((target() * sin(a)).rounded())
                let ov = Int((oldFrom * cos(a)).rounded())
                if nv != lastNew { lastNew = nv; new.run("window.__ytmac.volume(\(nv))") }
                if ov != lastOld { lastOld = ov; old.run("window.__ytmac.volume(\(ov))") }
                step += 1
                if step % 15 == 1 { PerfMonitor.note(String(format: "crossfade ramp %.0f%%: new %d, old %d", p * 100, nv, ov)) }
                // Developer log: are both players really playing mid-crossfade?
                if step == 45, UserDefaults.standard.bool(forKey: "perfLog") {
                    Task {
                        let o = await old.evaluate("(()=>{const s=window.__ytmac.state();return s.state+'@'+s.time.toFixed(1)})()") as? String ?? "?"
                        let n = await new.evaluate("(()=>{const s=window.__ytmac.state();return s.state+'@'+s.time.toFixed(1)})()") as? String ?? "?"
                        PerfMonitor.note("crossfade mid-check: old player \(o), new player \(n) (state 1 = playing)")
                    }
                }
                if p >= 1 {
                    timer.cancel()
                    self.crossfadeRamp = nil
                    old.run("window.__ytmac.pause()")
                    self.isCrossfading = false
                    PerfMonitor.note("crossfade done: old player paused")
                }
            }
        }
        crossfadeRamp = timer
        timer.resume()
    }

    /// Stops a crossfade where it is (you paused, skipped, picked another song): the
    /// other page stops, and the playing one goes to `volume`.
    func cancelCrossfade(volume: Double) {
        guard isCrossfading else { return }
        crossfadeGeneration += 1
        crossfadeRamp?.cancel()
        crossfadeRamp = nil
        isCrossfading = false
        standby?.run("window.__ytmac && window.__ytmac.pause()")
        active.run("window.__ytmac && window.__ytmac.volume(\(Int(volume.rounded())))")
        if UserDefaults.standard.bool(forKey: "perfLog") {
            let (a, b) = (active, standby)
            Task {
                try? await Task.sleep(nanoseconds: 600_000_000)
                let q = "(()=>{const s=window.__ytmac.state();return s.state+' vol '+s.volume})()"
                let x = await a.evaluate(q) as? String ?? "?"
                let y = await b?.evaluate(q) as? String ?? "-"
                PerfMonitor.note("crossfade cancelled: playing player \(x), other player \(y) (2 = paused)")
            }
        }
    }

    // MARK: - State

    /// Reads the playing page's state now (normally every 0.2 s).
    func poll() {
        guard pageLoaded else { return }
        let sent = Date()
        active.webView.evaluateJavaScript("window.__ytmac ? window.__ytmac.state() : null") { [weak self] result, _ in
            guard let self, let d = result as? [String: Any] else { return }
            let received = Date()
            var s = PlayerSnapshot()
            s.measuredAt = sent.addingTimeInterval(received.timeIntervalSince(sent) / 2)
            s.ready = d["ready"] as? Bool ?? false
            s.state = (d["state"] as? NSNumber)?.intValue ?? -1
            s.time = (d["time"] as? NSNumber)?.doubleValue ?? 0
            s.duration = (d["duration"] as? NSNumber)?.doubleValue ?? 0
            s.videoId = d["videoId"] as? String
            s.volume = (d["volume"] as? NSNumber)?.doubleValue ?? 100
            s.muted = d["muted"] as? Bool ?? false
            s.rate = (d["rate"] as? NSNumber)?.doubleValue ?? 1
            s.hasVideo = d["hasVideo"] as? Bool ?? false
            s.ad = d["ad"] as? Bool ?? false
            if s != self.snapshot { self.snapshot = s }
        }
    }

    fileprivate func handle(message: Any, from page: PlayerPage) {
        guard let d = message as? [String: Any], let type = d["type"] as? String else { return }
        if type == "remote" {   // a Control Center / media-key / AirPods button, from either page
            NowPlayingService.shared.handleRemote(action: d["action"] as? String ?? "", seekTime: d["seekTime"] as? Double)
            return
        }
        if type == "boot" {
            if page === active { Task { await refreshClientInfo() } } else { standbyDidBoot(page) }
            return
        }
        if type == "youthere" { PerfMonitor.note("youthere prompt answered on the \(page === active ? "playing" : "second") player") }
        // Only the playing page's song concerns the app (the other one is fading
        // out, or waiting for the next song).
        guard page === active else { return }
        onEvent?(type, d)
    }

    fileprivate func pageDidLoad(_ page: PlayerPage) async {
        if page === active {
            await refreshClientInfo()
        } else if (await page.evaluate("!!(window.ytcfg && document.querySelector('#movie_player'))")) as? Bool == true {
            standbyDidBoot(page)
        }
    }

    private func standbyDidBoot(_ page: PlayerPage) {
        guard page !== active, !page.loaded else { return }
        PerfMonitor.note("crossfade: second player ready")
        page.loaded = true
        standbyReady = true
        NotificationCenter.default.post(name: .playerPagesChanged, object: nil)
    }

    fileprivate func pageCrashed(_ page: PlayerPage) {
        if page === active {
            // Recover from a crashed web process instead of silently going quiet.
            reload()
        } else {
            page.loaded = false
            standbyReady = false
            if isCrossfading { cancelCrossfade(volume: snapshot.volume) }
            page.load()
        }
    }

    func refreshClientInfo() async {
        let r = await active.evaluate("""
        (function(){ try { const g = (k)=>window.ytcfg && ytcfg.get(k);
          return JSON.stringify({v:g('INNERTUBE_CLIENT_VERSION'), vd:g('VISITOR_DATA'), hl:g('HL'), gl:g('GL'),
            li:g('LOGGED_IN'), pid:g('DELEGATED_SESSION_ID')}); } catch(e) { return null } })()
        """)
        guard let s = r as? String, let j = try? JSON(data: Data(s.utf8)) else { return }
        if let v = j.v.string { client.clientVersion = v }
        if let v = j.vd.string { client.visitorData = v }
        if let v = j.hl.string { client.hl = v }
        if let v = j.gl.string { client.gl = v }
        client.loggedIn = j.li.bool ?? false
        client.pageId = j.pid.string
        active.loaded = true
        if !pageLoaded { pageLoaded = true }
        NotificationCenter.default.post(name: .ytBridgeReady, object: nil)
    }

    fileprivate static func policy(for navigationAction: WKNavigationAction) -> WKNavigationActionPolicy {
        // Keep the hidden player on music.youtube.com; open anything else externally.
        guard let url = navigationAction.request.url else { return .cancel }
        if url.scheme == "about" || url.scheme == "blob" || url.scheme == "data" { return .allow }
        guard url.scheme == "https", let host = url.host else { return .cancel }
        if navigationAction.targetFrame?.isMainFrame == false { return .allow }
        // Exact domains or real subdomains only ("evilyoutube.com" must not pass).
        let trusted = ["youtube.com", "google.com", "gstatic.com"]
        if trusted.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return .allow }
        return .cancel
    }
}

extension Notification.Name {
    static let ytBridgeReady = Notification.Name("ytBridgeReady")
    /// A player page was added or removed (Crossfade turned on or off).
    static let playerPagesChanged = Notification.Name("playerPagesChanged")
    /// The other page became the player (a crossfade started the next song on it).
    static let playerPageSwapped = Notification.Name("playerPageSwapped")
}

/// One hidden music.youtube.com page with its own YouTube player.
@MainActor
final class PlayerPage: NSObject, WKNavigationDelegate {
    let webView: WKWebView
    /// The YouTube Music app inside has booted (ytcfg and the player exist).
    var loaded = false
    weak var bridge: WebBridge?

    init(bridge: WebBridge) {
        self.bridge = bridge
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()   // persistent cookies = stays signed in
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.isElementFullscreenEnabled = true
        WebBridge.enableMediaSession(config.preferences)
        WebBridge.disableBackgroundThrottling(config.preferences)
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        let ucc = WKUserContentController()
        ucc.addUserScript(WKUserScript(source: WebBridge.injectedJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        ucc.addUserScript(WKUserScript(source: WebBridge.injectedCSSJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        config.userContentController = ucc
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1280, height: 720), configuration: config)
        super.init()
        webView.customUserAgent = WebBridge.userAgent
        webView.navigationDelegate = self
        webView.underPageBackgroundColor = .black
        webView.setValue(false, forKey: "drawsBackground")
        ucc.add(WeakHandler(self), name: "ytmac")
    }

    func load() {
        webView.load(URLRequest(url: URL(string: WebBridge.origin + "/")!))
    }

    /// Runs script once the page has booted (nil before).
    func js(_ code: String) async -> Any? {
        guard loaded else { return nil }
        return try? await webView.evaluateJavaScript(code)
    }

    /// Runs script whether or not the page has booted.
    func evaluate(_ code: String) async -> Any? {
        try? await webView.evaluateJavaScript(code)
    }

    /// Fire-and-forget (the fast volume steps of a fade).
    func run(_ code: String) {
        guard loaded else { return }
        webView.evaluateJavaScript(code, completionHandler: nil)
    }

    /// Takes the page down for good (Crossfade turned off).
    func close() {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "ytmac")
        webView.removeFromSuperview()
        loaded = false
    }

    fileprivate func received(_ body: Any) { bridge?.handle(message: body, from: self) }

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in
            // ytcfg is available once the document has loaded.
            try? await Task.sleep(nanoseconds: 300_000_000)
            await self.bridge?.pageDidLoad(self)
        }
    }

    /// No connection: keep trying, so the player works as soon as the network is back.
    nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if !loaded, self.webView.navigationDelegate != nil { load() }   // no delegate = closed
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        WebBridge.policy(for: navigationAction)
    }

    nonisolated func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Task { @MainActor in self.bridge?.pageCrashed(self) }
    }
}

private final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var page: PlayerPage?
    init(_ p: PlayerPage) { page = p }
    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        // Only YouTube Music's own page may talk to the app.
        guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.protocol == "https",
              message.frameInfo.securityOrigin.host == "music.youtube.com" else { return }
        let body = message.body
        Task { @MainActor in self.page?.received(body) }
    }
}

extension String {
    var jsEscaped: String {
        replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
}
