// The box editor (overlay/masks-editor.js), the page OBS shows (overlay/masks.html) and "the picture never leaves the PC".
// node advanced/tests/test_masks_editor.js   (exit 0 = all good)
const fs = require("fs"), path = require("path"), vm = require("vm");
const kit = path.join(__dirname, "..", "..");
const dir = path.join(kit, "overlay");
const E = require(path.join(dir, "masks-editor.js"));
const M = require(path.join(dir, "masks-core.js"));
const read = (...p) => fs.readFileSync(path.join(kit, ...p), "utf8");
const html = read("overlay", "masks.html"), code = read("overlay", "masks-editor.js"), core = read("overlay", "masks-core.js");
const page = html.split("<script>")[1].split("</script>")[0];

let bad = 0;
const ok = (c, msg) => { if (!c) { bad++; console.log("FAIL " + msg); } else console.log("ok   " + msg); };
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// what OBS draws on a canvas of w x h when masks-config.js holds this text (null = no such file)
function obs(w, h, text, search) {
  const made = [], els = {}, loads = [];
  const mk = (tag) => ({ tag, style: {}, className: "", textContent: "",
    appendChild(c) { c.parentNode = this; if (this === els.stage) { made.push(c); } return c; }, removeChild() {},
    set innerHTML(v) { if (this === els.stage) { made.length = 0; } } });
  const head = mk("head");
  head.appendChild = (c) => { c.parentNode = head; loads.push(c); return c; };
  const doc = { getElementById: (id) => (els[id] = els[id] || mk("div")), createElement: (t) => mk(t), head };
  const win = { innerWidth: w, innerHeight: h, addEventListener() {}, WuberMasks: M };
  const ctx = { window: win, document: doc, location: { search: search || "" }, console: { error() {} }, setInterval() {}, JSON };
  vm.createContext(ctx);
  vm.runInContext(page, ctx);
  const deliver = (t) => { const s = loads.shift(); if (t === null) { s.onerror(); } else { try { vm.runInContext(t, ctx); } catch (e) { /* a cut-off file */ } s.onload(); } };
  deliver(text);
  const out = () => ({ boxes: made.map((m) => [m.style.left, m.style.top, m.style.width, m.style.height].map(parseFloat)),
    fail: els.fail.style.display === "flex", shown: els.fail.style.display === "none", todo: (els.todo || { style: {} }).style.display === "block" });
  return out();
}

// any picture size: what is saved is exactly what was drawn, and OBS draws it on the game picture
for (const [W, H] of [[3840, 2160], [2560, 1440], [1920, 1080], [2688, 2160], [3440, 1440], [1366, 768]]) {
  const b = { name: "Chat", x: Math.round(W / 4), y: Math.round(H / 2), w: Math.round(W / 4), h: Math.round(H / 4) };
  const cfg = E.configObject([b], W, H);
  ok(same(cfg, { game: [W, H], boxes: [b] }), W + "x" + H + ": saved as the picture size and the box in its pixels");
  const got = obs(W, H, E.configText(cfg));
  ok(got.shown && !got.fail && !got.todo && same(got.boxes[0], [b.x, b.y, b.w, b.h]), W + "x" + H + ": a canvas of the same size draws the box where it was drawn");
  ok(same(E.fromConfig(cfg, W, H), [b]), W + "x" + H + ": the editor reads it back");
  const r = M.gameRect(3840, 2160, W, H), on4k = obs(3840, 2160, E.configText(cfg)).boxes[0];
  ok(on4k[0] <= r.x + b.x * r.s + 1e-6 && on4k[0] + on4k[2] >= r.x + (b.x + b.w) * r.s - 1e-6, W + "x" + H + ": on a 4K canvas the box sits on the game picture, never smaller");
}
ok(same(E.fromConfig({ game: [3840, 2160], boxes: [{ name: "Chat", x: 0, y: 1500, w: 900, h: 660 }] }, 1920, 1080), [{ name: "Chat", x: 0, y: 750, w: 450, h: 330 }]), "boxes saved on a 4K picture come back on a 1080p picture");
ok(same(E.fromConfig(null, 1920, 1080), []), "no saved boxes: an empty picture");

