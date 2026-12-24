#!/usr/bin/env node
// SPDX-License-Identifier: GPL-3.0-only
// Unit tests for site/assets/helper/counts.js (no external packages).
"use strict";

const assert = require("assert");
const fs = require("fs");
const path = require("path");

const countsPath = path.resolve(__dirname, "..", "site", "assets", "helper", "counts.js");
const counts = require(countsPath);

function makeElement(tag, attrs) {
  const el = {
    tagName: tag.toUpperCase(),
    attrs: Object.assign({}, attrs || {}),
    children: [],
    className: (attrs && attrs.class) || "",
    hidden: Boolean(attrs && attrs.hidden),
    _text: "",
    get textContent() {
      if (this.children.length === 0) return this._text;
      return this.children.map((c) => c.textContent).join("");
    },
    set textContent(v) {
      this.children = [];
      this._text = String(v);
    },
    setAttribute(k, v) {
      this.attrs[k] = String(v);
    },
    getAttribute(k) {
      return Object.prototype.hasOwnProperty.call(this.attrs, k) ? this.attrs[k] : null;
    },
    appendChild(child) {
      this.children.push(child);
      return child;
    },
    querySelector(sel) {
      return this.querySelectorAll(sel)[0] || null;
    },
    querySelectorAll(sel) {
      const out = [];
      const match = (node) => {
        if (sel === "[data-growing]") return node.getAttribute("data-growing") !== null;
        if (sel === "[data-growing-live]") return node.getAttribute("data-growing-live") !== null;
        if (sel === "[data-growing-status]") return node.getAttribute("data-growing-status") !== null;
        if (sel === "[data-growing-fallback]") return node.getAttribute("data-growing-fallback") !== null;
        const m = sel.match(/^\[data-growing-count="([^"]+)"\]$/);
        if (m) return node.getAttribute("data-growing-count") === m[1];
        return false;
      };
      const walk = (node) => {
        for (const c of node.children) {
          if (match(c)) out.push(c);
          walk(c);
        }
      };
      walk(this);
      return out;
    },
  };
  return el;
}

function makeFakeDoc(includeBreakdown) {
  const root = makeElement("body");
  const card = makeElement("section", { "data-growing": includeBreakdown ? "helper" : "home" });
  const liveD = makeElement("div", { "data-growing-live": "", hidden: true });
  const numD = makeElement("dd", { "data-growing-count": "drivers" });
  numD.textContent = "—";
  liveD.appendChild(numD);

  const liveC = makeElement("div", { "data-growing-live": "", hidden: true });
  const numC = makeElement("dd", { "data-growing-count": "clickers" });
  numC.textContent = "—";
  liveC.appendChild(numC);

  const liveR = makeElement("div", { "data-growing-live": "", hidden: true });
  const numR = makeElement("dd", { "data-growing-count": "riders" });
  numR.textContent = "—";
  liveR.appendChild(numR);

  const status = makeElement("p", { "data-growing-status": "", hidden: true });
  const fallback = makeElement("p", { "data-growing-fallback": "", hidden: true });
  card.appendChild(liveD);
  card.appendChild(liveC);
  card.appendChild(liveR);
  card.appendChild(status);
  card.appendChild(fallback);
  root.appendChild(card);

  let box = null;
  if (includeBreakdown) {
    box = makeElement("div", { id: "helper-counts", hidden: true });
    card.appendChild(box);
  }

  return {
    root,
    card,
    liveBlocks: [liveD, liveC, liveR],
    nums: { drivers: numD, clickers: numC, riders: numR },
    status,
    fallback,
    box,
    doc: {
      createElement: (tag) => makeElement(tag),
      querySelectorAll: (sel) => root.querySelectorAll(sel),
      getElementById: (id) => (box && id === "helper-counts" ? box : null),
    },
  };
}

function collectTags(el, tag, out) {
  out = out || [];
  if (el.tagName === tag.toUpperCase()) out.push(el);
  for (const ch of el.children) collectTags(ch, tag, out);
  return out;
}

