// Draws a page: Home, an album or playlist, an artist, search results…
// The data comes from Rust; src/models.rs lists what a Page, a Shelf and an Item hold.

import { ask, el, icon, image, showMenu, time, toast } from "./dom.js";
import { addToQueue, onChange, player, playList, playNext, playPlaylist, playSong } from "./player.js";
import { openPage } from "./app.js";

/// Songs drawn at once in a long list; the rest appears while scrolling.
const PART = 100;

/// Draws `page` into `container`. `asLists` puts songs under each other instead of in
/// columns that scroll sideways (used for the library).
export function drawPage(page, container, { asLists = false } = {}) {
  if (page.kind === "collection") return drawCollection(page, container);

  if (page.kind === "artist") container.append(artistHeader(page));
  else if (page.title) container.append(el("h1", { text: page.title }));

  if (page.chips?.length) container.append(el("div", { class: "chips" }, page.chips.map(chip)));

  if (!page.shelves.length) {
    container.append(message("Nothing here yet", "When there is something to show, it appears on this page."));
    return;
  }

  let items; // the element that holds the items of the last shelf
  const alone = page.shelves.length === 1 && !page.more;
  const addShelves = (shelves) => {
    for (const shelf of shelves) {
      const wrap = asLists || alone || (page.kind === "artist" && shelf.style === "songs");
      const drawn = shelf.title === "Top result" ? topResult(shelf) : drawShelf(shelf, wrap);
      items = drawn.querySelector(".items");
      container.append(drawn);
    }
  };
  addShelves(page.shelves);

  let more = page.more;
  loadNearEnd(container, () => more, async () => {
    const next = await ask("load_more", { token: more });
    // The next part is either more shelves, or more items for the last one.
    addShelves(next.shelves);
    items.append(...next.tracks.map(items.classList.contains("cards") ? card : (item) => row(item)));
    more = next.more;
  });
}

// ---- Albums and playlists ----

function drawCollection(page, container) {
  const tracks = page.tracks;
  const album = tracks[0]?.album?.browseId;
  const isAlbum = Boolean(album) && tracks.every((track) => track.album?.browseId === album);
  let more = page.more;
  let drawn = 0;
  let loading; // the request on its way, so that two never ask for the same part

  const load = (command) => {
    loading ??= ask(command, { token: more }).then((answer) => {
      const isAll = command === "all_tracks";
      tracks.push(...(isAll ? answer : answer.tracks));
      more = isAll ? null : answer.more;
    }).finally(() => { loading = null; });
    return loading;
  };

  /// Plays the whole list, also the songs this page hasn't loaded yet.
  const play = async (index, options) => {
    try {
      if (more) toast("Loading all songs…");
      if (loading) await loading;
      if (more) await load("all_tracks");
    } catch (error) {
      toast(`Playing only the first ${tracks.length} songs. ${error}`);
    }
    playList([...tracks], index, options);
  };

  const list = el("div", { class: isAlbum ? "items songs numbered" : "items songs" });
  const drawPart = () => {
    const part = tracks.slice(drawn, drawn + PART);
    list.append(...part.map((track, i) => {
      const index = drawn + i;
      return row(track, () => play(index), isAlbum ? index + 1 : null);
    }));
    drawn += part.length;
  };

  container.append(collectionHeader(page, tracks.length ? play : null), list);
  if (!tracks.length) container.append(message("No songs", "This list is empty."));
  drawPart();
  loadNearEnd(container, () => drawn < tracks.length || more, async () => {
    if (drawn === tracks.length) await load("load_more");
    drawPart();
  }, list);
  container.append(...page.shelves.map((shelf) => drawShelf(shelf)));
}

function collectionHeader(page, play) {
  return el("header", { class: "collection-header" },
    el("div", { class: "cover" }, image(page.image, 240)),
    el("div", { class: "details" },
      el("h1", { text: page.title }),
      page.artists.length > 0 && el("p", { class: "by" }, links(page.artists)),
      page.subtitle && el("p", { class: "about", text: page.subtitle }),
      page.description && description(page.description),
      play && el("div", { class: "buttons" },
        el("button", { class: "pill main", onclick: () => play(0) }, icon("play"), "Play"),
        el("button", { class: "pill", onclick: () => play(0, { shuffle: true }) }, icon("shuffle"), "Shuffle"))));
}

/// Two lines of text; a click shows all of it.
function description(text) {
  const button = el("button", { class: "description", title: "Show more or less", "aria-expanded": "false" },
    el("span", { text }));
  button.onclick = () => button.setAttribute("aria-expanded", String(button.classList.toggle("open")));
  return button;
}

// ---- Artists ----

