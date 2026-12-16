// The box editor of overlay/masks.html: coordinate maths, the saved masks-config.js, and "the picture never leaves".
// node tests/test_masks_editor.js   (exit 0 = all good)
const fs = require("fs"), path = require("path"), vm = require("vm");
const dir = path.join(__dirname, "..", "overlay");
const E = require(path.join(dir, "masks-editor.js"));
const html = fs.readFileSync(path.join(dir, "masks.html"), "utf8");
const code = fs.readFileSync(path.join(dir, "masks-editor.js"), "utf8");
const page = html.split("<script>")[1].split("</script>")[0];

let bad = 0;
const ok = (c, msg) => { if (!c) { bad++; console.log("FAIL " + msg); } else console.log("ok   " + msg); };
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// what OBS draws for a game window of w x h when masks-config.js holds this text
function obs(w, h, text, level) {
  const made = [], els = {};
  const mk = () => ({ style: {}, className: "", appendChild(c) { made.push(c); }, firstChild: {}, lastChild: {} });
  const doc = { getElementById: (id) => (els[id] = els[id] || mk()), createElement: () => mk() };
  const ctx = { window: { innerWidth: w, innerHeight: h }, document: doc, location: { search: level || "" }, console: { error() {} }, URLSearchParams };
  vm.createContext(ctx);
  if (text !== null) { vm.runInContext(text, ctx); ctx.window.WUBER_CONFIG_LOADED = true; }
  vm.runInContext(page, ctx);
  return { boxes: made.map((m) => [m.style.left, m.style.top, m.style.width, m.style.height].map(parseFloat)), fail: !!(els.fail && els.fail.style.display === "flex") };
}

// any picture size -> the right box on the 2560x1440 base and in the row of that size
for (const [W, H] of [[3840, 2160], [2560, 1440], [1920, 1080], [2688, 2160], [3440, 1440], [1366, 768]]) {
  const b = { name: "Chat", x: Math.round(W / 4), y: Math.round(H / 2), w: Math.round(W / 4), h: Math.round(H / 4) };
  const rows = E.toRows(b, W, H), base = rows["2560x1440"];
  ok(Math.abs(base[0] - 640) <= 1 && Math.abs(base[1] - 720) <= 1 && Math.abs(base[2] - 640) <= 2 && Math.abs(base[3] - 360) <= 2, W + "x" + H + ": the 2560x1440 row");
  ok(base[0] <= b.x * 2560 / W + 1e-6 && base[0] + base[2] >= (b.x + b.w) * 2560 / W - 1e-6, W + "x" + H + ": rounding never shrinks a box");
  if (W !== 2560) { ok(same(rows[W + "x" + H], [b.x, b.y, b.w, b.h]), W + "x" + H + ": its own row is exactly what was drawn"); }
  else { ok(Object.keys(rows).length === 1, "2560x1440 needs only the one row"); }
  const got = obs(W, H, E.configText([b], W, H));
  ok(!got.fail && same(got.boxes[0], [b.x, b.y, b.w, b.h]), W + "x" + H + ": the saved file draws the box where it was drawn");
  ok(same(E.fromRows(Object.assign({ name: "Chat" }, rows), W, H), b), W + "x" + H + ": the editor reads it back");
}

const four = E.configText([{ name: "Chat", x: 0, y: 1500, w: 900, h: 660 }], 3840, 2160);
const at1080 = obs(1920, 1080, four);
ok(same(at1080.boxes[0], [0, 750, 450, 330]), "a 4K screenshot also works on a 1080p window");
ok(obs(3840, 2160, four).boxes.length === 1, "saved boxes replace the built-in always boxes");
ok(obs(3840, 2160, four, "?level=panic").boxes.length === 5, "the built-in panic boxes stay at panic level");
ok(obs(2560, 1440, null).boxes.length === 8, "no saved file: the built-in list");
ok(obs(2560, 1440, "// cut off").fail, "a damaged saved file hides the whole screen");
ok(obs(2560, 1440, "window.WUBER_MASKS = [];").fail, "an empty saved file hides the whole screen");
ok(obs(2560, 1440, 'window.WUBER_MASKS = [{"name":"x","level":"always","2560x1440":[0,0,null,"a"]}];').fail, "bad numbers hide the whole screen");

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

// never uploads: no way to send anything in the page or the editor, and the browser is told to refuse connections
const banned = /\bfetch\s*\(|XMLHttpRequest|sendBeacon|WebSocket|EventSource|RTCPeerConnection|FormData|FileReader|localStorage|sessionStorage|indexedDB|<form|https?:\/\//i;
ok(!banned.test(code), "the editor has no fetch, XHR, socket, form, storage or web address");
ok(!banned.test(html.replace(/<!--[\s\S]*?-->/g, "")), "nor has the page");
ok(html.includes("connect-src 'none'; form-action 'none'"), "the page forbids connections and form posts");
process.exit(bad ? 1 : 0);
