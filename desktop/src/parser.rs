//! Turns YouTube Music's replies into the types in models.rs.
//!
//! The replies are deeply nested and change now and then, so nothing here fails:
//! a part that is missing or unknown is left out.

use crate::models::{Chip, Item, Link, Page, Queue, Shelf};
use serde_json::Value;

/// Short ways to look inside a reply.
pub trait Look {
    /// Follows a dotted path: `reply.at("title.runs.0.text")`.
    fn at(&self, path: &str) -> &Value;
    /// Follows a path and gives the string there.
    fn string(&self, path: &str) -> Option<String>;
    /// Follows a path to a list. Empty if there is none.
    fn list(&self, path: &str) -> &[Value];
    /// Follows a path to a text object and joins its pieces.
    fn text(&self, path: &str) -> Option<String>;
    /// The first value called `key`, however deep it is.
    fn find(&self, key: &str) -> &Value;
}

impl Look for Value {
    fn at(&self, path: &str) -> &Value {
        path.split('.').fold(self, |value, step| match step.parse::<usize>() {
            Ok(number) => &value[number],
            Err(_) => &value[step],
        })
    }
    fn string(&self, path: &str) -> Option<String> {
        self.at(path).as_str().map(str::to_owned)
    }
    fn list(&self, path: &str) -> &[Value] {
        self.at(path).as_array().map_or(&[], Vec::as_slice)
    }
    fn text(&self, path: &str) -> Option<String> {
        let text = self.at(path);
        if let Some(simple) = text.as_str().or(text["simpleText"].as_str()) {
            return Some(simple.to_owned());
        }
        let runs = text.list("runs");
        (!runs.is_empty()).then(|| runs.iter().filter_map(|r| r["text"].as_str()).collect())
    }
    fn find(&self, key: &str) -> &Value {
        const NOTHING: &Value = &Value::Null;
        if let Some(found) = self.get(key) {
            return found;
        }
        let children: Vec<&Value> = match self {
            Value::Object(map) => map.values().collect(),
            Value::Array(list) => list.iter().collect(),
            _ => return NOTHING,
        };
        children.into_iter().map(|c| c.find(key)).find(|v| !v.is_null()).unwrap_or(NOTHING)
    }
}

/// Every value called `key`, however deep.
fn find_all<'a>(value: &'a Value, key: &str, found: &mut Vec<&'a Value>) {
    match value {
        Value::Object(map) => {
            for (name, child) in map {
                if name == key { found.push(child) } else { find_all(child, key, found) }
            }
        }
        Value::Array(list) => list.iter().for_each(|child| find_all(child, key, found)),
        _ => {}
    }
}

// ---- Small helpers ----

/// "3:21" or "1:02:03" in seconds.
fn seconds(text: &str) -> Option<f64> {
    let parts: Vec<&str> = text.split(':').collect();
    if !(2..=3).contains(&parts.len()) || parts[1..].iter().any(|p| p.len() != 2) {
        return None;
    }
    parts.iter().try_fold(0.0, |total, p| Some(total * 60.0 + p.parse::<u32>().ok()? as f64))
}

/// The largest picture on offer.
fn image(value: &Value) -> Option<String> {
    let biggest = value.find("thumbnails").as_array()?.iter().max_by_key(|t| t["width"].as_u64())?;
    let url = biggest["url"].as_str()?;
    Some(if url.starts_with("//") { format!("https:{url}") } else { url.to_owned() })
}

fn kind_of_page(target: &Value) -> &'static str {
    let page = target.at("browseEndpointContextSupportedConfigs.browseEndpointContextMusicConfig.pageType");
    let id = target["browseId"].as_str().unwrap_or("");
    match page.as_str().unwrap_or("").trim_start_matches("MUSIC_PAGE_TYPE_") {
        "ALBUM" | "AUDIOBOOK" => "album",
        "PLAYLIST" => "playlist",
        "ARTIST" | "USER_CHANNEL" | "LIBRARY_ARTIST" => "artist",
        "PODCAST_SHOW_DETAIL_PAGE" => "podcast",
        "NON_MUSIC_AUDIO_TRACK_PAGE" => "episode",
        _ if id.starts_with("MPRE") => "album",
        _ if id.starts_with("VL") => "playlist",
        _ if id.starts_with("UC") || id.starts_with("MPLA") => "artist",
        _ if id.starts_with("MPSP") => "podcast",
        _ => "",
    }
}