const four = E.configText(E.configObject([{ name: "Chat", x: 0, y: 1500, w: 900, h: 660 }], 3840, 2160));
ok(same(obs(1920, 1080, four).boxes[0], [0, 750, 450, 330]), "a 4K screenshot also works on a 1080p canvas");
ok(obs(3840, 2160, four).boxes.length === 2, "saved boxes replace the built-in guesses (plus the marker corner)");
ok(obs(3840, 2160, four, "?level=panic").boxes.length === 6, "the built-in panic boxes stay at panic level");
const none = obs(2560, 1440, null);
ok(none.boxes.length === 9 && none.todo && none.shown, "no saved file: the built-in guesses and the MASKS NOT DRAWN YET line");
ok(obs(2560, 1440, "// cut off").fail, "a damaged saved file hides the whole picture");
ok(obs(2560, 1440, "window.WUBER_MASKS = {\"game\":[2560,1440],\"boxes\":[").fail, "a half-written saved file hides the whole picture");
ok(obs(2560, 1440, "window.WUBER_MASKS = {\"game\":[2560,1440],\"boxes\":[]};").fail, "an empty saved file hides the whole picture");
ok(obs(2560, 1440, 'window.WUBER_MASKS = {"game":[2560,1440],"boxes":[{"name":"x","x":0,"y":0,"w":null,"h":"a"}]};').fail, "bad numbers hide the whole picture");
ok(/id="fail">/.test(html) && /#fail\s*\{[^}]*display:flex/.test(html), "the cover is on until the page has drawn its boxes (fail closed)");
ok(/setInterval\(look, EVERY\)/.test(page) && /masks-config\.js\?/.test(page), "the page looks at the saved file again by itself (no refresh click in OBS)");

// dragging
ok(same(E.rectFrom(500, 400, -50, 100, 1920, 1080), { x: 0, y: 100, w: 500, h: 300 }), "drawing backwards and off the picture");
const box = { name: "Chat", x: 100, y: 100, w: 200, h: 100 };
ok(same(E.dragBox(box, "move", 5000, -5000, 1920, 1080), { name: "Chat", x: 1720, y: 0, w: 200, h: 100 }), "a moved box stays inside");
ok(same(E.dragBox(box, "se", 50, 20, 1920, 1080), { name: "Chat", x: 100, y: 100, w: 250, h: 120 }), "a corner resizes");
ok(same(E.dragBox(box, "w", 300, 0, 1920, 1080), { name: "Chat", x: 300, y: 100, w: 100, h: 100 }), "a side pulled past the other one");

for (const [W, H] of [[3840, 2160], [2560, 1440], [1920, 1080], [2688, 2160]]) {
  const u = E.usualBoxes(W, H);
  ok(same(u.map((b) => b.name), ["Chat", "Whispers"]) && u[0].x === 0 && u[0].y + u[0].h === H && u[1].y + u[1].h === u[0].y && u.every((b) => b.w <= W && b.y >= 0), W + "x" + H + ": the usual boxes sit bottom-left");
}

// what is saved holds names and whole numbers only: never the picture
const payload = E.configObject([{ name: "Chat", x: 1.4, y: 2.6, w: 10.2, h: 5.5 }], 1920, 1080);
ok(same(Object.keys(payload), ["game", "boxes"]) && same(Object.keys(payload.boxes[0]), ["name", "x", "y", "w", "h"]) && payload.boxes.every((b) => [b.x, b.y, b.w, b.h].every(Number.isInteger)), "the saved list is names and whole numbers");
ok(payload.boxes[0].x === 1 && payload.boxes[0].x + payload.boxes[0].w >= 12, "saved rounding never shrinks a box");

// never uploads. The page OBS shows, the sums and the editor have no way to send anything at all;
// the Draw my masks page may talk to the helper on this PC (its own address) and to nothing else.
const banned = /\bfetch\s*\(|XMLHttpRequest|sendBeacon|WebSocket|EventSource|RTCPeerConnection|FormData|FileReader|localStorage|sessionStorage|indexedDB|<form|https?:\/\//i;
const bare = (s) => s.replace(/<!--[\s\S]*?-->/g, "");
ok(!banned.test(code), "the editor has no fetch, XHR, socket, form, storage or web address");
ok(!banned.test(core), "nor have the sums");
ok(!banned.test(bare(html)), "nor has the page OBS shows");
ok(html.includes("connect-src 'none'; form-action 'none'"), "the page OBS shows forbids connections and form posts");
const glue = read("setup", "draw-masks.js"), drawPage = read("setup", "draw-masks.html");
const outward = /XMLHttpRequest|sendBeacon|WebSocket|EventSource|RTCPeerConnection|FormData|FileReader|localStorage|sessionStorage|indexedDB|<form|https?:\/\/|\/\//i;
ok(!outward.test(glue.replace(/^\s*\/\/.*$/gm, "")) && !outward.test(bare(drawPage)), "Draw my masks has no socket, form, storage or web address");
const calls = glue.match(/fetch\(\s*"[^"]*"/g) || [];
ok(calls.length === 2 && calls.every((c) => /fetch\(\s*"\.\.\/api\/(masks|state)"/.test(c)) && !/fetch\(\s*[^"\s]/.test(glue), "it only talks to the helper's own address (../api/masks, ../api/state)");
ok(/body: JSON\.stringify\(cfg\)/.test(glue) && !/img|canvas|toDataURL|blob/i.test(glue), "what it sends is the list of boxes, never the picture");
process.exit(bad ? 1 : 0);
