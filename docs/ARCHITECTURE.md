# Architecture

New to the code? Start with [Changing things](CHANGING-THINGS.md), which says which file to open for what.

Encore is a Swift Package (`Package.swift`) with one executable target. `build.sh` wraps the binary into a sandboxed `.app`, using `Resources/Info.plist` and `Resources/Encore.entitlements`.

```
Sources/Encore/
  App/    entry point, scenes, app model, Dock icon
  Core/   networking, parsing, playback, lyrics, preferences, stores
  UI/     SwiftUI views and styles
```

## Playback (`Core/WebBridge.swift`, `Core/PlayerScript.swift`, `Core/Player.swift`)

A hidden `WKWebView` loads music.youtube.com with your session. An injected script (`window.__ytmac`) exposes:

- player state
- load, play, pause, seek, volume and playback rate
- HD selection and volume fades
- song endings: a song is ended (or, on repeat one, restarted) 0.35 s before the media element finishes, so YouTube's own autoplay never starts a different song first. Endings during ads are ignored.
- a canvas video mode, used for Song/Video switching

There is no equaliser: WebKit hands Web Audio pure silence for YouTube's (Media Source) audio, so routing it through Web Audio filters would only mute it.

The view is kept alive in an off-screen parking window, or mounted in the main window for video.

`PlayerController` owns the queue: radio/autoplay, shuffle, repeat, sleep timer, a persisted queue and counterpart video switching. It also runs crossfade. `WebBridge` keeps a second, muted player page for a song's last 40 seconds (and closes it again); the next song starts there, the two pages swap roles, and a 30 Hz equal-power volume ramp (driven from Swift, since hidden pages' timers are throttled) fades one out and the other in. Smart rules: same album plays straight through, at most a tenth of the song. It also runs the SponsorBlock check and records play stats. `PlaybackClock` extrapolates playback time between polls, which keeps lyrics smooth.

## Data (`Core/InnerTube.swift`, `Core/Parser.swift`, `Core/JSON.swift`)

Library, search and browse requests go to InnerTube's JSON API over `URLSession`, using the web view's cookies and a `SAPISIDHASH` authorisation header. `JSON` is a tolerant, dynamic-member wrapper. `Parser` turns renderers into `MediaItem`, `Track`, `Shelf` and page models, and ignores anything it doesn't recognise.

`music/get_queue` fills in track lengths that list responses leave out (`DurationCache` in `Core/Stores.swift`).

## Lyrics (`Core/Lyrics.swift`, `UI/KaraokeLayer.swift`)

Sources, in order:

1. Better Lyrics word-synced TTML, parsed by `TTMLParser`
2. LRCLIB line-synced LRC
3. YouTube Music's own plain lyrics

Each line is laid out with Core Text into a bitmap and animated with one `CALayer` per letter. Each word has a gradient sweep mask, the letters lift as they are sung, long-held words swell, and each word gets a fading glow.

Timing defaults follow Better Lyrics:

| Setting | Value |
| --- | --- |
| Lead | 150 ms (word-synced) / 115 ms (line-synced) |
| Sweep | 1.6 × word duration, starting 10% early |
| Line scale | 0.95 → 1 over 166 ms |
| Scroll curve | cubic-bezier(0.86, 0, 0.2, 1) over 750 ms |

## Interface (`UI/`)

**Themes (`UI/Themes/`).** `Prefs.look` holds the chosen theme and its palette; the main window hands it down as `@Environment(\.look)`. Views ask `look.isClassic`: Classic draws the original look, and everything else goes through the theme. Classic is the off switch, so its code stays as it was.

- `ThemeDesign.swift` says what a theme can draw: Home, Explore, Library, an album, an artist, Search, Settings, the player screens and the small windows. It is a class with a plain version of each. A theme is one file in `Designs/`, a subclass that replaces the parts it does its own way.
- The pages collect the content (`HomeContent`, `AlbumContent` and so on) and ask the design for rows. `ThemedPages.swift` shows those rows and builds only the ones near the screen.
- `Kit.swift`, `PageParts.swift` and `PlayerParts.swift` hold what the themes share: covers, song rows, buttons, sliders, lyrics. `Tones.swift` works out the light and dark colours, `CoverColour.swift` the main colour of a cover, `FitText.swift` titles that shrink or roll, `LiquidGlass.swift` the glass of the player.
- `OpenSongs.swift` loads the songs of the album a theme shows open on Home. `ThemePreview.swift` draws the small pictures of every theme in Settings from your own Home.
- Anything that moves for ever (rolling titles, records, bars) runs in Core Animation, not SwiftUI, so it costs almost nothing.
- `Snapshot.swift` (debug builds only) draws pages to pictures, to compare with the mock-ups: `.build/debug/Encore -snapshot <folder> -data <samples> -themes vinyl -pages home,album -modes dark,light`. Add `-full` for whole pages, `-front` for clear glass, `-wait 12` for the previews in Settings.

