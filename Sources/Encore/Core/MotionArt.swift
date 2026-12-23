import Foundation
import CryptoKit

/// Apple Music motion artwork (the animated covers), looked up on Apple's
/// official catalog API with the listener's own MusicKit key.
///
/// The matching is ported from BitChord's AppleMusicCanvas: a free-text search
/// returns plausible wrong albums, so hits are scored and compilations skipped.
/// Unlike BitChord, the bearer token is signed here from the user's key; nothing
/// is taken from Apple's web player.
@MainActor
final class MotionArt: ObservableObject {
    static let shared = MotionArt()

    /// The looping clip for the current track, or nil.
    @Published private(set) var current: URL?
    @Published private(set) var hasKey = MusicKitKey.load() != nil

    private var cache: [String: URL?] = [:]
    private var lookup: Task<Void, Never>?
    private var token: (jwt: String, expires: Date)?

    /// Several covers (Now Playing, mini players) call this for the same track; only one lookup runs.
    func update(for track: Track?, enabled: Bool) {
        guard enabled, let track, let key = MusicKitKey.load() else {
            lookup?.cancel(); inFlight = nil; current = nil; return
        }
        if let hit = cache[track.videoId] { current = hit; return }
        guard inFlight != track.videoId else { return }
        lookup?.cancel()
        current = nil
        let id = track.videoId
        inFlight = id
        lookup = Task {
            // A failed request isn't "no clip": it's not remembered, so the song is tried again.
            do {
                let url = try await search(title: track.title, artist: track.artistLine, album: track.album?.name, key: key)
                guard !Task.isCancelled else { return }
                cache[id] = url
                current = url
            } catch {}
            if !Task.isCancelled { inFlight = nil }
        }
    }
    private var inFlight: String?

    func setKey(_ key: MusicKitKey?) {
        if let key { key.save() } else { MusicKitKey.clear() }
        token = nil
        cache.removeAll()
        hasKey = key != nil
    }

    // MARK: - Catalog search (ported from BitChord)

    private static let amp = "https://amp-api.music.apple.com/v1/catalog/us"
    private static let minScore = 12

    private func search(title rawTitle: String, artist: String, album: String?, key: MusicKitKey) async throws -> URL? {
        let title = rawTitle.cleanedForCanvas
        var term = title.localizedCaseInsensitiveContains(artist) ? "" : artist + " "
        term += title
        if let album, !album.isEmpty, !title.localizedCaseInsensitiveContains(album) { term += " " + album }

        guard let body = try await get("\(Self.amp)/search", ["term": term, "types": "songs", "limit": "10",
                                                          "extend": "editorialVideo", "include": "albums"], key: key),
              let songs = ((body["results"] as? [String: Any])?["songs"] as? [String: Any])?["data"] as? [[String: Any]]
        else { return nil }

        let ranked = songs.compactMap { s in Self.score(s, title: title, artist: artist, album: album).map { ($0, s) } }
            .sorted { $0.0 > $1.0 }
        for (score, song) in ranked where score >= Self.minScore {
            let attrs = song["attributes"] as? [String: Any] ?? [:]
            if let video = attrs["editorialVideo"] as? [String: Any], let url = Self.motionURL(video) { return url }
            guard let albumId = Self.albumId(song),
                  let body = try await get("\(Self.amp)/albums/\(albumId)", ["extend": "editorialVideo"], key: key),
                  let record = (body["data"] as? [[String: Any]])?.first,
                  let a = record["attributes"] as? [String: Any],
                  !Self.isCompilation(a["name"] as? String ?? ""),
                  let video = a["editorialVideo"] as? [String: Any],
                  let url = Self.motionURL(video)
            else { continue }
            return url
        }
        return nil
    }

