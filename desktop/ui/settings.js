// Your choices, and the page where you change them. style.css and player.css do the rest:
// most settings only set a colour or an attribute on the page.

import { call, el, toast } from "./dom.js";

const DEFAULTS = {
  accent: "#ff457a",
  background: "artwork", // "artwork", "accent" or "black"
  motion: true,
  panels: "frosted", // or "solid"
  cards: "medium", // "small", "medium" or "large"
  lyricsSize: "medium", // the same three
  lyricsAlign: "left", // or "center"
  lyricsWords: true,
  keepPlaying: true,
  rememberQueue: true,
};

const ACCENTS = [
  ["Pink", "#ff457a"], ["Red", "#ff453a"], ["Orange", "#ff9f0a"], ["Yellow", "#ffd60a"], ["Green", "#30d158"],
  ["Teal", "#40c8e0"], ["Blue", "#0a84ff"], ["Indigo", "#6e6cf5"], ["Purple", "#bf5af2"], ["Graphite", "#98989d"],
];

function saved() {
  try { return JSON.parse(localStorage.getItem("settings")) || {}; } catch { return {}; } // damaged: use the defaults
}

/// What you chose. Other files may read this, but only change() writes it.
export const settings = { ...DEFAULTS, ...saved() };

const watchers = [];

/// Runs `fn` whenever a setting changes.
export function onSetting(fn) { watchers.push(fn); }

function change(name, value) {
  settings[name] = value;
  localStorage.setItem("settings", JSON.stringify(settings));
  apply();
  for (const fn of watchers) fn(name);
}

/// Dark text on a bright accent colour, white on the others.
export function textOn(colour) {
  const [red, green, blue] = [1, 3, 5].map((at) => parseInt(colour.slice(at, at + 2), 16));
  return red * 0.299 + green * 0.587 + blue * 0.114 > 165 ? "#111" : "#fff";
}

function apply() {
  const page = document.documentElement;
  page.style.setProperty("--accent", settings.accent);
  page.style.setProperty("--on-accent", textOn(settings.accent));
  for (const name of ["background", "motion", "panels", "cards", "lyricsSize", "lyricsAlign", "lyricsWords"]) {
    page.dataset[name] = settings[name];
  }
}
apply();
document.documentElement.dataset.system = navigator.userAgent.includes("Linux") ? "linux" : "other";

// ---- The page ----

/// A line of the page: a name, what it does, and the control.
function line(title, about, control) {
  return el("div", { class: "setting" },
    el("div", { class: "setting-text" }, el("div", { class: "setting-title", text: title }), el("p", { class: "about", text: about })),
    control);
}

const group = (title, ...lines) => el("section", { class: "settings-group" }, el("h2", { text: title }), lines);

function toggle(name, title, about) {
  return line(title, about, el("input", {
    type: "checkbox", class: "switch", role: "switch", "aria-label": title, checked: settings[name],
    onchange: (event) => change(name, event.target.checked),
  }));
}

/// A few options next to each other, of which one is chosen.
function choice(name, title, about, options) {
  return line(title, about, el("div", { class: "choice", role: "radiogroup", "aria-label": title },
    Object.entries(options).map(([value, text]) => el("label", {},
      el("input", { type: "radio", name, value, checked: settings[name] === value, onchange: () => change(name, value) }),
      el("span", { text })))));
}

function accentPicker() {
  const custom = el("input", { type: "color", class: "custom-colour", title: "Any colour", "aria-label": "Any colour", value: settings.accent });
  const dots = ACCENTS.map(([name, colour]) => el("input", {
    type: "radio", name: "accent", class: "dot", title: name, "aria-label": name, value: colour,
    checked: settings.accent === colour, onchange: () => { change("accent", colour); custom.value = colour; },
  }));
  for (const dot of dots) dot.style.setProperty("--dot", dot.value);
  custom.addEventListener("input", () => {
    for (const dot of dots) dot.checked = dot.value === custom.value;
    change("accent", custom.value);
  });
  return line("Accent colour", "The colour of buttons and of what's playing. The last one lets you pick any colour.",
    el("div", { class: "dots", role: "radiogroup", "aria-label": "Accent colour" }, dots, custom));
}

const SIZES = { small: "Small", medium: "Medium", large: "Large" };
const REPOSITORY = "https://github.com/SoggySun/encore";
const KEYS = [
  ["Play or pause", "Space"], ["Search", "Ctrl + F or /"], ["Back and forward", "Alt + ← or →"], ["Settings", "Ctrl + ,"],
  ["Move a song in the queue", "Alt + ↑ or ↓"], ["Close Now Playing or the queue", "Esc"],
];

/// `account` is { name, image }, or null when signed out.
export function settingsPage(account) {
  const version = el("span", { class: "about" });
  window.__TAURI__.app.getVersion().then((number) => { version.textContent = `Version ${number}, an early version`; }, () => {});
  return el("div", { class: "settings" },
    el("h1", { text: "Settings" }),
    group("Appearance",
      accentPicker(),
      choice("background", "Background", "Colours from the song's cover, from the accent colour, or plain black.",
        { artwork: "Cover", accent: "Accent", black: "Black" }),
      toggle("motion", "Moving background", "The colours turn slowly. Off uses a little less power."),
      choice("panels", "Panels", "Frosted shows what's behind. Solid scrolls more smoothly on older computers.",
        { frosted: "Frosted", solid: "Solid" }),
      choice("cards", "Cover size", "The size of albums and playlists on Home and other pages.", SIZES)),
    group("Lyrics",
      choice("lyricsSize", "Text size", "In Now Playing.", SIZES),
      choice("lyricsAlign", "Alignment", "Where each line starts.", { left: "Left", center: "Centre" }),
      toggle("lyricsWords", "Word by word", "Fills each word as it's sung. Off lights up the whole line.")),
    group("Playback",
      toggle("keepPlaying", "Keep playing", "Adds similar songs when the queue runs out."),
      toggle("rememberQueue", "Remember the queue", "Opens with the songs you had last time.")),
    group("Account",
      line(account ? account.name : "Not signed in",
        account ? "Your library, likes and history come from this account." : "Sign in to see your library and like songs.",
        el("button", { class: account ? "pill" : "pill main", text: account ? "Sign out" : "Sign in", onclick: () => call(account ? "sign_out" : "sign_in") }))),
    group("Keyboard", KEYS.map(([title, keys]) => el("div", { class: "setting" }, el("div", { class: "setting-title", text: title }), el("kbd", { text: keys })))),
    group("About",
      el("div", { class: "setting" },
        el("div", { class: "setting-text about-encore" }, el("img", { src: "logo.png", alt: "" }), el("div", {}, el("div", { class: "setting-title", text: "Encore" }), version)),
        el("button", { class: "pill", text: "Copy GitHub link", onclick: () => navigator.clipboard.writeText(REPOSITORY).then(() => toast("Link copied"), () => toast(REPOSITORY)) })),
      el("p", { class: "about", text: "Unofficial, and not affiliated with Google or YouTube." })));
}
