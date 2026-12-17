// SPDX-License-Identifier: GPL-3.0-only. The away videos' rules (overlay/videos-core.js) and the page itself (overlay/videos.html) in a made-up browser.
// node advanced/tests/test_videos_core.js
"use strict";
var assert = require("assert"), fs = require("fs"), path = require("path");
var OVERLAY = path.join(__dirname, "..", "..", "overlay");
var V = require(path.join(OVERLAY, "videos-core.js")), M = require(path.join(OVERLAY, "music-core.js"));
var n = 0;
function check(ok, what) { assert.ok(ok, what); n++; }

// ---- only the kit's own files
["a.mp4", "Wuber/1. How it works.webm", "x/y.MP4", "z.m4v"].forEach(function (v) { check(V.isOwnVideo(v), v); });
["../a.mp4", "a/../../b.mp4", "/c.mp4", "\\server\\c.mp4", "C" + ":/x.mp4", "http://x/y.mp4", "file:///c.mp4", "data:video/mp4,x.mp4", "a.exe", "a.mp4.txt",
  "a.mp4.part", "a//b.mp4", "./a.mp4", "", 5, null].forEach(function (v) { check(!V.isOwnVideo(v), String(v)); });
[undefined, null, {}, { videos: "a.mp4" }, { videos: [] }].forEach(function (c) { check(V.videos(c).length === 0, "empty is fine"); });
assert.deepStrictEqual(V.videos({ videos: ["a.mp4", "../b.mp4"] }), ["a.mp4"]); n++;
check(V.address("A #1/50% & more?.mp4") === "../videos/A%20%231/50%25%20%26%20more%3F.mp4", "address");

// ---- only on the two away scenes
["Wuber - Be right back", "Wuber - Auto away"].forEach(function (s) { check(V.away(s), s); });
["Wuber - Live", "Wuber - Starting soon", "Wuber - Privacy screen", "Wuber - Login cover", "Wuber - Masks", "My own scene", "", undefined].forEach(function (s) { check(!V.away(s), String(s)); });

// ---- the round: every video once, none twice in a row, broken ones never again
var all = ["1.mp4", "2.mp4", "3.mp4"], q = [], last = "", seen = [];
for (var i = 0; i < 300; i++) { var x = V.next(all, q, {}, last); check(x.name !== last, "not twice in a row"); last = x.name; q = x.queue; seen.push(last); }
for (i = 0; i < 300; i += 3) { check(seen.slice(i, i + 3).sort().join() === all.join(), "a round plays every video"); }
check(V.next(["1.mp4"], [], {}, "1.mp4").name === "1.mp4", "one video goes round");
check(V.next(all, ["gone.mp4"], { "1.mp4": true, "3.mp4": true }, "").name === "2.mp4", "gone and broken files are passed over");
check(V.next(all, all, { "1.mp4": true, "2.mp4": true, "3.mp4": true }, "").name === null, "all broken: nothing, and no more tries");
check(V.next([], [], {}, "").name === null, "empty");

// ---- what the music, the banner and the panel hear
check(V.heard({ playing: true, sound: true }, 100).sound && V.heard({ playing: true, sound: false }, 100).playing, "heard");
check(!V.heard({ playing: true, sound: true }, V.GONE).playing && !V.heard(null, 0).playing && !V.heard({ playing: 1 }, 0).playing, "a silent page is a gone page");
var h = 1, steps = 0;
while (h > 0) { h = M.hold(h, true); steps++; }
check(steps === 8 && steps * 100 < 900, "the music is gone before the video's sound starts (HUSH in videos.html)");
for (steps = 0; h < 1; steps++) { h = M.hold(h, false); }
check(steps === 20 && M.hold(1, false) === 1 && M.hold(0, true) === 0, "and comes back in two seconds");

