// SPDX-License-Identifier: GPL-3.0-only. Wuber Streamer Kit: where the privacy boxes go on the stream.
// Used by masks.html (the page OBS shows) and by the tests. No network, no storage: it only does sums.
(function (root) {
  "use strict";
  var BASE_W = 2560, BASE_H = 1440;
  // Wuber's login cover marker (Wuber: Settings, This window, "Streaming: login cover marker") is a 32 x 16 pixel block in the game's
  // top-left corner. A box always covers that corner, a little bigger: MARK in the pixels of your screenshot, MARK_GUESS (in the
  // 2560x1440 starting-guess pixels) before you save your own boxes, big enough for any game window 860 pixels wide or more.
  var MARK = [48, 24], MARK_GUESS = [96, 48];

  /* THE BUILT-IN LIST, in the pixels of a 2560x1440 game picture.
     "always" boxes are STARTING GUESSES, shown only until you save your own with Draw my masks. Never go live with them.
     "panic" boxes are the extra ones of the HIDE CHAT key (the source "Privacy masks - PANIC"); they stay after you save your own. */
  var BUILTIN = [
    { name: "chat",                       level: "always", box: [0, 920, 747, 520] },
    { name: "whispers",                   level: "always", box: [0, 627, 693, 280] },
    { name: "battlenet toast",            level: "always", box: [0, 787, 453, 133] },
    { name: "wuber list",                 level: "always", box: [1867, 240, 693, 720] },
    { name: "wuber chat lines",           level: "always", box: [1867, 960, 693, 267] },
    { name: "trade window names",         level: "always", box: [53, 147, 507, 173] },
    { name: "friends list",               level: "always", box: [2000, 80, 560, 147] },
    { name: "mail",                       level: "always", box: [133, 333, 853, 560] },
    { name: "party frames",               level: "panic",  box: [27, 80, 373, 440] },
    { name: "target frame",               level: "panic",  box: [413, 53, 427, 147] },
    { name: "guild and community window", level: "panic",  box: [853, 200, 1013, 933] },
    { name: "whole chat corner (panic)",  level: "panic",  box: [0, 693, 1040, 747] }
  ];

  function num(n) { return typeof n === "number" && isFinite(n); }

  // Where the game picture sits on a page of pw x ph: OBS fits the game inside the canvas, centred, keeping its shape.
  function gameRect(pw, ph, gw, gh) {
    var s = Math.min(pw / gw, ph / gh);
    return { x: (pw - gw * s) / 2, y: (ph - gh * s) / 2, w: gw * s, h: gh * s, s: s };
  }

  // The saved file (masks-config.js) as { game: [w, h], boxes: [{name, x, y, w, h}] } in the pixels of the screenshot.
  // Anything wrong throws: the page then hides the whole picture instead of showing a half-right set of boxes.
  function readConfig(raw) {
    if (!raw || typeof raw !== "object") { throw new Error("masks-config.js is damaged"); }
    var g = raw.game, list = raw.boxes;
    if (!g || g.length !== 2 || !num(g[0]) || !num(g[1]) || g[0] < 1 || g[1] < 1) { throw new Error("masks-config.js has no picture size"); }
    if (!list || !list.length) { throw new Error("masks-config.js has no boxes"); }
    var boxes = list.map(function (b) {
      if (!b || !num(b.x) || !num(b.y) || !num(b.w) || !num(b.h) || b.w <= 0 || b.h <= 0) { throw new Error("masks-config.js has a box without numbers"); }
      return { name: String(b.name || "mask"), x: b.x, y: b.y, w: b.w, h: b.h };
    });
    return { game: [g[0], g[1]], boxes: boxes };
  }

  // Every box to draw on a page of pw x ph, in page pixels, rounded OUTWARD so a mask is never smaller than drawn.
  // cfg: a config from readConfig, or null (no saved file: the built-in guesses). level: "normal" or "panic".
  function place(pw, ph, cfg, level) {
    if (!(pw > 0 && ph > 0)) { throw new Error("the page has no size"); }
    var g = cfg ? cfg.game : [BASE_W, BASE_H];
    var r = gameRect(pw, ph, g[0], g[1]);
    var out = [];
    function put(name, x, y, w, h, kx, ky) {
      var l = Math.max(0, Math.floor(r.x + x * kx + 1e-6)), t = Math.max(0, Math.floor(r.y + y * ky + 1e-6));
      var rt = Math.min(pw, Math.ceil(r.x + (x + w) * kx - 1e-6)), bt = Math.min(ph, Math.ceil(r.y + (y + h) * ky - 1e-6));
      if (rt > l && bt > t) { out.push({ name: name, x: l, y: t, w: rt - l, h: bt - t }); }
    }
    if (cfg) { cfg.boxes.forEach(function (b) { put(b.name, b.x, b.y, b.w, b.h, r.s, r.s); }); }
    BUILTIN.forEach(function (b) {
      if (b.level === "panic" ? level === "panic" : !cfg) { put(b.name, b.box[0], b.box[1], b.box[2], b.box[3], r.w / BASE_W, r.h / BASE_H); }
    });
    // last: the corner with Wuber's login cover marker, always covered
    if (cfg) { put("", 0, 0, MARK[0], MARK[1], r.s, r.s); } else { put("", 0, 0, MARK_GUESS[0], MARK_GUESS[1], r.w / BASE_W, r.h / BASE_H); }
    return out;
  }

  var api = { BASE_W: BASE_W, BASE_H: BASE_H, MARK: MARK, MARK_GUESS: MARK_GUESS, BUILTIN: BUILTIN, gameRect: gameRect, readConfig: readConfig, place: place };
  if (typeof module !== "undefined" && module.exports) { module.exports = api; } else { root.WuberMasks = api; }
})(typeof window !== "undefined" ? window : this);
