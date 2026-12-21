'use strict';

const test = require('node:test');
const assert = require('node:assert');
const cp = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const Q = require('../quick-scenes.js');
const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');

function collectKnownLabSceneIds() {
  const labDir = path.join(REPO_ROOT, 'lab', 'WuberLab');
  const files = fs.readdirSync(labDir).filter((f) => f === 'PhotoShots.lua' || /^Auto.*\.lua$/.test(f));
  const ids = new Set();
  for (const f of files) {
    const src = fs.readFileSync(path.join(labDir, f), 'utf8');
    let m;
    const re = /\bid\s*=\s*"([A-Za-z0-9_]+)"/g;
    while ((m = re.exec(src)) !== null) ids.add(m[1]);
    // Also handle dynamic prefixes/tables in AutoSteps.lua, Auto270.lua, and AutoLayout2.lua
    if (f === 'AutoSteps.lua') {
      for (const sec of ['riding', 'driving', 'map', 'sound', 'window']) ids.add('a_set_' + sec);
    }
    if (f === 'Auto270.lua') {
      for (const v of ['lift', 'address']) ids.add('a270_stow_' + v);
    }
    if (f === 'AutoLayout2.lua') {
      let m2;
      const reRow = /\{\s*"([a-z][a-z0-9_]+)",\s*(?:true|false|"[a-z_]+"),/g;
      while ((m2 = reRow.exec(src)) !== null) ids.add(m2[1]);
    }
  }
  return ids;
}

test('tag ordering sorts v2.9.10 newer than v2.9.9 and releases newer than prereleases', () => {
  const sorted = Q.sortTagsDesc(['v2.9.1', 'v2.9.9', 'v2.9.10-rc1', 'v2.9.10', 'v2.10.0', 'v1.9.9']);
  assert.deepStrictEqual(sorted, ['v2.10.0', 'v2.9.10', 'v2.9.10-rc1', 'v2.9.9', 'v2.9.1', 'v1.9.9']);
  assert.ok(Q.compareTagsDesc('v2.9.10', 'v2.9.9') < 0);
  assert.ok(Q.compareTagsDesc('v2.9.9', 'v2.9.10') > 0);
});

test('latestTag and changedFilesSince work in a temp git repo with v2.9.9 and v2.9.10 tags', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'quick-scenes-git-'));
  const git = (...args) => cp.execFileSync('git', args, { cwd: dir, encoding: 'utf8' });
  try {
    git('init');
    git('config', 'user.name', 'Anita Lift');
    git('config', 'user.email', 'noreply@example.com');
    fs.mkdirSync(path.join(dir, 'Wuber', 'UI', 'Rider'), { recursive: true });
    fs.mkdirSync(path.join(dir, 'Wuber', 'UI', 'Driver'), { recursive: true });

    fs.writeFileSync(path.join(dir, 'Wuber', 'UI', 'Rider', 'Home.lua'), '-- v2.9.9\n');
    git('add', '.');
    git('commit', '-m', 'c1');
    git('tag', 'v2.9.9');

    fs.writeFileSync(path.join(dir, 'Wuber', 'UI', 'Driver', 'Earnings.lua'), '-- v2.9.10\n');
    git('add', '.');
    git('commit', '-m', 'c2');
    git('tag', 'v2.9.10');

    fs.writeFileSync(path.join(dir, 'Wuber', 'UI', 'Rider', 'Trips.lua'), '-- after 2.9.10\n');
    git('add', '.');
    git('commit', '-m', 'c3');

    assert.strictEqual(Q.latestTag(dir), 'v2.9.10');
    const res = Q.changedFilesSince(dir);
    assert.strictEqual(res.since, 'v2.9.10');
    assert.deepStrictEqual(res.files, ['Wuber/UI/Rider/Trips.lua']);
    const mapped = Q.mapFilesToScenes(res.files);
    assert.deepStrictEqual(mapped.scenes, ['trips']);

    const sinceOld = Q.changedFilesSince(dir, 'v2.9.9');
    assert.strictEqual(sinceOld.since, 'v2.9.9');
    assert.deepStrictEqual(sinceOld.files.sort(), ['Wuber/UI/Driver/Earnings.lua', 'Wuber/UI/Rider/Trips.lua']);

    const luaOut = cp.execFileSync(process.execPath, [path.join(__dirname, '..', 'quick-scenes.js'), dir, '--emit-lua'], { encoding: 'utf8' }).trim();
    assert.strictEqual(luaOut, 'quick = { "trips" },');

    const jsonOut = JSON.parse(cp.execFileSync(process.execPath, [path.join(__dirname, '..', 'quick-scenes.js'), dir, '--json'], { encoding: 'utf8' }));
    assert.strictEqual(jsonOut.since, 'v2.9.10');
    assert.deepStrictEqual(jsonOut.scenes, ['trips']);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('mapFilesToScenes maps files, falls back to core, deduplicates, and caps at max', () => {
  assert.deepStrictEqual(Q.mapFilesToScenes(['README.md', 'docs/FOO.md']).scenes, Q.CORE_SCENES);
  assert.deepStrictEqual(Q.mapFilesToScenes(['Wuber/UI/Rider/Trips.lua', 'Wuber/UI/Rider/Trips.lua']).scenes, ['trips']);
  assert.deepStrictEqual(Q.mapFilesToScenes(['Wuber\\Eats\\Order.lua']).scenes, ['home_eats_order']);

  const many = Q.mapFilesToScenes([
    'Wuber/UI/Rider/Home.lua',
    'Wuber/UI/Rider/Confirm.lua',
    'Wuber/UI/Rider/Pay.lua',
    'Wuber/UI/Rider/Done.lua',
    'Wuber/UI/Rider/Trips.lua',
    'Wuber/UI/Rider/Wrapped.lua',
    'Wuber/UI/Driver/Console.lua',
    'Wuber/UI/Driver/Crew.lua',
    'Wuber/UI/Driver/Messages.lua',
    'Wuber/UI/Driver/Earnings.lua',
    'Wuber/UI/Driver/Customers.lua',
    'Wuber/UI/Driver/Raid.lua',
    'Wuber/UI/Settings/Panel.lua',
  ], { max: 5 });
  assert.strictEqual(many.scenes.length, 5);
  assert.strictEqual(many.capped, true);
  assert.strictEqual(many.coreFallback, false);
  assert.ok(many.allScenes.length > 5);
  assert.ok(many.estimateSecs < 180);
  const budgeted = Q.mapFilesToScenes([
    'Wuber/UI/Rider/Home.lua',
    'Wuber/UI/Rider/Confirm.lua',
    'Wuber/UI/Rider/Pay.lua',
    'Wuber/UI/Driver/Console.lua',
    'Wuber/UI/Driver/Earnings.lua',
  ], { maxSecs: 18 });
  assert.ok(budgeted.estimateSecs <= 18, 'respects maxSecs cap: ' + budgeted.estimateSecs);
  assert.strictEqual(Q.formatLua(['home', 'trips']), 'quick = { "home", "trips" },');
});

test('every scene ID referenced in RULES exists in lab/WuberLab', () => {
  const known = collectKnownLabSceneIds();
  const missing = [];
  for (const rule of Q.RULES) {
    for (const id of rule.scenes) {
      if (!known.has(id)) missing.push(`${rule.match} -> ${id}`);
    }
  }
  assert.deepStrictEqual(missing, [], 'unknown scene IDs in RULES: ' + missing.join(', '));
});