| File | Contents |
| --- | --- |
| `ContentView.swift` | Window layout: animated background, sidebar, detail pane, queue, floating top bar and player bar, search panel, Now Playing overlay |
| `Sidebar.swift` | The resizable sidebar and its Customise sheet |
| `Theme.swift` | Glass panels (Liquid Glass on macOS 26, frosted or solid otherwise), button styles, the shared animation timings (`Motion`) |
| `AmbientBackground.swift` | The moving background made from the song's cover (Core Animation) |
| `WindowChrome.swift` | Traffic-light placement, the area the window is dragged by |
| `Pages.swift` | Home, Explore and browse shelves |
| `CollectionPage.swift` | Albums and playlists, on a native `List` for fast scrolling |
| `ArtistPage.swift`, `LibraryPage.swift`, `SearchPage.swift` | The artist, library and search results pages |
| `PageControls.swift` | Controls the pages share: filter field, chips |
| `Feed.swift` | The endless Home/Explore feed: a SwiftUI scroll view whose rows are prepared ahead while you're not scrolling, released far from view (keeping their exact height), and paused during width animations |
| `Components.swift` | Cards (fixed size, so carousels never measure them), the right-click menu, loading and error views |
| `TrackRow.swift`, `Shelf.swift` | One song in a list; carousels and left-packed grids |
| `PlayerBar.swift` | Player bar, transport, scrubber, volume, crossfade |
| `NowPlayingView.swift` | Now Playing (Lyrics and Artwork views), video host, Up Next |
| `LyricsView.swift` | The lyrics pane: which lines show, scrolling, blur |
| `TiltingCover.swift`, `CoverMotion.swift` | The big cover: tilt and breathing; animated covers (all Core Animation) |
| `LockScreenArt.swift` | The lock screen player: a non-activating panel placed above the lock screen through a private window-server space (SkyLight, looked up at run time), shown only while the screen is locked and music plays. An iPhone-style card (cover, title, progress, controls, AirPlay output picker) on tinted Liquid Glass; clicking the cover fills the screen with the art (sharp, fitted, over a blurred copy) |
| `Uploads.swift` | Library › Uploads: uploaded songs, albums, artists (with "more" pages) and uploading files (the same two-step upload music.youtube.com uses) |
| `UserExtensionsView.swift` | Settings for the user's own JavaScript extensions |

Other parts:

- `App/MoveToApplications.swift` offers to move Encore to Applications when you open it from the disk image. The sandboxed app can't write there, so `Sources/EncoreUpdater/Install.swift` copies it, reopens it, and puts the disk image in the Trash.
- `Core/Updater.swift` reads the repository's releases feed, downloads the new zip with progress, and hands it to `Sources/EncoreUpdater` (bundled as `Contents/Helpers/Encore Updater.app`, not sandboxed) through a request file in the app's container, since a sandboxed app can't pass launch arguments. The helper verifies the zip's Ed25519 signature against the release key, checks the bundle ID, keeps the app's custom name (re-signing it), moves the old copy to the Trash, installs the new one and reopens it. `scripts/package.sh` signs each release zip with the key in `~/.config/encore/update-signing-key` (kept off the repository).
- `Core/WidgetFeed.swift` writes what's playing to `~/Library/Application Support/Encore Widget/` for the WidgetKit extension in `Sources/EncoreWidgets` (bundled in `Contents/PlugIns`), and acts on its buttons.
- `Core/UserExtensions.swift` runs the user's extensions in JavaScriptCore with a small `encore` API.
| `QueueAndMini.swift` | Queue inspector, mini player, menu bar player |
| `SignIn.swift` | The welcome screen and the sign-in web view |
| `SettingsView.swift`, `SettingsParts.swift` | The settings pages, and the rows and cards they're built from |
| `About.swift` | The About window |

## Preferences and stores

| File | Stores |
| --- | --- |
| `Prefs.swift` | All settings, in `UserDefaults` |
| `Stores.swift` | Sidebar layout, Speed Dial, local play counts and the track-length cache, as JSON in `UserDefaults` |
| `Shortcuts.swift` | Rebindable shortcuts |

## Debugging

- **Frame-pacing log:** run `defaults write local.ytmusicmac perfLog -bool YES` (add `perfLogAll` to count every frame, not just scrolling). The log is written to `~/Library/Containers/local.ytmusicmac/Data/tmp/perf.log`, along with crossfade decisions.
- **Sidebar animation benchmark:** with `perfLog` on, posting the distributed notification `local.ytmusicmac.perf.toggleSidebar` toggles the sidebar and logs the frames of that animation.
- **Opening benchmark:** the notification `local.ytmusicmac.perf.open` opens what its object names (`home`, `explore`, `library`, `playlist:<id>`, `player`, `lyrics`, `queue` or `close`) and logs the frames of the next 0.7 s. `local.ytmusicmac.perf.scrollTest` scrolls the page down and up for 6 s. On a 120 Hz screen a perfect run is 84 and 720 frames.
- **Launch at an exact window size:** `open build/Encore.app --args -debugWindowSize 1400x900`

## Windows and Linux

SwiftUI, AppKit and WebKit are Apple-only, so Windows and Linux have an app of their own in [`desktop/`](../desktop/README.md), written in Rust with Tauri. It is an early version. It works the same way: a hidden YouTube Music page plays the sound, using the same player script, and the requests, parser and lyrics are ports of the Swift files in `Core/`. A fix to one of those usually belongs in both apps.