// ---- the page: its own script in a made-up browser with a clock we turn by hand
function page(files, opts) {
  opts = opts || {};
  var p = { now: 1000, videos: [], told: [], timers: [], listeners: {}, scene: "scene" in opts ? opts.scene : "Wuber - Be right back", skip: "1", list: files, store: {} };
  function Video() {
    var el = { on: {}, currentTime: 0, duration: 5, volume: 1, ended: false, className: "", videoWidth: 1920, paused: true, webkitAudioDecodedByteCount: 1,
      addEventListener: function (e, f) { el.on[e] = f; }, removeAttribute: function () { el.src = ""; }, load: function () {},
      play: function () { el.paused = false; return Promise.resolve(); }, pause: function () { el.paused = true; } };
    return el;
  }
  var body = { className: "", appendChild: function (el) { el.parentNode = body; p.videos.push(el); el.began = p.now; }, removeChild: function (el) { el.parentNode = null; } };
  var win = {
    WuberVideos: V, addEventListener: function (e, f) { p.listeners[e] = f; },
    localStorage: { getItem: function (k) { return p.store[k] || null; }, setItem: function (k, v) { p.store[k] = v; } },
    obsstudio: { getCurrentScene: function (f) { f({ name: p.scene }); } }
  };
  var doc = { body: body, createElement: function (t) { return t === "video" ? Video() : {}; }, head: {
    appendChild: function (s) {
      s.parentNode = { removeChild: function () {} };
      if (/^videos-list/.test(s.src)) { win.WUBER_VIDEOS = { videos: p.list }; } else { win.WUBER_SKIP = p.skip; }
      s.onload();
    } } };
  function Channel() { this.postMessage = function (m) { p.told.push(m); }; }
  function at(f, ms, again) { p.timers.push({ f: f, at: p.now + ms, ms: again ? ms : 0 }); }
  var html = fs.readFileSync(path.join(OVERLAY, "videos.html"), "utf-8"), code = html.slice(html.lastIndexOf("<script>") + 8, html.lastIndexOf("</" + "script>"));
  new Function("window", "document", "BroadcastChannel", "Date", "setInterval", "setTimeout", code)(
    win, doc, Channel, { now: function () { return p.now; } }, function (f, ms) { at(f, ms, true); }, function (f, ms) { at(f, ms, false); });
  p.run = function (ms) {                        // the clock, 50 ms at a time; good videos get ready and play, bad ones fail
    for (var end = p.now + ms; p.now < end;) {
      p.now += 50;
      p.videos.forEach(function (v) {
        if (!v.parentNode) { return; }
        var name = decodeURIComponent(v.src.replace("../videos/", "")), kind = name.split("-")[0];
        if (kind === "broken") { if (!v.failed) { v.failed = true; v.on.error(); } return; }
        if (kind === "nopicture") { v.videoWidth = 0; v.on.loadedmetadata(); return; }
        if (kind === "stuck") { if (!v.ready) { v.ready = true; v.on.canplay(); } return; }
        if (kind === "never") { return; }
        if (kind === "mute") { v.webkitAudioDecodedByteCount = 0; }
        if (!v.ready) { v.ready = true; v.on.canplay(); }
        if (!v.paused) { v.currentTime = Math.min(v.duration, v.currentTime + 0.05); v.ended = v.currentTime >= v.duration; }
      });
      p.timers.slice().forEach(function (t) { if (p.now >= t.at) { if (t.ms) { t.at += t.ms; } else { p.timers.splice(p.timers.indexOf(t), 1); } t.f(); } });
    }
  };
  p.go = function (scene) { p.scene = scene; p.listeners.obsSceneChanged({ detail: { name: scene } }); };
  p.live = function () { return p.videos.filter(function (v) { return v.parentNode; }); };
  p.body = body;
  p.word = function () { return p.told[p.told.length - 1]; };
  return p;
}
var p = page(["a.mp4", "b.mp4"]);
p.run(800);
check(p.live().length === 1 && p.live()[0].paused && p.word().sound, "the music gets time to fade before the video starts");
p.run(1500);
check(!p.live()[0].paused && p.live()[0].className === "on" && p.live()[0].volume === 1, "then it plays");
var first = p.live()[0].src;
p.run(5000);
check(p.live().length === 1 && p.live()[0].src !== first, "the next one, and only one at a time");
check(p.told.every(function (m) { return m.playing; }), "the music does not come back between two videos");
p.go("Wuber - Live");
check(p.live().length === 0 && p.videos.every(function (v) { return v.paused; }) && p.word().playing === false, "another scene: picture and sound stop in the same moment");
var made = p.videos.length;
p.run(60000);
check(p.videos.length === made, "nothing is loaded on another scene");
["Wuber - Live", "Wuber - Privacy screen", "", undefined].forEach(function (s) {
  var o = page(["a.mp4"], { scene: s }); o.run(20000);
  check(o.videos.length === 0 && o.told.length === 0, "nothing on: " + s);
});
p = page([]); p.run(60000);
check(p.videos.length === 0 && p.told.length === 0, "an empty folder: nothing happens");
p = page(["broken-1.mp4", "broken-2.mp4", "nopicture-3.mp4"]); p.run(600000);
check(p.videos.length === 3 && p.live().length === 0 && !p.told.some(function (m) { return m.playing; }), "broken files: one try each, the card stays, the music stays");
p = page(["stuck-1.mp4", "never-2.mp4"]); p.run(600000);
check(p.videos.length === 2 && p.live().length === 0 && p.word().playing === false, "a video that hangs is given up");
p = page(["broken-1.mp4", "a.mp4"]); p.run(60000);
check(p.videos.filter(function (v) { return v.failed; }).length <= 1 && p.live().length === 1, "a broken file is passed over, the good one plays");
p = page(["mute-1.mp4"]); p.run(4000);
check(p.word().playing === true && p.word().sound === false, "a video without sound lets the music play");
p = page(["a.mp4", "b.mp4"]); p.run(3000); first = p.live()[0].src; p.skip = "2"; p.run(1100);
check(p.videos[0].volume === 0, "skip: its sound is gone");
p.run(1500);
check(p.live().length === 1 && p.live()[0].src !== first, "skip: the next video");
// ---- the small label: top left, in videos.html, and only while a video plays; the banner's card is gone then
p = page(["a.mp4", "b.mp4"]);
check(p.body.className === "", "no video yet: no label");
p.run(2500);
check(p.body.className === "away", "a video plays: the label");
p.run(5000);
check(p.body.className === "away", "between two videos the label stays, as the music stays away");
p.go("Wuber - Live");
check(p.body.className === "", "another scene: no label");
p = page(["a.mp4"], { scene: "Wuber - Live" }); p.run(20000);
check(p.body.className === "", "no away scene: no label");
p = page([]); p.run(20000);
check(p.body.className === "", "an empty folder: no label");
p = page(["broken-1.mp4", "nopicture-2.mp4"]); p.run(60000);
check(p.body.className === "", "only broken files: no label, the old card stays");

