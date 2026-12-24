// Small helpers every other file uses to build the page.
// Text always goes in as text, never as HTML, so a song title can't inject code.

/// Makes an element: el("button", { class: "round", onclick: play }, "Play").
/// Children can be text, elements or lists of them; null and false are skipped.
export function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [name, value] of Object.entries(props || {})) {
    if (value == null || value === false) continue;
    if (name === "text") node.textContent = value;
    else if (name.startsWith("on")) node.addEventListener(name.slice(2), value);
    else node.setAttribute(name, value === true ? "" : value);
  }
  node.append(...children.flat().filter((child) => child != null && child !== false));
  return node;
}

// The drawings, on a 24 by 24 grid. "fill" ones are solid shapes, the rest are lines.
const FILLED = {
  play: "M7 4.5v15a.8.8 0 0 0 1.2.7l12-7.5a.8.8 0 0 0 0-1.4l-12-7.5A.8.8 0 0 0 7 4.5z",
  pause: "M7 4h3a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1zM14 4h3a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1h-3a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1z",
  next: "M4 5.8v12.4a.7.7 0 0 0 1.1.6L13 13v5.2a.7.7 0 0 0 1.1.6l8-6.2a.7.7 0 0 0 0-1.2l-8-6.2a.7.7 0 0 0-1.1.6V11L5.1 5.2A.7.7 0 0 0 4 5.8z",
  previous: "M20 5.8v12.4a.7.7 0 0 1-1.1.6L11 13v5.2a.7.7 0 0 1-1.1.6l-8-6.2a.7.7 0 0 1 0-1.2l8-6.2a.7.7 0 0 1 1.1.6V11l7.9-5.8A.7.7 0 0 1 20 5.8z",
  "heart-filled": "M12 20.5S3.5 15.5 3.5 9.3A4.7 4.7 0 0 1 12 6.5a4.7 4.7 0 0 1 8.5 2.8c0 6.2-8.5 11.2-8.5 11.2z",
  more: "M5 10.3a1.7 1.7 0 1 0 0 3.4 1.7 1.7 0 0 0 0-3.4zM12 10.3a1.7 1.7 0 1 0 0 3.4 1.7 1.7 0 0 0 0-3.4zM19 10.3a1.7 1.7 0 1 0 0 3.4 1.7 1.7 0 0 0 0-3.4z",
};
const LINES = {
  shuffle: "M3 7h3.5c5 0 6 10 11 10H21M3 17h3.5c1.7 0 2.9-1.2 3.9-2.7M13.5 9.5C14.5 8 15.7 7 17.5 7H21M18.5 4.5 21 7l-2.5 2.5M18.5 14.5 21 17l-2.5 2.5",
  repeat: "M4 11V9.5A3.5 3.5 0 0 1 7.5 6H20M17.5 3.5 20 6l-2.5 2.5M20 13v1.5a3.5 3.5 0 0 1-3.5 3.5H4M6.5 20.5 4 18l2.5-2.5",
  "repeat-one": "M4 11V9.5A3.5 3.5 0 0 1 7.5 6H20M17.5 3.5 20 6l-2.5 2.5M20 13v1.5a3.5 3.5 0 0 1-3.5 3.5H4M6.5 20.5 4 18l2.5-2.5M10.8 10.5l1.5-1v5",
  heart: "M12 20.5S3.5 15.5 3.5 9.3A4.7 4.7 0 0 1 12 6.5a4.7 4.7 0 0 1 8.5 2.8c0 6.2-8.5 11.2-8.5 11.2z",
  queue: "M8.5 6H21M8.5 12H21M8.5 18H21M3.5 6h.6M3.5 12h.6M3.5 18h.6",
  lyrics: "M5 4.5h14a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-7l-4.5 3.5v-3.5H5a2 2 0 0 1-2-2v-9a2 2 0 0 1 2-2zM7.5 9h9M7.5 13h6",
  volume: "M4 9.5v5h3.5l4.5 4v-13l-4.5 4zM15.5 9a4.2 4.2 0 0 1 0 6M18 6.5a7.8 7.8 0 0 1 0 11",
  mute: "M4 9.5v5h3.5l4.5 4v-13l-4.5 4zM16 9.5l5 5M21 9.5l-5 5",
  close: "M6 6l12 12M18 6 6 18",
  down: "M5.5 9l6.5 6.5L18.5 9",
  search: "M10.5 4a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13zM15.3 15.3 20.5 20.5",
  home: "M3.5 11.5 12 4l8.5 7.5M5.5 10v9.5h4.5v-5.5h4v5.5h4.5V10",
  explore: "M4 4h6.5v6.5H4zM13.5 4H20v6.5h-6.5zM4 13.5h6.5V20H4zM13.5 13.5H20V20h-6.5z",
  charts: "M4 4v16h16M7.5 14.5l4-4.5 3 3 5-6.5",
  new: "M11 4l1.8 5.2L18 11l-5.2 1.8L11 18l-1.8-5.2L4 11l5.2-1.8zM18.5 15.5v5M16 18h5",
  moods: "M12 3.5a8.5 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17zM8.5 14.5c1.8 2.3 5.2 2.3 7 0M9 9.5v.6M15 9.5v.6",
  playlists: "M3.5 6h11M3.5 11h11M3.5 16h6M18 17.5V7l3 1.5M18 17.5a2.3 2.3 0 1 1-4.6 0 2.3 2.3 0 0 1 4.6 0z",
  songs: "M10 17.5V5.5l9-2v11.5M10 17.5a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM19 15a3 3 0 1 1-6 0 3 3 0 0 1 6 0z",
  albums: "M5 9h14v11H5zM7 6h10M9 3.5h6",
  artists: "M12 4a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM4.5 20c.6-3.7 3.6-5.5 7.5-5.5s6.9 1.8 7.5 5.5",
  history: "M4 5v4.5h4.5M4.3 9.5A8.2 8.2 0 1 1 3.8 13M12 8v4.5l3 2",
  liked: "M7.5 10.5v9H4v-9zM7.5 10.5 11.5 3.5a2.2 2.2 0 0 1 2.2 2.6L13 9.5h5.2a2 2 0 0 1 2 2.4l-1.3 6a2 2 0 0 1-2 1.6H7.5",
  settings: "M10.2 5.6L10.5 3.2L13.5 3.2L13.8 5.6L15.3 6.3L17.1 4.7L19.3 6.9L17.7 8.7L18.4 10.2L20.8 10.5L20.8 13.5L18.4 13.8L17.7 15.3L19.3 17.1L17.1 19.3L15.3 17.7L13.8 18.4L13.5 20.8L10.5 20.8L10.2 18.4L8.7 17.7L6.9 19.3L4.7 17.1L6.3 15.3L5.6 13.8L3.2 13.5L3.2 10.5L5.6 10.2L6.3 8.7L4.7 6.9L6.9 4.7L8.7 6.3zM12 9.2a2.8 2.8 0 1 0 0 5.6 2.8 2.8 0 0 0 0-5.6z",
  back: "M14.5 5 8 12l6.5 7",
  forward: "M9.5 5 16 12l-6.5 7",
};