fn kind_of_video(link: &Value) -> Option<&'static str> {
    let kind = link.at("watchEndpoint.watchEndpointMusicSupportedConfigs.watchEndpointMusicConfig.musicVideoType");
    Some(match kind.as_str()?.trim_start_matches("MUSIC_VIDEO_TYPE_") {
        "OMV" | "UGC" | "OFFICIAL_SOURCE_MUSIC" => "video",
        "PODCAST_EPISODE" => "episode",
        _ => "song",
    })
}

fn is_explicit(r: &Value) -> bool {
    r.list("badges").iter().chain(r.list("subtitleBadges"))
        .any(|b| b.at("musicInlineBadgeRenderer.icon.iconType") == "MUSIC_EXPLICIT_BADGE")
}

/// What a line such as "Song • Artist • Album • 3:21" says.
#[derive(Default)]
struct Details {
    label: String,
    artists: Vec<Link>,
    album: Option<Link>,
    duration: Option<f64>,
}

fn details(runs: &[Value]) -> Details {
    let mut d = Details::default();
    let mut plain = String::new();
    for (i, run) in runs.iter().enumerate() {
        let text = run["text"].as_str().unwrap_or("");
        let target = run.at("navigationEndpoint.browseEndpoint");
        let link = || Link { name: text.to_owned(), browse_id: target.string("browseId") };
        match kind_of_page(target) {
            "artist" => { d.artists.push(link()); continue }
            "album" => { d.album = Some(link()); continue }
            _ => {}
        }
        let lower = text.to_lowercase();
        if i == 0 && ["song", "video", "album", "single", "ep", "playlist", "artist", "episode", "podcast"].contains(&lower.as_str()) {
            d.label = lower;
        } else if let Some(length) = seconds(text) {
            d.duration = Some(length);
        } else {
            plain += text;
        }
    }
    // An artist without a page comes as plain text.
    if d.artists.is_empty() {
        let first = plain.split('•').map(str::trim).find(|s| !s.is_empty()).unwrap_or("");
        let lower = first.to_lowercase();
        let is_a_count = ["views", "plays", "subscribers", "monthly", "songs", "tracks"].iter().any(|w| lower.contains(w));
        let is_a_year = first.len() == 4 && first.parse::<u16>().is_ok();
        if !first.is_empty() && !is_a_count && !is_a_year {
            d.artists.push(Link { name: first.to_owned(), browse_id: None });
        }
    }
    d
}

/// The playlist behind a page's ID: "VLPL123" is the page of playlist "PL123".
fn playlist_of(browse_id: &str) -> Option<String> {
    browse_id.strip_prefix("VL").map(str::to_owned)
}

// ---- Items ----

const PLAY_BUTTON: &str = "musicItemThumbnailOverlayRenderer.content.musicPlayButtonRenderer.playNavigationEndpoint";

fn item(wrapper: &Value) -> Option<Item> {
    let (name, r) = wrapper.as_object()?.iter().find(|(name, _)| name.ends_with("Renderer"))?;
    match name.as_str() {
        "musicTwoRowItemRenderer" => card(r),
        "musicResponsiveListItemRenderer" => row(r),
        "musicNavigationButtonRenderer" => mood(r),
        "musicMultiRowListItemRenderer" => episode(r),
        _ => None,
    }
}

fn items(list: &[Value]) -> Vec<Item> {
    list.iter().filter_map(item).collect()
}

