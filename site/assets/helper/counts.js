(function (root) {
  "use strict";

  var REALMS = [
    { code: "EU-PvE", label: "EU PvE" },
    { code: "EU-PvP", label: "EU PvP" },
    { code: "EU-RP", label: "EU RP" },
    { code: "EU-HC", label: "EU Hardcore" },
    { code: "US-PvE", label: "US PvE" },
    { code: "US-PvP", label: "US PvP" },
    { code: "US-RP", label: "US RP" },
    { code: "US-HC", label: "US Hardcore" }
  ];

  var FACTIONS = [
    { code: "H", label: "Horde" },
    { code: "A", label: "Alliance" }
  ];

  var LIST_BASE = "https://helper.wuber.io/v1/list/";
  var FETCH_TIMEOUT_MS = 8000;

  function formatInt(n) {
    var v = typeof n === "number" && isFinite(n) && n > 0 ? Math.floor(n) : 0;
    return String(v).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  }

  function plural(n, word) {
    return formatInt(n) + " " + (n === 1 ? word : word + "s");
  }

  function countRoles(names) {
    var d = 0, r = 0, c = 0;
    if (!Array.isArray(names)) return { d: 0, r: 0, c: 0 };
    for (var i = 0; i < names.length; i++) {
      var entry = names[i];
      var role = entry && entry[1];
      if (role === "d") d++;
      else if (role === "c") c++;
      else if (role === "r") r++;
    }
    return { d: d, r: r, c: c };
  }

  function listTargets() {
    var targets = [];
    var order = 0;
    for (var i = 0; i < REALMS.length; i++) {
      for (var j = 0; j < FACTIONS.length; j++) {
        targets.push({
          order: order++,
          realm: REALMS[i].code,
          realmLabel: REALMS[i].label,
          factionCode: FACTIONS[j].code,
          faction: FACTIONS[j].label,
          url: LIST_BASE + encodeURIComponent(REALMS[i].code) + "/" + FACTIONS[j].code + ".json"
        });
      }
    }
    return targets;
  }

  function aggregateLists(items, totalExpected) {
    var totD = 0, totC = 0, totR = 0;
    var nonEmpty = [];
    for (var i = 0; i < items.length; i++) {
      var item = items[i];
      totD += item.counts.d;
      totC += item.counts.c;
      totR += item.counts.r;
      if (item.total > 0) nonEmpty.push(item);
    }
    nonEmpty.sort(function (a, b) {
      if (b.total !== a.total) return b.total - a.total;
      return (a.order || 0) - (b.order || 0);
    });
    return {
      okCount: items.length,
      expectedCount: totalExpected || (REALMS.length * FACTIONS.length),
      drivers: totD,
      clickers: totC,
      riders: totR,
      total: totD + totC + totR,
      activeLists: nonEmpty.length,
      nonEmpty: nonEmpty
    };
  }

  function statusLine(summary) {
    if (summary.okCount < summary.expectedCount) {
      return "Live from " + formatInt(summary.okCount) + " of " + formatInt(summary.expectedCount) +
        " public Helper lists right now (updated every 15 minutes).";
    }
    if (summary.activeLists > 0) {
      return "Live from all " + formatInt(summary.expectedCount) + " public Helper lists (" +
        plural(summary.activeLists, "active realm list") + ", updated every 15 minutes).";
    }
    return "Live from all " + formatInt(summary.expectedCount) + " public Helper lists (updated every 15 minutes).";
  }

  function fetchOne(target, fetchFn) {
    var ctrl = typeof AbortController === "function" ? new AbortController() : null;
    var timer = ctrl ? setTimeout(function () { ctrl.abort(); }, FETCH_TIMEOUT_MS) : null;
    var clear = function () { if (timer) { clearTimeout(timer); timer = null; } };
    var req;
    try {
      req = ctrl ? fetchFn(target.url, { signal: ctrl.signal }) : fetchFn(target.url);
    } catch (err) {
      clear();
      return Promise.reject(err);
    }
    return req
      .then(function (res) {
        if (!res || !res.ok) throw new Error("status " + (res ? res.status : "none"));
        return res.json();
      })
      .then(function (data) {
        clear();
        if (!data || data.v !== 1 || !Array.isArray(data.names)) {
          throw new Error("bad list");
        }
        var counts = countRoles(data.names);
        return {
          order: target.order,
          realm: target.realm,
          realmLabel: target.realmLabel,
          faction: target.faction,
          counts: counts,
          total: counts.d + counts.c + counts.r
        };
      }, function (err) {
        clear();
        throw err;
      });
  }

  function fetchAll(fetchFn) {
    var targets = listTargets();
    var tasks = targets.map(function (t) { return fetchOne(t, fetchFn); });
    return Promise.allSettled(tasks).then(function (results) {
      var ok = [];
      for (var i = 0; i < results.length; i++) {
        if (results[i].status === "fulfilled") ok.push(results[i].value);
      }
      return aggregateLists(ok, targets.length);
    });
  }

  function renderGrowingCard(card, summary) {
    var driversEl = card.querySelector('[data-growing-count="drivers"]');
    var clickersEl = card.querySelector('[data-growing-count="clickers"]');
    var ridersEl = card.querySelector('[data-growing-count="riders"]');
    var totalEl = card.querySelector('[data-growing-count="total"]');
    if (driversEl) driversEl.textContent = formatInt(summary.drivers);
    if (clickersEl) clickersEl.textContent = formatInt(summary.clickers);
    if (ridersEl) ridersEl.textContent = formatInt(summary.riders);
    if (totalEl) totalEl.textContent = formatInt(summary.total);

    var liveBlocks = card.querySelectorAll("[data-growing-live]");
    for (var i = 0; i < liveBlocks.length; i++) {
      liveBlocks[i].hidden = false;
    }

    var statusEl = card.querySelector("[data-growing-status]");
    if (statusEl) {
      statusEl.textContent = statusLine(summary);
      statusEl.hidden = false;
    }
  }

  function renderHelperBreakdown(box, summary, doc) {
    box.textContent = "";

    var lead = doc.createElement("p");
    lead.className = "growing-summary";
    var strong = doc.createElement("strong");
    strong.textContent = "On the list now: " +
      plural(summary.drivers, "driver") + ", " +
      plural(summary.clickers, "clicker") + ", " +
      plural(summary.riders, "rider");
    lead.appendChild(strong);
    box.appendChild(lead);

    if (summary.nonEmpty.length > 0) {
      var wrap = doc.createElement("div");
      wrap.className = "table-wrap";
      var table = doc.createElement("table");
      table.className = "growing-table";

      var thead = doc.createElement("thead");
      var hr = doc.createElement("tr");
      var headers = [
        { text: "Realm", num: false },
        { text: "Side", num: false },
        { text: "Drivers", num: true },
        { text: "Clickers", num: true },
        { text: "Riders", num: true }
      ];
      for (var h = 0; h < headers.length; h++) {
        var th = doc.createElement("th");
        th.setAttribute("scope", "col");
        th.textContent = headers[h].text;
        if (headers[h].num) th.className = "num";
        hr.appendChild(th);
      }
      thead.appendChild(hr);
      table.appendChild(thead);

      var tbody = doc.createElement("tbody");
      for (var i = 0; i < summary.nonEmpty.length; i++) {
        var item = summary.nonEmpty[i];
        var tr = doc.createElement("tr");
        var cells = [
          { text: item.realmLabel || item.realm, num: false },
          { text: item.faction, num: false },
          { text: formatInt(item.counts.d), num: true },
          { text: formatInt(item.counts.c), num: true },
          { text: formatInt(item.counts.r), num: true }
        ];
        for (var k = 0; k < cells.length; k++) {
          var td = doc.createElement("td");
          td.textContent = cells[k].text;
          if (cells[k].num) td.className = "num";
          tr.appendChild(td);
        }
        tbody.appendChild(tr);
      }
      table.appendChild(tbody);
      wrap.appendChild(table);
      box.appendChild(wrap);
    }

    box.hidden = false;
  }

  function run(doc, fetchFn) {
    if (!doc || typeof fetchFn !== "function" || typeof Promise !== "function" || typeof Promise.allSettled !== "function") {
      return Promise.resolve(null);
    }
    var cards = doc.querySelectorAll("[data-growing]");
    var box = doc.getElementById("helper-counts");
    if ((!cards || cards.length === 0) && !box) {
      return Promise.resolve(null);
    }
    return fetchAll(fetchFn).then(function (summary) {
      if (!summary || summary.okCount === 0) return summary;
      for (var i = 0; i < cards.length; i++) {
        renderGrowingCard(cards[i], summary);
      }
      if (box) {
        renderHelperBreakdown(box, summary, doc);
      }
      return summary;
    });
  }

  if (typeof module === "object" && module.exports) {
    module.exports = {
      REALMS: REALMS,
      FACTIONS: FACTIONS,
      LIST_BASE: LIST_BASE,
      formatInt: formatInt,
      plural: plural,
      countRoles: countRoles,
      listTargets: listTargets,
      aggregateLists: aggregateLists,
      statusLine: statusLine,
      fetchAll: fetchAll,
      renderGrowingCard: renderGrowingCard,
      renderHelperBreakdown: renderHelperBreakdown,
      run: run
    };
  } else if (typeof document !== "undefined" && typeof fetch === "function") {
    run(document, fetch);
  }
})(typeof globalThis !== "undefined" ? globalThis : this);
