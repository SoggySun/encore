# Changing things

A guide for editing Encore by hand, written for someone new to Swift. You don't need to understand the whole app to change one part of it.

## Try a change

1. Open `Package.swift` in Xcode (free on the App Store), or use any text editor.
2. Edit a file and save it.
3. In Terminal, in this folder, run:

   ```bash
   APP_NAME="Encore Dev" BUNDLE_ID=local.ytmusicmac.dev ./build.sh --run
   ```

This builds a separate test app, "Encore Dev", with its own settings and sign-in. Your real Encore isn't touched. If something is wrong, the build stops and prints the file, the line and the reason.

To see what you changed, run `git diff`. Commit when something works (`git commit -am "What I changed"`), so there is always a good version to go back to.

## Which file do I open?

Everything is in `Sources/Encore`. `UI/` is what you see, `Core/` is what happens behind it, `App/` starts the app.

| I want to change… | Open | Look for |
| --- | --- | --- |
| The accent colours | `Core/Prefs.swift` | `static let accents` |
| Which settings are on by default | `Core/Prefs.swift` | `init` |
| How fast panels and menus move | `UI/Theme.swift` | `enum Motion` |
| A theme's name, colours or letters | `UI/Themes/AppTheme.swift` | `AppTheme`, `ThemePalette` |
| One theme's pages, player and small windows | `UI/Themes/Designs/`, one file per theme | `home`, `album`, `playing`, `strip` … |
| What themes share: song rows, buttons, sliders | `UI/Themes/Kit.swift` | |
| The slim sidebar of the themes | `UI/Themes/ThemedChrome.swift` | `SlimSidebar` |
| The pill beside the window buttons (hide sidebar, back, forward) | `UI/Themes/ThemedChrome.swift` | `WindowPill` |
| How the sidebar's menus open and close | `UI/Themes/HoverMenu.swift` | `HoverMenu` (`wait`, `rest`) |
| How clear the player's glass is | `UI/Themes/LiquidGlass.swift` | `tint` |
| The theme everyone starts with | `Core/Prefs.swift` | `.headliner` |
| The look of glass panels and buttons | `UI/Theme.swift` | `GlassPanel`, `CapsuleButtonStyle` |
| The app icon | `App/IconArt.swift` | `colors`; then delete `Resources/AppIcon.icns` and build |
| The moving background | `UI/AmbientBackground.swift` | `AmbientLayerView` |
| The sidebar | `UI/Sidebar.swift` | `SidebarView` |
| The bar at the top | `UI/Chrome.swift` | |
| The bar at the bottom | `UI/PlayerBar.swift` | `PlayerBar` |
| Album and playlist cards | `UI/Components.swift` | `CardView` |
| The right-click menu of a song or album | `UI/Components.swift` | `ItemMenu` |
| A song in a list | `UI/TrackRow.swift` | `TrackRow` |
| Home and Explore | `UI/Pages.swift` | `ShelvesPage` |
| An album or playlist page | `UI/CollectionPage.swift` | `CollectionView` |
| Artist, library and search pages | `UI/ArtistPage.swift`, `UI/LibraryPage.swift`, `UI/SearchPage.swift` | |
| The Now Playing screen | `UI/NowPlayingView.swift` | `NowPlayingView` |
| The lyrics | `UI/LyricsView.swift` | `SyncedLyricsView` |
| The queue and the mini player | `UI/QueueAndMini.swift` | |
| The Settings window | `UI/SettingsView.swift` | |
| Keyboard shortcuts | `Core/Shortcuts.swift` | the `KeyCombo` list |
| The menus at the top of the screen | `App/EncoreApp.swift` | `Button(` |
| The welcome and sign-in screens | `UI/SignIn.swift` | `SignInPrompt` |
| Play, pause, next, queue, shuffle, crossfade | `Core/Player.swift` | the `// MARK:` headings |
| The desktop widgets | `Sources/EncoreWidgets` | |

Searching the project for the words you see on screen (⇧⌘F in Xcode) also works: the text of a button is written next to what it does.

## Example: add a setting

Say you want a switch called "Big titles".

1. In `Core/Prefs.swift`, search for `followCursor` and copy how it's done. It appears three times: where it's declared, where `init` sets its default, and where Reset puts it back. Add `bigTitles` in the same places.
2. In `UI/SettingsView.swift`, add a row next to a similar one:

   ```swift
   SettingsToggle("Big titles", $prefs.bigTitles)
   ```

3. Use it in any view:

   ```swift
   @ObservedObject private var prefs = Prefs.shared
   // …
   Text(title).font(.system(size: prefs.bigTitles ? 40 : 28))
   ```

## Words you'll meet

- **View**: a piece of the screen. A `struct … : View` has a `body` that says what it shows.
- **`@State`**: a value a view remembers. When it changes, the view redraws.
- **`@Published`** and **`@ObservedObject`**: the same idea for values that many views share, such as `Prefs` or the player.
- **`async` / `await` / `Task`**: waiting for something slow, such as the internet, without freezing the app.
- **`guard … else { return }`**: "stop here unless this is true".
- **`// MARK:`**: a heading inside a file. Xcode lists them in the bar above the editor.

## How a click becomes music

1. You click a song: `TrackRow` calls the player.
2. `PlayerController` (`Core/Player.swift`) sets the queue and asks for the song to load.
3. `WebBridge` (`Core/WebBridge.swift`) passes that to a hidden YouTube Music page.
4. The script in `Core/PlayerScript.swift` plays it there, and `WebBridge` asks it a few times a second how it's going.
5. `PlayerController` updates its values, and the views that show them redraw.

Lists of songs, albums and search results take another way: `Core/InnerTube.swift` asks YouTube Music, and `Core/Parser.swift` turns the answer into the types in `Core/Models.swift`.

## Handle with care

These parts look odd for a reason. Read their comments first, and change one thing at a time.

- `Core/PlayerScript.swift` and `Core/WebBridge.swift`: they depend on how YouTube's page works.
- `Core/Parser.swift`: it depends on the shape of YouTube's answers. If a page suddenly shows nothing, the cause is usually here.
- `UI/KaraokeLayer.swift`, `UI/Feed.swift`, `UI/CoverMotion.swift`, `GlidingKnob` in `UI/Themes/PlayerParts.swift`: written for speed. An endless SwiftUI animation (`.repeatForever`, `TimelineView`) keeps redrawing the window and uses a lot of power, so endless motion here uses Core Animation.
- `Core/Updater.swift` and `Sources/EncoreUpdater`: a mistake here can leave people unable to update.