async function runTests() {
  // 1. Pure helpers
  assert.strictEqual(counts.formatInt(0), "0");
  assert.strictEqual(counts.formatInt(-5), "0");
  assert.strictEqual(counts.formatInt(42), "42");
  assert.strictEqual(counts.formatInt(1234), "1,234");
  assert.strictEqual(counts.formatInt(62194), "62,194");
  assert.strictEqual(counts.plural(1, "driver"), "1 driver");
  assert.strictEqual(counts.plural(0, "driver"), "0 drivers");
  assert.strictEqual(counts.plural(1200, "rider"), "1,200 riders");

  assert.deepStrictEqual(
    counts.countRoles([
      ["SecretWarlock", "d", 100],
      ["SecretClicker", "c", 101],
      ["SecretRider", "r", 102],
      ["UnknownRole", "x", 103],
      "dr",
      { 1: "d" },
      null,
    ]),
    { d: 1, r: 1, c: 1 }
  );

  // settleAll fallback works even without Promise.allSettled
  {
    const savedAllSettled = Promise.allSettled;
    try {
      Promise.allSettled = undefined;
      const settled = await counts.settleAll([Promise.resolve("ok"), Promise.reject(new Error("fail"))]);
      assert.strictEqual(settled.length, 2);
      assert.strictEqual(settled[0].status, "fulfilled");
      assert.strictEqual(settled[0].value, "ok");
      assert.strictEqual(settled[1].status, "rejected");
    } finally {
      Promise.allSettled = savedAllSettled;
    }
  }

  // 2. Endpoint allowlist: strictly the 20 existing public Helper list files
  const targets = counts.listTargets();
  assert.strictEqual(targets.length, 20);
  const allowedUrl = /^https:\/\/helper\.wuber\.io\/v1\/list\/(EU|US)-(PvE|PvP|RP|RPPvP|HC)\/(H|A)\.json$/;
  for (const t of targets) {
    assert.match(t.url, allowedUrl, "unexpected URL: " + t.url);
  }

  // 3. Static source guard: zero cookies, storage, analytics, innerHTML, player name indexing, or other origins
  const src = fs.readFileSync(countsPath, "utf8");
  assert.strictEqual(src.includes('credentials: "omit"'), true, "counts.js must omit credentials");
  for (const forbidden of [
    "document.cookie",
    "localStorage",
    "sessionStorage",
    "innerHTML",
    "outerHTML",
    "sendBeacon",
    "XMLHttpRequest",
    "eval(",
    "google",
    "analytics",
    "entry[0]",
    "names[i][0]",
  ]) {
    assert.strictEqual(src.toLowerCase().includes(forbidden.toLowerCase()), false, "forbidden token in counts.js: " + forbidden);
  }
  const urlsInSrc = src.match(/https?:\/\/[^\s"'`]+/g) || [];
  assert.deepStrictEqual(urlsInSrc, ["https://helper.wuber.io/v1/list/"]);

  // 4. All 20 lists succeed: totals, sorting, formatting, credentials omitted, accessible table, zero player names leaked
  {
    const seenUrls = [];
    const seenOpts = [];
    const mockFetch = async (url, opts) => {
      seenUrls.push(url);
      seenOpts.push(opts);
      if (url.endsWith("/EU-PvE/H.json")) {
        return {
          ok: true,
          status: 200,
          json: async () => ({
            v: 1,
            names: [
              ["PrivateDriverOne", "d", 10],
              ["PrivateDriverTwo", "d", 11],
              ["PrivateClickerOne", "c", 12],
              ["PrivateRiderOne", "r", 13],
            ],
          }),
        };
      }
      if (url.endsWith("/US-PvP/A.json")) {
        return {
          ok: true,
          status: 200,
          json: async () => ({
            v: 1,
            names: [
              ["HiddenLockAlpha", "d", 20],
              ["HiddenRiderBeta", "r", 21],
            ],
          }),
        };
      }
      return { ok: true, status: 200, json: async () => ({ v: 1, names: [] }) };
    };

    const page = makeFakeDoc(true);
    const summary = await counts.run(page.doc, mockFetch);
    assert.strictEqual(seenUrls.length, 20);
    for (const u of seenUrls) assert.match(u, allowedUrl);
    for (const o of seenOpts) {
      assert.strictEqual(o && o.credentials, "omit", "must omit credentials");
      assert.strictEqual(o && o.mode, "cors", "must use cors mode");
    }

    assert.strictEqual(summary.okCount, 20);
    assert.strictEqual(summary.drivers, 3);
    assert.strictEqual(summary.clickers, 1);
    assert.strictEqual(summary.riders, 2);
    assert.strictEqual(summary.total, 6);
    assert.strictEqual(summary.activeLists, 2);

    assert.strictEqual(page.nums.drivers.textContent, "3");
    assert.strictEqual(page.nums.clickers.textContent, "1");
    assert.strictEqual(page.nums.riders.textContent, "2");
    for (const b of page.liveBlocks) assert.strictEqual(b.hidden, false);
    assert.strictEqual(page.status.hidden, false);
    assert.strictEqual(page.fallback.hidden, true);
    assert.match(page.status.textContent, /all 20 public Helper lists/);
    assert.match(page.status.textContent, /6 listed characters/);
    assert.match(page.status.textContent, /2 active realm lists/);

    assert.strictEqual(page.box.hidden, false);
    const captions = collectTags(page.box, "caption");
    assert.strictEqual(captions.length, 1, "breakdown table needs an accessible caption");
    const rowHeaders = collectTags(collectTags(page.box, "tbody")[0], "th");
    assert.strictEqual(rowHeaders.length, 2, "each breakdown row needs a scope=row header");
    for (const rh of rowHeaders) assert.strictEqual(rh.getAttribute("scope"), "row");
    const boxText = page.box.textContent;
    assert.match(boxText, /On the list now: 3 drivers, 1 clicker, 2 riders/);
    assert.match(boxText, /EU PvE/);
    assert.match(boxText, /US PvP/);
    assert.ok(boxText.indexOf("EU PvE") < boxText.indexOf("US PvP"), "higher-total realm should sort first");
    for (const secret of ["PrivateDriverOne", "PrivateDriverTwo", "PrivateClickerOne", "PrivateRiderOne", "HiddenLockAlpha", "HiddenRiderBeta"]) {
      assert.strictEqual(boxText.includes(secret), false, "player name leaked into DOM: " + secret);
      assert.strictEqual(page.card.textContent.includes(secret), false, "player name leaked into card: " + secret);
    }
  }

  // 5. Partial failure (some HTTP 500, some bad v, some network reject): renders reachable lists honestly
  {
    const mockFetch = async (url) => {
      if (url.endsWith("/EU-PvE/H.json")) {
        return { ok: true, status: 200, json: async () => ({ v: 1, names: [["A", "d"], ["B", "c"]] }) };
      }
      if (url.endsWith("/EU-PvE/A.json")) {
        return { ok: false, status: 503, json: async () => ({}) };
      }
      if (url.endsWith("/US-HC/H.json")) {
        return { ok: true, status: 200, json: async () => ({ v: 2, names: [["Bad", "d"]] }) };
      }
      if (url.endsWith("/US-HC/A.json")) {
        throw new Error("offline");
      }
      return { ok: true, status: 200, json: async () => ({ v: 1, names: [] }) };
    };

    const page = makeFakeDoc(false);
    const summary = await counts.run(page.doc, mockFetch);
    assert.strictEqual(summary.okCount, 17);
    assert.strictEqual(summary.drivers, 1);
    assert.strictEqual(summary.clickers, 1);
    assert.strictEqual(summary.riders, 0);
    assert.strictEqual(page.nums.drivers.textContent, "1");
    assert.strictEqual(page.status.hidden, false);
    assert.strictEqual(page.fallback.hidden, true);
    assert.match(page.status.textContent, /17 of 20 public Helper lists/);
    assert.match(page.status.textContent, /3 could not be reached/);
  }

  // 6. Total offline / all fetches fail: live elements stay hidden, offline fallback reveals cleanly
  {
    const mockFetch = async () => {
      throw new Error("network down");
    };
    const page = makeFakeDoc(true);
    const summary = await counts.run(page.doc, mockFetch);
    assert.strictEqual(summary.okCount, 0);
    for (const b of page.liveBlocks) assert.strictEqual(b.hidden, true);
    assert.strictEqual(page.status.hidden, true);
    assert.strictEqual(page.fallback.hidden, false);
    assert.strictEqual(page.box.hidden, true);
    assert.strictEqual(page.nums.drivers.textContent, "—");
  }

  // 7. All 20 lists respond with empty arrays: renders 0 cleanly, omits table
  {
    const mockFetch = async () => ({ ok: true, status: 200, json: async () => ({ v: 1, names: [] }) });
    const page = makeFakeDoc(true);
    const summary = await counts.run(page.doc, mockFetch);
    assert.strictEqual(summary.okCount, 20);
    assert.strictEqual(summary.total, 0);
    assert.strictEqual(page.nums.drivers.textContent, "0");
    assert.strictEqual(page.fallback.hidden, true);
    assert.strictEqual(page.box.hidden, false);
    assert.strictEqual(page.box.children.length, 2, "summary paragraph and empty-realm note, no empty table");
    assert.strictEqual(collectTags(page.box, "table").length, 0);
    assert.match(page.box.textContent, /No characters are listed on the responding realms yet\./);
  }

  // 8. Missing fetch: reveals offline fallback without throwing
  {
    const page = makeFakeDoc(true);
    const summary = await counts.run(page.doc, null);
    assert.strictEqual(summary, null);
    for (const b of page.liveBlocks) assert.strictEqual(b.hidden, true);
    assert.strictEqual(page.fallback.hidden, false);
    assert.strictEqual(page.box.hidden, true);
  }

  // 9. Legacy #helper-counts container without [data-growing] card still works
  {
    const box = makeElement("div", { id: "helper-counts", hidden: true });
    const legacyDoc = {
      createElement: (tag) => makeElement(tag),
      querySelectorAll: () => [],
      getElementById: (id) => (id === "helper-counts" ? box : null),
    };
    const mockFetch = async (url) => {
      if (url.endsWith("/EU-PvE/H.json")) {
        return { ok: true, status: 200, json: async () => ({ v: 1, names: [["A", "d"], ["B", "c"]] }) };
      }
      return { ok: true, status: 200, json: async () => ({ v: 1, names: [] }) };
    };
    const summary = await counts.run(legacyDoc, mockFetch);
    assert.strictEqual(summary.okCount, 20);
    assert.strictEqual(box.hidden, false);
    assert.match(box.textContent, /On the list now: 1 driver, 1 clicker, 0 riders/);
  }

  // 10. Zero leaked fetch timers across success, HTTP error, bad schema, async reject, and sync throw
  {
    const origSetTimeout = global.setTimeout;
    const origClearTimeout = global.clearTimeout;
    let activeTimers = 0;
    let nextId = 1;
    try {
      global.setTimeout = () => {
        activeTimers++;
        return nextId++;
      };
      global.clearTimeout = () => {
        activeTimers = Math.max(0, activeTimers - 1);
      };
      let idx = 0;
      const mixedFetch = (url) => {
        idx++;
        if (idx === 1) throw new Error("sync failure");
        if (idx === 2) return Promise.reject(new Error("async failure"));
        if (idx === 3) return Promise.resolve({ ok: false, status: 503, json: async () => ({}) });
        if (idx === 4) return Promise.resolve({ ok: true, status: 200, json: async () => ({ v: 2, names: [] }) });
        return Promise.resolve({ ok: true, status: 200, json: async () => ({ v: 1, names: [] }) });
      };
      const summary = await counts.fetchAll(mixedFetch);
      assert.strictEqual(summary.okCount, 16);
      assert.strictEqual(activeTimers, 0, "all abort timers must be cleared");
    } finally {
      global.setTimeout = origSetTimeout;
      global.clearTimeout = origClearTimeout;
    }
  }

  console.log("test_helper_counts.js: all 10 test groups passed");
}

runTests().catch((err) => {
  console.error(err);
  process.exit(1);
});
