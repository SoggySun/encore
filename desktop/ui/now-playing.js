// Now Playing (the large cover with the lyrics) and the queue panel.

import { el, image, time } from "./dom.js";
import {
  player, onChange, position, seek, resume, quietly, iconButton, pageLink, artistLinks,
  playAt, removeSong, moveSong, clearQueue,
} from "./player.js";

const calm = matchMedia("(prefers-reduced-motion: reduce)");

let screen;             // the Now Playing section
let panel;              // the queue panel
const parts = {};       // the elements inside them that change

export function startNowPlaying() {
  screen = document.getElementById("now-playing");
  panel = document.getElementById("queue-panel");
  buildScreen();
  buildPanel();
  onChange(draw);
  document.addEventListener("keydown", (event) => {
    if (event.key !== "Escape" || event.target.closest("input[type=text]")) return;
    if (isOpen(panel)) toggleQueue();
    else closeNowPlaying();
  });
}

function draw() {
  if (document.hidden) return stopFrames();
  if (isOpen(screen)) drawScreen();
  if (isOpen(panel)) drawQueue();
}

// ---- Opening and closing ----

const isOpen = (box) => !box.hidden && !box.classList.contains("closing");

function open(box) {
  clearTimeout(box.closeTimer);
  box.classList.remove("closing");
  box.hidden = false;
}

function close(box) {
  box.classList.add("closing"); // player.css fades it out
  box.closeTimer = setTimeout(() => {
    box.hidden = true;
    box.classList.remove("closing");
  }, calm.matches ? 0 : 220);
}

/// Marks the button in the bar that belongs to a panel.
function markButton(label, on) {
  const button = document.querySelector(`#player-bar [aria-label="${label}"]`);
  button.classList.toggle("on", on);
  button.setAttribute("aria-pressed", on);
}

/// The app behind Now Playing can't be reached with the Tab key while it's covered.
function coverApp(covered) {
  for (const id of ["sidebar", "top-bar", "page"]) document.getElementById(id).inert = covered;
}

export function toggleNowPlaying() {
  if (isOpen(screen)) return closeNowPlaying();
  if (!player.current) return;
  open(screen);
  coverApp(true);
  markButton("Lyrics", true);
  drawScreen();
  parts.down.focus({ preventScroll: true });
}

export function closeNowPlaying() {
  if (!isOpen(screen)) return;
  const hadFocus = screen.contains(document.activeElement);
  close(screen);
  coverApp(false);
  markButton("Lyrics", false);
  stopFrames();
  if (hadFocus) document.querySelector("#player-bar .bar-cover").focus();
}

export function toggleQueue() {
  const show = !isOpen(panel);
  if (show) open(panel);
  else close(panel);
  markButton("Queue", show);
  if (!show) return;
  drawQueue();
  parts.list.children[player.index]?.scrollIntoView({ block: "center" });
}

// ---- Now Playing ----

let drawnSong = "";     // the song on the screen
let lyricsFor = "";     // the song the lyrics belong to
let lines = [];         // timed lyrics: {start, end, words, row, fills}
let active = -1;        // the line being sung
let scrolledTo = null;
let youScrolledAt = 0;
let frame = 0;

function buildScreen() {
  parts.back = el("div", { class: "np-back" });
  parts.cover = el("div", { class: "np-cover" });
  parts.title = el("h2", { class: "np-title" });
  parts.artist = el("div", { class: "np-artist" });
  parts.album = el("div", { class: "np-album" });
  parts.lyrics = el("div", { class: "np-lyrics", tabindex: "-1" });
  parts.down = iconButton("down", "Close Now Playing", closeNowPlaying, "np-down");
  screen.setAttribute("aria-label", "Now Playing");
  screen.append(parts.back, parts.down, el("div", { class: "np-content" },
    el("div", { class: "np-song" }, parts.cover, parts.title, parts.artist, parts.album),
    parts.lyrics));
  // When you scroll the lyrics yourself, they wait a few seconds before following again.
  for (const type of ["wheel", "touchmove", "pointerdown"]) {
    parts.lyrics.addEventListener(type, () => { youScrolledAt = Date.now(); }, { passive: true });
  }
}

function drawScreen() {
  const song = player.current;
  if (!song) return closeNowPlaying();
  const key = `${song.videoId} ${song.album?.browseId}`;
  if (key !== drawnSong) {
    drawnSong = key;
    parts.back.replaceChildren(image(song.image, 60));
    parts.cover.replaceChildren(image(song.image, 544));
    parts.title.textContent = song.title;
    parts.artist.replaceChildren(...artistLinks(song).filter(Boolean));
    parts.album.replaceChildren(song.album ? pageLink(song.album.name, song.album.browseId) : "");
  }
  if (lyricsFor !== song.videoId) loadLyrics(song);
  drawPosition();
  startFrames();
}

