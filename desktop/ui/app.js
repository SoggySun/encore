// Moving between pages: the sidebar, back and forward, the search field, the account.
// pages.js draws the pages themselves.

import { ask, call, el, icon, image, showMenu } from "./dom.js";
import { drawPage, markPlaying, message, skeleton } from "./pages.js";
import { playList, playPlaylist, playSong, startPlayer } from "./player.js";
import { closeNowPlaying } from "./now-playing.js";
import { settingsPage } from "./settings.js";
import { startBackground } from "./background.js";

// Name, icon and YouTube Music's ID of each page in the sidebar.
const MUSIC = [
  ["Home", "home", "FEmusic_home"],
  ["Explore", "explore", "FEmusic_explore"],
  ["Charts", "charts", "FEmusic_charts"],
  ["Moods & Genres", "moods", "FEmusic_moods_and_genres"],
  ["New Releases", "new", "FEmusic_new_releases"],
];
const LIBRARY = [
  ["Liked Music", "liked", "VLLM"],
  ["Playlists", "playlists", "FEmusic_liked_playlists"],
  ["Songs", "songs", "FEmusic_liked_videos"],
  ["Albums", "albums", "FEmusic_liked_albums"],
  ["Artists", "artists", "FEmusic_library_corpus_track_artists"],
  ["History", "history", "FEmusic_history"],
];
const isLibrary = (id) => LIBRARY.some((entry) => entry[2] === id);
/// Not a page of YouTube Music: settings.js draws it.
const SETTINGS = "settings";

/// Pages kept for the back button.
const MAX_HISTORY = 20;

const byId = (id) => document.getElementById(id);
const pageArea = byId("page");
const field = byId("search-field");
const suggestions = byId("suggestions");

// ---- Pages and history ----

// Every visited page: { browseId, params } or { query }, plus `view` (what was drawn)
// and `scroll` (how far down it was). Each page is drawn into a view of its own, so an
// answer that comes late can never replace a page opened after it.
const visited = [];
let position = -1;

/// Opens a page of YouTube Music.
export function openPage(browseId, params) {
  go({ browseId, params });
}

function go(entry) {
  const current = visited[position];
  const isSame = current && current.browseId === entry.browseId && current.params === entry.params && current.query === entry.query;
  if (isSame) {
    current.scroll = 0;
    load(current);
    show(current);
    return;
  }
  visited.length = position + 1; // what was "forward" is gone
  visited.push(entry);
  if (visited.length > MAX_HISTORY) visited.shift();
  moveTo(visited.length - 1);
}

function moveTo(index) {
  if (!visited[index]) return;
  position = index;
  show(visited[index]);
}

// The player asks this way when you click an artist or album in it.
document.addEventListener("open-page", (event) => openPage(event.detail.browseId));

let shown;

function show(entry) {
  if (shown && shown !== entry) shown.scroll = pageArea.scrollTop;
  shown = entry;
  if (!entry.view) load(entry);
  pageArea.replaceChildren(entry.view);
  pageArea.scrollTop = entry.scroll || 0;
  markPlaying();

  if (document.activeElement !== field) field.value = entry.query || "";
  closeNowPlaying();
  byId("back").disabled = position === 0;
  byId("forward").disabled = position === visited.length - 1;
  for (const button of byId("sidebar").querySelectorAll("button")) {
    if (button.dataset.page === entry.browseId) button.setAttribute("aria-current", "page");
    else button.removeAttribute("aria-current");
  }
  byId("open-settings").classList.toggle("on", entry.browseId === SETTINGS);
}

/// Gets a page and draws it into a new view.
async function load(entry) {
  const view = el("div", { class: "view" }, skeleton());
  entry.view = view;
  const { browseId, params, query } = entry;
  let content;
  try {
    if ((isLibrary(browseId) || browseId === SETTINGS) && account === undefined) await refreshAccount();
    if (browseId === SETTINGS) {
      content = settingsPage(account);
    } else if (isLibrary(browseId) && account === null) {
      content = message("Sign in to see your library",
        "Your playlists, songs, albums and artists from YouTube Music appear here.", "Sign in", () => call("sign_in"));
    } else {
      const page = query ? await ask("search", { query }) : await ask("open_page", { browseId, params });
      if (query) page.title = `Results for “${query}”`;
      page.title ||= [...MUSIC, ...LIBRARY].find((item) => item[2] === browseId)?.[0];
      content = el("div", {});
      drawPage(page, content, { asLists: isLibrary(browseId) });
    }
  } catch (error) {
    content = message("This page couldn't be loaded", String(error), "Retry", () => {
      load(entry);
      show(entry);
    });
  }
  view.replaceChildren(content);
}

