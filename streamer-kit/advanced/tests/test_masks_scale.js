// Where the mask boxes land on the stream (overlay/masks-core.js): any canvas, any game window shape, no numbers typed.
// node advanced/tests/test_masks_scale.js   (exit 0 = all good)
const path = require("path");
const M = require(path.join(__dirname, "..", "..", "overlay", "masks-core.js"));

let bad = 0;
const ok = (c, msg) => { if (!c) { bad++; console.log("FAIL " + msg); } else console.log("ok   " + msg); };
const near = (a, b, d) => Math.abs(a - b) <= (d || 1);

// no saved file: the built-in guesses, scaled with the canvas
const a = M.place(2560, 1440, null, "normal"), b = M.place(3840, 2160, null, "normal"), c = M.place(1920, 1080, null, "normal");
ok(a.length === 9 && b.length === 9 && c.length === 9, "normal level: 8 built-in boxes and the marker corner at 1440p, 4K and 1080p");
ok(M.place(2560, 1440, null, "panic").length === 13 && M.place(3840, 2160, null, "panic").length === 13, "panic level: 12 boxes and the marker corner");
ok(a.every((x, i) => near(b[i].x, x.x * 1.5) && near(b[i].y, x.y * 1.5) && near(b[i].w, x.w * 1.5, 2) && near(b[i].h, x.h * 1.5, 2)), "4K boxes are 1.5x the 1440p boxes");
ok(b.every((x) => x.x >= 0 && x.y >= 0 && x.x + x.w <= 3840 && x.y + x.h <= 2160), "no 4K box leaves the picture");
ok(M.BUILTIN.length === 12 && M.BUILTIN.every((r) => r.box.length === 4 && (r.level === "always" || r.level === "panic")), "one row per built-in box");

// where the game picture sits: fitted inside the canvas, centred, as OBS does with the game capture
ok(JSON.stringify(M.gameRect(3840, 2160, 3840, 2160)) === JSON.stringify({ x: 0, y: 0, w: 3840, h: 2160, s: 1 }), "a 16:9 game fills a 16:9 canvas");
const narrow = M.gameRect(3840, 2160, 2688, 2160);
ok(narrow.x === 576 && narrow.y === 0 && narrow.w === 2688 && narrow.h === 2160, "a narrow game window sits in the middle with bars at the sides");
const wide = M.gameRect(1920, 1080, 3440, 1440);
ok(wide.x === 0 && near(wide.y, (1080 - 1440 * 1920 / 3440) / 2, 0.01) && near(wide.w, 1920, 0.01), "an ultrawide game sits in the middle with bars above and below");

// saved boxes: drawn on a screenshot of the game, placed on the game picture whatever the canvas is
const cfg = M.readConfig({ game: [2688, 2160], boxes: [{ name: "Chat", x: 0, y: 1512, w: 1210, h: 648 }, { name: "Edge", x: 2600, y: 0, w: 88, h: 100 }] });
const four = M.place(3840, 2160, cfg, "normal");
ok(four.length === 3 && four[0].x === 576 && four[0].y === 1512 && four[0].w === 1210 && four[0].h === 648, "narrow game on a 4K canvas: the box moves in with the picture, same size");
ok(four[1].x + four[1].w === 576 + 2688, "a box at the game's right edge ends at the picture's right edge");
const small = M.place(1920, 1080, cfg, "normal");
ok(small[0].x === 288 && small[0].y === 756 && small[0].w === 605 && small[0].h === 324, "the same file on a 1080p canvas: half the size, still on the chat");
ok(M.place(3840, 2160, cfg, "normal").length === 3, "saved boxes replace the built-in guesses (plus the marker corner)");
ok(M.place(3840, 2160, cfg, "panic").length === 7, "the built-in panic boxes stay at panic level");
const pan = M.place(3840, 2160, cfg, "panic")[2];
ok(pan.x >= 576 && pan.x + pan.w <= 576 + 2688, "panic boxes are placed on the game picture too");
// rounding never shrinks a box
for (const [pw, ph] of [[1920, 1080], [2560, 1440], [3840, 2160], [1366, 768], [3440, 1440]]) {
  const r = M.gameRect(pw, ph, 2688, 2160), got = M.place(pw, ph, cfg, "normal")[0];
  ok(got.x <= r.x + 0 * r.s + 1e-6 && got.x + got.w >= r.x + 1210 * r.s - 1e-6 && got.y <= r.y + 1512 * r.s + 1e-6 && got.y + got.h >= Math.min(ph, r.y + 2160 * r.s) - 1e-6, pw + "x" + ph + ": the drawn box is covered completely");
}

// the login cover marker (32 x 16 game pixels, top left of the game picture) is always covered, last, with room to spare
for (const [pw, ph] of [[1920, 1080], [2560, 1440], [3840, 2160], [1366, 768]]) {
  for (const [gw, gh] of [[2688, 2160], [3840, 2160], [1920, 1080], [1280, 720]]) {
    const saved = M.readConfig({ game: [gw, gh], boxes: [{ name: "Chat", x: 0, y: 100, w: 300, h: 200 }] });
    const r = M.gameRect(pw, ph, gw, gh);
    for (const [cf, lvl] of [[saved, "normal"], [saved, "panic"]]) {
      const list = M.place(pw, ph, cf, lvl), m = list[list.length - 1];
      ok(m.x <= r.x + 1e-6 && m.y <= r.y + 1e-6 && m.x + m.w >= r.x + 32 * r.s - 1e-6 && m.y + m.h >= r.y + 16 * r.s - 1e-6,
        pw + "x" + ph + ", game " + gw + "x" + gh + ", " + lvl + ": the marker corner is covered");
    }
  }
}
for (const [pw, ph] of [[1920, 1080], [3840, 2160]]) {
  for (const gw of [1920, 2560, 3840, 1280]) {          // no saved file: the guess must cover the marker of any game window this wide (16:9)
    const r = M.gameRect(pw, ph, gw, gw * 9 / 16), list = M.place(pw, ph, null, "normal"), m = list[list.length - 1];
    ok(m.x <= r.x + 1e-6 && m.x + m.w >= r.x + 32 * r.s - 1e-6 && m.y + m.h >= r.y + 16 * r.s - 1e-6, pw + "x" + ph + ", game " + gw + " wide, no saved boxes: the marker corner is covered");
  }
}

// a damaged file never gives "some" boxes
for (const [raw, why] of [[undefined, "nothing"], [[], "the old list format"], [{ game: [0, 0], boxes: [{ name: "x", x: 0, y: 0, w: 1, h: 1 }] }, "no picture size"],
  [{ game: [100, 100], boxes: [] }, "no boxes"], [{ game: [100, 100], boxes: [{ name: "x", x: 0, y: 0, w: null, h: "a" }] }, "bad numbers"]]) {
  let threw = false;
  try { M.readConfig(raw); } catch (e) { threw = true; }
  ok(threw, "refused: " + why);
}
process.exit(bad ? 1 : 0);
