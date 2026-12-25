<p align="center">
  <img src="docs/media/icon.png" width="128" height="128" alt="Encore app icon">
</p>

<h1 align="center">Encore</h1>

<p align="center">
  <b>YouTube Music, made for the Mac.</b><br>
  A native SwiftUI client with ten designs to choose from, word-by-word synced lyrics, a lock screen player and Liquid Glass.<br>
  There's an early version for Windows and Linux too.
</p>

<p align="center">
  <a href="https://github.com/SoggySun/encore/releases/latest"><img src="https://img.shields.io/github/v/release/SoggySun/encore?label=release&color=F2457B" alt="Latest release"></a>
  <a href="https://github.com/SoggySun/encore/releases"><img src="https://img.shields.io/github/downloads/SoggySun/encore/total?color=444" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-444?logo=apple" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-444" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Windows%20%C2%B7%20Linux-early-444" alt="Early version for Windows and Linux">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white" alt="Swift and SwiftUI">
  <img src="https://img.shields.io/badge/Rust-Tauri-B7410E?logo=rust&logoColor=white" alt="Rust and Tauri">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/SoggySun/encore?color=444" alt="MIT license"></a>
</p>

<p align="center">
  <a href="#install"><b>Download for Mac, Windows or Linux</b></a> ·
  <a href="#features">Features</a> ·
  <a href="#build-from-source">Build</a> ·
  <a href="docs/ARCHITECTURE.md">Architecture</a>
</p>

<p align="center">
  <a href="docs/media/encore-1.4.mp4?raw=true"><img src="docs/media/encore-1.4.webp" width="880" alt="One song playing on while Encore changes through its ten designs"></a><br>
  <sub><a href="docs/media/encore-1.4.mp4?raw=true">Download it with sound</a> (25 seconds). The music is our own version of the traditional song "Bella ciao".</sub>
</p>

> [!NOTE]
> Encore is an independent, unofficial project. It isn't affiliated with Google, YouTube or Apple. You sign in with your own YouTube Music account, and Premium works as usual (no ads, higher-quality audio).

## Ten designs, one app

A theme in Encore isn't a colour swap. Each one is its own Home, album page, player, lyrics screen and mini player, in light and dark. Pick one in **Settings → Appearance**, or go back to the look before 1.4 with **Use the Classic look**.

![All ten designs, in dark and light](docs/screenshots/themes.jpg)

<sub>Left to right, top to bottom: Headliner, Setlist, Accordion, Flyer, Vinyl, Mixtape, Sticker, Bubble (its player), Backstage and Sampler.</sub>

## Features

**Find and play**
- Home, Explore, Charts, Moods and New Releases, plus your whole library: liked songs, playlists, albums, artists, uploads and history.
- Search with live suggestions and filters for songs, videos, albums, artists, playlists and podcasts. Paste a YouTube link and it opens or plays.
- **Speed Dial** keeps the things you play most at the top of Home.
- Make, edit and delete playlists, save the queue as one, and upload your own music by dropping files on the Uploads page.
- A queue you can reorder, shuffle, repeat, radio, and similar music when the queue ends. It's still there after a restart.
- Crossfade up to 12 s that leaves albums gapless, a sleep timer and playback speed.

**Now Playing**
- A full-window player in the style of your theme: a turntable, a cassette, a backstage pass. It has **animated covers** and Song/Video switching.
- **Lyrics that follow the singer.** Each word fills as it's sung, waits through pauses, and glows on long notes. Choose the style, size and alignment, or click a line to jump to it.
- Timings come from Better Lyrics, KuGou, NetEase and LRCLIB, with YouTube Music's own lyrics as the fallback.

**All over your Mac**
- A lock screen player with controls and an AirPlay picker, tinted to the cover.
- A mini player, a menu bar player, and two desktop widgets in up to three sizes.
- Media keys, Control Center, AirPods and the Dock menu all work. Song-change notifications are there if you want them.

**Your way**
- Ten designs plus Classic, each in light and dark, with the theme's own colours or yours. Panels can be Liquid Glass, Frosted or Solid.
- Titles too long for their place roll by like a signboard, so nothing is cut off for good.
- Five app icons, from the pink ticket to the first "e", that follow the system's light, dark, clear and tinted styles.
- A slim sidebar you can rearrange, rebindable shortcuts, a ⌘K command menu, and two-finger swipes to go back.
- A layout that fits anything from full screen to a half-screen tile.

**Extras**
- SponsorBlock skips intros and talking, and songs you disliked can skip themselves.
- Small JavaScript extensions of your own, and the Better Lyrics extension if you prefer its look.
- Signed updates that install themselves.

**On Windows and Linux**
- A separate app in Rust with the Classic look (the ten designs are Mac-only for now): browsing, search, your library, the queue, timed lyrics and media keys. It's an early version, and [this list](desktop/README.md#what-it-can-do) says what it has and what is still Mac-only.

## Screenshots

| Home | Now Playing |
| --- | --- |
| ![Home in the Headliner design](docs/screenshots/home.jpg) | ![The player in the Vinyl design](docs/screenshots/nowplaying.jpg) |
| **Lyrics** | **Appearance** |
| ![Synced lyrics in the Setlist design](docs/screenshots/lyrics.jpg) | ![Appearance settings](docs/screenshots/settings.jpg) |
| **Explore** | **The mini player in every design** |
| ![Explore](docs/screenshots/explore.jpg) | ![The mini player in all ten designs](docs/screenshots/players.jpg) |

<sub>Taken signed out, with sample content. Artwork belongs to its owners. The lyrics are a traditional folk song.</sub>

## Install

All downloads are on the [latest release](https://github.com/SoggySun/encore/releases/latest) page.

### Mac

1. Download `Encore-x.y.z.dmg`, open it and drag **Encore** into Applications.
2. The app isn't notarised yet, so macOS blocks the first open. Go to **System Settings → Privacy & Security** and choose **Open Anyway**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Encore.app
   ```
3. Click **Continue with Google** and sign in on Google's own page.

Encore keeps itself up to date after that. You need an Apple Silicon Mac with macOS 14 or later. Liquid Glass needs macOS 26; earlier versions use frosted glass.

### Windows and Linux

This is a separate app, written in Rust with [Tauri](https://tauri.app). It is an early version, so [some Mac features are missing](desktop/README.md#what-it-can-do).

| System | File |
| --- | --- |
| Windows 10 or 11 | `Encore_x.y.z_x64-setup.exe` |
| Ubuntu, Debian, Mint | `Encore_x.y.z_amd64.deb` |
| Fedora, openSUSE | `Encore-x.y.z-1.x86_64.rpm` |
| Other Linux | `Encore_x.y.z_amd64.AppImage` (make it executable, then open it) |

The Windows installer isn't signed, so Windows may warn about an unknown publisher. Choose **More info**, then **Run anyway**. This version doesn't update itself yet.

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

The Rust code for Windows and Linux is in [desktop/](desktop/README.md), which also explains how to build it.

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
- The Mac app needs Apple Silicon. Notarisation and a Universal build are next on the list.

## Credits

The lyric timing is modelled on [Better Lyrics](https://github.com/better-lyrics/better-lyrics) and [ytm-rs](https://github.com/grapedjuice/ytm-rs), but written from scratch. Lyrics data comes from Better Lyrics, [LRCLIB](https://lrclib.net), KuGou and NetEase Cloud Music. The Better Lyrics extension (GPLv3) is downloaded from its own release and run unmodified. Skip segments come from [SponsorBlock](https://sponsor.ajay.app).

## License

[MIT](LICENSE). "YouTube" and "YouTube Music" are trademarks of Google LLC.