// CSS of the two pages, read from the files (no browser here): one rule's declarations as an object
function rule(css, selector) {
  var out = {}, at = css.indexOf(selector + " {");
  assert.ok(at >= 0, "rule " + selector);
  css.slice(at).split("}")[0].split("{")[1].split(";").forEach(function (d) { var i = d.indexOf(":"); if (i > 0) { out[d.slice(0, i).trim()] = d.slice(i + 1).trim(); } });
  return out;
}
function style(file) { var h = fs.readFileSync(path.join(OVERLAY, file), "utf-8"); return h.slice(h.indexOf("<style>"), h.indexOf("</style>")).replace(/\/\*[\s\S]*?\*\//g, ""); }
var vcss = style("videos.html"), bcss = style("brb-banner.html");
var lab = rule(vcss, "#label");
check(lab.position === "absolute" && lab.left === "2%" && lab.top === "2%" && lab.height === "3.5vh", "label: top left, 2 % from the edges, 3.5 % of the height");
check(lab.right === undefined && lab.bottom === undefined && lab.opacity === "0", "label: only top left, hidden until a video plays");
check(/#F9C53E/i.test(lab.color) && /#F9C53E/i.test(lab.border) && /#0B0B16/i.test(lab.background), "label: gold line, night ground");
check(rule(vcss, "body.away #label").opacity === "1", "label: shown only in the away state");
check(/^html, body \{[^}]*background:transparent/.test(vcss.slice(vcss.indexOf("html, body")).replace(/^\s+/, "")), "the page itself stays see-through");
var htmlV = fs.readFileSync(path.join(OVERLAY, "videos.html"), "utf-8");
check((htmlV.match(/id="label"/g) || []).length === 1 && />Back soon</.test(htmlV), "one label, the banner's words");
check(rule(bcss, "body.video").opacity === "0", "banner: nothing shows while a video plays");
check(!/\.video\s+\.(card|big|sub|tag)/.test(bcss) && !/body\.video\s+\.|\.video\s+\.card/.test(bcss), "banner: no rule brings back a part of the card in the video state");
var card = rule(bcss, ".card");
check(card.width === "480px" && card.height === "300px" && /pulse/.test(card.animation), "banner: with no video the card is as before");
check(!/body\s*\{[^}]*[{;]\s*opacity\s*:/.test(bcss.replace(/body\.video\s*\{[^}]*\}/, "")), "banner: with no video the page is fully there");

console.log("away videos: " + n + " checks OK");
