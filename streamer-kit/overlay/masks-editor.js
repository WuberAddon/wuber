// SPDX-License-Identifier: GPL-3.0-only. Wuber Streamer Kit: the point-and-drag box editor of masks.html?edit=1.
// The screenshot stays in this browser tab. It is never uploaded and never written anywhere.
(function (root) {
  "use strict";
  var BASE = "2560x1440", BW = 2560, BH = 1440;
  var NAMES = ["Chat", "Whispers", "Party/raid names", "Minimap coords", "Custom"];
  var CONFIG_FILE = "masks-config.js";

  /* ---- the coordinate maths: a box is {name, x, y, w, h} in the pixels of the picture (or game window) ---- */
  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

  // [x, y, w, h] scaled by kx, ky and rounded OUTWARD, so a mask is never smaller than what was drawn
  function scaled(x, y, w, h, kx, ky) {
    var l = Math.floor(x * kx + 1e-6), t = Math.floor(y * ky + 1e-6);
    return [l, t, Math.ceil((x + w) * kx - 1e-6) - l, Math.ceil((y + h) * ky - 1e-6) - t];
  }

  // the rows saved for one box: always the 2560x1440 row, plus a row of its own for the picture's size
  function toRows(b, W, H) {
    var rows = {};
    rows[BASE] = scaled(b.x, b.y, b.w, b.h, BW / W, BH / H);
    if (W !== BW || H !== BH) { rows[W + "x" + H] = scaled(b.x, b.y, b.w, b.h, 1, 1); }
    return rows;
  }

  // a saved box back into the pixels of a W x H picture
  function fromRows(entry, W, H) {
    var own = entry[W + "x" + H], a = own || entry[BASE];
    var r = own ? a : scaled(a[0], a[1], a[2], a[3], W / BW, H / BH);
    return { name: entry.name, x: r[0], y: r[1], w: r[2], h: r[3] };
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

  // Chat at the bottom-left, Whispers just above it. The game's window scales its chat with its height,
  // so both are measured from the height and fit a wide or a narrow window alike.
  function usualBoxes(W, H) {
    var w = Math.min(W, Math.round(H * 0.56));
    var chatTop = Math.round(H * 0.70), whisperTop = Math.round(H * 0.50);
    return [
      { name: "Chat", x: 0, y: chatTop, w: w, h: H - chatTop },
      { name: "Whispers", x: 0, y: whisperTop, w: w, h: chatTop - whisperTop }
    ];
  }

  function configText(boxes, W, H) {
    var list = boxes.map(function (b) {
      var entry = { name: b.name, style: "solid", level: "always" }, rows = toRows(b, W, H);
      Object.keys(rows).forEach(function (k) { entry[k] = rows[k]; });
      return "  " + JSON.stringify(entry);
    });
    return "// Saved by the Wuber masks page from a " + W + "x" + H + " screenshot. Put this file in the kit's overlay folder.\n" +
      "window.WUBER_MASKS = [\n" + list.join(",\n") + "\n];\n";
  }

  /* ---- the page ---- */
  function start(opts) {
    var doc = root.document;
    var saved = (opts && opts.saved) || [];
    var boxes = [], sel = -1, W = 0, H = 0, view = 1, url = null, drag = null;

    function make(tag, parent, text, cls) {
      var e = doc.createElement(tag);
      if (text) { e.textContent = text; }
      if (cls) { e.className = cls; }
      if (parent) { parent.appendChild(e); }
      return e;
    }

    var bar = make("div", doc.body, "", "ed-bar");
    var pick = make("button", bar, "Use a screenshot");
    var file = make("input", bar); file.type = "file"; file.accept = "image/*"; file.style.display = "none";
    var usual = make("button", bar, "Add the usual boxes");
    var names = make("select", bar);
    NAMES.forEach(function (n) { var o = make("option", names, n); o.value = n; });
    var custom = make("input", bar); custom.type = "text"; custom.placeholder = "Name of the box"; custom.style.display = "none";
    var del = make("button", bar, "Delete box");
    var save = make("button", bar, "Save masks");
    var msg = make("div", bar, "Press Use a screenshot, or drop a picture onto this page. It stays on your PC.", "ed-msg");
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

    function open(f) {
      if (!f || !/^image\//.test(f.type)) { say("That is not a picture. Use a .jpg or .png screenshot."); return; }
      var next = root.URL.createObjectURL(f);   // a link to the file inside this tab only
      var probe = new root.Image();
      probe.onload = function () {
        var first = !W;
        var kept = boxes.map(function (b) { return toRows(b, W, H); });
        kept.forEach(function (k, i) { k.name = boxes[i].name; });
        if (url) { root.URL.revokeObjectURL(url); }
        url = next; W = probe.naturalWidth; H = probe.naturalHeight;
        boxes = (first ? saved.filter(function (e) { return e && e[BASE]; }) : kept).map(function (e) { return fromRows(e, W, H); });
        sel = -1; img.src = url; work.style.display = "block";
        ["stage", "bg", "grid", "info"].forEach(function (id) { doc.getElementById(id).style.display = "none"; });
        say("Picture " + W + "x" + H + ". Drag on the picture to draw a box; drag a box or its corners to fit it.");
        fit();
      };
      probe.onerror = function () { root.URL.revokeObjectURL(next); say("That picture could not be opened. Use a .jpg or .png screenshot."); };
      probe.src = next;
    }

    pick.onclick = function () { file.click(); };
    file.onchange = function () { open(file.files[0]); file.value = ""; };
    doc.addEventListener("dragover", function (ev) { ev.preventDefault(); });
    doc.addEventListener("drop", function (ev) { ev.preventDefault(); open(ev.dataTransfer && ev.dataTransfer.files[0]); });

    usual.onclick = function () {
      usualBoxes(W, H).forEach(function (u) {
        if (!boxes.some(function (b) { return b.name === u.name; })) { boxes.push(u); }
      });
      sel = -1; draw();
      say("Now drag the boxes so they cover your chat and whispers.");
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
      var link = doc.createElement("a");
      var href = root.URL.createObjectURL(new root.Blob([configText(boxes, W, H)], { type: "text/javascript" }));
      link.href = href; link.download = CONFIG_FILE;
      doc.body.appendChild(link); link.click(); doc.body.removeChild(link);
      root.setTimeout(function () { root.URL.revokeObjectURL(href); }, 1000);
      say("Downloaded " + CONFIG_FILE + ". Save it into the overlay folder, replacing the old one. In OBS, give both Privacy masks sources Width " + W +
        " and Height " + H + ", then press Refresh cache of current page on each.");
    };

    root.addEventListener("resize", fit);
    buttons();
  }

  var api = { BASE: BASE, NAMES: NAMES, scaled: scaled, toRows: toRows, fromRows: fromRows, rectFrom: rectFrom,
    dragBox: dragBox, usualBoxes: usualBoxes, configText: configText, start: start };
  if (typeof module !== "undefined" && module.exports) { module.exports = api; } else { root.WuberEditor = api; }
})(typeof window !== "undefined" ? window : this);
