// SPDX-License-Identifier: GPL-3.0-only. Wuber Streamer Kit: the Draw my masks page.
// With START HERE running, the finished boxes (names and numbers, never the picture) go to the helper on this PC,
// which writes overlay/masks-config.js. Opened as a plain file, the page can only download that file.
(function () {
  "use strict";
  var served = location.protocol !== "file:";
  var saved = window.WUBER_MASKS && window.WUBER_MASKS.boxes ? window.WUBER_MASKS : null;
  var closed = "The setup helper is closed, so nothing was saved. Double-click START HERE in the kit folder, keep its black window open, and press Save masks again.";

  function post(cfg, done) {
    fetch("../api/masks", { method: "POST", headers: { "Content-Type": "application/json", "X-Wuber-Kit": "1" }, body: JSON.stringify(cfg) })
      .then(function (r) { return r.json(); })
      .then(function (j) { done(j.ok, j.ok ? j.message + " You can close this tab." : j.message); })
      .catch(function () { done(false, closed); });
  }

  // the newest game screenshot, read by the helper from the game's own Screenshots folder on this PC
  function loadShot(show, say) {
    fetch("../api/state", { cache: "no-store" }).then(function (r) { return r.json(); }).then(function (s) {
      if (s.shot && s.shot.found) { hide(); show("../api/shot?" + Date.now(), false, s.shot.note); }
      else { say("No game screenshot found. Press Print Screen in the game, then press this button again. Or press Choose another picture and pick it yourself (it is in the game's Screenshots folder)."); }
    }).catch(function () { say(closed); });
  }
  function hide() { var e = document.getElementById("empty"); if (e) { e.style.display = "none"; } }

  var ed = window.WuberEditor.start(served ? { saved: saved, save: post, loadShot: loadShot } : { saved: saved });
  document.addEventListener("change", hide, true);
  document.addEventListener("drop", hide, true);
  if (served) { loadShot(ed.show, ed.say); }
})();
