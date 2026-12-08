(function () {
  var box = document.getElementById("helper-counts");
  if (!box || typeof fetch !== "function") return;

  var realms = ["EU-PvE", "EU-PvP", "EU-RP", "EU-HC", "US-PvE", "US-PvP", "US-RP", "US-HC"];
  var factions = [
    { code: "H", label: "Horde" },
    { code: "A", label: "Alliance" }
  ];

  function countRoles(names) {
    var d = 0, r = 0, c = 0;
    for (var i = 0; i < names.length; i++) {
      var role = names[i] && names[i][1];
      if (role === "d") d++;
      else if (role === "c") c++;
      else if (role === "r") r++;
    }
    return { d: d, r: r, c: c };
  }

  function plural(n, word) {
    return n + " " + (n === 1 ? word : word + "s");
  }

  var tasks = [];
  realms.forEach(function (realm) {
    factions.forEach(function (fac) {
      var url = "https://helper.wuber.io/v1/list/" + encodeURIComponent(realm) + "/" + fac.code + ".json";
      tasks.push(
        fetch(url)
          .then(function (res) {
            if (!res.ok) throw new Error("status " + res.status);
            return res.json();
          })
          .then(function (data) {
            if (!data || data.v !== 1 || !Array.isArray(data.names)) {
              throw new Error("bad list");
            }
            return { realm: realm, faction: fac.label, counts: countRoles(data.names), total: data.names.length };
          })
      );
    });
  });

  Promise.allSettled(tasks).then(function (results) {
    var ok = [];
    var totD = 0, totR = 0, totC = 0;
    results.forEach(function (res) {
      if (res.status === "fulfilled") {
        ok.push(res.value);
        totD += res.value.counts.d;
        totR += res.value.counts.r;
        totC += res.value.counts.c;
      }
    });
    if (ok.length === 0) return;

    var lead = document.createElement("p");
    var strong = document.createElement("strong");
    strong.textContent = "On the list now: " + plural(totD, "driver") + ", " + plural(totR, "rider") + ", " + plural(totC, "clicker");
    lead.appendChild(strong);
    box.appendChild(lead);

    var nonEmpty = ok.filter(function (item) { return item.total > 0; });
    if (nonEmpty.length > 0) {
      var ul = document.createElement("ul");
      nonEmpty.forEach(function (item) {
        var li = document.createElement("li");
        li.textContent = item.realm + " " + item.faction + ": " + plural(item.counts.d, "driver") + ", " + plural(item.counts.r, "rider") + ", " + plural(item.counts.c, "clicker");
        ul.appendChild(li);
      });
      box.appendChild(ul);
    }

    box.hidden = false;
  });
})();
