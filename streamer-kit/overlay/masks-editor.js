// SPDX-License-Identifier: GPL-3.0-only. Wuber Streamer Kit: the point-and-drag box editor ("Draw my masks").
// The screenshot stays in this browser tab. This file has no way to send anything anywhere: it only hands the
// finished list of boxes (names and numbers) to the page that started it.
(function (root) {
  "use strict";
  var NAMES = ["Chat", "Whispers", "Party/raid names", "Wuber list", "Friends list", "Minimap coords", "Custom"];
  var CONFIG_FILE = "masks-config.js";

  /* ---- the coordinate maths: a box is {name, x, y, w, h} in the pixels of the picture (the game window) ---- */
  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

  // [x, y, w, h] scaled by kx, ky and rounded OUTWARD, so a mask is never smaller than what was drawn
  function scaled(x, y, w, h, kx, ky) {
    var l = Math.floor(x * kx + 1e-6), t = Math.floor(y * ky + 1e-6);
    return [l, t, Math.ceil((x + w) * kx - 1e-6) - l, Math.ceil((y + h) * ky - 1e-6) - t];
  }

  // what is saved: the size of the picture and the boxes in its pixels. Names and whole numbers only.
  function configObject(boxes, W, H) {
    return { game: [W, H], boxes: boxes.map(function (b) {
      var r = scaled(b.x, b.y, b.w, b.h, 1, 1);
      return { name: String(b.name), x: r[0], y: r[1], w: r[2], h: r[3] };
    }) };
  }

  // the text of masks-config.js (the file the page OBS shows reads)
  function configText(cfg) {
    return "// Your mask boxes, saved by the Wuber Streamer Kit. Measured on a " + cfg.game[0] + "x" + cfg.game[1] + " picture of your game.\n" +
      "window.WUBER_MASKS = {\"game\":" + JSON.stringify(cfg.game) + ",\"boxes\":[\n  " +
      cfg.boxes.map(function (b) { return JSON.stringify(b); }).join(",\n  ") + "\n]};\n";
  }

  // saved boxes back onto a picture of W x H (the same picture size gives exactly the same boxes)
  function fromConfig(cfg, W, H) {
    if (!cfg || !cfg.game || !cfg.boxes) { return []; }
    var kx = W / cfg.game[0], ky = H / cfg.game[1];
    return cfg.boxes.map(function (b) {
      var r = scaled(b.x, b.y, b.w, b.h, kx, ky);
      return { name: b.name, x: r[0], y: r[1], w: Math.min(r[2], W - r[0]), h: Math.min(r[3], H - r[1]) };
    });
  }

  // the box between two dragged points, kept inside the picture
  function rectFrom(x0, y0, x1, y1, W, H) {
    var l = clamp(Math.min(x0, x1), 0, W), r = clamp(Math.max(x0, x1), 0, W);
    var t = clamp(Math.min(y0, y1), 0, H), b = clamp(Math.max(y0, y1), 0, H);
    return { x: Math.round(l), y: Math.round(t), w: Math.round(r - l), h: Math.round(b - t) };
  }

  // mode "move", or the sides being pulled: any of n s e w ("nw", "e", ...)
  function dragBox(box, mode, dx, dy, W, H) {
    var out = { name: box.name, x: box.x, y: box.y, w: box.w, h: box.h };
    if (mode === "move") {
      out.x = Math.round(clamp(box.x + dx, 0, W - box.w));
      out.y = Math.round(clamp(box.y + dy, 0, H - box.h));
      return out;
    }
    var l = box.x, t = box.y, r = box.x + box.w, b = box.y + box.h;
    if (mode.indexOf("w") >= 0) { l += dx; }
    if (mode.indexOf("e") >= 0) { r += dx; }
    if (mode.indexOf("n") >= 0) { t += dy; }
    if (mode.indexOf("s") >= 0) { b += dy; }
    var n = rectFrom(l, t, r, b, W, H);
    out.x = n.x; out.y = n.y; out.w = Math.max(1, n.w); out.h = Math.max(1, n.h);
    return out;
  }

  // Chat at the bottom-left, Whispers just above it. The game scales its chat with the window's height,
  // so both are measured from the height and fit a wide or a narrow window alike.
  function usualBoxes(W, H) {
    var w = Math.min(W, Math.round(H * 0.56));
    var chatTop = Math.round(H * 0.70), whisperTop = Math.round(H * 0.50);
    return [
      { name: "Chat", x: 0, y: chatTop, w: w, h: H - chatTop },
      { name: "Whispers", x: 0, y: whisperTop, w: w, h: chatTop - whisperTop }
    ];
  }

  /* ---- the page ----
     opts.saved : the boxes saved earlier ({game, boxes}) or null
     opts.save  : function (cfg, done) that stores the boxes and calls done(ok, text); without it the file is downloaded
     opts.shot  : true when the page can show the newest game screenshot by itself (opts.loadShot does it) */
  function start(opts) {
    opts = opts || {};
    var doc = root.document;
    var saved = opts.saved || null;
    var boxes = [], sel = -1, W = 0, H = 0, view = 1, url = null, drag = null, first = true;

    function make(tag, parent, text, cls) {
      var e = doc.createElement(tag);
      if (text) { e.textContent = text; }
      if (cls) { e.className = cls; }
      if (parent) { parent.appendChild(e); }
      return e;
    }

    var bar = make("div", doc.body, "", "ed-bar");
    var newest = opts.loadShot ? make("button", bar, "Use my newest game screenshot") : null;
    var pick = make("button", bar, opts.loadShot ? "Choose another picture" : "Use a screenshot");
    var file = make("input", bar); file.type = "file"; file.accept = "image/*"; file.style.display = "none";
    var usual = make("button", bar, "Add the usual boxes");
    make("label", bar, "Box name:", "ed-label");
    var names = make("select", bar);
    NAMES.forEach(function (n) { var o = make("option", names, n); o.value = n; });
    var custom = make("input", bar); custom.type = "text"; custom.placeholder = "Name of the box"; custom.style.display = "none";
    var del = make("button", bar, "Delete box");
    var save = make("button", bar, "Save masks", "ed-save");
    var msg = make("div", bar, "Press Use a screenshot, or drop a picture of your game onto this page. It stays on your PC.", "ed-msg");
    var work = make("div", doc.body, "", "ed-work");
    var img = make("img", work); img.alt = ""; img.draggable = false;
    var layer = make("div", work, "", "ed-layer");
    work.style.display = "none";

    function say(t) { msg.textContent = t; fit(); }   // the bar can grow a line: the picture moves down with it
    function chosenName() { return names.value === "Custom" ? (custom.value || "Custom") : names.value; }

    function buttons() {
      usual.disabled = !W;
      del.disabled = sel < 0;
      save.disabled = !boxes.length;
      custom.style.display = names.value === "Custom" ? "" : "none";
    }

    function draw() {
      layer.innerHTML = "";
      boxes.forEach(function (b, i) {
        var e = make("div", layer, b.name, "ed-box" + (i === sel ? " ed-sel" : ""));
        e.style.left = b.x * view + "px"; e.style.top = b.y * view + "px";
        e.style.width = b.w * view + "px"; e.style.height = b.h * view + "px";
        e.setAttribute("data-i", i);
        if (i === sel) {
          ["n", "s", "e", "w", "nw", "ne", "sw", "se"].forEach(function (m) {
            make("div", e, "", "ed-h ed-h-" + m).setAttribute("data-mode", m);
          });
        }
      });
      buttons();
    }

    function fit() {
      if (!W) { return; }
      var top = bar.offsetHeight;
      view = Math.min(root.innerWidth / W, (root.innerHeight - top) / H);
      work.style.top = top + "px";
      work.style.width = W * view + "px"; work.style.height = H * view + "px";
      draw();
    }

    function select(i) {
      sel = i;
      if (i >= 0) {
        var n = boxes[i].name;
        names.value = NAMES.indexOf(n) >= 0 ? n : "Custom";
        custom.value = names.value === "Custom" && n !== "Custom" ? n : "";
      }
      draw();
    }

    function remove() {
      if (sel < 0) { return; }
      boxes.splice(sel, 1); sel = -1; draw();
    }

    // show a picture: src is a link inside this tab (a chosen file) or the helper's copy of the newest game screenshot
    function show(src, mine, note) {
      var probe = new root.Image();
      probe.onload = function () {
        var keep = first ? saved : configObject(boxes, W, H);
        if (url) { root.URL.revokeObjectURL(url); }
        url = mine ? src : null; W = probe.naturalWidth; H = probe.naturalHeight;
        boxes = fromConfig(keep, W, H);
        first = false;
        sel = -1; img.src = src; work.style.display = "block";
        say((note ? "This is " + note + ". " : "Picture " + W + "x" + H + ". ") +
          (boxes.length ? "Your saved boxes are back: drag them to fit. " : "Press Add the usual boxes, then drag them to fit. ") +
          "Drag on the picture to draw a new box over anything with other players' names. Then press Save masks.");
        fit();
      };
      probe.onerror = function () {
        if (mine) { root.URL.revokeObjectURL(src); }
        say("That picture could not be opened. Press Print Screen in the game, then use a .jpg or .png screenshot.");
      };
      probe.src = src;
    }
    function open(f) {
      if (!f || !/^image\//.test(f.type)) { say("That is not a picture. Use a .jpg or .png screenshot."); return; }
      show(root.URL.createObjectURL(f), true, "");   // a link to the file inside this tab only
    }

    if (newest) { newest.onclick = function () { opts.loadShot(show, say); }; }
    pick.onclick = function () { file.click(); };
    file.onchange = function () { open(file.files[0]); file.value = ""; };
    doc.addEventListener("dragover", function (ev) { ev.preventDefault(); });
    doc.addEventListener("drop", function (ev) { ev.preventDefault(); open(ev.dataTransfer && ev.dataTransfer.files[0]); });

    usual.onclick = function () {
      usualBoxes(W, H).forEach(function (u) {
        if (!boxes.some(function (b) { return b.name === u.name; })) { boxes.push(u); }
      });
      sel = -1; draw();
      say("Now drag the boxes so they cover your chat and whispers. Then press Save masks.");
    };
    names.onchange = function () { if (sel >= 0) { boxes[sel].name = chosenName(); } draw(); if (names.value === "Custom") { custom.focus(); } };
    custom.oninput = function () { if (sel >= 0) { boxes[sel].name = chosenName(); draw(); } };
    del.onclick = remove;
    doc.addEventListener("keydown", function (ev) {
      if ((ev.key === "Delete" || ev.key === "Backspace") && ev.target !== custom) { ev.preventDefault(); remove(); }
    });

    function point(ev) {
      var r = work.getBoundingClientRect();
      return { x: (ev.clientX - r.left) / view, y: (ev.clientY - r.top) / view };
    }

    work.addEventListener("pointerdown", function (ev) {
      if (ev.button !== 0) { return; }
      ev.preventDefault();
      if (doc.activeElement && doc.activeElement.blur) { doc.activeElement.blur(); }
      var p = point(ev), t = ev.target, mode = t.getAttribute("data-mode");
      var holder = mode ? t.parentNode : t, i = holder.getAttribute("data-i");
      if (i === null) {
        boxes.push({ name: chosenName(), x: Math.round(p.x), y: Math.round(p.y), w: 0, h: 0 });
        drag = { mode: "new", from: p };
        sel = boxes.length - 1; draw();
      } else {
        select(+i);
        drag = { mode: mode || "move", from: p, box: boxes[+i] };
      }
      work.setPointerCapture(ev.pointerId);
    });
    work.addEventListener("pointermove", function (ev) {
      if (!drag) { return; }
      var p = point(ev);
      if (drag.mode === "new") {
        var r = rectFrom(drag.from.x, drag.from.y, p.x, p.y, W, H);
        r.name = boxes[sel].name; boxes[sel] = r;
      } else {
        boxes[sel] = dragBox(drag.box, drag.mode, p.x - drag.from.x, p.y - drag.from.y, W, H);
      }
      draw();
    });
    function done() {
      if (drag && drag.mode === "new" && (boxes[sel].w * view < 8 || boxes[sel].h * view < 8)) { remove(); }   // a click, not a drag
      drag = null;
    }
    work.addEventListener("pointerup", done);
    work.addEventListener("pointercancel", done);

    save.onclick = function () {
      var cfg = configObject(boxes, W, H);
      if (opts.save) {                                  // the START HERE helper writes the file: nothing to move
        save.disabled = true;
        say("Saving...");
        opts.save(cfg, function (ok, text) { say(text); buttons(); });
        return;
      }
      var link = doc.createElement("a");                // opened as a plain file: the browser can only download it
      var href = root.URL.createObjectURL(new root.Blob([configText(cfg)], { type: "text/javascript" }));
      link.href = href; link.download = CONFIG_FILE;
      doc.body.appendChild(link); link.click(); doc.body.removeChild(link);
      root.setTimeout(function () { root.URL.revokeObjectURL(href); }, 1000);
      say("Downloaded " + CONFIG_FILE + ". Move it into the kit's overlay folder, replacing the old one (the name must stay exactly " + CONFIG_FILE +
        "). OBS then shows the boxes by itself. Tip: open this page with START HERE and there is no file to move.");
    };

    root.addEventListener("resize", fit);
    buttons();
    return { show: show, say: say };
  }

  var api = { NAMES: NAMES, scaled: scaled, configObject: configObject, configText: configText, fromConfig: fromConfig,
    rectFrom: rectFrom, dragBox: dragBox, usualBoxes: usualBoxes, start: start };
  if (typeof module !== "undefined" && module.exports) { module.exports = api; } else { root.WuberEditor = api; }
})(typeof window !== "undefined" ? window : this);
