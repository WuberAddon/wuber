/* SPDX-License-Identifier: GPL-3.0-only. Wuber Streamer Kit: the away videos' rules (no page, no picture, no sound: the tests run these).
   It only ever makes addresses inside the kit's own videos folder, and it only ever plays on the two away scenes. */
(function (root) {
  "use strict";
  var TYPES = /\.(mp4|m4v|webm)$/i;
  var AWAY = ["Wuber - Be right back", "Wuber - Auto away"];
  var CHANNEL = "wuber-away-videos";   // videos.html tells the music, the banner and the panel what it is doing
  var GONE = 1500;                     // ms without a word from videos.html: it is gone, everything goes back to normal

  // a video is a plain path below the videos folder: no drive, no web address, no way up and out
  function isOwnVideo(v) {
    if (typeof v !== "string" || !TYPES.test(v) || /^[\/\\]|[:\\]/.test(v)) { return false; }
    return v.split("/").every(function (part) { return part !== "" && part !== "." && part !== ".."; });
  }
  function videos(list) {
    var all = list && Object.prototype.toString.call(list.videos) === "[object Array]" ? list.videos : [];
    return all.filter(isOwnVideo);
  }
  function address(v) { return "../videos/" + v.split("/").map(encodeURIComponent).join("/"); }
  function away(scene) { return AWAY.indexOf(scene) >= 0; }      // a scene it does not know: nothing plays

  // every video once in a random order; a new round never starts with the one that just ended
  function shuffle(list, last, random) {
    var a = list.slice(), r = random || Math.random;
    for (var i = a.length - 1; i > 0; i--) {
      var j = Math.floor(r() * (i + 1)), x = a[i];
      a[i] = a[j]; a[j] = x;
    }
    if (a.length > 1 && a[0] === last) { a.push(a.shift()); }
    return a;
  }

  // the next video and what is left of the round. A file that would not play (bad) is not tried again, so a folder of
  // broken files ends in { name: null }: the plain away card, and no more tries.
  function next(all, queue, bad, last, random) {
    function good(v) { return all.indexOf(v) >= 0 && !bad[v]; }
    var q = (queue || []).filter(good);
    if (!q.length) { q = shuffle(all.filter(good), last, random); }
    return { name: q.length ? q[0] : null, queue: q.slice(1) };
  }

  // what the others were last told, and how long ago: too long ago counts as "nothing plays"
  function heard(msg, age) {
    if (!msg || msg.playing !== true || !(age < GONE)) { return { playing: false, sound: false }; }
    return { playing: true, sound: msg.sound !== false };
  }

  // for music.html, brb-banner.html and panel.html: fn({ playing, sound }) now and at every change
  function listen(fn) {
    var msg = null, at = 0, was = "";
    function look() {
      var s = heard(msg, Date.now() - at), key = s.playing + "/" + s.sound;
      if (key !== was) { was = key; fn(s); }
    }
    if (typeof BroadcastChannel === "undefined") { look(); return; }
    var c = new BroadcastChannel(CHANNEL);
    c.onmessage = function (e) { msg = e.data; at = Date.now(); look(); };
    setInterval(look, 250);
    look();
  }

  var api = { videos: videos, isOwnVideo: isOwnVideo, address: address, away: away, shuffle: shuffle, next: next, heard: heard,
    listen: listen, CHANNEL: CHANNEL, GONE: GONE, AWAY: AWAY };
  if (typeof module !== "undefined" && module.exports) { module.exports = api; } else { root.WuberVideos = api; }
})(this);