/// A picture with a title under it.
fn card(r: &Value) -> Option<Item> {
    let link = &r["navigationEndpoint"];
    let play = r["thumbnailOverlay"].at(PLAY_BUTTON);
    let d = details(r.list("subtitle.runs"));
    let mut item = Item {
        title: r.text("title")?,
        subtitle: r.text("subtitle").unwrap_or_default(),
        image: image(&r["thumbnailRenderer"]),
        artists: d.artists,
        album: d.album,
        duration: d.duration,
        explicit: is_explicit(r),
        ..Item::default()
    };
    if let Some(video) = link.string("watchEndpoint.videoId") {
        item.kind = kind_of_video(link).unwrap_or("song").into();
        item.video_id = Some(video);
        item.playlist_id = link.string("watchEndpoint.playlistId");
    } else if let Some(id) = link.string("browseEndpoint.browseId") {
        item.kind = kind_of_page(&link["browseEndpoint"]).into();
        item.playlist_id = playlist_of(&id)
            .or_else(|| play.string("watchPlaylistEndpoint.playlistId"))
            .or_else(|| play.string("watchEndpoint.playlistId"));
        item.params = link.string("browseEndpoint.params");
        item.browse_id = Some(id);
    } else {
        let playlist = link.string("watchPlaylistEndpoint.playlistId")?;
        item.kind = "playlist".into();
        item.browse_id = Some(format!("VL{playlist}"));
        item.playlist_id = Some(playlist);
    }
    Some(item)
}

/// A row in a list, usually a song.
fn row(r: &Value) -> Option<Item> {
    let columns: Vec<&Value> = r.list("flexColumns").iter()
        .map(|c| c.at("musicResponsiveListItemFlexColumnRenderer.text")).collect();
    let title = columns.first()?.text("runs.0.text")?;
    let title_link = columns[0].at("runs.0.navigationEndpoint");
    let play = r["overlay"].at(PLAY_BUTTON);

    // The columns after the title hold artist, album and so on: read them as one line.
    let mut runs: Vec<Value> = vec![];
    for column in &columns[1..] {
        let more = column.list("runs");
        if !runs.is_empty() && !more.is_empty() {
            runs.push(serde_json::json!({ "text": " • " }));
        }
        runs.extend_from_slice(more);
    }
    let d = details(&runs);
    let mut item = Item {
        title,
        subtitle: runs.iter().filter_map(|r| r["text"].as_str()).collect::<String>().trim_matches([' ', '•']).to_owned(),
        image: image(&r["thumbnail"]),
        artists: d.artists,
        album: d.album,
        duration: d.duration.or_else(|| {
            seconds(&r.text("fixedColumns.0.musicResponsiveListItemFixedColumnRenderer.text")?)
        }),
        explicit: is_explicit(r),
        ..Item::default()
    };
    let video = r.string("playlistItemData.videoId")
        .or_else(|| play.string("watchEndpoint.videoId"))
        .or_else(|| title_link.string("watchEndpoint.videoId"))
        .or_else(|| r.string("navigationEndpoint.watchEndpoint.videoId"));
    if let Some(video) = video {
        let kind = kind_of_video(play).or_else(|| kind_of_video(title_link));
        item.kind = match (kind, d.label.as_str()) {
            (Some(kind), _) => kind.into(),
            (None, "video" | "episode") => d.label,
            _ => "song".into(),
        };
        item.video_id = Some(video);
        item.playlist_id = play.string("watchEndpoint.playlistId");
        return Some(item);
    }
    let link = if r["navigationEndpoint"].is_null() { title_link } else { &r["navigationEndpoint"] };
    let id = link.string("browseEndpoint.browseId")?;
    item.kind = kind_of_page(&link["browseEndpoint"]).into();
    item.playlist_id = playlist_of(&id).or_else(|| play.string("watchPlaylistEndpoint.playlistId"));
    item.params = link.string("browseEndpoint.params");
    item.browse_id = Some(id);
    Some(item)
}

