/* The Pioneer Driver page (wuber.io/pioneer): paste, one button, the number. Plain JS, no libraries. */
(function () {
  "use strict";
  var d = document;
  var form = d.getElementById("pio-form"), box = d.getElementById("pio-claim"), send = d.getElementById("pio-send");
  var hint = d.getElementById("pio-hint"), error = d.getElementById("pio-error"), done = d.getElementById("pio-done");
  if (!form || !box || !send || !done) return;

  var ENDPOINT = "https://helper.wuber.io/v1/pioneer";
  var MAX_CLAIM = 1000; // the service takes no more
  var WAIT_MS = 20000;
  var KNOWN = /^\s*Wuber Pioneer claim \d+\s*$/m;

  var IS_CLAIM = "That's it. Now press the button.";
  var NOT_CLAIM = "This is not the text from Wuber. In the game, open Drive, click Claim and press Ctrl+C.";
  var TOO_FEW = "A Pioneer place needs 420 confirmed summons. Keep driving!";
  var WAIT = "That was a lot in a short time. Please wait one minute, then press the button again.";
  var TOMORROW = "That was a lot for one day. Please come back tomorrow.";
  var DOWN = "We can't take claims right now. Please try again later. Your Claim button in Wuber stays until you press Done there.";

  var isClaim = function (text) { return text.length <= MAX_CLAIM && KNOWN.test(text); };
  var say = function (el, text) { if (el.textContent !== text) el.textContent = text; };

  var look = function () {
    var text = box.value.trim(), known = isClaim(text);
    say(error, "");
    say(hint, !text ? "" : known ? IS_CLAIM : NOT_CLAIM);
    hint.classList.toggle("ok", known);
  };

  // Ctrl+V works anywhere on the page, and replaces what is in the box
  d.addEventListener("paste", function (ev) {
    if (form.hidden || !ev.clipboardData) return;
    var text = ev.clipboardData.getData("text/plain");
    if (!text || (ev.target === box && !isClaim(text))) return;
    ev.preventDefault();
    if (send.disabled) return;
    box.value = text.slice(0, MAX_CLAIM + 1);
    look();
    if (isClaim(text)) send.focus();
  });
  box.addEventListener("input", look);

  var busy = function (on) {
    send.disabled = on;
    send.textContent = on ? "One moment..." : "Claim my place";
    box.readOnly = on;
  };

  var show = function (title, name, more) {
    say(d.getElementById("pio-title"), title);
    say(d.getElementById("pio-name"), name);
    say(d.getElementById("pio-more"), more);
    form.hidden = true;
    done.hidden = false;
    d.getElementById("pio-title").focus();
  };

  form.addEventListener("submit", function (ev) {
    ev.preventDefault();
    if (send.disabled) return;
    look();
    if (!isClaim(box.value.trim())) {
      say(error, NOT_CLAIM);
      say(hint, "");
      box.focus();
      return;
    }
    busy(true);
    var stop = new AbortController(), timer = setTimeout(function () { stop.abort(); }, WAIT_MS);
    fetch(ENDPOINT, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ v: 1, claim: box.value.trim() }),
      credentials: "omit",
      signal: stop.signal
    })
      .then(function (res) { return res.json(); })
      .then(function (data) {
        data = data || {};
        if (data.ok === true && Number.isInteger(data.no) && typeof data.name === "string") {
          return show("You're Pioneer #" + data.no + "!", data.name, "Your badge shows with the next Wuber update. You can press Done in Wuber now.");
        }
        if (data.ok === true && data.look) {
          return show("Thank you! We'll have a look.", "", "Come back in a few days and paste it again to see your number. You can press Done in Wuber now.");
        }
        if (data.ok === true && data.full) {
          return show("All 1,000 Pioneer places are taken.", "", "Thank you for driving! Your summons still count for your driver titles.");
        }
        if (data.ok === true && data.declined) {
          return show("This one did not get a place.", "", "Do you think that's wrong? Tell us at wuber.io/bug.");
        }
        var why = data.why;
        say(error, why === "wait" ? WAIT : why === "tomorrow" ? TOMORROW : why === "too_few" ? TOO_FEW : why === "bad_claim" ? NOT_CLAIM : DOWN);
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