async function loadLyrics(song) {
  lyricsFor = song.videoId;
  showMessage("");
  parts.lyrics.classList.add("loading");
  const details = await quietly("get_queue", { videoId: song.videoId });
  if (lyricsFor !== song.videoId) return; // another song by now
  // The album and the length help to find the right lyrics.
  const same = details?.tracks?.find((track) => track.videoId === song.videoId);
  const track = { ...song, album: song.album || same?.album, duration: song.duration || same?.duration || player.duration || null };
  const lyrics = await quietly("get_lyrics", { track, lyricsId: details?.lyricsId });
  if (lyricsFor !== song.videoId) return;
  parts.lyrics.classList.remove("loading");
  if (lyrics?.lines?.length) showTimed(lyrics);
  else if (lyrics?.text) showPlain(lyrics);
  else showMessage("No lyrics found");
}

function clearLyrics() {
  stopFrames();
  lines = [];
  active = -1;
  scrolledTo = null;
  youScrolledAt = 0;
  parts.lyrics.classList.remove("loading");
  parts.lyrics.scrollTop = 0;
}

function showMessage(text) {
  clearLyrics();
  parts.lyrics.replaceChildren(el("p", { class: "np-message", text }));
}

const source = (lyrics) => el("p", { class: "np-source", text: lyrics.source ? `Lyrics: ${lyrics.source}` : "" });

function showPlain(lyrics) {
  clearLyrics();
  parts.lyrics.replaceChildren(el("p", { class: "np-plain", text: lyrics.text }), source(lyrics));
}

function showTimed(lyrics) {
  clearLyrics();
  lines = lyrics.lines.map(makeLine);
  parts.lyrics.replaceChildren(...lines.map((line) => line.row), source(lyrics));
  drawLyrics();
  startFrames();
}

/// One line: a button that jumps to it. A line without words is a break: three dots.
function makeLine(line) {
  const fills = line.words.length
    ? line.words.map((word) => el("span", { class: "np-word", text: word.text }))
    : [0, 1, 2].map(() => el("span", { class: "np-dot" }));
  const row = el("button", {
    class: line.words.length ? "np-line" : "np-line np-break",
    type: "button",
    "aria-label": line.words.length ? null : `Break at ${time(line.start)}`,
    onclick: () => {
      youScrolledAt = 0;
      seek(line.start);
      if (!player.playing) resume();
    },
  }, fills);
  return { ...line, row, fills };
}

// ---- Following the song ----

// Lines light up a moment early, because the eye needs time too.
const LEAD = 0.15;

/// The last line that has started at this time (-1 before the first).
function lineAt(seconds) {
  let found = -1;
  for (let i = 0; i < lines.length && lines[i].start <= seconds; i++) found = i;
  return found;
}

/// Lights the line and the words that are being sung now.
function drawLyrics() {
  const now = position() + LEAD;
  const line = lineAt(now);
  if (line !== active) {
    lines[active]?.row.classList.remove("active");
    lines[line]?.row.classList.add("active");
    active = line;
  }
  if (lines[active]) {
    if (lines[active].words.length) fillWords(lines[active], now);
    else breathe(lines[active], now);
  }
  // The view moves half a second ahead, so it arrives before the voice.
  const target = lineAt(now + 0.5);
  if (target !== scrolledTo && Date.now() - youScrolledAt > 3000) {
    const first = scrolledTo === null;
    scrolledTo = target;
    const box = parts.lyrics;
    const top = target < 0 ? 0 : lines[target].row.offsetTop - box.clientHeight * 0.36;
    box.scrollTo({ top, behavior: first || calm.matches ? "auto" : "smooth" });
  }
}

const between = (value) => Math.max(0, Math.min(1, value));

function fillWords(line, now) {
  line.words.forEach((word, i) => {
    const sung = between((now - word.start) / Math.max(word.end - word.start, 0.05));
    line.fills[i].style.setProperty("--sung", sung.toFixed(3));
  });
}

/// The dots fill one after the other, and swell slowly while they wait.
function breathe(line, now) {
  const done = between((now - line.start) / Math.max(line.end - line.start, 0.1)) * 3;
  const swell = calm.matches ? 1 : 0.95 + 0.1 * Math.sin(now * 2.6);
  line.fills.forEach((dot, i) => {
    const full = between(done - i);
    dot.style.opacity = 0.3 + 0.7 * full;
    dot.style.transform = `scale(${(swell * (0.85 + 0.25 * full)).toFixed(3)})`;
  });
}

/// Draws the lyrics once, for changes while the song is paused. Called by the bar.
export function drawPosition() {
  if (lines.length && !frame && isOpen(screen)) drawLyrics();
}

// Frames are only drawn while there is something to see: timed lyrics, playing, on screen.
function startFrames() {
  if (!frame) nextFrame();
}

function nextFrame() {
  frame = 0;
  if (!lines.length || !player.playing || document.hidden || !isOpen(screen)) return;
  drawLyrics();
  frame = requestAnimationFrame(nextFrame);
}

