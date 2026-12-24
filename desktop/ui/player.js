// The queue, playback and the bar at the bottom.
//
// YouTube's own player, in a hidden window, makes the sound. This file decides which song
// it plays. Rust passes on what the player reports, as "player" events (see hear() below).

import { ask, call, el, icon, image, time, toast } from "./dom.js";
import { settings } from "./settings.js";
import { startNowPlaying, toggleNowPlaying, toggleQueue, closeNowPlaying, drawPosition } from "./now-playing.js";

/// What is playing now. Other files may read this, but only this file changes it.
export const player = {
  queue: [],
  index: 0,
  get current() { return this.queue[this.index] || null; },
  playing: false,
  time: 0,
  duration: 0,
  volume: 80,
  muted: false,
  shuffle: false,
  repeat: "off", // "off", "all" or "one"
  liked: false,
};

const watchers = [];

/// Runs `fn` whenever the song, the queue or a button's state changes (not every second).
export function onChange(fn) { watchers.push(fn); }

function changed() {
  drawBar();
  for (const fn of watchers) fn();
}

// Every new choice of what to play gets a number. An answer that comes back for an older
// number is ignored, so a slow reply can't change a newer queue.
let playNumber = 0;
// The same, for loading one song.
let loadNumber = 0;

let moreToken = null;      // asks YouTube for the next part of the queue
let morePlaylist = null;
let fetching = null;       // the request for more songs that is on its way
let unshuffled = null;     // the order before Shuffle was turned on

let needsLoad = false;     // the player page doesn't have this song yet: Play loads it
let loadedAt = 0;
let started = false;       // the page has begun to play what we loaded
let skipTimer;
let reloads = 0;           // how often we put our own song back (at most twice)
let endedLoad = 0;         // the load whose end we already handled
let failedLoad = 0;        // the load whose error we already handled
let failures = 0;          // songs in a row that wouldn't play
let trustButtonUntil = 0;  // just after a press, the button is right and the page is late
let trustSeekUntil = 0;    // the same after a jump in the song

/// Like call(), but for extras: no message when it fails, just null.
export const quietly = (command, args) => ask(command, args).catch(() => null);

const tell = (action, value = null) => quietly("player", { action, value });
const tellVolume = () => tell("volume", player.muted ? 0 : player.volume);
const tellLoop = () => tell("loop", player.repeat === "one");

// ---- The position in the song ----

// The page reports the time a few times a second. In between we count on ourselves, so the
// lyrics move smoothly.
let clock = { time: 0, at: 0, running: false };

/// The position in the song right now, in seconds.
export function position() {
  if (!clock.running) return clock.time;
  const now = clock.time + (performance.now() - clock.at) / 1000;
  return player.duration ? Math.min(now, player.duration) : now;
}

function setClock(seconds, running) {
  clock = { time: seconds, at: performance.now(), running };
  player.time = seconds;
}

function syncClock(seconds, running) {
  const error = seconds - position();
  // Just after a jump the page can still report the old place.
  if (Math.abs(error) > 2 && Date.now() < trustSeekUntil) return;
  // Correct small differences bit by bit, so nothing visibly jerks.
  const small = running === clock.running && Math.abs(error) < 0.3;
  setClock(small ? position() + error * 0.2 : seconds, running);
}

// ---- Starting something new ----

// A copy, so the same song can be in the queue twice.
const copies = (items) => items.filter((item) => item.videoId).map((item) => ({ ...item }));

function shuffled(items) {
  const list = [...items];
  for (let i = list.length - 1; i > 0; i--) {
    const other = Math.floor(Math.random() * (i + 1));
    [list[i], list[other]] = [list[other], list[i]];
  }
  return list;
}

/// Plays a list of songs, from `index` on.
export function playList(items, index = 0, { shuffle = false, more = null, playlistId = null } = {}) {
  const songs = copies(items);
  if (!songs.length) return;
  playNumber++;
  moreToken = more;
  morePlaylist = playlistId;
  fetching = null;
  failures = 0;
  player.shuffle = shuffle;
  unshuffled = shuffle ? songs : null;
  player.queue = shuffle ? shuffled(songs) : songs;
  // Songs that can't be played were left out, so count again where we start.
  player.index = shuffle ? 0 : copies(items.slice(0, index)).length;
  if (player.index >= songs.length) player.index = 0;
  loadCurrent();
}