function artistHeader(page) {
  return el("header", { class: "artist-header" },
    page.image && image(page.image, 600),
    el("div", { class: "details" },
      el("h1", { text: page.title }),
      page.subtitle && el("p", { class: "about", text: page.subtitle }),
      page.description && description(page.description),
      el("div", { class: "buttons" },
        page.playlistId && el("button", { class: "pill main", onclick: () => playPlaylist(page.playlistId, { shuffle: true }) },
          icon("shuffle"), "Shuffle"),
        page.radioId && el("button", { class: "pill", onclick: () => playPlaylist(page.radioId) }, icon("play"), "Radio"))));
}

// ---- Shelves ----

/// A titled group of items. With `wrap` everything is visible at once, otherwise the
/// items form a row that scrolls sideways.
function drawShelf(shelf, wrap = false) {
  const sideways = !wrap && shelf.style !== "moods";
  const items = el("div", { class: `items ${shelf.style} ${sideways ? "sideways" : ""}` },
    shelf.items.map({ cards: card, songs: (item) => row(item), moods: mood }[shelf.style]));
  return el("section", { class: "shelf", "aria-label": shelf.title },
    // The library's lists have no title of their own.
    (shelf.title || shelf.moreId || sideways) && el("div", { class: "shelf-title" },
      el("h2", { text: shelf.title }),
      shelf.moreId && el("button", { class: "see-all", text: "See all", onclick: () => openPage(shelf.moreId, shelf.moreParams) }),
      sideways && arrows(items)),
    items);
}

/// Previous and next buttons for a row that scrolls sideways.
function arrows(strip) {
  const move = (direction) => strip.scrollBy({ left: direction * strip.clientWidth * 0.8 });
  const previous = el("button", { class: "round", "aria-label": "Scroll back", onclick: () => move(-1) }, icon("back"));
  const next = el("button", { class: "round", "aria-label": "Scroll on", onclick: () => move(1) }, icon("forward"));
  const update = () => {
    previous.disabled = strip.scrollLeft < 2;
    next.disabled = strip.scrollLeft + strip.clientWidth > strip.scrollWidth - 2;
  };
  strip.addEventListener("scroll", update, { passive: true });
  // Also runs when the row first appears on screen.
  new ResizeObserver(update).observe(strip);
  return el("div", { class: "arrows" }, previous, next);
}

/// The best match of a search as a big card, with the other matches next to it.
function topResult(shelf) {
  const [best, ...others] = shelf.items;
  const text = best.subtitle || names(best);
  return el("section", { class: "shelf top-result", "aria-label": shelf.title },
    el("div", { class: `best ${best.kind}`, oncontextmenu: (event) => songMenu(event, best) },
      el("div", { class: "cover" }, image(best.image, 120)),
      el("h2", { text: best.title }),
      el("p", { class: "about", text }),
      el("button", { class: "pill main", onclick: () => open(best) }, best.videoId && icon("play"), best.videoId ? "Play" : "Open")),
    el("div", { class: "items songs" }, others.map((item) => row(item))));
}

// ---- Items ----

/// Plays a song, or opens the page of anything else.
function open(item) {
  if (item.videoId) playSong(item);
  else if (item.browseId) openPage(item.browseId, item.params);
}

/// A picture with a title under it.
function card(item) {
  const list = !item.videoId && item.kind !== "artist" && item.playlistId;
  return el("div", { class: `card ${item.kind}`, "data-video": item.videoId, oncontextmenu: (event) => songMenu(event, item) },
    el("button", { class: "card-main", onclick: () => open(item) },
      el("div", { class: "cover" }, image(item.image, 170), item.videoId && el("span", { class: "over" }, icon("play"))),
      el("span", { class: "title", text: item.title }),
      el("span", { class: "about", text: item.subtitle })),
    list && el("button", { class: "round play-list", "aria-label": `Play ${item.title}`, onclick: () => playPlaylist(list) }, icon("play")));
}

/// One line in a list: usually a song, in search results also an album or artist.
/// `number` takes the place of the picture on album pages.
function row(item, play = () => open(item), number) {
  const isSong = Boolean(item.videoId);
  const line = el("div", {
    class: `row ${item.kind}`,
    "data-video": item.videoId,
    // The whole line can be clicked, except where it has a button of its own.
    onclick: (event) => { if (!event.target.closest("button")) play(); },
    oncontextmenu: (event) => songMenu(event, item),
  },
    el("button", { class: "cover", "aria-label": `${isSong ? "Play" : "Open"} ${item.title}`, onclick: play },
      number ? el("span", { class: "number", text: number }) : image(item.image, 44),
      isSong && el("span", { class: "over" }, icon("play"))),
    el("div", { class: "names" },
      el("div", { class: "title" },
        el("span", { text: item.title, title: item.title }),
        item.explicit && el("span", { class: "explicit", text: "E", title: "Explicit" })),
      el("div", { class: "about" }, item.artists.length ? links(item.artists) : item.subtitle)),
    el("div", { class: "album about" }, item.album && links([item.album])),
    el("span", { class: "time", text: item.duration ? time(item.duration) : "" }),
    isSong && el("button", { class: "round more", "aria-label": `More for ${item.title}`, onclick: (event) => songMenu(event, item) },
      icon("more")));
  mark(line);
  return line;
}