// ---- Sidebar ----

function drawSidebar() {
  const group = (title, entries) => [
    el("h2", { text: title }),
    entries.map(([name, picture, browseId]) =>
      el("button", { "data-page": browseId, onclick: () => openPage(browseId) }, icon(picture), name)),
  ];
  byId("sidebar").append(...group("Music", MUSIC).flat(), ...group("Library", LIBRARY).flat(), el("div", { id: "my-playlists" }));
}

/// Your own playlists, under the library. An extra: when they don't load, they are left out.
async function drawPlaylists() {
  const mine = accountRequest;
  const page = account ? await ask("open_page", { browseId: "FEmusic_liked_playlists" }).catch(() => null) : null;
  if (mine !== accountRequest) return; // signed in or out in the meantime
  const lists = (page?.shelves || []).flatMap((shelf) => shelf.items).filter((item) => item.browseId?.startsWith("VL") && item.browseId !== "VLLM");
  byId("my-playlists").replaceChildren(...(lists.length ? [el("h2", { text: "Playlists" })] : []), ...lists.map((item) =>
    el("button", { "data-page": item.browseId, title: item.title, onclick: () => openPage(item.browseId) }, image(item.image, 24), el("span", { text: item.title }))));
}

// ---- Search ----

let asked = 0; // counts up with every change, so answers for older text are ignored
let typingTimer;

function closeSuggestions() {
  asked += 1;
  clearTimeout(typingTimer);
  suggestions.hidden = true;
  suggestions.replaceChildren();
  field.setAttribute("aria-expanded", "false");
  field.removeAttribute("aria-activedescendant");
}

function onType() {
  const text = field.value.trim();
  if (!text) return closeSuggestions();
  asked += 1;
  const mine = asked;
  clearTimeout(typingTimer);
  // Waits for a short pause in the typing instead of asking for every letter.
  typingTimer = setTimeout(async () => {
    // Without suggestions the search still works, so a failure is not shown.
    const found = await ask("suggestions", { text }).catch(() => []);
    if (mine === asked) showSuggestions(found);
  }, 150);
}

function showSuggestions(found) {
  if (!found.length) return closeSuggestions();
  suggestions.replaceChildren(...found.map((text, i) =>
    el("div", {
      id: `suggestion-${i}`, role: "option", "aria-selected": "false", onclick: () => search(text),
      // Keeps the text field focused, which would otherwise close the list first.
      onpointerdown: (event) => event.preventDefault(),
    }, icon("search"), el("span", { text }))));
  suggestions.hidden = false;
  field.setAttribute("aria-expanded", "true");
  field.removeAttribute("aria-activedescendant");
}

/// Highlights the next (1) or previous (-1) suggestion.
function moveChoice(step) {
  const options = [...suggestions.children];
  if (!options.length) return;
  const now = options.findIndex((option) => option.ariaSelected === "true");
  const next = now < 0 && step < 0 ? options.length - 1 : (now + step + options.length) % options.length;
  options.forEach((option, i) => { option.ariaSelected = String(i === next); });
  field.setAttribute("aria-activedescendant", options[next].id);
  options[next].scrollIntoView({ block: "nearest" });
}

function search(text) {
  closeSuggestions();
  const query = text.trim();
  if (!query) return;
  field.blur();
  if (openLink(query)) {
    field.value = "";
    return;
  }
  field.value = query;
  go({ query });
}