/// Plays one song, then songs like it.
export function playSong(item) {
  if (!item.videoId) return;
  playList([item]);
  fetchMore();
}

export async function playPlaylist(playlistId, { shuffle = false } = {}) {
  const request = ++playNumber;
  const list = await call("get_queue", { playlistId }).catch(() => null);
  if (!list || request !== playNumber) return;
  if (!list.tracks.length) return toast("Couldn't load that. Try again.");
  playList(list.tracks, 0, { shuffle, more: list.more, playlistId: list.playlistId || playlistId });
}

// ---- Changing the queue ----

/// Adds the songs that aren't in the queue yet.
function append(tracks) {
  const known = new Set(player.queue.map((song) => song.videoId));
  player.queue.push(...copies(tracks).filter((song) => !known.has(song.videoId)));
  queueChanged();
}

function queueChanged() {
  save();
  changed();
}

export function playNext(item) {
  if (!player.current) return playSong(item);
  player.queue.splice(player.index + 1, 0, ...copies([item]));
  queueChanged();
  toast("Playing next");
}

export function addToQueue(item) {
  if (!player.current) return playSong(item);
  player.queue.push(...copies([item]));
  queueChanged();
  toast("Added to queue");
}

/// Plays the song at this place in the queue.
export function playAt(index) {
  if (!player.queue[index]) return;
  player.index = index;
  loadCurrent();
}

/// Takes a song out of the queue. The one that's playing stays.
export function removeSong(index) {
  if (index === player.index || !player.queue[index]) return;
  player.queue.splice(index, 1);
  if (index < player.index) player.index--;
  queueChanged();
}

export function moveSong(from, to) {
  const current = player.current;
  const [song] = player.queue.splice(from, 1);
  player.queue.splice(to, 0, song);
  player.index = player.queue.indexOf(current);
  queueChanged();
}

/// Empties the queue, except for the song that's playing.
export function clearQueue() {
  if (!player.current) return;
  playNumber++; // songs still on their way don't belong here any more
  fetching = null;
  moreToken = null;
  player.queue = [player.current];
  player.index = 0;
  queueChanged();
}

export function toggleShuffle() {
  const current = player.current;
  if (!player.shuffle) {
    unshuffled = [...player.queue];
    const done = player.queue.slice(0, player.index + 1);
    player.queue = [...done, ...shuffled(player.queue.slice(player.index + 1))];
  } else if (unshuffled) {
    // Back to the first order: without songs removed since, then the songs added since.
    const left = new Set(player.queue);
    const before = new Set(unshuffled);
    player.queue = [...unshuffled.filter((song) => left.has(song)), ...player.queue.filter((song) => !before.has(song))];
    player.index = Math.max(0, player.queue.indexOf(current));
    unshuffled = null;
  }
  player.shuffle = !player.shuffle;
  queueChanged();
}

export function toggleRepeat() {
  player.repeat = { off: "all", all: "one", one: "off" }[player.repeat];
  tellLoop();
  queueChanged();
}

/// Gets more songs for the end of the queue. If that's already happening, waits for it.
function fetchMore() {
  if (fetching) return fetching;
  // Only what is left of the playlist itself, when similar songs are turned off.
  if (!moreToken && !settings.keepPlaying) return Promise.resolve();
  const request = playNumber;
  const last = player.queue.at(-1);
  const answer = moreToken
    ? quietly("queue_more", { token: moreToken, playlistId: morePlaylist })
    : quietly("get_queue", { videoId: last.videoId, playlistId: "RDAMVM" + last.videoId });
  const mine = answer.then((more) => {
    if (request !== playNumber) return;
    fetching = null;
    moreToken = more?.more || null;
    if (!more) return;
    morePlaylist = more.playlistId || morePlaylist;
    // A radio starts with the song itself, often with more details (its album).
    const same = more.tracks.find((track) => track.videoId === last.videoId);
    if (same) Object.assign(last, same, { image: last.image || same.image });
    append(more.tracks);
  });
  fetching = mine;
  return mine;
}