fn mood(r: &Value) -> Option<Item> {
    Some(Item {
        kind: "mood".into(),
        title: r.text("buttonText")?,
        browse_id: Some(r.string("clickCommand.browseEndpoint.browseId")?),
        params: r.string("clickCommand.browseEndpoint.params"),
        ..Item::default()
    })
}

fn episode(r: &Value) -> Option<Item> {
    Some(Item {
        kind: "episode".into(),
        title: r.text("title")?,
        subtitle: r.text("subtitle").unwrap_or_default(),
        image: image(&r["thumbnail"]),
        video_id: r.string("onTap.watchEndpoint.videoId"),
        browse_id: r.string("title.runs.0.navigationEndpoint.browseEndpoint.browseId"),
        ..Item::default()
    })
}

/// The big "Top result" on a search page.
fn top_result(r: &Value) -> Option<Item> {
    let title_link = r.at("title.runs.0.navigationEndpoint");
    let link = if title_link.is_null() { &r["onTap"] } else { title_link };
    let d = details(r.list("subtitle.runs"));
    let video_id = link.string("watchEndpoint.videoId");
    let browse_id = link.string("browseEndpoint.browseId");
    if video_id.is_none() && browse_id.is_none() {
        return None;
    }
    let kind = if video_id.is_some() { kind_of_video(link).unwrap_or("song") } else { kind_of_page(&link["browseEndpoint"]) };
    Some(Item {
        kind: kind.into(),
        title: r.text("title")?,
        subtitle: r.text("subtitle").unwrap_or_default(),
        image: image(&r["thumbnail"]),
        playlist_id: browse_id.as_deref().and_then(playlist_of),
        video_id,
        browse_id,
        artists: d.artists,
        album: d.album,
        duration: d.duration,
        explicit: is_explicit(r),
        ..Item::default()
    })
}

// ---- Shelves and pages ----

fn shelf(section: &Value) -> Option<Shelf> {
    let (name, r) = section.as_object()?.iter().find(|(name, _)| name.ends_with("Renderer"))?;
    let list = if r["contents"].is_null() { r.list("items") } else { r.list("contents") };
    let (title, more) = match name.as_str() {
        "musicCarouselShelfRenderer" | "musicImmersiveCarouselShelfRenderer" => {
            let header = r["header"].as_object().and_then(|h| h.values().next()).unwrap_or(&Value::Null);
            let button = header.at("moreContentButton.buttonRenderer.navigationEndpoint.browseEndpoint");
            let title_link = header.at("title.runs.0.navigationEndpoint.browseEndpoint");
            (header.text("title"), if button.is_null() { title_link } else { button })
        }
        "musicShelfRenderer" | "musicPlaylistShelfRenderer" => (r.text("title"), r.at("bottomEndpoint.browseEndpoint")),
        "gridRenderer" => (r.text("header.gridHeaderRenderer.title"), &Value::Null),
        // A wrapper around another shelf, or straight around items.
        "itemSectionRenderer" => match list.iter().find_map(shelf) {
            Some(inner) => return Some(inner),
            None => (None, &Value::Null),
        },
        _ => return None,
    };
    let items = items(list);
    let style = match items.first()?.kind.as_str() {
        "mood" => "moods",
        _ if !list[0]["musicTwoRowItemRenderer"].is_null() => "cards",
        _ => "songs",
    };
    Some(Shelf {
        title: title.unwrap_or_default(),
        style,
        items,
        more_id: more.string("browseId"),
        more_params: more.string("params"),
    })
}

/// The list of sections that make up a page, wherever this reply keeps it.
fn sections(j: &Value) -> Vec<&Value> {
    let one = j.list("contents.singleColumnBrowseResultsRenderer.tabs.0.tabRenderer.content.sectionListRenderer.contents");
    if !one.is_empty() {
        return one.iter().collect();
    }
    let two = j.at("contents.twoColumnBrowseResultsRenderer");
    if !two.is_null() {
        return two.list("tabs.0.tabRenderer.content.sectionListRenderer.contents").iter()
            .chain(two.list("secondaryContents.sectionListRenderer.contents")).collect();
    }
    j.list("continuationContents.sectionListContinuation.contents").iter().collect()
}