/// Opens what a YouTube link points to. False when the text isn't such a link.
function openLink(text) {
  if (!/^(https?:\/\/)?([\w-]+\.)*(youtube\.com|youtu\.be)\//i.test(text)) return false;
  let link;
  try {
    link = new URL(/^https?:/i.test(text) ? text : `https://${text}`);
  } catch {
    return false;
  }
  const [first, second] = link.pathname.split("/").filter(Boolean);
  const list = link.searchParams.get("list");
  const video = link.hostname === "youtu.be" ? first
    : ["shorts", "live"].includes(first) ? second : link.searchParams.get("v");

  if (video) playLink(video, list);
  else if (list?.startsWith("RD")) playPlaylist(list); // a radio has no page of its own
  else if (list) openPage(`VL${list}`);
  else if (["channel", "browse"].includes(first) && second) openPage(second);
  else return false;
  return true;
}

/// Plays a video of which only the ID is known. YouTube's queue for it has the title.
async function playLink(videoId, playlistId) {
  const queue = await call("get_queue", { videoId, playlistId: playlistId || `RDAMVM${videoId}` }).catch(() => null);
  if (!queue) return; // the error is on screen
  const index = queue.tracks.findIndex((track) => track.videoId === videoId);
  if (playlistId && index >= 0) playList(queue.tracks, index);
  else playSong(queue.tracks[index] ?? { kind: "video", title: "YouTube video", subtitle: "", artists: [], videoId });
}

function startSearch() {
  field.before(icon("search"));
  field.addEventListener("input", onType);
  field.addEventListener("blur", closeSuggestions);
  field.addEventListener("paste", (event) => {
    if (!openLink(event.clipboardData.getData("text").trim())) return;
    event.preventDefault();
    field.value = "";
    closeSuggestions();
  });
  field.addEventListener("keydown", (event) => {
    // Enter and the arrows also belong to the keyboards that compose Japanese or Chinese.
    if (event.isComposing) return;
    if (event.key === "ArrowDown") moveChoice(1);
    else if (event.key === "ArrowUp") moveChoice(-1);
    else if (event.key === "Enter") search(suggestions.querySelector("[aria-selected=true]")?.textContent ?? field.value);
    else if (event.key === "Escape" && !suggestions.hidden) closeSuggestions();
    else if (event.key === "Escape") field.blur();
    else return;
    event.preventDefault();
    event.stopPropagation();
  });
}

// ---- Account ----

let account; // { name, image }, null when signed out, undefined while unknown
let accountRequest = 0;

async function refreshAccount() {
  accountRequest += 1;
  const mine = accountRequest;
  const answer = await ask("account").catch(() => undefined);
  if (mine !== accountRequest) return; // signed in or out in the meantime
  account = answer;
  const button = byId("account");
  button.className = account ? "signed-in" : "pill";
  button.title = account?.name || "";
  button.setAttribute("aria-label", account ? `Account: ${account.name}` : "Sign in");
  button.replaceChildren(account ? image(account.image, 32) : "Sign in");
  drawPlaylists();
}

function startAccount() {
  byId("account").onclick = (event) => {
    if (!account) return call("sign_in");
    const place = event.currentTarget.getBoundingClientRect();
    showMenu(place.left, place.bottom + 6, [["Settings", () => openPage(SETTINGS)], ["Sign out", () => call("sign_out")]]);
  };
  window.__TAURI__.event.listen("account-changed", async () => {
    await refreshAccount();
    // Every page can look different now: load them again when they are next shown.
    for (const entry of visited) entry.view = null;
    show(visited[position]);
  });
}

// ---- Keyboard ----

document.addEventListener("keydown", (event) => {
  const isTyping = event.target.closest("input, textarea");
  if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === "f" || event.key === "/" && !isTyping) {
    closeNowPlaying();
    field.focus();
    field.select();
  } else if ((event.ctrlKey || event.metaKey) && event.key === ",") {
    openPage(SETTINGS);
  } else if (event.altKey && event.key === "ArrowLeft") {
    moveTo(position - 1);
  } else if (event.altKey && event.key === "ArrowRight") {
    moveTo(position + 1);
  } else {
    return;
  }
  event.preventDefault();
});

// ---- Start ----

byId("back").append(icon("back"));
byId("back").onclick = () => moveTo(position - 1);
byId("forward").append(icon("forward"));
byId("forward").onclick = () => moveTo(position + 1);
byId("open-settings").append(icon("settings"));
byId("open-settings").onclick = () => openPage(SETTINGS);
drawSidebar();
startSearch();
startAccount();
refreshAccount();
startPlayer();
startBackground();
openPage("FEmusic_home");
