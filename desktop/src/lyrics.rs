//! Finds timed lyrics on the web, from two free services:
//! - Better Lyrics (lyrics-api.boidu.dev): often timed word by word, in the TTML format.
//! - LRCLIB (lrclib.net): timed line by line, in the LRC format.

use std::{
    future::{poll_fn, Future},
    pin::pin,
    task::Poll,
    time::Duration,
};

use roxmltree::Node;
use serde_json::Value;

use crate::models::{Item, Line, Lyrics, Word};

/// Asks both services at the same time. Word-timed lyrics win, then LRCLIB,
/// then Better Lyrics timed by line only.
pub async fn find(http: &reqwest::Client, track: &Item) -> Option<Lyrics> {
    let mut better_request = pin!(better_lyrics(http, track));
    let mut lrclib_request = pin!(lrclib(http, track));
    // None = no answer yet, Some(None) = answered, but has no lyrics.
    let mut better = None;
    let mut lrc = None;
    poll_fn(|cx| {
        if better.is_none() {
            if let Poll::Ready(answer) = better_request.as_mut().poll(cx) {
                better = Some(answer);
            }
        }
        // Word timing is the best we can get: don't wait for LRCLIB.
        if matches!(better, Some(Some((_, true)))) {
            return Poll::Ready(());
        }
        if lrc.is_none() {
            if let Poll::Ready(answer) = lrclib_request.as_mut().poll(cx) {
                lrc = Some(answer);
            }
        }
        if better.is_some() && lrc.is_some() {
            Poll::Ready(())
        } else {
            Poll::Pending
        }
    })
    .await;

    match better.flatten() {
        Some((lyrics, true)) => Some(lyrics),
        by_line => lrc.flatten().or(by_line.map(|(lyrics, _)| lyrics)),
    }
}

/// The lyrics, and whether they are timed word by word.
async fn better_lyrics(http: &reqwest::Client, track: &Item) -> Option<(Lyrics, bool)> {
    let mut query = vec![("s", clean_title(&track.title)), ("a", first_artist(track))];
    if let Some(seconds) = track.duration {
        query.push(("d", (seconds as i64).to_string()));
    }
    if let Some(album) = &track.album {
        query.push(("al", album.name.clone()));
    }
    let answer = fetch(http, "https://lyrics-api.boidu.dev/getLyrics", &query).await?;
    let (lines, word_timed) = parse_ttml(answer["ttml"].as_str()?)?;
    // Lyrics that go on long after the song are for another version, so badly out of step.
    if track.duration.is_some_and(|seconds| lines.last().is_some_and(|line| line.end > seconds + 8.0)) {
        return None;
    }
    let source = if word_timed { "Better Lyrics (word-synced)" } else { "Better Lyrics (line-synced)" };
    Some((timed(lines, source), word_timed))
}

async fn lrclib(http: &reqwest::Client, track: &Item) -> Option<Lyrics> {
    let song = vec![("track_name", clean_title(&track.title)), ("artist_name", first_artist(track))];
    let mut query = song.clone();
    if let Some(album) = &track.album {
        query.push(("album_name", album.name.clone()));
    }
    if let Some(seconds) = track.duration {
        query.push(("duration", (seconds as i64).to_string()));
    }
    let exact = fetch(http, "https://lrclib.net/api/get", &query).await;
    if let Some(lines) = exact.and_then(|answer| parse_lrc(answer["syncedLyrics"].as_str()?)) {
        return Some(timed(lines, "LRCLIB"));
    }
    // No exact match: search, and take the version closest in length.
    let results = fetch(http, "https://lrclib.net/api/search", &song).await?;
    let lines = parse_lrc(closest(results.as_array()?, track.duration)?)?;
    Some(timed(lines, "LRCLIB"))
}

/// The timed lyrics of the search result closest in length, at most 8 seconds off.
fn closest(results: &[Value], duration: Option<f64>) -> Option<&str> {
    let off = |song: &Value| match (duration, song["duration"].as_f64()) {
        (Some(wanted), Some(found)) => (found - wanted).abs(),
        (Some(_), None) => f64::INFINITY,
        (None, _) => 0.0,
    };
    let with_lyrics = results.iter().filter(|song| song["syncedLyrics"].is_string());
    let best = with_lyrics.min_by(|a, b| off(a).total_cmp(&off(b)))?;
    if off(best) > 8.0 {
        return None;
    }
    best["syncedLyrics"].as_str()
}

async fn fetch(http: &reqwest::Client, url: &str, query: &[(&str, String)]) -> Option<Value> {
    let request = http
        .get(url)
        .query(query)
        .header("User-Agent", "Encore/0.1 (desktop client)")
        .timeout(Duration::from_secs(10));
    let response = request.send().await.ok()?.error_for_status().ok()?;
    response.json().await.ok()
}