    private func get(_ url: String, _ query: [String: String], key: MusicKitKey) async throws -> [String: Any]? {
        guard var c = URLComponents(string: url) else { return nil }
        c.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let u = c.url, let jwt = developerToken(key) else { return nil }
        var req = URLRequest(url: u, timeoutInterval: 8)
        req.setValue("Bearer \(jwt)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 { token = nil }
        if code == 404 { return nil }   // Apple doesn't have it
        guard code == 200 else { throw APIError.http(code, "") }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    /// ES256 developer token signed with the user's key; Apple allows up to six months, 12 h is plenty.
    private func developerToken(_ key: MusicKitKey) -> String? {
        if let token, token.expires > Date().addingTimeInterval(60) { return token.jwt }
        guard let pk = try? P256.Signing.PrivateKey(pemRepresentation: key.pem) else { return nil }
        let now = Int(Date().timeIntervalSince1970), exp = now + 12 * 3600
        func b64(_ d: Data) -> String {
            d.base64EncodedString().replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        }
        let header = b64(Data(#"{"alg":"ES256","kid":"\#(key.keyID)"}"#.utf8))
        let claims = b64(Data(#"{"iss":"\#(key.teamID)","iat":\#(now),"exp":\#(exp)}"#.utf8))
        let input = header + "." + claims
        guard let sig = try? pk.signature(for: Data(input.utf8)) else { return nil }
        let jwt = input + "." + b64(sig.rawRepresentation)
        token = (jwt, Date(timeIntervalSince1970: TimeInterval(exp)))
        return jwt
    }

    // MARK: - Matching helpers (BitChord's scoring)

    static func score(_ record: [String: Any], title: String, artist: String, album: String?) -> Int? {
        guard let a = record["attributes"] as? [String: Any] else { return nil }
        let hitName = a["name"] as? String ?? "", hitArtist = a["artistName"] as? String ?? ""
        let hitAlbum = a["albumName"] as? String ?? ""
        if isCompilation(hitName) || isCompilation(hitAlbum) { return nil }
        let wanted = splitArtists(artist), credited = splitArtists(hitArtist)
        guard !wanted.isEmpty, !credited.isEmpty, wanted.allSatisfy(credited.contains) else { return nil }
        var v = 10
        let wt = norm(title), ht = norm(hitName)
        v += ht == wt ? 15 : (ht.contains(wt) || wt.contains(ht)) ? 7 : -10
        if let album, !album.isEmpty, !hitAlbum.isEmpty {
            let wa = norm(album), ga = norm(hitAlbum)
            v += ga == wa ? 20 : (ga.contains(wa) || wa.contains(ga)) ? 10 : 0
        }
        for w in ["deluxe", "expanded", "remastered", "remix", "version", "edit", "mix", "bonus"] {
            let inW = title.localizedCaseInsensitiveContains(w), inH = hitName.localizedCaseInsensitiveContains(w)
            v += inW && inH ? 5 : inH ? -3 : 0
        }
        return v
    }

    /// Square rendition first: it fills a square cover without cropping.
    static func motionURL(_ video: [String: Any]) -> URL? {
        func link(_ k: String) -> String? {
            guard let asset = video[k] as? [String: Any] else { return nil }
            return (asset["video"] ?? asset["videoUrl"] ?? asset["hlsUrl"] ?? asset["url"]) as? String
        }
        let s = link("motionDetailSquare") ?? link("motionSquareVideo1x1") ?? link("motionDetailRaw")
            ?? link("motionDetailTall") ?? link("motionTallVideo3x4")
        return s.flatMap(URL.init(string:))
    }

    static func albumId(_ song: [String: Any]) -> String? {
        let rel = (((song["relationships"] as? [String: Any])?["albums"] as? [String: Any])?["data"] as? [[String: Any]])?.first?["id"] as? String
        if let rel { return rel.hasPrefix("pl.") ? nil : rel }
        guard let url = (song["attributes"] as? [String: Any])?["url"] as? String,
              let tail = url.components(separatedBy: "/album/").dropFirst().first else { return nil }
        let id = String(tail.split(separator: "?").first?.split(separator: "/").last ?? "")
        return !id.isEmpty && id.allSatisfy(\.isNumber) ? id : nil
    }

    static func isCompilation(_ name: String) -> Bool {
        let l = name.lowercased()
        return ["playlist", "set list", "essentials", "dj mix", "mixed", "apple music", "today's hits", "session"]
            .contains { l.contains($0) }
    }

    static func norm(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .init(identifier: "en"))
            .replacingOccurrences(of: "æ", with: "ae").replacingOccurrences(of: "œ", with: "oe")
            .replacingOccurrences(of: "ß", with: "ss")
            .replacingOccurrences(of: "[^a-z0-9\\s]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    static func splitArtists(_ raw: String) -> [String] {
        raw.replacingOccurrences(of: #"\s*,\s*|\s*&\s*|\s+×\s+|\s+x\s+|\bfeat\.?\b|\bft\.?\b|\bfeaturing\b|\bwith\b"#,
                                 with: "\u{1}", options: [.regularExpression, .caseInsensitive])
            .split(separator: "\u{1}").map { norm(String($0)) }.filter { !$0.isEmpty }
    }
}

private extension String {
    /// YouTube Music packaging that catalog searches never see (BitChord's cleanedForCanvas).
    var cleanedForCanvas: String {
        let s = replacingOccurrences(of: #"\((?:from|official|lyrical|video|audio)[^)]*\)|\[[^\]]*\]|\b(?:official (?:video|audio|music video)|lyrical|full song|4k video)\b"#,
                                     with: " ", options: [.regularExpression, .caseInsensitive])
            .components(separatedBy: " | ").first ?? self
        let t = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? self : t
    }
}

/// The user's MusicKit key (.p8 from developer.apple.com) plus its Key ID and Team ID.
/// Kept in the app's sandbox container, readable only by this user: the app is ad-hoc
/// signed, so a Keychain item would prompt for access again after every update.
struct MusicKitKey: Codable {
    var keyID: String
    var teamID: String
    var pem: String

    private static var file: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Encore", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("musickit-key.json")
    }

    static func load() -> MusicKitKey? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(MusicKitKey.self, from: $0) }
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: Self.file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.file.path)
    }

    static func clear() { try? FileManager.default.removeItem(at: file) }

    /// True when the PEM parses as a P-256 signing key.
    var isValid: Bool { (try? P256.Signing.PrivateKey(pemRepresentation: pem)) != nil }
}
