// SPDX-License-Identifier: GPL-3.0-only. Wuber Streamer Kit: the START HERE page.
// It talks only to the helper that "START HERE" started on this PC (the page's own address). Nothing goes anywhere else.
(function () {
  "use strict";
  var served = location.protocol !== "file:";
  var $ = function (id) { return document.getElementById(id); };
  var chosen = null, lastMics = "", alive = true;

  function el(tag, cls, text) { var e = document.createElement(tag); if (cls) { e.className = cls; } if (text) { e.textContent = text; } return e; }

  // a small drawing of the OBS window with one thing lit up
  function obsPicture(holder, lit) {
    var w = el("div", "obs");
    w.appendChild(el("div", "bar", "OBS Studio - Scenes: Wuber stream"));
    var menu = el("div", "menu");
    ["File", "Edit", "View", "Docks", "Profile", "Scene Collection", "Tools", "Help"].forEach(function (m) { menu.appendChild(el("span", "", m)); });
    w.appendChild(menu);
    w.appendChild(el("div", "view", lit === "live" ? "your game shows here" : "your game, with the masks on top"));
    var docks = el("div", "docks");
    function dock(title, rows, cls) {
      var d = el("div", "dock"); d.appendChild(el("h4", "", title));
      rows.forEach(function (r) { var x = el("div", cls + (r[1] ? " " + r[1] : ""), r[0]); d.appendChild(x); });
      docks.appendChild(d);
    }
    dock("Scenes", [["Wuber - Live", lit === "live" ? "hit" : ""], ["Wuber - Starting soon"], ["Wuber - Be right back"], ["Wuber - Auto away"], ["Wuber - Privacy screen"], ["Wuber - Masks"], ["Wuber - Game feed"], ["Wuber - Login cover"]], "row");
    dock("Sources", [["Wuber bottom bar"], ["Mic/Aux"], ["Game audio"], ["Wuber panel"], ["Wuber - Masks"], ["Wuber - Login cover"], ["Login cover backup"], ["Wuber - Game feed"], ["Music"]], "row");
    dock("Audio Mixer", [["Game audio"], ["Mic/Aux"], ["Music"]], "row");
    dock("Controls", [["Start Streaming", lit === "rec" ? "nope" : ""], ["Start Recording", lit === "rec" ? "hit" : ""], ["Studio Mode"], ["Settings"], ["Exit"]], "btn");
    w.appendChild(docks);
    holder.appendChild(w);
    holder.appendChild(el("div", "note", lit === "live" ? "A drawing of OBS: click the lit line, bottom left." : "A drawing of OBS: press the lit button, bottom right. Not Start Streaming."));
  }
  obsPicture($("pic-live"), "live");
  obsPicture($("pic-rec"), "rec");

  function mark(id, done) { var s = $(id); if (s) { s.className = "step" + (done ? " done" : ""); } }

  function showMics(state) {
    var key = JSON.stringify(state.mics) + state.obsOpen;
    if (key === lastMics) { return; }
    lastMics = key;
    var box = $("mics");
    box.innerHTML = "";
    if (!state.mics.length) { box.appendChild(el("p", "note", "No microphone found yet. Plug yours in or switch it on: it appears here by itself.")); }
    state.mics.forEach(function (m) {
      var lab = el("label", m.picked ? "on" : "");
      var r = document.createElement("input"); r.type = "radio"; r.name = "mic"; r.value = m.id;
      if (m.picked && chosen === null) { r.checked = true; }
      if (chosen === m.id) { r.checked = true; }
      r.onchange = function () { chosen = m.id; $("mic-go").disabled = false; };
      lab.appendChild(r);
      lab.appendChild(document.createTextNode(m.name + (m.picked ? "  (chosen)" : "")));
      if (m.phone) { lab.appendChild(el("span", "phone", "Bluetooth headset microphone: it sounds like a phone call. Choose another one if you can.")); }
      box.appendChild(lab);
    });
    $("mic-go").disabled = chosen === null;
  }

  // the login cover line at the top of the list: green while the helper watches OBS, red otherwise
  function showCover(item) {
    var c = $("cover");
    if (!c) { return; }
    c.className = "cover " + (item ? item.state : "bad");
    c.textContent = "";
    c.appendChild(el("b", "", item ? item.title : "Login cover: not working"));
    c.appendChild(el("span", "", item ? item.detail : "The black START HERE window is closed, so nothing watches the game: your stream shows \"Back in a moment\" instead of the game. Double-click START HERE again."));
  }

  function showState(state) {
    var by = {};
    showCover(state.items.filter(function (i) { return i.id === "cover"; })[0]);
    var items = $("items");
    items.innerHTML = "";
    state.items.forEach(function (i) {
      by[i.id] = i.state;
      if (i.id === "cover") { return; }          // it has its own box above the list
      var row = el("div", "item " + i.state);
      row.appendChild(el("div", "dot"));
      var t = el("div"); t.appendChild(el("b", "", i.title)); if (i.detail) { t.appendChild(el("span", "", i.detail)); }
      row.appendChild(t);
      items.appendChild(row);
    });
    var waiting = state.items.filter(function (i) { return i.state === "wait" || i.state === "warn"; }).length;
    $("verdict").textContent = state.left ? (state.left === 1 ? "1 thing left to do, in red." : state.left + " things left to do, in red.") : (waiting ? "Nothing in red. Look at the yellow and grey lines." : "All green. Record a minute, watch it back, then you are ready.");
    $("verdict").style.color = state.left ? "#ff6b6b" : "#4fd28a";
    mark("step-mic", by.mic === "ok");
    mark("step-obs", by.active === "ok" && by.game === "ok");
    mark("step-masks", by.masks === "ok");
    mark("step-rec", by.recording === "ok");
    showMics(state);
    showMusic(state.tracks || 0);
  }

  // ---- music: the folder, and a preview on this PC. The helper is asked for a track by its number, never by a file name.
  var tracks = [], count = -1, order = [], at = 0, player = new Audio(), loading = 0, blob = "";
  player.volume = 0.4;
  function post(path, body) {
    return fetch("../api/" + path, { method: "POST", headers: { "Content-Type": "application/json", "X-Wuber-Kit": "1" }, body: JSON.stringify(body) })
      .then(function (r) { return r.json(); });
  }
  function showMusic(n) {
    mark("step-music", n > 0);
    $("music-count").textContent = n ? n + " track" + (n === 1 ? "" : "s") + " found" : "No music yet";
    $("music-player").hidden = !n;
    if (n === count) { return; }
    count = n;
    fetch("../api/tracks", { cache: "no-store" }).then(function (r) { return r.json(); }).then(function (j) {
      tracks = j.tracks;
      order = tracks.map(function (t, i) { return i; });
      for (var i = order.length - 1; i > 0; i--) { var k = Math.floor(Math.random() * (i + 1)), x = order[i]; order[i] = order[k]; order[k] = x; }
      at = 0;
    }).catch(gone);
  }
  function playAt() {
    if (!order.length) { return; }
    var n = order[at % order.length], mine = ++loading;
    var name = tracks[n].split("/").pop().replace(/\.[^.]+$/, "");
    $("music-now").textContent = "Loading " + name + "...";
    $("music-play").textContent = "Pause";
    // the whole file at once, so the small helper is never left waiting on a half-read one
    fetch("../api/track/" + n).then(function (r) { if (!r.ok) { throw new Error("gone"); } return r.blob(); }).then(function (b) {
      if (mine !== loading) { return; }
      if (blob) { URL.revokeObjectURL(blob); }
      blob = URL.createObjectURL(b);
      player.src = blob;
      $("music-now").textContent = "Playing: " + name;
      $("lic-track").value = tracks[n].replace(/\.[^.]+$/, "");
      return player.play();
    }).catch(function () { $("music-now").textContent = "This file would not play: " + name; $("music-play").textContent = "Play"; });
  }
  $("music-play").onclick = function () {
    if ($("music-play").textContent === "Pause") { loading++; player.pause(); $("music-play").textContent = "Play"; return; }
    if (player.src && !player.ended) { $("music-play").textContent = "Pause"; player.play(); } else { playAt(); }
  };
  $("music-skip").onclick = function () { player.pause(); at++; playAt(); };
  player.onended = function () { at++; playAt(); };
  $("music-vol").oninput = function () { player.volume = $("music-vol").value / 100; };
  $("music-open").onclick = function () {
    post("open-music", {}).then(function (j) { $("music-say").textContent = j.message; }).catch(gone);
  };
  $("lic-go").onclick = function () {
    post("licence", { track: $("lic-track").value, source: $("lic-source").value, licence: $("lic-licence").value }).then(function (j) {
      $("lic-say").className = "say " + (j.ok ? "good" : "no"); $("lic-say").textContent = j.message;
    }).catch(gone);
  };

  function gone() {
    if (!alive) { return; }
    alive = false;
    $("offline").style.display = "block";
    $("verdict").textContent = "The setup helper is closed.";
    $("mic-go").disabled = true; $("check-go").disabled = true;
    ["music-open", "music-play", "music-skip", "lic-go"].forEach(function (id) { $(id).disabled = true; });
    $("music-count").textContent = "";
    showCover(null);
  }

  function look() {
    return fetch("../api/state", { cache: "no-store" }).then(function (r) { return r.json(); }).then(function (s) {
      if (!alive) {
        alive = true; $("offline").style.display = "none"; $("check-go").disabled = false;
        ["music-open", "music-play", "music-skip", "lic-go"].forEach(function (id) { $(id).disabled = false; });
      }
      showState(s);
    }).catch(gone);
  }

  if (!served) { gone(); $("verdict").textContent = "Double-click START HERE to switch this list on."; return; }

  $("mic-go").onclick = function () {
    var say = $("mic-say");
    say.className = "say"; say.textContent = "Saving...";
    fetch("../api/mic", { method: "POST", headers: { "Content-Type": "application/json", "X-Wuber-Kit": "1" }, body: JSON.stringify({ id: chosen }) })
      .then(function (r) { return r.json(); })
      .then(function (j) { say.className = "say " + (j.ok ? "good" : "no"); say.textContent = j.message; lastMics = ""; return look(); })
      .catch(gone);
  };
  $("check-go").onclick = function () { $("verdict").textContent = "Looking..."; look(); };
  look();
  setInterval(look, 3000);
})();