// ---- Play, pause, next, previous ----

function loadCurrent(start = 0) {
  const song = player.current;
  if (!song) return;
  loadNumber++;
  needsLoad = false;
  reloads = 0;
  player.duration = song.duration || 0;
  player.liked = false;
  sendLoad(start);
  checkLiked(song);
  // Repeat all goes round this queue, so nothing is added to it.
  if (player.repeat !== "all" && player.queue.length - player.index <= 3) fetchMore();
  queueChanged();
}

/// Tells the page to play our song.
async function sendLoad(start) {
  const load = loadNumber;
  loadedAt = Date.now();
  started = false;
  setClock(start, false);
  player.playing = true;
  // Loading takes a moment, and until then the page reports the song before.
  trustButtonUntil = Date.now() + 8000;
  trustSeekUntil = Date.now() + 1500;
  try {
    await call("player", { action: "load", value: { videoId: player.current.videoId, start } });
  } catch {
    if (load !== loadNumber) return;
    needsLoad = true;
    player.playing = false;
    changed();
    return;
  }
  if (load !== loadNumber) return;
  // YouTube can change these for each song, so set them every time.
  tellVolume();
  tellLoop();
  const { title, artists, album, image } = player.current;
  tell("nowplaying", { title, artist: artists.map((a) => a.name).join(", "), album: album?.name, art: image });
  if (!player.playing) tell("pause"); // you pressed Pause while it was loading
}

export function resume() {
  if (!player.current) return;
  if (needsLoad || failedLoad === loadNumber) return loadCurrent(clock.time);
  tell("play");
  player.playing = true;
  trustButtonUntil = Date.now() + 2000;
  changed();
}

export function pause() {
  tell("pause");
  clearTimeout(skipTimer);
  player.playing = false;
  trustButtonUntil = Date.now() + 1500;
  setClock(position(), false);
  savePosition();
  changed();
}

export function togglePlay() {
  if (player.playing) pause();
  else resume();
}

export async function next() {
  if (!player.current) return;
  if (player.index + 1 < player.queue.length) return playAt(player.index + 1);
  if (player.repeat === "all") return playAt(0);
  const load = loadNumber;
  await fetchMore();
  if (load !== loadNumber) return; // something else was picked meanwhile
  if (player.index + 1 < player.queue.length) playAt(player.index + 1);
  else if (endedLoad === load || failedLoad === load) stopAtEnd();
}

function stopAtEnd() {
  pause();
  seek(0);
}

export function previous() {
  if (position() > 3 || player.index === 0) seek(0);
  else playAt(player.index - 1);
}

export function seek(seconds) {
  const running = clock.running;
  setClock(Math.max(0, seconds), running);
  // Not loaded yet (the app just opened): Play starts from here.
  if (!needsLoad) {
    trustSeekUntil = Date.now() + 1000;
    // The page can say "paused" for a moment while it jumps.
    if (player.playing) trustButtonUntil = Math.max(trustButtonUntil, Date.now() + 1000);
    endedLoad = 0;
    tell("seek", player.time);
  }
  savePosition();
  drawTime();
  changed();
}

function songEnded() {
  endedLoad = loadNumber;
  if (player.repeat === "one") {
    seek(0);
    tell("play");
    return;
  }
  // Pause at the end of the queue, before YouTube starts a song of its own.
  if (player.index + 1 >= player.queue.length && player.repeat !== "all") tell("pause");
  next();
}

function songFailed() {
  failedLoad = loadNumber;
  failures++;
  if (failures >= 3) {
    failures = 0;
    pause();
    toast("Songs aren't playing right now. Check your connection and try again.");
    return;
  }
  toast("This song couldn't be played. Skipping…");
  const load = loadNumber;
  skipTimer = setTimeout(() => { if (load === loadNumber) next(); }, 1500);
}

