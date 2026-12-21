/* Wuber Helper website "Take me off" form. Plain JS, no libraries. */
(function () {
  "use strict";
  var form = document.getElementById("takeoff-form");
  var result = document.getElementById("takeoff-result");
  if (!form || !result) return;

  var nameInput = form.querySelector('[name="name"]');
  var realmSelect = form.querySelector('[name="realm"]');
  var submitBtn = form.querySelector('[type="submit"]');
  var ENDPOINT = "https://helper.wuber.io/v1/takeoff";

  var MSG_DONE = "Taken off. The list changes within about 20 minutes.";
  var MSG_BAD_NAME = "That is not a character name: two words, letters only.";
  var MSG_RATE_LIMIT = "Too many tries from here. Try again in an hour.";
  var MSG_ERROR = "Could not reach the list. Try again later.";

  form.addEventListener("submit", function (ev) {
    ev.preventDefault();
    var name = nameInput ? String(nameInput.value || "").trim() : "";
    var realm = realmSelect ? String(realmSelect.value || "") : "";
    if (submitBtn) submitBtn.disabled = true;
    result.textContent = "Sending...";

    return fetch(ENDPOINT, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ name: name, realm: realm })
    })
      .then(function (res) {
        if (res.status === 400) {
          result.textContent = MSG_BAD_NAME;
          return;
        }
        if (res.status === 429) {
          result.textContent = MSG_RATE_LIMIT;
          return;
        }
        if (!res.ok) {
          result.textContent = MSG_ERROR;
          return;
        }
        return res.json().then(function (data) {
          result.textContent = data && data.ok === true ? MSG_DONE : MSG_ERROR;
        });
      })
      .catch(function () {
        result.textContent = MSG_ERROR;
      })
      .then(function () {
        if (submitBtn) submitBtn.disabled = false;
      });
  });

  if (submitBtn) submitBtn.disabled = false;
})();