const MORE: &str = "continuations.0.nextContinuationData.continuation";

/// Home, Explore, a mood, a library section…
pub fn browse(j: &Value) -> Page {
    let library_list = [j.find("gridRenderer"), j.find("musicShelfRenderer")];
    Page {
        kind: "browse",
        title: j["header"].as_object().and_then(|h| h.values().next()).and_then(|h| h.text("title")).unwrap_or_default(),
        chips: j.find("chipCloudRenderer").list("chips").iter().filter_map(chip).collect(),
        shelves: sections(j).into_iter().filter_map(shelf).collect(),
        more: j.find("sectionListRenderer").string(MORE)
            .or_else(|| j.string("continuationContents.sectionListContinuation.continuations.0.nextContinuationData.continuation"))
            .or_else(|| library_list.iter().find_map(|l| l.string(MORE))),
        ..Page::default()
    }
}

fn chip(j: &Value) -> Option<Chip> {
    let chip = &j["chipCloudChipRenderer"];
    let target = chip.at("navigationEndpoint.browseEndpoint");
    Some(Chip {
        title: chip.text("text")?,
        browse_id: target.string("browseId")?,
        params: target.string("params"),
        selected: chip["isSelected"] == true,
    })
}

/// An album or playlist.
pub fn collection(j: &Value, browse_id: &str) -> Page {
    let header = ["musicResponsiveHeaderRenderer", "musicDetailHeaderRenderer", "musicImmersiveHeaderRenderer"]
        .iter().map(|name| j.find(name)).find(|h| !h.is_null()).unwrap_or(&Value::Null);
    let title = header.text("title").unwrap_or_default();
    let cover = image(&header["thumbnail"]);
    let mut artists = details(header.list("straplineTextOne.runs")).artists;
    if artists.is_empty() {
        artists = details(header.list("subtitle.runs")).artists;
    }

    let is_track_list = |s: &&Value| !s["musicShelfRenderer"].is_null() || !s["musicPlaylistShelfRenderer"].is_null();
    let all = sections(j);
    let list = all.iter().copied().find(is_track_list)
        .and_then(|s| s.as_object()?.values().next()).unwrap_or(&Value::Null);
    let mut tracks: Vec<Item> = items(list.list("contents")).into_iter().filter(|t| t.video_id.is_some()).collect();
    let is_album = browse_id.starts_with("MPRE");
    for track in &mut tracks {
        if track.image.is_none() { track.image = cover.clone() }
        if track.artists.is_empty() { track.artists = artists.clone() }
        if is_album && track.album.is_none() {
            track.album = Some(Link { name: title.clone(), browse_id: Some(browse_id.to_owned()) });
        }
    }
    let last = list.list("contents").last().unwrap_or(&Value::Null);
    let menu = header.list("buttons").iter().flat_map(|b| b.list("menuRenderer.items"));
    let radio = menu.map(|i| &i["menuNavigationItemRenderer"]).find(|i| i.at("icon.iconType") == "MIX");
    Page {
        kind: "collection",
        chips: vec![],
        subtitle: [header.text("subtitle"), header.text("secondSubtitle")].into_iter().flatten().collect::<Vec<_>>().join(" • "),
        description: header.text("description.musicDescriptionShelfRenderer.description"),
        // The page's own ID comes first: the reply can also mention other albums.
        playlist_id: playlist_of(browse_id)
            .or_else(|| tracks.first()?.playlist_id.clone())
            .or_else(|| j.find("watchPlaylistEndpoint").string("playlistId")),
        radio_id: radio.and_then(|r| r.string("navigationEndpoint.watchPlaylistEndpoint.playlistId")),
        more: list.string(MORE).or_else(|| last.string("continuationItemRenderer.continuationEndpoint.continuationCommand.token")),
        shelves: all.iter().copied().filter(|s| !is_track_list(s)).filter_map(shelf).collect(),
        image: cover,
        title,
        artists,
        tracks,
    }
}

