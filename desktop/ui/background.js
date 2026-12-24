// The soft, slowly turning colours behind the whole window, made from the song's cover.

import { el } from "./dom.js";
import { onChange, player } from "./player.js";
import { onSetting, settings } from "./settings.js";

const FADE = 1400; // milliseconds, the same as in style.css

let shown = null; // the address of the cover that is on screen

export function startBackground() {
  onChange(draw);
  onSetting(draw);
  draw();
}

function draw() {
  const cover = settings.background === "artwork" ? player.current?.image ?? null : null;
  if (cover === shown) return;
  shown = cover;
  const box = document.getElementById("background");
  if (!cover) return replace(box, null);
  const picture = new Image();
  picture.onload = () => { if (shown === cover) replace(box, melt(picture)); };
  // The colours are all that counts, so a small picture is enough.
  picture.src = cover.replace(/=w\d+-h\d+/, "=w120-h120").replace(/=s\d+/, "=s120");
}

/// The new colours fade in over the old ones, which then go.
function replace(box, art) {
  const old = [...box.children];
  if (art) box.append(art);
  else for (const layer of old) layer.classList.add("leaving");
  setTimeout(() => { for (const layer of old) layer.remove(); }, FADE);
}

/// Shrinks the picture to a few dots and enlarges it again in steps. That blurs it once,
/// where a CSS blur would cost work for every frame.
function melt(picture) {
  let from = picture;
  for (const size of [6, 12, 24, 48, 96, 192]) {
    const step = el("canvas", { width: size, height: size });
    const pen = step.getContext("2d");
    pen.imageSmoothingQuality = "high";
    pen.drawImage(from, 0, 0, size, size);
    from = step;
  }
  // Lighter, or a dark cover would leave the window almost black.
  const pen = from.getContext("2d");
  pen.globalCompositeOperation = "screen";
  pen.drawImage(from, 0, 0);
  const second = el("canvas", { width: 192, height: 192 });
  second.getContext("2d").drawImage(from, 0, 0);
  return el("div", { class: "art" }, from, second);
}
