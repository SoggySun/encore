//! The shapes of data the app passes around. Everything here is turned into JSON for
//! the interface, where `video_id` becomes `videoId`.

use serde::{Deserialize, Serialize};

/// An artist or an album: a name, and the page it links to (if any).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct Link {
    pub name: String,
    pub browse_id: Option<String>,
}

/// Anything you can click: a song, album, playlist, artist or mood.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct Item {
    /// "song", "video", "album", "playlist", "artist", "podcast", "episode" or "mood".
    pub kind: String,
    pub title: String,
    pub subtitle: String,
    pub image: Option<String>,
    /// Set when it can be played.
    pub video_id: Option<String>,
    pub playlist_id: Option<String>,
    /// Set when it opens a page.
    pub browse_id: Option<String>,
    pub params: Option<String>,
    pub artists: Vec<Link>,
    pub album: Option<Link>,
    /// Length in seconds.
    pub duration: Option<f64>,
    pub explicit: bool,
}

/// A titled row or list of items.
#[derive(Clone, Debug, Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Shelf {
    pub title: String,
    /// "cards", "songs" or "moods".
    pub style: &'static str,
    pub items: Vec<Item>,
    pub more_id: Option<String>,
    pub more_params: Option<String>,
}

/// A mood button at the top of Home, such as "Relax".
#[derive(Clone, Debug, Default, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Chip {
    pub title: String,
    pub browse_id: String,
    pub params: Option<String>,
    pub selected: bool,
}

/// A page: Home, an album, a playlist, an artist, search results…
#[derive(Clone, Debug, Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Page {
    /// "browse", "collection" (album or playlist) or "artist".
    pub kind: &'static str,
    pub title: String,
    pub subtitle: String,
    pub description: Option<String>,
    pub image: Option<String>,
    pub artists: Vec<Link>,
    pub chips: Vec<Chip>,
    pub shelves: Vec<Shelf>,
    /// The songs of an album or playlist.
    pub tracks: Vec<Item>,
    pub playlist_id: Option<String>,
    pub radio_id: Option<String>,
    /// Asks YouTube Music for the next part of a long page.
    pub more: Option<String>,
}

/// Songs to play next.
#[derive(Clone, Debug, Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Queue {
    pub tracks: Vec<Item>,
    pub lyrics_id: Option<String>,
    pub playlist_id: Option<String>,
    pub more: Option<String>,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct Word {
    pub text: String,
    pub start: f64,
    pub end: f64,
}

/// One line of lyrics. An empty `words` is an instrumental break.
#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct Line {
    pub start: f64,
    pub end: f64,
    pub words: Vec<Word>,
}

#[derive(Clone, Debug, Default, Serialize)]
pub struct Lyrics {
    /// Timed lines. Empty when only plain text was found.
    pub lines: Vec<Line>,
    pub text: Option<String>,
    pub source: String,
}