/// YouTube asks some people to sign in before it plays anything. Skipping songs won't help.
function signInNeeded() {
  failedLoad = loadNumber;
  pause();
  needsLoad = true; // Play tries again
  toast("YouTube wants you to sign in before it plays this song.");
}

/// YouTube started a song we didn't ask for: put ours back, but don't fight for ever.
function wrongSong() {
  if (needsLoad || Date.now() - loadedAt < 1500) return;
  if (!player.playing) {
    needsLoad = true;
    tell("pause");
  } else if (reloads < 2) {
    reloads++;
    sendLoad(position());
  }
}

// ---- What the player page reports ----

function hear({ player: page, events }) {
  if (page?.ready) hearState(page);
  for (const event of events || []) hearEvent(event);
}

function hearState(page) {
  const song = player.current;
  if (!song || needsLoad || !page.videoId) return;
  const isPlaying = page.state === 1;
  if (page.ad) {
    // Free accounts sometimes get an ad first. The button follows it; the song's clock waits.
    if (isPlaying !== player.playing && Date.now() > trustButtonUntil) {
      player.playing = isPlaying;
      changed();
    }
    return;
  }
  if (page.videoId !== song.videoId) {
    if (isPlaying) wrongSong();
    return;
  }
  // Give the page a moment: right after a load it can still hold the last song's answer.
  if (page.problem && !started && player.playing && failedLoad !== loadNumber && Date.now() - loadedAt > 3000) {
    return page.problem === "LOGIN_REQUIRED" ? signInNeeded() : songFailed();
  }
  if (isPlaying && !started) {
    started = true;
    // You pressed Pause while the song was loading, but it started anyway.
    if (!player.playing) {
      trustButtonUntil = Date.now() + 1500;
      tell("pause");
    }
  }
  if (isPlaying && page.time > 0) failures = 0;
  if (page.duration > 0) player.duration = page.duration;
  const second = Math.floor(player.time);
  syncClock(page.time, isPlaying);

  // Buffering in the middle of a song still counts as playing, so the button stays calm.
  const shown = isPlaying || (page.state === 3 && player.playing);
  if (shown === player.playing) {
    // The page caught up with a press of the button. Not while buffering: it may still pause.
    if (page.state !== 3) trustButtonUntil = 0;
  } else if (Date.now() > trustButtonUntil) {
    player.playing = shown;
    changed();
  }
  if (Math.floor(player.time) !== second && second % 5 === 0) savePosition();
  drawTime();
}

function hearEvent(event) {
  if (event.type === "remote") return pressMediaKey(event);
  if (event.type === "boot") return pageStarted();
  const song = player.current;
  if (!song || needsLoad) return;
  // Something that happened before the page got our latest request.
  if (event.expected && event.expected !== song.videoId) return;
  const ours = !event.videoId || event.videoId === song.videoId;

  if (event.type === "videochange" && !ours) wrongSong();
  // The end can be reported twice, also just after the next song was loaded.
  if (event.type === "ended" && ours && endedLoad !== loadNumber && Date.now() - loadedAt > 1000) songEnded();
  if (event.type === "error" && ours && failedLoad !== loadNumber) songFailed();
}

/// The page has just (re)started, for example after you signed in. It knows nothing yet.
function pageStarted() {
  tellVolume();
  tellLoop();
  if (!player.current || needsLoad) return;
  if (player.playing && reloads < 2) {
    reloads++;
    sendLoad(position());
  } else if (!player.playing) {
    needsLoad = true;
  }
}

function pressMediaKey({ action, seekTime }) {
  if (action === "play") resume();
  if (action === "pause" || action === "stop") pause();
  if (action === "nexttrack") next();
  if (action === "previoustrack") previous();
  if (action === "seekto" && seekTime != null) seek(seekTime);
}

// ---- Likes ----

async function checkLiked(song) {
  const load = loadNumber;
  const liked = await quietly("is_liked", { videoId: song.videoId });
  if (load !== loadNumber || liked == null) return;
  player.liked = liked;
  changed();
}

