/* Wuber website: reveals, copy buttons, the dispatch preview and the two tools. No libraries. */
(function () {
  "use strict";
  var d = document, root = d.documentElement;
  var still = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  window.WUBER_READY = true;

  // short reveals (a slide, never hidden); everything is visible without this script
  var reveals = [].slice.call(d.querySelectorAll(".reveal, .pop"));
  if ("IntersectionObserver" in window && !still) {
    var io = new IntersectionObserver(function (es) {
      es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add("in"); io.unobserve(e.target); } });
    }, { rootMargin: "0px 0px -8% 0px" });
    reveals.forEach(function (el) { io.observe(el); });
  } else {
    reveals.forEach(function (el) { el.classList.add("in"); });
  }

  // hero magic: embers, motes drawn into the portal and a pointer trail; nothing of it runs when motion is reduced
  (function () {
  var hero = d.querySelector(".hero"), stage = hero && hero.querySelector(".stage");
  if (!hero || !stage || still || !window.requestAnimationFrame) return;
    var cv = d.createElement("canvas"), g = cv.getContext("2d"), mc = d.createElement("canvas"), mg = mc.getContext("2d");
    cv.className = "fx"; cv.setAttribute("aria-hidden", "true"); hero.insertBefore(cv, hero.firstChild);
    // the motes spiral into the swirl on their own canvas, between the swirl and the crest
    mc.className = "motes"; stage.insertBefore(mc, stage.querySelector(".crest"));
    var COL = ["205,125,245", "136,63,218", "164,232,92"], ps = [], W = 0, H = 0, R = 1, S = 0, M = 0;
    var on = false, seen = true, raf = 0, last = 0, trail = 0, lx = -99, ly = -99, small = false;
    var size = function () {
      W = hero.clientWidth; H = hero.clientHeight; small = W < 640;
      R = Math.min(window.devicePixelRatio || 1, small ? 1.5 : 2);
      cv.width = W * R; cv.height = H * R; g.setTransform(R, 0, 0, R, 0, 0);
      S = stage.clientWidth; M = S * 1.3;
      mc.width = M * R; mc.height = M * R; mg.setTransform(R, 0, 0, R, 0, 0);
    };
    var rnd = function (a, b) { return a + Math.random() * (b - a); };
    var add = function (k, x, y) {
      if (ps.length >= 60) return;
      var p = { k: k, t: 0, c: COL[Math.random() < .3 ? 2 : Math.random() < .5 ? 0 : 1] };
      if (k === 0) { p.x = rnd(0, W); p.y = y; p.v = rnd(10, 28); p.r = rnd(.8, 2.2); p.w = rnd(0, 6); p.a = rnd(.25, .55); }
      else if (k === 1) { p.d = rnd(.4, .55) * S; p.o = rnd(0, 6.3); p.v = rnd(.08, .14) * S; p.r = rnd(1.6, 3); p.a = .9; p.c = Math.random() < .33 ? COL[2] : "214,184,255"; }
      else { p.x = x; p.y = y; p.vx = rnd(-30, 30); p.vy = rnd(-30, 20); p.r = rnd(1, 2.2); p.a = .8; p.c = Math.random() < .25 ? COL[2] : COL[0]; trail++; }
      ps.push(p);
    };
    var dot = function (x, y, r, c, a, h) {
      h = h || g;
      h.fillStyle = "rgba(" + c + "," + a * .22 + ")"; h.beginPath(); h.arc(x, y, r * 3, 0, 6.3); h.fill();
      h.fillStyle = "rgba(" + c + "," + a + ")"; h.beginPath(); h.arc(x, y, r, 0, 6.3); h.fill();
    };
    var frame = function (t) {
      raf = 0; if (!on) return;
      var dt = last ? Math.min((t - last) / 1000, .05) : 0, ne = 0, nm = 0, i, p, f;
      last = t;
      for (i = 0; i < ps.length; i++) { if (ps[i].k === 0) ne++; else if (ps[i].k === 1) nm++; }
      if (ne < (small ? 16 : 28) && Math.random() < .3) add(0, 0, H + 6);
      if (nm < (small ? 6 : 10) && Math.random() < .2) add(1);
      g.clearRect(0, 0, W, H); g.globalCompositeOperation = "lighter";
      mg.clearRect(0, 0, M, M); mg.globalCompositeOperation = "lighter";
      for (i = ps.length - 1; i >= 0; i--) {
        p = ps[i]; p.t += dt;
        if (p.k === 0) {
          p.y -= p.v * dt; f = Math.min(1, p.t, p.y / (H * .5));
          if (p.y < 0) f = -1; else dot(p.x + Math.sin(p.t + p.w) * 8, p.y, p.r, p.c, p.a * f);
        } else if (p.k === 1) {
          p.d -= p.v * dt; p.o -= dt * 60 / (p.d + 30);
          f = Math.min(1, p.t * 2, (p.d - S * .05) / (S * .1));
          if (p.d < S * .05) f = -1; else dot(M / 2 + Math.cos(p.o) * p.d, M / 2 + Math.sin(p.o) * p.d, p.r * (.4 + p.d / S), p.c, p.a * f, mg);
        } else {
          p.x += p.vx * dt; p.y += p.vy * dt; f = 1 - p.t / .6;
          if (f <= 0) { f = -1; trail--; } else dot(p.x, p.y, p.r * f, p.c, p.a * f);
        }
        if (f < 0) { ps[i] = ps[ps.length - 1]; ps.pop(); }
      }
      raf = requestAnimationFrame(frame);
    };
    var run = function () {
      var want = seen && !d.hidden && !cv.hidden;
      hero.classList.toggle("rest", !want);
      if (want && !on) { on = true; last = 0; raf = requestAnimationFrame(frame); }
      else if (!want && on) { on = false; if (raf) cancelAnimationFrame(raf); raf = 0; }
    };
    size();
    for (var k = 0; k < (small ? 10 : 18); k++) add(0, 0, rnd(0, H));
    var sz = 0;
    window.addEventListener("resize", function () { if (!sz) sz = setTimeout(function () { sz = 0; size(); }, 150); });
    window.addEventListener("load", size);
    if ("IntersectionObserver" in window) new IntersectionObserver(function (es) { seen = es[0].isIntersecting; run(); }).observe(hero);
    d.addEventListener("visibilitychange", run);
    var mq = window.matchMedia("(prefers-reduced-motion: reduce)");
    if (mq.addEventListener) mq.addEventListener("change", function () { cv.hidden = mc.hidden = mq.matches; ps = []; run(); });
    if (window.matchMedia("(pointer: fine)").matches) {
      hero.addEventListener("pointermove", function (e) {
        if (e.pointerType === "touch" || !on || trail >= 16) return;
        var b = hero.getBoundingClientRect(), x = e.clientX - b.left, y = e.clientY - b.top;
        if (Math.abs(x - lx) + Math.abs(y - ly) < 10) return;
        lx = x; ly = y; add(2, x, y);
      });
    }
    run();
  })();

  // copy buttons
  function copy(text, btn) {
    var done = function () {
      btn.classList.add("done");
      var tag = btn.querySelector(".cmd-tag") || btn, old = tag.textContent;
      tag.textContent = "Copied";
      setTimeout(function () { tag.textContent = old; btn.classList.remove("done"); }, 1400);
    };
    if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(text).then(done, function () {});
    else { var t = d.createElement("textarea"); t.value = text; d.body.appendChild(t); t.select(); try { d.execCommand("copy"); done(); } catch (e) {} t.remove(); }
  }
  d.addEventListener("click", function (ev) {
    var b = ev.target.closest("[data-copy], [data-copy-from]");
    if (!b) return;
    var text = b.getAttribute("data-copy");
    if (text === null) { var src = d.getElementById(b.getAttribute("data-copy-from")); text = src ? (src.value || src.textContent) : ""; }
    copy(text, b);
  });

  // a video card: nothing comes from YouTube until a click puts its player in the picture's place
  function playVideo(box, start) {
    var vid = box.getAttribute("data-video") || "";
    if (!/^[A-Za-z0-9_-]{11}$/.test(vid)) return;
    var pic = box.querySelector(".video-pic"), card = box.querySelector(".video-card"), f = d.createElement("iframe");
    f.title = "Video: " + (box.getAttribute("data-title") || "");
    f.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen";
    f.allowFullscreen = true;
    f.referrerPolicy = "strict-origin-when-cross-origin"; // YouTube's player refuses a page that sends no referrer
    f.src = "https://www.youtube-nocookie.com/embed/" + vid + "?autoplay=1&playsinline=1&rel=0" + (start ? "&start=" + start : "");
    if (card.tagName === "A") { // the link becomes a plain box, so a press on the title no longer leaves the page
      var plain = d.createElement("div"), say = card.querySelector(".video-title .sr");
      if (say) say.remove();
      plain.className = card.className;
      while (card.firstChild) plain.appendChild(card.firstChild);
      card.replaceWith(plain);
    }
    pic.textContent = ""; pic.appendChild(f); // (a new player for each chapter: the Back button stays as it was)
    f.focus();
  }
  d.addEventListener("click", function (ev) {
    var a = ev.target.closest(".video a");
    if (!a || ev.button || ev.ctrlKey || ev.metaKey || ev.shiftKey || ev.altKey) return;
    ev.preventDefault();
    var box = a.closest(".video");
    playVideo(box, parseInt(a.getAttribute("data-start"), 10) || 0);
    if (a.hasAttribute("data-start")) box.scrollIntoView({ block: "nearest" });
  });

  // the dispatch preview (simulated; the plain page shows the finished ride)
  var box = d.getElementById("dispatch");
  if (box) {
    var SCRIPTS = JSON.parse(d.getElementById("dispatch-data").textContent);
    var feed = box.querySelector(".feed"), go = box.querySelector("[data-go]"), seg = box.querySelectorAll(".seg button");
    var meter = { status: box.querySelector("[data-m=status]"), fare: box.querySelector("[data-m=fare]"), place: box.querySelector("[data-m=place]"),
      clicks: box.querySelector("[data-m=clicks]"), count: box.querySelector("[data-m=count]"), title: box.querySelector("[data-m=title]"), head: box.querySelector("[data-m=head]") };
    var mode = "rider", timers = [];
    var stop = function () { timers.forEach(clearTimeout); timers = []; };
    var draw = function (s, upto) {
      feed.innerHTML = "";
      s.steps.forEach(function (st, i) {
        var li = d.createElement("li");
        li.className = i < upto ? "done" : i === upto ? "now" : "todo";
        li.innerHTML = '<span class="dot" aria-hidden="true"></span><span class="t"></span><span class="clock"></span>';
        li.querySelector(".t").textContent = st.t;
        var dd = d.createElement("span"); dd.className = "d"; dd.textContent = st.d; li.querySelector(".t").appendChild(dd);
        li.querySelector(".clock").textContent = i <= upto ? st.c : "";
        feed.appendChild(li);
      });
      var last = s.steps[Math.min(upto, s.steps.length - 1)];
      meter.head.textContent = s.head;
      meter.status.textContent = upto < 0 ? s.idle : last.m;
      meter.fare.textContent = s.fare; meter.place.textContent = s.place;
      meter.clicks.textContent = (upto < 0 ? s.clicks0 : last.k) + " of 2";
      var n = upto >= s.steps.length - 1 ? s.count1 : s.count0;
      meter.count.textContent = n; meter.title.textContent = n >= 10 ? "Cabbie" : "Learner";
      go.textContent = upto >= s.steps.length - 1 ? "Run it again" : s.go;
    };
    var tick = function (el, from, to) {
      if (still) { el.textContent = to; return; }
      var n = from; var step = function () { n += 1; el.textContent = n; if (n < to) timers.push(setTimeout(step, 90)); };
      timers.push(setTimeout(step, 90));
    };
    var run = function () {
      stop();
      var s = SCRIPTS[mode];
      if (still) { draw(s, s.steps.length - 1); return; }
      draw(s, -1);
      s.steps.forEach(function (_, i) {
        timers.push(setTimeout(function () {
          draw(s, i);
          if (i === s.steps.length - 1 && s.count1 > s.count0) { meter.count.textContent = s.count0; tick(meter.count, s.count0, s.count1); }
        }, 650 + i * 950));
      });
    };
    seg.forEach(function (b) {
      b.addEventListener("click", function () {
        seg.forEach(function (o) { o.setAttribute("aria-pressed", o === b ? "true" : "false"); });
        mode = b.getAttribute("data-mode"); stop(); draw(SCRIPTS[mode], -1);
      });
    });
    go.addEventListener("click", run);
    draw(SCRIPTS[mode], -1);
  }

  // gold calculator (an estimate; the reader fills in every number)
  var calc = d.getElementById("calc");
  if (calc) {
    var val = function (n) { var v = parseFloat(calc.querySelector("[name=" + n + "]").value); return isFinite(v) && v >= 0 ? v : 0; };
    var money = function (copper) {
      copper = Math.round(copper); var g = Math.floor(copper / 10000), s = Math.floor(copper % 10000 / 100);
      return (g ? g + "g " : "") + s + "s";
    };
    var upd = function () {
      var price = val("gold") * 10000 + val("silver") * 100, per = val("per"), hours = val("hours"), share = Math.min(100, val("share")), tip = val("tips");
      var gross = price * per * (1 + tip / 100), mine = gross * (1 - share / 100);
      calc.querySelector("[data-o=hour]").textContent = "about " + money(gross);
      calc.querySelector("[data-o=mine]").textContent = "about " + money(mine);
      calc.querySelector("[data-o=shift]").textContent = "about " + money(mine * hours);
      calc.querySelector("[data-o=shards]").textContent = Math.ceil(per * hours);
    };
    calc.addEventListener("input", upd); upd();
  }

  // advert and macro builder
  var bark = d.getElementById("bark");
  if (bark) {
    var f = function (n) { return (bark.querySelector("[name=" + n + "]").value || "").trim(); };
    var build = function () {
      var place = f("place") || "Orgrimmar", price = f("price") || "50s", word = f("word") || "summon";
      bark.querySelector("#bark-ad").textContent = "WTS summons to " + place + ", " + price + ". Whisper me \"" + word + " " + place.toLowerCase().split(" ")[0] + "\". Pay after you land. [Wuber]";
      bark.querySelector("#bark-reply").textContent = "Hi, summon to " + place + " is " + price + ". Accept my invite, then click the portal when it pops up. Pay in the trade window after you land.";
      bark.querySelector("#bark-macro").textContent = "/cast Ritual of Summoning\n/p Summoning %t to " + place + ". Clickers, please click the portal.";
    };
    bark.addEventListener("input", build); build();
  }

  // mobile navigation drawer
  var topBar = d.querySelector(".top"), navBtn = d.querySelector(".nav-toggle"), mainNav = d.getElementById("main-nav");
  if (topBar && navBtn && mainNav) {
    var setNav = function (open) {
      topBar.classList.toggle("nav-open", open);
      navBtn.setAttribute("aria-expanded", open ? "true" : "false");
      navBtn.setAttribute("aria-label", open ? "Close menu" : "Open menu");
    };
    navBtn.addEventListener("click", function () { setNav(!topBar.classList.contains("nav-open")); });
    mainNav.addEventListener("click", function (ev) { if (ev.target.closest("a")) setNav(false); });
    d.addEventListener("keydown", function (ev) { if (ev.key === "Escape") setNav(false); });
  }
})();