fn first_artist(track: &Item) -> String {
    track.artists.first().map(|artist| artist.name.clone()).unwrap_or_default()
}

/// Removes parts like "(Official Video)" or " - Lyrics", which the services don't know.
fn clean_title(title: &str) -> String {
    const EXTRAS: [&str; 10] =
        ["official", "video", "audio", "lyric", "visualiser", "visualizer", "remaster", "from", "feat", "ft."];
    let mut clean = String::new();
    let mut rest = title;
    while let Some(open) = rest.find(['(', '[']) {
        let Some(length) = rest[open..].find([')', ']']) else { break };
        let close = open + length + 1;
        let inside = rest[open..close].to_lowercase();
        if EXTRAS.iter().any(|extra| inside.contains(extra)) {
            clean.push_str(rest[..open].trim_end());
        } else {
            clean.push_str(&rest[..close]);
        }
        rest = &rest[close..];
    }
    clean.push_str(rest);

    let extra_part = clean.match_indices(" - ").map(|(dash, _)| dash).find(|dash| {
        let after = clean[dash + 3..].trim_start().to_lowercase();
        after.starts_with("official") || after.starts_with("lyric")
    });
    clean[..extra_part.unwrap_or(clean.len())].trim().to_string()
}

/// Lyrics made of these lines, with an empty line in each long gap (an instrumental break).
fn timed(lines: Vec<Line>, source: &str) -> Lyrics {
    let mut all: Vec<Line> = Vec::new();
    for line in lines {
        let break_start = match all.last() {
            None if line.start > 4.0 => Some(0.5),
            Some(previous) if line.start - previous.end > 4.5 => Some(previous.end + 0.3),
            _ => None,
        };
        if let Some(start) = break_start {
            all.push(Line { start, end: line.start - 0.2, words: vec![] });
        }
        all.push(line);
    }
    Lyrics { lines: all, text: None, source: source.to_string() }
}

// ---- LRC: "[01:23.45]A line", sometimes with a "<01:23.45>" before each word ----

fn parse_lrc(lrc: &str) -> Option<Vec<Line>> {
    let mut raw: Vec<(f64, &str)> = Vec::new();
    for line in lrc.lines() {
        let tags = split_at_times(line, '[', ']');
        // A repeated line has several times in front: "[00:10.00][00:50.00]Chorus".
        let Some(&(_, text)) = tags.last() else { continue };
        raw.extend(tags.iter().map(|&(start, _)| (start, text.trim())));
    }
    raw.sort_by(|a, b| a.0.total_cmp(&b.0));

    let pace = singing_pace(&raw);
    let mut lines = Vec::new();
    for (i, &(start, text)) in raw.iter().enumerate() {
        let next_start = raw.get(i + 1).map_or(start + 6.0, |next| next.0);
        let mut words = timed_words(text, next_start);
        if words.is_empty() {
            words = estimate_words(text, start, next_start, pace);
        }
        // A line without text only says when the singing stops, which `next_start` used.
        if let Some(last) = words.last() {
            lines.push(Line { start, end: last.end.min(next_start), words });
        }
    }
    (!lines.is_empty()).then_some(lines)
}

/// Each time tag in the text, with the text between it and the next one.
fn split_at_times(text: &str, open: char, close: char) -> Vec<(f64, &str)> {
    let mut tags: Vec<(f64, usize, usize)> = Vec::new(); // time, where the tag starts and ends
    for (start, _) in text.match_indices(open) {
        let Some(length) = text[start..].find(close) else { break };
        if let Some(time) = lrc_time(&text[start + 1..start + length]) {
            tags.push((time, start, start + length + 1));
        }
    }
    let mut pieces = Vec::new();
    for (i, &(time, _, tag_end)) in tags.iter().enumerate() {
        let piece_end = tags.get(i + 1).map_or(text.len(), |next| next.1);
        pieces.push((time, &text[tag_end..piece_end]));
    }
    pieces
}

/// "01:23.45" in seconds. None for other tags, like "ar:Artist".
fn lrc_time(tag: &str) -> Option<f64> {
    if !tag.chars().all(|c| c.is_ascii_digit() || ":.,".contains(c)) {
        return None;
    }
    let (minutes, seconds) = tag.split_once(':')?;
    Some(minutes.parse::<f64>().ok()? * 60.0 + seconds.replace(',', ".").parse::<f64>().ok()?)
}

/// The words of a line that has a time in front of each word. Empty if it has none.
fn timed_words(text: &str, next_start: f64) -> Vec<Word> {
    let pieces = split_at_times(text, '<', '>');
    let mut words: Vec<Word> = Vec::new();
    for (i, &(start, piece)) in pieces.iter().enumerate() {
        if piece.starts_with(char::is_whitespace) {
            add_space(&mut words);
        }
        if piece.trim().is_empty() {
            continue;
        }
        let end = pieces.get(i + 1).map_or(next_start, |next| next.0);
        words.push(Word { text: piece.trim().to_string(), start, end });
        if piece.ends_with(char::is_whitespace) {
            add_space(&mut words);
        }
    }
    trim_last(&mut words);
    words
}