async function toggleLike() {
  const song = player.current;
  if (!song) return;
  const liked = !player.liked;
  player.liked = liked; // shown at once, and put back if YouTube refuses
  changed();
  try {
    await call("like", { videoId: song.videoId, liked });
  } catch {
    if (player.current === song) player.liked = !liked;
    changed();
  }
}

// ---- Remembering the queue for next time ----

function save() {
  // At most 200 songs, from a little before the current one.
  const from = Math.max(0, Math.min(player.index - 50, player.queue.length - 200));
  const queue = player.queue.slice(from, from + 200);
  localStorage.setItem("queue", JSON.stringify(settings.rememberQueue ? { queue, index: player.index - from, repeat: player.repeat } : null));
  savePosition();
}

function savePosition() { localStorage.setItem("position", position()); }

function restore() {
  player.volume = Number(localStorage.getItem("volume") ?? 80);
  let saved = null;
  try { saved = JSON.parse(localStorage.getItem("queue")); } catch { /* damaged: start empty */ }
  if (!saved?.queue?.length) return;
  player.queue = saved.queue;
  player.index = saved.queue[saved.index] ? saved.index : 0;
  player.repeat = saved.repeat || "off";
  player.duration = player.current.duration || 0;
  setClock(Number(localStorage.getItem("position")) || 0, false);
  needsLoad = true;
  checkLiked(player.current);
}

// ---- The bar ----

/// A round button with a drawing. The label is for the tooltip and for screen readers.
export function iconButton(name, label, onclick, extra = "") {
  return el("button", { class: `player-button ${extra}`, type: "button", title: label, "aria-label": label, onclick }, icon(name));
}

/// Changes a button's drawing, label and colour, only where something is different.
function setButton(button, name, label, on) {
  if (button.dataset.icon !== name) {
    button.dataset.icon = name;
    button.replaceChildren(icon(name));
  }
  button.title = label;
  button.setAttribute("aria-label", label);
  button.classList.toggle("on", !!on);
}

/// A name that opens its page, or plain text if it has none.
export function pageLink(name, browseId) {
  if (!browseId) return el("span", { text: name });
  return el("button", { class: "player-link", type: "button", text: name, onclick: () => {
    closeNowPlaying();
    document.dispatchEvent(new CustomEvent("open-page", { detail: { browseId } }));
  } });
}

/// "Artist, Other Artist", each a link.
export function artistLinks(song) {
  if (!song.artists?.length) return [el("span", { text: song.subtitle || "" })];
  return song.artists.flatMap((artist, i) => [i ? ", " : null, pageLink(artist.name, artist.browseId)]);
}

const parts = {};      // the elements of the bar that change
let drawnSong;
let dragging = false;  // you are holding the seek bar

function buildBar() {
  parts.cover = el("button", { class: "bar-cover", type: "button", title: "Now Playing", "aria-label": "Open Now Playing", onclick: toggleNowPlaying });
  parts.title = el("div", { class: "bar-title" });
  parts.artist = el("div", { class: "bar-artist" });
  parts.like = iconButton("heart", "Like", toggleLike);
  parts.shuffle = iconButton("shuffle", "Shuffle", toggleShuffle);
  parts.play = iconButton("play", "Play", togglePlay, "play");
  parts.repeat = iconButton("repeat", "Repeat", toggleRepeat);
  parts.now = el("span", { class: "bar-time", text: "0:00" });
  parts.total = el("span", { class: "bar-time", text: "0:00" });
  parts.seek = el("input", { type: "range", class: "slider", min: 0, max: 0, step: 1, value: 0, "aria-label": "Position in the song" });
  parts.mute = iconButton("volume", "Mute", toggleMute);
  parts.volume = el("input", { type: "range", class: "slider bar-volume", min: 0, max: 100, step: 1, "aria-label": "Volume" });
  parts.lyrics = iconButton("lyrics", "Lyrics", toggleNowPlaying);
  parts.queue = iconButton("queue", "Queue", toggleQueue);

  document.getElementById("player-bar").append(
    el("div", { class: "bar-song" }, parts.cover, el("div", { class: "bar-names" }, parts.title, parts.artist), parts.like),
    el("div", { class: "bar-middle" },
      el("div", { class: "bar-buttons" }, parts.shuffle, iconButton("previous", "Previous", previous), parts.play, iconButton("next", "Next", next), parts.repeat),
      el("div", { class: "bar-seek" }, parts.now, parts.seek, parts.total)),
    el("div", { class: "bar-tools" }, parts.mute, parts.volume, parts.lyrics, parts.queue));

  // While you drag, the bar shows where you are, not where the song is.
  parts.seek.addEventListener("input", () => {
    dragging = true;
    parts.now.textContent = time(parts.seek.value);
    fillSlider(parts.seek);
  });
  parts.seek.addEventListener("change", () => { dragging = false; seek(Number(parts.seek.value)); });
  // Dragging back to the starting point sends no "change".
  parts.seek.addEventListener("pointerup", () => setTimeout(() => { dragging = false; }));
  parts.volume.addEventListener("input", () => {
    player.volume = Number(parts.volume.value);
    player.muted = false;
    localStorage.setItem("volume", player.volume);
    tellVolume();
    drawBar();
  });
}

