# Encore for Windows and Linux

A YouTube Music player written in Rust (with [Tauri](https://tauri.app)) and plain HTML, CSS and JavaScript.
It is a port of the Mac app in this repository. It is unofficial and not affiliated with Google or YouTube.

**Status:** an early version. It installs, opens and browses on Windows and Ubuntu test machines, where its sound and media keys
work too. YouTube blocks those machines, so playing real songs has only been checked on a Mac.

## What it can do

- Home, Explore, Charts, New Releases, Moods, and your library and history
- Search with suggestions
- Queue, shuffle, repeat, and radio from a song
- Full-screen player with timed lyrics
- Sign in to your YouTube Music account, like songs, use your media keys
- Settings for the accent colour, the background, panels, cover size, lyrics and playback

Only the Mac app has: crossfade, sleep timer, mini player, widgets, uploads, extensions, music videos,
moving covers, auto-update and editing playlists.

## Install the tools

**Windows**

1. Install the [Microsoft C++ Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/) and tick "Desktop development with C++".
2. Install Rust from [rustup.rs](https://rustup.rs).
3. WebView2 is already part of Windows 11 and most Windows 10 computers. If it is missing, get it [from Microsoft](https://developer.microsoft.com/microsoft-edge/webview2/).

**Linux (Ubuntu or Debian)**

1. Install Rust from [rustup.rs](https://rustup.rs).
2. Install the libraries, then the GStreamer packages that play the sound:

```sh
sudo apt update
sudo apt install libwebkit2gtk-4.1-dev build-essential curl wget file libxdo-dev libssl-dev libayatana-appindicator3-dev librsvg2-dev
sudo apt install gstreamer1.0-plugins-good gstreamer1.0-plugins-bad gstreamer1.0-libav
```

## Run it

Open a terminal in the `desktop` folder:

```sh
cargo run
```

The first run takes several minutes. Later runs are much faster. `cargo test` runs the tests.

## Build an installer

You also need [Node.js](https://nodejs.org). In the `desktop` folder:

```sh
npx @tauri-apps/cli@2 build
```

The installers appear in `target/release/bundle/`. An installer must be built on the system it is for.
Ready-made ones are on the [latest release](https://github.com/SoggySun/encore/releases/latest) page. GitHub builds them on every change: for the newest build, open the Actions tab, pick "desktop", and download from a finished run.

## Which file to open to change what

| To change | Open |
| --- | --- |
| Colours, spacing, general look | `ui/style.css` |
| Look of the player bar, queue and full-screen player | `ui/player.css` |
| Sidebar, search, account, moving between pages | `ui/app.js` |
| How a page of songs and albums is drawn | `ui/pages.js` |
| Settings: what there is, and the page itself | `ui/settings.js` |
| The moving colours behind the window | `ui/background.js` |
| Icons and small shared helpers | `ui/dom.js` |
| Queue, shuffle, repeat, player bar buttons | `ui/player.js` |
| Full-screen cover, lyrics view, queue panel | `ui/now-playing.js` |
| The page's basic layout | `ui/index.html` |
| Windows and the commands the interface can call | `src/main.rs` |
| The hidden YouTube Music page | `src/player_page.rs`, `src/player_script.js` |
| Requests to YouTube Music | `src/youtube.rs` |
| Reading YouTube Music's answers | `src/parser.rs`, `src/models.rs` |
| Where lyrics come from | `src/lyrics.rs` |

## How a click becomes music

1. You click a song. `ui/pages.js` hands it to `playSong` in `ui/player.js`.
2. `ui/player.js` asks Rust to load that song.
3. Rust (`src/main.rs` and `src/player_page.rs`) passes this to a hidden window that has music.youtube.com open.
4. `src/player_script.js`, inside that page, tells YouTube's own player to play it. That player makes the sound.
5. Rust checks on the player five times a second and reports back, so the bar at the bottom stays up to date.