/// How fast this singer goes, in characters per second: the middle value over all lines.
/// Slow songs are around 3 to 5, fast ones 12 to 16. The middle value ignores the few
/// lines that are followed by a long instrumental break.
fn singing_pace(raw: &[(f64, &str)]) -> f64 {
    let mut rates = Vec::new();
    for pair in raw.windows(2) {
        let letters = pair[0].1.chars().count() as f64;
        let gap = pair[1].0 - pair[0].0;
        if letters >= 3.0 && gap > 0.3 {
            rates.push(letters / gap);
        }
    }
    if rates.is_empty() {
        return 13.0;
    }
    rates.sort_by(f64::total_cmp);
    rates[rates.len() / 2].clamp(2.5, 16.0)
}

/// Spreads words over the time a line is probably sung, when we only know when it starts.
fn estimate_words(text: &str, start: f64, next_start: f64, pace: f64) -> Vec<Word> {
    let letters = text.chars().count() as f64 + 1.0;
    let gap = (next_start - start).max(0.4);
    let sung = (letters / pace * 1.08).max(1.2).min(gap * 0.94);
    spread_words(text, start, start + sung)
}

/// Shares the time between the words by their length. The last word gets a bit more,
/// because singers usually hold the end of a line.
fn spread_words(text: &str, start: f64, end: f64) -> Vec<Word> {
    let texts: Vec<&str> = text.split_whitespace().collect();
    let mut weights: Vec<f64> = texts.iter().map(|word| word.chars().count() as f64 + 1.0).collect();
    if let [_, .., last] = weights.as_mut_slice() {
        *last *= 1.6;
    }
    let total: f64 = weights.iter().sum();
    let span = (end - start).max(0.3);
    let mut time = start;
    let mut words = Vec::new();
    for (word, weight) in texts.iter().zip(weights) {
        let word_end = time + span * weight / total;
        words.push(Word { text: format!("{word} "), start: time, end: word_end });
        time = word_end;
    }
    trim_last(&mut words);
    words
}

// ---- TTML: XML with a <p> for each line and a <span begin end> for each word or syllable ----

/// The lines, and whether any of them is timed word by word.
fn parse_ttml(ttml: &str) -> Option<(Vec<Line>, bool)> {
    let document = roxmltree::Document::parse(ttml).ok()?;
    let mut lines = Vec::new();
    let mut word_timed = false;
    for p in document.descendants().filter(|node| node.tag_name().name() == "p") {
        let start = ttml_time(p, "begin").unwrap_or(0.0);
        let end = ttml_time(p, "end").unwrap_or(start);
        let mut words = Vec::new();
        add_spans(p, &mut words);
        trim_last(&mut words);
        if let (Some(first), Some(last)) = (words.first(), words.last()) {
            word_timed = true;
            lines.push(Line { start: first.start, end: end.max(last.end), words });
        } else if end > start {
            // Only the line is timed: from the start to the end of the singing.
            let text: String = p.children().filter(|node| node.is_text()).filter_map(|node| node.text()).collect();
            let words = spread_words(&text, start, end);
            if !words.is_empty() {
                lines.push(Line { start, end, words });
            }
        }
    }
    (!lines.is_empty()).then_some((lines, word_timed))
}

/// Adds the timed words inside this node. Spans with no space between them are
/// syllables of one word.
fn add_spans(parent: Node, words: &mut Vec<Word>) {
    for node in parent.children() {
        if node.is_text() && node.text().is_some_and(|text| text.starts_with(char::is_whitespace)) {
            add_space(words);
        }
        if node.tag_name().name() != "span" {
            continue;
        }
        let background = node.attributes().any(|a| a.name() == "role" && a.value() == "x-bg");
        if background {
            add_space(words);
        }
        let first = words.len();
        if node.children().any(|child| child.is_element()) {
            add_spans(node, words);
        } else if let Some(start) = ttml_time(node, "begin") {
            let text = node.text().unwrap_or("");
            if !text.trim().is_empty() {
                let end = ttml_time(node, "end").unwrap_or(start).max(start + 0.05);
                words.push(Word { text: text.trim().to_string(), start, end });
                if text.ends_with(char::is_whitespace) {
                    add_space(words);
                }
            }
        }
        if background && words.len() > first {
            // Background vocals go in parentheses (some songs already have them).
            if !words[first].text.starts_with('(') {
                words[first].text.insert(0, '(');
            }
            trim_last(words);
            let last = words.len() - 1;
            if !words[last].text.ends_with(')') {
                words[last].text.push(')');
            }
            add_space(words);
        }
    }
}