function toggleMute() {
  player.muted = !player.muted;
  tellVolume();
  changed();
}

/// The part of a slider before the knob is brighter (see .slider in player.css).
function fillSlider(slider) {
  slider.style.setProperty("--filled", `${(slider.value / (Number(slider.max) || 1)) * 100}%`);
}

function drawBar() {
  if (document.hidden) return; // drawn again as soon as the window shows
  const song = player.current;
  const songKey = song && `${song.videoId} ${song.title} ${song.album?.browseId}`;
  if (songKey !== drawnSong) {
    drawnSong = songKey;
    parts.cover.replaceChildren(image(song?.image, 56));
    parts.title.replaceChildren(song ? pageLink(song.title, song.album?.browseId) : "Not playing");
    parts.title.title = song?.title || "";
    parts.artist.replaceChildren(...(song ? artistLinks(song).filter(Boolean) : []));
  }
  document.getElementById("player-bar").classList.toggle("empty", !song);
  setButton(parts.like, player.liked ? "heart-filled" : "heart", player.liked ? "Remove like" : "Like", player.liked);
  setButton(parts.shuffle, "shuffle", player.shuffle ? "Shuffle: on" : "Shuffle: off", player.shuffle);
  setButton(parts.play, player.playing ? "pause" : "play", player.playing ? "Pause" : "Play");
  setButton(parts.repeat, player.repeat === "one" ? "repeat-one" : "repeat", `Repeat: ${player.repeat}`, player.repeat !== "off");
  const silent = player.muted || player.volume === 0;
  setButton(parts.mute, silent ? "mute" : "volume", player.muted ? "Unmute" : "Mute");
  parts.volume.value = player.muted ? 0 : player.volume;
  fillSlider(parts.volume);
  drawTime();
}

function drawTime() {
  if (document.hidden) return;
  drawPosition();
  if (dragging) return;
  const total = Math.floor(player.duration);
  const now = Math.min(Math.floor(player.time), total || Infinity);
  if (Number(parts.seek.max) !== total) parts.seek.max = total;
  parts.seek.value = now;
  parts.seek.setAttribute("aria-valuetext", `${time(now)} of ${time(total)}`);
  parts.now.textContent = time(now);
  parts.total.textContent = time(total);
  fillSlider(parts.seek);
}

/// Space plays and pauses, unless it means something else where you are.
function pressSpace(event) {
  if (event.code !== "Space" || event.ctrlKey || event.altKey || event.metaKey) return;
  if (event.target.closest("button, textarea, select, [contenteditable], input:not([type=range])")) return;
  event.preventDefault(); // or the page scrolls
  if (!event.repeat) togglePlay();
}

/// Called once, by app.js.
export function startPlayer() {
  restore();
  buildBar();
  startNowPlaying();
  document.addEventListener("keydown", pressSpace);
  document.addEventListener("visibilitychange", changed);
  window.addEventListener("pagehide", savePosition);
  window.__TAURI__.event.listen("player", (event) => hear(event.payload));
  tellVolume();
  changed();
}