function stopFrames() {
  cancelAnimationFrame(frame);
  frame = 0;
}

// ---- The queue panel ----

let drawnQueue = [];    // the songs in the list, to see if it has to be drawn again
let drag = null;        // the row you are moving

function buildPanel() {
  parts.list = el("ol", { class: "queue-list" });
  parts.clear = el("button", { class: "queue-clear", type: "button", text: "Clear", onclick: clearQueue });
  panel.setAttribute("aria-label", "Queue");
  panel.append(el("header", { class: "queue-top" }, el("h2", { text: "Queue" }), parts.clear,
    iconButton("close", "Close queue", toggleQueue)), parts.list);
  parts.list.addEventListener("pointermove", moveDrag);
  parts.list.addEventListener("pointerup", endDrag);
  parts.list.addEventListener("pointercancel", cancelDrag);
}

function drawQueue() {
  if (drag) return; // drawn when you let go
  const same = drawnQueue.length === player.queue.length && player.queue.every((song, i) => song === drawnQueue[i]);
  if (!same) {
    drawnQueue = [...player.queue];
    parts.list.replaceChildren(...(drawnQueue.length ? drawnQueue.map(queueRow) : [el("li", { class: "queue-empty", text: "Nothing in the queue." })]));
  }
  [...parts.list.children].forEach((row, i) => row.classList.toggle("current", i === player.index && !!player.current));
  parts.clear.disabled = player.queue.length < 2;
}

const rowIndex = (row) => [...parts.list.children].indexOf(row);

function queueRow(song) {
  const row = el("li", { class: "queue-row" },
    el("button", { class: "queue-song", type: "button", title: "Alt + arrow keys move it", onclick: () => playAt(rowIndex(row)), onkeydown: (event) => moveWithKeys(event, row) },
      image(song.image, 40),
      el("span", { class: "queue-names" },
        el("span", { class: "queue-title", text: song.title }),
        el("span", { class: "queue-artist", text: (song.artists || []).map((artist) => artist.name).join(", ") || song.subtitle }))),
    iconButton("close", `Remove ${song.title}`, () => removeSong(rowIndex(row)), "queue-remove"));
  row.addEventListener("pointerdown", (event) => startDrag(event, row));
  // A drag that ends on the row isn't a click on it.
  row.addEventListener("click", (event) => { if (justDragged) event.stopPropagation(); }, true);
  return row;
}

function moveWithKeys(event, row) {
  const step = { ArrowUp: -1, ArrowDown: 1 }[event.key];
  if (!event.altKey || !step) return;
  event.preventDefault();
  const from = rowIndex(row);
  const to = from + step;
  if (to < 0 || to >= player.queue.length) return;
  moveSong(from, to);
  parts.list.children[to].querySelector(".queue-song").focus();
}

// Dragging uses plain pointer events: the browser's own drag and drop doesn't work
// inside a Tauri window on Windows.
let justDragged = false;

function startDrag(event, row) {
  justDragged = false;
  if (event.button !== 0 || event.target.closest(".queue-remove")) return;
  drag = { row, from: rowIndex(row), to: rowIndex(row), y: event.clientY, scroll: parts.list.scrollTop, height: row.offsetHeight, moving: false };
}

function moveDrag(event) {
  if (!drag) return;
  const list = parts.list;
  if (!drag.moving) {
    if (Math.abs(event.clientY - drag.y) < 5) return; // still a click
    drag.moving = true;
    list.setPointerCapture(event.pointerId);
    list.classList.add("dragging");
    drag.row.classList.add("dragged");
  }
  // Near the top or bottom, the list scrolls along.
  const box = list.getBoundingClientRect();
  if (event.clientY < box.top + 30) list.scrollTop -= 10;
  if (event.clientY > box.bottom - 30) list.scrollTop += 10;

  const moved = event.clientY - drag.y + list.scrollTop - drag.scroll;
  drag.to = Math.max(0, Math.min(player.queue.length - 1, drag.from + Math.round(moved / drag.height)));
  drag.row.style.transform = `translateY(${moved}px)`;
  // The rows in between make room.
  [...list.children].forEach((row, i) => {
    if (row === drag.row) return;
    const up = i > drag.from && i <= drag.to;
    const down = i < drag.from && i >= drag.to;
    row.style.transform = up ? `translateY(${-drag.height}px)` : down ? `translateY(${drag.height}px)` : "";
  });
}

function endDrag() {
  if (!drag) return;
  const { from, to, moving } = drag;
  justDragged = moving;
  cancelDrag();
  if (moving && from !== to) moveSong(from, to);
}

function cancelDrag() {
  if (!drag) return;
  drag = null;
  parts.list.classList.remove("dragging");
  for (const row of parts.list.children) {
    row.style.transform = "";
    row.classList.remove("dragged");
  }
  drawQueue();
}
