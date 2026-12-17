/* SPDX-License-Identifier: GPL-3.0-only. Wuber Streamer Kit: the music player's rules (no page, no sound: the tests run these).
   It only ever makes addresses inside the kit's own music folder. */
(function (root) {
  "use strict";
  var TYPES = /\.(mp3|ogg|m4a|wav|flac)$/i;
  // the music's level on top of the OBS slider: full on the waiting scenes, lower under the game (8 dB down)
  var QUIET = 0.4, LOUD = 1;
  var LOUD_SCENES = ["Wuber - Starting soon", "Wuber - Be right back", "Wuber - Auto away", "Wuber - Privacy screen"];

  // a track is a plain path below the music folder: no drive, no web address, no way up and out
  function isOwnTrack(t) {
    if (typeof t !== "string" || !TYPES.test(t) || /^[\/\\]|[:\\]/.test(t)) { return false; }
    return t.split("/").every(function (part) { return part !== "" && part !== "." && part !== ".."; });
  }
  function tracks(list) {
    var all = list && Object.prototype.toString.call(list.tracks) === "[object Array]" ? list.tracks : [];
    return all.filter(isOwnTrack);
  }
  function address(t) { return "../music/" + t.split("/").map(encodeURIComponent).join("/"); }
  function level(scene) { return LOUD_SCENES.indexOf(scene) >= 0 ? LOUD : QUIET; }    // not known: the quiet one

  // the music makes room for an away video with sound: gone in 0.8 s, back in 2 s (asked ten times a second)
  function hold(now, videoHasSound) { return videoHasSound ? Math.max(0, Math.round((now - 0.125) * 1000) / 1000) : Math.min(1, now + 0.05); }

  // every track once in a random order; a new round never starts with the track that just ended
  function shuffle(list, last, random) {
    var a = list.slice(), r = random || Math.random;
    for (var i = a.length - 1; i > 0; i--) {
      var j = Math.floor(r() * (i + 1)), x = a[i];
      a[i] = a[j]; a[j] = x;
    }
    if (a.length > 1 && a[0] === last) { a.push(a.shift()); }
    return a;
  }

  var api = { tracks: tracks, isOwnTrack: isOwnTrack, address: address, level: level, hold: hold, shuffle: shuffle, QUIET: QUIET, LOUD: LOUD };
  if (typeof module !== "undefined" && module.exports) { module.exports = api; } else { root.WuberMusic = api; }
})(this);
