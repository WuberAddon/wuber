/* The bug report page (wuber.io/bug): paste, Send, done. Plain JS, no libraries. */
(function () {
  "use strict";
  var d = document;
  var form = d.getElementById("bug-form"), report = d.getElementById("bug-report"), note = d.getElementById("bug-note");
  var send = d.getElementById("bug-send"), hint = d.getElementById("bug-hint"), error = d.getElementById("bug-error");
  var done = d.getElementById("bug-done");
  if (!form || !report || !note || !send || !done) return;

  var ENDPOINT = "https://helper.wuber.io/v1/bug";
  var MAX_REPORT = 150000; // the service takes no more
  var WAIT_MS = 20000;
  var ID = /^WB-[0-9A-Z]{4}$/;
  // the first lines of a report: "Wuber bug report", "Wuber 3.0.0"
  var KNOWN = /^[^\w\n]{0,10}Wuber(?: bug report\b|[^\w\n]{1,10}v?\d{1,3}\.\d)/im;

  var IS_REPORT = "This is a Wuber bug report. Now press Send.";
  var IS_CUT = "This is very long. We will send the first part. Now press Send.";
  var NOT_REPORT = "This is not a Wuber bug report, but you can still send it. To get a report: open Wuber in the game, go to Settings and press Bug report.";
  var EMPTY = "Paste your bug report first, or write what went wrong.";
  var WAIT = "You sent a lot in a short time. Please wait one minute, then press Send again.";
  var TOMORROW = "You sent a lot today. Please send this one tomorrow, or ask in #help on our Discord.";
  var DOWN = "We can't take your report right now. Your text is still here. Try again later, or paste it in #help on our Discord.";

  var isReport = function (text) { return KNOWN.test(text.slice(0, 2000)); };
  var say = function (el, text) { if (el.textContent !== text) el.textContent = text; };

  var look = function () {
    var text = report.value, known = isReport(text);
    say(error, "");
    say(hint, !text.trim() ? "" : text.length > MAX_REPORT ? IS_CUT : known ? IS_REPORT : NOT_REPORT);
    hint.classList.toggle("ok", known);
  };

  // Ctrl+V works anywhere on the page. A whole report always goes into the big box and replaces what is there.
  d.addEventListener("paste", function (ev) {
    if (form.hidden || !ev.clipboardData) return;
    var text = ev.clipboardData.getData("text/plain");
    if (!text) return;
    var typing = ev.target === report || ev.target === note;
    if (typing && !isReport(text)) return;
    ev.preventDefault();
    if (send.disabled) return;
    report.value = text;
    report.scrollTop = 0;
    look();
    send.focus();
  });
  report.addEventListener("input", look);
  note.addEventListener("input", function () { say(error, ""); });

  // the first part of a text, never half a letter
  var cut = function (text) {
    if (text.length <= MAX_REPORT) return text;
    var c = text.charCodeAt(MAX_REPORT - 1);
    return text.slice(0, c >= 0xD800 && c <= 0xDBFF ? MAX_REPORT - 1 : MAX_REPORT);
  };

  var busy = function (on) {
    send.disabled = on;
    send.textContent = on ? "Sending..." : "Send";
    report.readOnly = note.readOnly = on;
  };

  form.addEventListener("submit", function (ev) {
    ev.preventDefault();
    if (send.disabled) return;
    say(error, "");
    if (!report.value.trim() && !note.value.trim()) {
      say(error, EMPTY);
      report.focus();
      return;
    }
    busy(true);
    var stop = new AbortController(), timer = setTimeout(function () { stop.abort(); }, WAIT_MS);
    fetch(ENDPOINT, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ v: 1, report: cut(report.value), note: note.value }),
      credentials: "omit",
      signal: stop.signal
    })
      .then(function (res) { return res.json(); })
      .then(function (data) {
        if (data && data.ok === true && ID.test(data.id)) {
          d.getElementById("bug-id").textContent = data.id;
          report.value = note.value = "";
          form.hidden = true;
          done.hidden = false;
          d.getElementById("bug-thanks").focus();
          return;
        }
        var why = data && data.why;
        say(error, why === "wait" ? WAIT : why === "tomorrow" ? TOMORROW : why === "empty" ? EMPTY : DOWN);
      })
      .catch(function () { say(error, DOWN); })
      .then(function () {
        clearTimeout(timer);
        busy(false);
        if (!form.hidden) send.focus();
      });
  });

  busy(false);
  look();
})();