function mood(item) {
  return el("button", { class: "mood", text: item.title, onclick: () => open(item) });
}

/// A mood at the top of Home. A second click on the chosen one goes back to all music.
function chip(item) {
  return el("button", { class: "chip", text: item.title, "aria-pressed": String(item.selected),
    onclick: () => (item.selected ? openPage("FEmusic_home") : openPage(item.browseId, item.params)) });
}

const names = (item) => item.artists.map((artist) => artist.name).join(", ");

/// Names separated by commas; those with a page of their own can be clicked.
function links(list) {
  return list.flatMap((link, i) => [
    i > 0 && ", ",
    link.browseId ? el("button", { class: "link", text: link.name, onclick: () => openPage(link.browseId) }) : link.name,
  ]);
}

/// The menu of a song, from a right click or its "more" button.
function songMenu(event, item) {
  if (!item.videoId) return;
  event.preventDefault();
  const artist = item.artists.find((link) => link.browseId);
  const entries = [
    ["Play next", () => playNext(item)],
    ["Add to queue", () => addToQueue(item)],
    artist && ["Go to artist", () => openPage(artist.browseId)],
    item.album?.browseId && ["Go to album", () => openPage(item.album.browseId)],
    ["Copy link", () => copy(`https://music.youtube.com/watch?v=${item.videoId}`)],
  ].filter(Boolean);
  // Opened with the keyboard there is no pointer position: use the button's place.
  const place = event.currentTarget.getBoundingClientRect();
  const pointer = event.clientX || event.clientY;
  showMenu(pointer ? event.clientX : place.left, pointer ? event.clientY : place.bottom, entries);
}

async function copy(text) {
  try {
    await navigator.clipboard.writeText(text);
    toast("Link copied");
  } catch {
    toast("The link couldn't be copied");
  }
}

// ---- The song that is playing ----

/// Highlights the lines and cards of the current song, everywhere in `parent`.
export function markPlaying(parent = document.getElementById("page")) {
  parent.querySelectorAll("[data-video]").forEach(mark);
}

function mark(element) {
  const id = element.dataset.video;
  element.classList.toggle("current", Boolean(id) && id === player.current?.videoId);
}

let marked;
onChange(() => {
  // The player reports its position many times a second: only a new song matters here.
  if (marked === player.current?.videoId) return;
  marked = player.current?.videoId;
  markPlaying();
});

// ---- Loading ----

/// Calls `load` whenever the end of the page (or of `after`) comes near, while
/// `hasMore()` says there is more.
function loadNearEnd(container, hasMore, load, after) {
  if (!hasMore()) return;
  const end = el("div", { class: "page-end" });
  if (after) after.after(end);
  else container.append(end);

  const watcher = new IntersectionObserver(async ([entry]) => {
    if (!entry.isIntersecting) return;
    watcher.disconnect();
    try {
      await load();
    } catch (error) {
      end.replaceChildren(message("Couldn't load more", String(error), "Retry", () => {
        end.replaceChildren();
        watcher.observe(end);
      }));
      return;
    }
    if (!after) container.append(end); // stays under what was just added
    // Watching again also checks at once whether the end is still in sight.
    if (hasMore()) watcher.observe(end);
    else end.remove();
  }, { root: document.getElementById("page"), rootMargin: "800px" });
  watcher.observe(end);
}

/// Grey shapes in the place of what is coming.
export function skeleton() {
  const cards = () => el("div", { class: "items cards sideways" },
    Array.from({ length: 8 }, () => el("div", { class: "card" }, el("div", { class: "cover" }), el("span", { class: "bone" }))));
  return el("div", { class: "skeleton", role: "status", "aria-label": "Loading" },
    el("div", { class: "bone big" }), cards(), el("div", { class: "bone big" }), cards());
}

/// A short text in the middle of the page, with or without a button.
export function message(title, text, buttonText, onclick) {
  return el("div", { class: "message" },
    el("h2", { text: title }),
    el("p", { text }),
    buttonText && el("button", { class: "pill main", text: buttonText, onclick }));
}
