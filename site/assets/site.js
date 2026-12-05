/* Wuber website: reveals, copy buttons, the portal pause, the dispatch preview and the two tools. No libraries. */
(function () {
  "use strict";
  var d = document, root = d.documentElement;
  var still = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  window.WUBER_READY = true;

  // short reveals; everything is visible without this script
  var reveals = [].slice.call(d.querySelectorAll(".reveal, .pop"));
  if ("IntersectionObserver" in window && !still) {
    var io = new IntersectionObserver(function (es) {
      es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add("in"); io.unobserve(e.target); } });
    }, { rootMargin: "0px 0px -8% 0px" });
    reveals.forEach(function (el) { io.observe(el); });
  } else {
    reveals.forEach(function (el) { el.classList.add("in"); });
  }

  // the portal turns only while it is on screen
  var hero = d.querySelector(".hero");
  if (hero && "IntersectionObserver" in window) {
    new IntersectionObserver(function (es) { hero.classList.toggle("paused", !es[0].isIntersecting); }).observe(hero);
  }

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
})();