/// One of the drawings above. It takes the text colour and is hidden from screen
/// readers: the button around it carries the label.
export function icon(name) {
  const space = "http://www.w3.org/2000/svg";
  const svg = document.createElementNS(space, "svg");
  svg.setAttribute("viewBox", "0 0 24 24");
  svg.setAttribute("class", name in FILLED ? "icon filled" : "icon");
  svg.setAttribute("aria-hidden", "true");
  const path = document.createElementNS(space, "path");
  path.setAttribute("d", FILLED[name] || LINES[name]);
  svg.append(path);
  return svg;
}

/// A picture that loads when it comes near the screen. Google's image servers send any
/// size that the address asks for, so small rows don't download large covers.
export function image(url, size) {
  const picture = el("img", { alt: "", loading: "lazy", decoding: "async", draggable: "false" });
  if (url) {
    // Twice the size, for screens with fine pixels.
    const pixels = Math.round(size * 2);
    picture.src = url
      .replace(/=w\d+-h\d+/, `=w${pixels}-h${pixels}`)
      .replace(/=s\d+/, `=s${pixels}`);
    // A missing picture shows the plain grey box instead of a "broken image" sign.
    picture.addEventListener("error", () => picture.removeAttribute("src"));
  }
  return picture;
}

/// 201 becomes "3:21", 3725 becomes "1:02:05".
export function time(seconds) {
  const total = Math.max(0, Math.floor(seconds || 0));
  const two = (number) => String(number).padStart(2, "0");
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor(total / 60) % 60;
  return hours ? `${hours}:${two(minutes)}:${two(total % 60)}` : `${minutes}:${two(total % 60)}`;
}

let toastTimer;

/// A short message at the bottom of the window.
export function toast(message) {
  const box = document.getElementById("toast");
  box.textContent = message;
  box.classList.add("shown");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => box.classList.remove("shown"), 3500);
}

/// Opens a small menu at a point of the window. Each entry is [text, function].
export function showMenu(x, y, entries) {
  document.querySelector(".menu")?.remove();
  const before = document.activeElement;
  const close = () => {
    menu.remove();
    document.removeEventListener("pointerdown", closeOutside, true);
    window.removeEventListener("blur", close);
  };
  const closeOutside = (event) => { if (!menu.contains(event.target)) close(); };
  const menu = el("div", { class: "menu", role: "menu" }, entries.map(([text, action]) =>
    el("button", { role: "menuitem", text, onclick: () => { close(); action(); } })));

  menu.addEventListener("keydown", (event) => {
    const buttons = [...menu.children];
    const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
    if (step) {
      const now = buttons.indexOf(document.activeElement);
      buttons[(now + step + buttons.length) % buttons.length].focus();
    } else if (event.key === "Escape" || event.key === "Tab") {
      close();
      before?.focus();
    } else {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
  });
  document.addEventListener("pointerdown", closeOutside, true);
  window.addEventListener("blur", close);

  document.body.append(menu);
  // Near an edge the menu moves back inside the window.
  menu.style.left = `${Math.max(8, Math.min(x, innerWidth - menu.offsetWidth - 8))}px`;
  menu.style.top = `${Math.max(8, Math.min(y, innerHeight - menu.offsetHeight - 8))}px`;
  menu.firstChild.focus();
}

/// Asks the Rust side to do something. The caller deals with errors itself.
export function ask(command, args) {
  return window.__TAURI__.core.invoke(command, args);
}

/// The same, but errors also appear as a toast. They are still passed on, so the caller
/// knows it failed.
export async function call(command, args) {
  try {
    return await ask(command, args);
  } catch (error) {
    toast(String(error));
    throw error;
  }
}
