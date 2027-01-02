/* The public download count: the pages come with a number, this asks for the newest one. Plain JS, no libraries. */
(function () {
  "use strict";
  var d = document, w = window;
  var ENDPOINT = "https://helper.wuber.io/v1/downloads";
  var EVERY_MS = 300000, WAIT_MS = 10000, COUNT_MS = 1400, TOO_MANY = 100000000;

  var spots = [].slice.call(d.querySelectorAll("[data-downloads]"));
  if (!spots.length || !w.fetch || !w.AbortController) return;
  var label = d.querySelector("[data-downloads-label]");
  var target = parseInt(spots[0].textContent.replace(/,/g, ""), 10), drawn = target;
  if (!(target >= 0)) return;
  var asked = 0, busy = false, frame = 0;

  var commas = function (n) { return String(n).replace(/\B(?=(\d{3})+$)/g, ","); };
  var draw = function (n) {
    drawn = n;
    spots.forEach(function (el) { el.textContent = commas(n); });
  };

  var show = function (total) {
    // only a whole, believable number that is higher than the one on the page
    if (!Number.isInteger(total) || total <= target || total >= TOO_MANY) return;
    target = total;
    if (label) label.setAttribute("aria-label", label.getAttribute("aria-label").replace(/^[\d,]+/, commas(total)));
    if (frame) w.cancelAnimationFrame(frame);
    frame = 0;
    if (!w.requestAnimationFrame || (w.matchMedia && w.matchMedia("(prefers-reduced-motion: reduce)").matches)) {
      draw(total);
      return;
    }
    var from = drawn, start = 0;
    var step = function (now) {
      start = start || now;
      var part = Math.min(1, (now - start) / COUNT_MS);
      draw(Math.round(from + (total - from) * (1 - Math.pow(1 - part, 3))));
      frame = part < 1 ? w.requestAnimationFrame(step) : 0;
    };
    frame = w.requestAnimationFrame(step);
  };

  // while the tab is in view: once at the start, then about every 5 minutes
  var ask = function () {
    if (busy || d.visibilityState === "hidden" || (asked && Date.now() - asked < EVERY_MS - 1000)) return;
    busy = true;
    asked = Date.now();
    var stop = new AbortController(), timer = setTimeout(function () { stop.abort(); }, WAIT_MS);
    fetch(ENDPOINT, { credentials: "omit", referrerPolicy: "no-referrer", signal: stop.signal })
      .then(function (res) { return res.status === 200 ? res.json() : null; })
      .then(function (data) { if (data) show(data.total); })
      .catch(function () { /* the number on the page stays */ })
      .then(function () { clearTimeout(timer); busy = false; });
  };

  d.addEventListener("visibilitychange", ask);
  setInterval(ask, EVERY_MS);
  if (d.readyState === "complete") ask();
  else w.addEventListener("load", ask);
})();
