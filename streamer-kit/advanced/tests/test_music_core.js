// SPDX-License-Identifier: GPL-3.0-only. The music player's rules (overlay/music-core.js).   node advanced/tests/test_music_core.js
"use strict";
var assert = require("assert"), path = require("path");
var M = require(path.join(__dirname, "..", "..", "overlay", "music-core.js"));
var n = 0;
function check(ok, what) { assert.ok(ok, what); n++; }

["a.mp3", "Lofi/1. High At The Planetarium/2. Ain_t No Rest.wav", "x/y.OGG", "z.m4a", "q.flac"].forEach(function (t) { check(M.isOwnTrack(t), t); });
["../a.mp3", "a/../../b.mp3", "/c.mp3", "\\server\\c.mp3", "C" + ":/x.mp3", "http://x/y.mp3", "file:///c.mp3", "data:audio/mp3,x.mp3", "a.exe", "a.mp3.txt", "a//b.mp3", "./a.mp3", "", 5, null].forEach(function (t) { check(!M.isOwnTrack(t), String(t)); });
assert.deepStrictEqual(M.tracks({ tracks: ["a.mp3", "../b.mp3"] }), ["a.mp3"]); n++;
[undefined, null, {}, { tracks: "a.mp3" }, { tracks: [] }].forEach(function (c) { check(M.tracks(c).length === 0, "empty is fine"); });
check(M.address("A #1/50% & more?.mp3") === "../music/A%20%231/50%25%20%26%20more%3F.mp3", "address");
check(M.level("Wuber - Live") === M.QUIET && M.level("") === M.QUIET && M.level("My own scene") === M.QUIET, "quiet unless a waiting scene");
["Wuber - Starting soon", "Wuber - Be right back", "Wuber - Auto away", "Wuber - Privacy screen"].forEach(function (s) { check(M.level(s) === M.LOUD && M.LOUD > M.QUIET, s); });
var list = ["1", "2", "3", "4", "5"];
for (var i = 0; i < 200; i++) {
  var out = M.shuffle(list, "3");
  check(out.slice().sort().join() === list.join() && out[0] !== "3", "shuffle keeps every track and does not repeat the last one");
}
check(M.shuffle(["only"], "only")[0] === "only", "one track loops");
console.log("music core: " + n + " checks OK");
