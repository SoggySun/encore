<p align="center">
  <img src="docs/media/icon.png" width="128" height="128" alt="Encore app icon">
</p>

<h1 align="center">Encore</h1>

<p align="center">
  <b>YouTube Music, made for the Mac.</b><br>
  A native SwiftUI client with word-by-word synced lyrics, a lock screen player, widgets and Liquid Glass.
</p>

<p align="center">
  <a href="https://github.com/SoggySun/encore/releases/latest"><img src="https://img.shields.io/github/v/release/SoggySun/encore?label=release&color=F2457B" alt="Latest release"></a>
  <a href="https://github.com/SoggySun/encore/releases"><img src="https://img.shields.io/github/downloads/SoggySun/encore/total?color=444" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-444?logo=apple" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-444" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white" alt="Swift and SwiftUI">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/SoggySun/encore?color=444" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/SoggySun/encore/releases/latest"><b>Download</b></a> ·
  <a href="#features">Features</a> ·
  <a href="#build-from-source">Build</a> ·
  <a href="docs/ARCHITECTURE.md">Architecture</a>
</p>

https://github.com/user-attachments/assets/ad9ed2b3-3770-4d98-b6e7-bf348c194970

> [!NOTE]
> Encore is an independent, unofficial project. It isn't affiliated with Google, YouTube or Apple. You sign in with your own YouTube Music account, and Premium works as usual (no ads, higher-quality audio).

## Features

**Listening**
- Home, Explore, Charts, Moods, New Releases and your whole library: playlists, liked songs, albums, artists, uploads and history.
- Search with live suggestions and filters for songs, videos, albums, artists, playlists and podcasts.
- A queue you can reorder, plus shuffle, repeat, autoplay radio, crossfade (up to 12 s), a sleep timer and playback speed.

**Now Playing**
- A full-window player with an animated background drawn from the artwork, and Song/Video switching.
- **Synced lyrics that follow the singer.** Each word fills as it's sung and waits through pauses and held notes. Timings come from Better Lyrics, KuGou, NetEase and LRCLIB, with YouTube Music's own lyrics as the fallback.

**All over your Mac**
- A lock screen player with controls and an AirPlay picker, tinted to the cover.
- A mini player, a menu bar player, and desktop widgets in three sizes.
- Media keys, Control Center, AirPods controls and the Dock menu all work.

**Your way**
- Light or dark, any accent colour, and Liquid Glass, Frosted or Solid panels.
- Five app icons, from the pink ticket to the first "e", that follow the system's light, dark, clear and tinted styles.
- Rebindable shortcuts, a ⌘K command menu, and a layout that adapts from full screen down to a half-screen tile.
- Small JavaScript extensions, plus built-in SponsorBlock and auto-skip for disliked songs.
- Signed in-app updates.

## Screenshots

| Home | Now Playing |
| --- | --- |
| ![Home](docs/screenshots/home.jpg) | ![Now Playing with synced lyrics](docs/screenshots/nowplaying.jpg) |
| **Lock screen and mini player** | **Search** |
| ![Lock screen card and mini player](docs/screenshots/players.jpg) | ![Search](docs/screenshots/search.jpg) |
| **Artist** | **Appearance** |
| ![Artist page](docs/screenshots/artist.jpg) | ![Appearance settings](docs/screenshots/settings.jpg) |

<sub>Taken signed out, with sample content. Artwork belongs to its owners. The lyrics are from a public-domain hymn.</sub>

## Install

1. Download `Encore-x.y.z.dmg` from the [latest release](https://github.com/SoggySun/encore/releases/latest), open it and drag **Encore** into Applications.
2. The app isn't notarised yet, so macOS blocks the first open. Go to **System Settings → Privacy & Security** and choose **Open Anyway**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Encore.app
   ```
3. Click **Continue with Google** and sign in on Google's own page.

Encore keeps itself up to date after that. You need an Apple Silicon Mac with macOS 14 or later. Liquid Glass needs macOS 26; earlier versions use frosted glass.

## Build from source

You need Xcode 16 or later (Xcode 26 for the Liquid Glass APIs).

```bash
git clone https://github.com/SoggySun/encore.git
cd encore
./build.sh --run       # builds build.noindex/Encore.app and opens it
```

`./build.sh --install` copies the app to Applications, and `scripts/package.sh` builds the release DMG and zip in `dist/`. You can also open `Package.swift` in Xcode. It has three targets: the app, the widgets (`EncoreWidgets`) and the update helper (`EncoreUpdater`).

## How it works

- **Interface:** SwiftUI and AppKit. The lyrics, artwork motion and backgrounds use Core Animation, so they stay light on the CPU.
- **Library and search:** YouTube Music's InnerTube API, parsed defensively, so a change on Google's side breaks one section rather than the app.
- **Playback:** a hidden `WKWebView` runs YouTube's own player. Stream deciphering, Premium quality and DRM stay in Google's code.
- **Updates:** each release zip is signed with Ed25519, and a small helper checks the signature before swapping the app.

To change something yourself, start with [docs/CHANGING-THINGS.md](docs/CHANGING-THINGS.md), which says which file to open for what. More detail is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

An early version for Windows and Linux, written in Rust, is in [desktop/](desktop/README.md).

## Privacy

- You sign in on Google's page. Encore never sees your password.
- The app runs in the App Sandbox with the hardened runtime. Its web views only load Google and YouTube addresses.
- There's no analytics or telemetry. Lyrics lookups send only the song's title, artist, album and length.
- **Sign Out** wipes cookies, website data and the saved queue.

## Limitations

- It's unofficial, so a change to music.youtube.com can break something until Encore is updated.
- There are no offline downloads, because YouTube keeps those to its own apps.
- There's no built-in equaliser, because WebKit doesn't expose the audio stream. A system-wide equaliser still works.
- The lock screen player uses a private macOS API, so a future macOS could switch it off.
- It's macOS and Apple Silicon only for now. Notarisation and a Universal build are next on the list.

## Credits

The lyric timing is modelled on [Better Lyrics](https://github.com/better-lyrics/better-lyrics) and [ytm-rs](https://github.com/grapedjuice/ytm-rs), but written from scratch. Lyrics data comes from Better Lyrics, [LRCLIB](https://lrclib.net), KuGou and NetEase Cloud Music. The Better Lyrics extension (GPLv3) is downloaded from its own release and run unmodified. Skip segments come from [SponsorBlock](https://sponsor.ajay.app).

## License

[MIT](LICENSE). "YouTube" and "YouTube Music" are trademarks of Google LLC.