pub fn artist(j: &Value) -> Page {
    let header = ["musicImmersiveHeaderRenderer", "musicVisualHeaderRenderer", "musicResponsiveHeaderRenderer"]
        .iter().map(|name| j.find(name)).find(|h| !h.is_null()).unwrap_or(&Value::Null);
    let subscribers = header.text("subscriptionButton.subscribeButtonRenderer.subscriberCountText");
    let picture = if header["thumbnail"].is_null() { &header["foregroundThumbnail"] } else { &header["thumbnail"] };
    Page {
        kind: "artist",
        title: header.text("title").unwrap_or_default(),
        subtitle: subscribers.map(|s| format!("{s} subscribers")).unwrap_or_default(),
        description: header.text("description"),
        image: image(picture),
        shelves: sections(j).into_iter().filter_map(shelf).collect(),
        playlist_id: header.string("playButton.buttonRenderer.navigationEndpoint.watchEndpoint.playlistId"),
        radio_id: header.string("startRadioButton.buttonRenderer.navigationEndpoint.watchEndpoint.playlistId"),
        ..Page::default()
    }
}

/// The next part of a long page: more shelves, or more items for the same list.
pub fn more(j: &Value) -> Page {
    let mut page = browse(j);
    if page.shelves.is_empty() {
        let mut found = vec![];
        find_all(j, "musicResponsiveListItemRenderer", &mut found);
        page.tracks = found.into_iter().filter_map(row).collect();
        if page.tracks.is_empty() {
            let mut found = vec![];
            find_all(j, "musicTwoRowItemRenderer", &mut found);
            page.tracks = found.into_iter().filter_map(card).collect();
        }
        page.more = j.find("nextContinuationData").string("continuation")
            .or_else(|| j.find("continuationCommand").string("token"));
    }
    page
}

pub fn search(j: &Value) -> Page {
    let mut page = Page { kind: "browse", ..Page::default() };
    let mut loose = vec![];
    for section in j.list("contents.tabbedSearchResultsRenderer.tabs.0.tabRenderer.content.sectionListRenderer.contents") {
        let top = &section["musicCardShelfRenderer"];
        if !top.is_null() {
            let mut results: Vec<Item> = top_result(top).into_iter().collect();
            results.extend(items(top.list("contents")));
            page.shelves.push(Shelf { title: "Top result".into(), style: "songs", items: results, ..Shelf::default() });
        } else if let Some(shelf) = shelf(section) {
            // Results without a heading come one by one. They are grouped below.
            if shelf.title.is_empty() { loose.extend(shelf.items) } else { page.shelves.push(shelf) }
        }
    }
    for (title, kind) in [("Songs", "song"), ("Videos", "video"), ("Albums", "album"), ("Artists", "artist"),
                          ("Playlists", "playlist"), ("Episodes", "episode"), ("Podcasts", "podcast")] {
        let items: Vec<Item> = loose.iter().filter(|i| i.kind == kind).cloned().collect();
        if let Some(first) = items.first() {
            let style = if first.video_id.is_some() { "songs" } else { "cards" };
            page.shelves.push(Shelf { title: title.into(), style, items, ..Shelf::default() });
        }
    }
    page
}

pub fn suggestions(j: &Value) -> Vec<String> {
    j.list("contents").iter()
        .flat_map(|s| s.list("searchSuggestionsSectionRenderer.contents"))
        .filter_map(|c| c.text("searchSuggestionRenderer.suggestion"))
        .collect()
}

// ---- Queue ----

fn queued(r: &Value) -> Option<Item> {
    let byline = if r["longBylineText"].is_null() { "shortBylineText" } else { "longBylineText" };
    let d = details(r[byline].list("runs"));
    Some(Item {
        kind: kind_of_video(&r["navigationEndpoint"]).unwrap_or("song").into(),
        title: r.text("title")?,
        image: image(&r["thumbnail"]),
        video_id: Some(r.string("videoId")?),
        artists: d.artists,
        album: d.album,
        duration: r.text("lengthText").as_deref().and_then(seconds),
        explicit: is_explicit(r),
        ..Item::default()
    })
}

