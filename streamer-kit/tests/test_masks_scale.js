// Runs the page script of overlay/masks.html in a fake page of several sizes and checks the boxes scale with the canvas.
// node tests/test_masks_scale.js   (exit 0 = all good)
const fs = require("fs"), path = require("path"), vm = require("vm");
const html = fs.readFileSync(path.join(__dirname, "..", "overlay", "masks.html"), "utf8");
const script = html.split("<script>")[1].split("</script>")[0];

function run(w, h, query, change) {
  const made = [];
  const els = {};
  const mk = () => ({ style: {}, children: [], className: "", set innerHTML(v) { this._h = v; }, appendChild(c) { made.push(c); this.children.push(c); }, firstChild: {}, lastChild: {}, set textContent(v) { this._t = v; } });
  const doc = { getElementById: (id) => (els[id] = els[id] || mk()), createElement: () => mk() };
  const win = { innerWidth: w, innerHeight: h };
  const ctx = { window: win, document: doc, location: { search: query || "" }, console, URLSearchParams };
  vm.createContext(ctx);
  vm.runInContext(change ? change(script) : script, ctx);
  return { stage: (els.stage || {}).style || {}, boxes: made.map((m) => ({ x: parseFloat(m.style.left), y: parseFloat(m.style.top), w: parseFloat(m.style.width), h: parseFloat(m.style.height) })), fail: (els.fail || {}).style };
}

let bad = 0;
const ok = (c, msg) => { if (!c) { bad++; console.log("FAIL " + msg); } else console.log("ok   " + msg); };
const a = run(2560, 1440), b = run(3840, 2160), c = run(1920, 1080), d = run(2560, 1440, "?level=panic"), e = run(3840, 2160, "?level=panic");
ok(a.boxes.length === 8 && b.boxes.length === 8 && c.boxes.length === 8, "normal level: 8 boxes at 2560x1440, 3840x2160 and 1920x1080");
ok(d.boxes.length === 12 && e.boxes.length === 12, "panic level: 12 boxes at 1440p and 4K");
ok(a.boxes.every((x, i) => Math.abs(b.boxes[i].x - x.x * 1.5) < 0.01 && Math.abs(b.boxes[i].y - x.y * 1.5) < 0.01 && Math.abs(b.boxes[i].w - x.w * 1.5) < 0.01 && Math.abs(b.boxes[i].h - x.h * 1.5) < 0.01), "4K boxes are exactly 1.5x the 1440p boxes (x, y, width, height)");
ok(e.boxes.every((x, i) => Math.abs(x.x - d.boxes[i].x * 1.5) < 0.01), "panic boxes scale the same way");
ok(b.boxes.every((x) => x.x >= 0 && x.y >= 0 && x.x + x.w <= 3840.5 && x.y + x.h <= 2160.5), "no 4K box leaves the picture");
ok(!(b.fail && b.fail.display === "flex"), "no fail-closed screen at 4K");
const odd = run(3000, 1688);
ok(odd.boxes.length === 8 && Math.abs(odd.boxes[0].w - a.boxes[0].w * 3000 / 2560) < 0.01, "an unknown size scales from the width");
// edit mode draws the 2560x1440 picture and shrinks it into any browser window
const ed = run(1920, 960, "?edit=1");
ok(ed.boxes.length === 12 && ed.boxes[0].w === d.boxes[0].w, "edit mode shows every box in the list's own numbers");
ok(ed.stage.transform === "scale(" + Math.min(1920 / 2560, 960 / 1440) + ")", "edit mode fits the browser window");
const list = script.replace(/\/\*[\s\S]*?\*\//, "");
ok((list.match(/"2560x1440": \[/g) || []).length === 12 && !/"(1280x720|1920x1080|3840x2160)": \[\d/.test(list), "one row per box");
// a row of its own for one size wins over the scaled row
const own = run(3840, 2160, "", (s) => s.replace('"2560x1440": [0, 920, 747, 520]', '"2560x1440": [0, 920, 747, 520], "3840x2160": [1, 2, 3, 4]'));
ok(own.boxes[0].x === 1 && own.boxes[0].h === 4, "a per-size row overrides the scaled one");
process.exit(bad ? 1 : 0);