/// "1:02.5", "62.5" or "62.5s" in seconds.
fn ttml_time(node: Node, name: &str) -> Option<f64> {
    let mut seconds = 0.0;
    for part in node.attribute(name)?.trim_end_matches('s').split(':') {
        seconds = seconds * 60.0 + part.parse::<f64>().ok()?;
    }
    Some(seconds)
}

/// Ends the last word with a space: what follows is a new word, not its next syllable.
fn add_space(words: &mut [Word]) {
    if let Some(last) = words.last_mut() {
        if !last.text.ends_with(' ') {
            last.text.push(' ');
        }
    }
}

/// The last word of a line needs no space after it.
fn trim_last(words: &mut [Word]) {
    if let Some(last) = words.last_mut() {
        last.text = last.text.trim_end().to_string();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn text(line: &Line) -> String {
        line.words.iter().map(|word| word.text.as_str()).collect()
    }

    #[test]
    fn cleans_titles() {
        assert_eq!(clean_title("Blue Teapot (Official Video) [Remastered 2011]"), "Blue Teapot");
        assert_eq!(clean_title("Blue Teapot (Part 2) - Lyrics HD"), "Blue Teapot (Part 2)");
        assert_eq!(clean_title("Été (feat. İpek) (Live)"), "Été (Live)");
        assert_eq!(clean_title("Self-made (unclosed"), "Self-made (unclosed");
    }

    #[test]
    fn reads_lines_and_spreads_words() {
        let lines = parse_lrc("[ar:Nobody]\n[00:10.00][00:20,50]Seven teapots dance\n[00:13.00]\n").unwrap();
        assert_eq!(lines.len(), 2);
        assert_eq!(lines[1].start, 20.5);
        assert_eq!(text(&lines[0]), "Seven teapots dance");
        assert_eq!(lines[0].words[0].text, "Seven ");
        assert!(lines[0].end <= 13.0 && lines[0].words[1].start == lines[0].words[0].end);
        assert!(parse_lrc("Seven teapots").is_none());
    }

    #[test]
    fn reads_word_times_in_lrc() {
        let lrc = "[00:01.00]<00:01.00>Tea<00:01.50>pots <00:02.00> dance<00:03.00>\n[00:09.00]Again";
        let lines = parse_lrc(lrc).unwrap();
        assert_eq!(text(&lines[0]), "Teapots dance");
        assert_eq!((lines[0].words[0].end, lines[0].end), (1.5, 3.0));
    }

    #[test]
    fn reads_ttml_with_background_vocals() {
        let ttml = r#"<tt xmlns="http://www.w3.org/ns/ttml" xmlns:ttm="http://www.w3.org/ns/ttml#metadata"><body>
            <p begin="1:01.0" end="1:04.0"><span begin="1:01.0" end="1:01.4">Tea</span><span
            begin="1:01.4" end="1:02.0">pots</span> <span begin="1:02.0" end="1:02.5">dance</span><span
            ttm:role="x-bg"><span begin="1:02.5" end="1:03.0">all</span> <span begin="1:03.0" end="1:03.5">night</span>
            <span begin="1:03.5" end="1:05.0">long</span></span></p></body></tt>"#;
        let (lines, word_timed) = parse_ttml(ttml).unwrap();
        assert!(word_timed);
        assert_eq!(text(&lines[0]), "Teapots dance (all night long)");
        assert_eq!((lines[0].start, lines[0].end), (61.0, 65.0));
    }

    #[test]
    fn reads_ttml_timed_by_line() {
        let ttml = r#"<tt><p begin="2.0s" end="4.0s">Seven teapots</p></tt>"#;
        let (lines, word_timed) = parse_ttml(ttml).unwrap();
        assert!(!word_timed);
        assert_eq!(lines[0].words[0].text, "Seven ");
        assert!((lines[0].words[1].end - 4.0).abs() < 0.001);
    }

    #[test]
    fn adds_breaks() {
        let line = |start, end| Line { start, end, words: spread_words("tea", start, end) };
        let lines = timed(vec![line(10.0, 12.0), line(13.0, 14.0), line(20.0, 21.0)], "").lines;
        let breaks: Vec<bool> = lines.iter().map(|line| line.words.is_empty()).collect();
        assert_eq!(breaks, [true, false, false, true, false]);
    }

    #[test]
    fn picks_the_closest_length() {
        let results = serde_json::json!([
            {"duration": 200.0, "syncedLyrics": "far"},
            {"duration": 181.0, "syncedLyrics": null},
            {"duration": 184.0, "syncedLyrics": "near"}
        ]);
        let results = results.as_array().unwrap();
        assert_eq!(closest(results, Some(180.0)), Some("near"));
        assert_eq!(closest(results, Some(150.0)), None);
        assert_eq!(closest(results, None), Some("far"));
    }
}