pub fn queue(j: &Value) -> Queue {
    let tabs = j.list("contents.singleColumnMusicWatchNextResultsRenderer.tabbedRenderer.watchNextTabbedResultsRenderer.tabs");
    // A reply with more songs has its tabs too, but they are empty.
    let more = j.at("continuationContents.playlistPanelContinuation");
    let first = tabs.first().map_or(more, |t| t.at("tabRenderer.content.musicQueueRenderer.content.playlistPanelRenderer"));
    let panel = if more.is_null() { first } else { more };
    Queue {
        tracks: panel.list("contents").iter().filter_map(|c| {
            let wrapped = c.at("playlistPanelVideoWrapperRenderer.primaryRenderer.playlistPanelVideoRenderer");
            queued(if wrapped.is_null() { &c["playlistPanelVideoRenderer"] } else { wrapped })
        }).collect(),
        lyrics_id: tabs.iter()
            .filter_map(|t| t.string("tabRenderer.endpoint.browseEndpoint.browseId"))
            .find(|id| id.starts_with("MPLY")),
        playlist_id: panel.string("playlistId"),
        more: panel.string("continuations.0.nextRadioContinuationData.continuation").or_else(|| panel.string(MORE)),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn reads_lengths() {
        assert_eq!(seconds("3:21"), Some(201.0));
        assert_eq!(seconds("1:02:03"), Some(3723.0));
        assert_eq!(seconds("1999"), None);
        assert_eq!(seconds("a:bc"), None);
    }

    #[test]
    fn reads_a_song_row() {
        let artist = json!({"text": "Someone", "navigationEndpoint": {"browseEndpoint": {"browseId": "UC1"}}});
        let song = row(&json!({
            "playlistItemData": {"videoId": "abc"},
            "flexColumns": [
                {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [{"text": "A song"}]}}},
                {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [artist, {"text": " • "}, {"text": "3:21"}]}}},
            ],
        })).unwrap();
        assert_eq!((song.title.as_str(), song.kind.as_str(), song.duration), ("A song", "song", Some(201.0)));
        assert_eq!(song.artists, [Link { name: "Someone".into(), browse_id: Some("UC1".into()) }]);
    }

    #[test]
    fn reads_more_songs_for_the_queue() {
        let empty_tab = json!({"tabRenderer": {"content": {"musicQueueRenderer": {"hack": true}}}});
        let reply = json!({
            "contents": {"singleColumnMusicWatchNextResultsRenderer": {"tabbedRenderer": {"watchNextTabbedResultsRenderer": {"tabs": [empty_tab]}}}},
            "continuationContents": {"playlistPanelContinuation": {"contents": [
                {"playlistPanelVideoRenderer": {"videoId": "abc", "title": {"runs": [{"text": "A song"}]}}},
            ]}},
        });
        assert_eq!(queue(&reply).tracks.len(), 1);
    }

    #[test]
    fn reads_the_moods_on_home() {
        let mood = json!({"text": {"runs": [{"text": "Relax"}]}, "navigationEndpoint": {"browseEndpoint": {"browseId": "FEmusic_home", "params": "x"}}});
        let page = browse(&json!({"header": {"chipCloudRenderer": {"chips": [{"chipCloudChipRenderer": mood}, {"other": 1}]}}}));
        assert_eq!(page.chips, [Chip { title: "Relax".into(), browse_id: "FEmusic_home".into(), params: Some("x".into()), selected: false }]);
    }

    #[test]
    fn missing_parts_do_not_crash() {
        assert!(browse(&json!({})).shelves.is_empty());
        assert!(collection(&json!({"contents": 3}), "VLPL1").tracks.is_empty());
        assert!(queue(&json!(null)).tracks.is_empty());
        assert!(row(&json!({"flexColumns": []})).is_none());
    }
}
