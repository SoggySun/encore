// One song in a list.

import SwiftUI

// MARK: - Track row

struct TrackRow: View {
    /// Fits "100:00:00" at 12 pt monospaced digits.
    static let timeColumn: CGFloat = 64
    let item: MediaItem
    var index: Int? = nil
    var showArtwork = true
    var showAlbum = true
    var playlistContext: (playlistId: String, editable: Bool)? = nil
    var onRemoved: (() -> Void)? = nil
    var onPlay: () -> Void
    @ObservedObject private var now = PlayerController.shared.now
    @ObservedObject private var durations = DurationCache.shared
    @ObservedObject private var likes = LikeStore.shared
    @State private var hover = false
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }

    private var duration: TimeInterval? { item.duration ?? item.videoId.flatMap(durations.duration) }

    private var isCurrent: Bool { item.videoId != nil && now.videoId == item.videoId }

    private var titleLine: some View {
        HStack(spacing: 5) {
            Text(item.title).font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                .foregroundStyle(isCurrent ? Color.accentColor : .primary)
                .lineLimit(1)
            if item.isExplicit { ExplicitBadge() }
            if item.kind == .video { Image(systemName: "play.rectangle").font(.system(size: 10)).foregroundStyle(.secondary) }
        }
    }

    /// "62M plays" / "4.6M views" from the subtitle, when YouTube gives one.
    private var playsText: String? {
        item.subtitle.components(separatedBy: " • ").first { $0.contains("plays") || $0.contains("views") }?
            .trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                if showArtwork {
                    Artwork(url: item.thumbnail, cornerRadius: 6, aspect: 1, size: 40)
                        .frame(width: 40, height: 40)
                        .overlay {
                            if hover || isCurrent {
                                RoundedRectangle(cornerRadius: 4).fill(.black.opacity(0.45))
                                if hover && !isCurrent {
                                    Image(systemName: "play.fill").foregroundStyle(.white)
                                } else { PlayingBars(animating: now.isPlaying).foregroundStyle(.white) }
                            }
                        }
                } else {
                    Group {
                        if isCurrent { PlayingBars(animating: now.isPlaying) }
                        else if hover { Image(systemName: "play.fill").font(.system(size: 11)) }
                        else { Text(index.map { "\($0)" } ?? "").font(.system(size: 13).monospacedDigit()).foregroundStyle(.secondary) }
                    }
                    .frame(width: 24)
                }
            }
            if showAlbum {
                // Wide lists: Apple Music-style columns that share the row's width.
                // No layoutPriority: the three columns split the width evenly
                // (a priority let the title swallow the artist/album columns).
                titleLine
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                ArtistLinks(artists: item.artists, fallback: item.subtitle, interactive: hover)
                    .font(.system(size: 12.5)).foregroundStyle(.secondary).lineLimit(1)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                Group {
                    if let album = item.album, hover {
                        Text(album.name)
                            .underlineOnHover()
                            .onTapGesture { if album.browseId != nil { model.openAlbum(album) } }
                    } else if let album = item.album {
                        Text(album.name)
                    } else {
                        Text(playsText ?? "")
                    }
                }
                .font(.system(size: 12.5)).foregroundStyle(.secondary).lineLimit(1)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    titleLine
                    ArtistLinks(artists: item.artists, fallback: item.subtitle, interactive: hover)
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let plays = playsText {
                    Text(plays).font(.system(size: 12)).foregroundStyle(.tertiary).lineLimit(1).fixedSize()
                }
            }
            // Like · length · more as one evenly spaced cluster. The length sits
            // centred in a column wide enough for "100:00:00", so the gaps on both
            // sides of it are equal and nothing moves, however long a track is.
            // The buttons are real controls only while the row is under the pointer;
            // otherwise the same icons are drawn as plain images. Every control (and
            // hover handler) on a page is re-measured on each scroll frame, and a list
            // has hundreds of rows, so this keeps scrolling smooth.
            HStack(spacing: 4) {
                if let vid = item.videoId, !hover {
                    let isLiked = likes.liked.contains(vid)
                    Image(systemName: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isLiked ? Color.accentColor : .primary)
                        .frame(width: 26, height: 26)
                        // Resting rows stay quiet: only a liked song keeps its thumb.
                        .opacity(isLiked ? 0.85 : 0)
                } else if let vid = item.videoId {
                    // Filled and in the accent colour when liked; tap again to unlike.
                    let isLiked = likes.liked.contains(vid)
                    Button {
                        player.setLike(isLiked ? .indifferent : .like, for: vid)
                        model.flash(isLiked ? "Removed from Liked Music" : "Added to Liked Music")
                    } label: {
                        Image(systemName: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                            .foregroundStyle(isLiked ? Color.accentColor : .primary)
                    }
                    .buttonStyle(BarIconStyle(size: 12, diameter: 26)).help(isLiked ? "Remove like" : "Like")
                    .opacity(hover || isLiked ? 1 : 0.4)
                } else {
                    Color.clear.frame(width: 26, height: 26)
                }
                Text(duration.map(formatTime) ?? "")
                    .font(.system(size: 12).monospacedDigit()).foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .frame(width: TrackRow.timeColumn, alignment: .center)
                if hover {
                    Menu {
                        ItemMenu(item: item, playlistContext: playlistContext, onRemoved: onRemoved)
                    } label: {
                        Image(systemName: "ellipsis").frame(width: 26, height: 26).contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 26, height: 26)
                } else {
                    Image(systemName: "ellipsis").font(.system(size: 13))
                        .frame(width: 26, height: 26).opacity(0)
                }
            }
            .fixedSize()
            .pinnedToTrailingEdge()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(isCurrent ? 0.08 : (hover ? 0.12 : 0)))
        }
        // Hairline between rows (hidden under the hover/current highlight).
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.primary.opacity(hover || isCurrent ? 0 : 0.07)).frame(height: 0.5)
                .padding(.leading, showArtwork ? 62 : 46).padding(.trailing, 10)
                .offset(y: 1)
        }
        .contentShape(Rectangle())
        .onAppear { if item.duration == nil, let v = item.videoId { durations.request(v) } }
        .onHover { h in if !(h && ScrollActivity.isScrolling) { hover = h } }
        .onTapGesture(count: 2) { onPlay() }
        .contextMenu {
            ItemMenu(item: item, playlistContext: playlistContext, onRemoved: onRemoved)
                
        }
        .overlay(alignment: .leading) {
            // Single click on the artwork / number plays, like Apple Music.
            Color.clear.frame(width: showArtwork ? 50 : 34).contentShape(Rectangle()).onTapGesture { onPlay() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onPlay() }
    }
}

struct ArtistLinks: View {
    let artists: [ArtistRef]
    var fallback: String = ""
    /// Off: plain text (no hover or click handling), e.g. a list row that isn't
    /// under the pointer; the row turns it on when hovered.
    var interactive = true
    private var model: AppModel { .shared }

    var body: some View {
        if artists.isEmpty {
            Text(fallback)
        } else if !interactive {
            Text(artists.map(\.name).joined(separator: ", "))
        } else {
            HStack(spacing: 0) {
                ForEach(Array(artists.enumerated()), id: \.offset) { i, a in
                    if a.browseId != nil {
                        Text(a.name).underlineOnHover().onTapGesture { model.openArtist(a) }
                    } else {
                        Text(a.name)
                    }
                    if i < artists.count - 1 { Text(", ") }
                }
            }
        }
    }
}

struct UnderlineOnHover: ViewModifier {
    @State private var hover = false
    func body(content: Content) -> some View {
        content.underline(hover).onHover { hover = $0 }
    }
}
extension View { func underlineOnHover() -> some View { modifier(UnderlineOnHover()) } }
