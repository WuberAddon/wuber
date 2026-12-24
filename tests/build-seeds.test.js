// node tests/build-seeds.test.js : the starter list tool against a sample WTF folder
'use strict';
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const B = require('../tools/build-seeds.js');

delete process.env.WUBER_SEEDS_NEVER;
delete process.env.WUBER_SEEDS_ASK;

const WTF = path.join(__dirname, 'fixtures', 'seeds', 'wtf-root');
const NOW = 1763420000; // the sample's clock (time()); Old Timer is 39 days older
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'wuber-seeds-'));
const core = path.join(tmp, 'Core.lua');
fs.copyFileSync(path.join(__dirname, '..', 'Wuber', 'Core', 'Base.lua'), core);
let n = 0;
const t = (name, fn) => { fn(); n++; console.log('PASS  ' + name); };

const { lists } = B.main([WTF, '--core', core, '--now', String(NOW)]);
t('drivers from the directory and seen lists, per ruleset, latest first', () => {
  assert.deepStrictEqual(lists['EU-PvE'], ['Bob Stone', 'Dan Driver']);
  assert.deepStrictEqual(lists['EU-PvP'], ['Pvp Lock']);
});
t('no founders, nobody older than 14 days, nobody who opted out, no bad names, no unknown ruleset', () => {
  const all = Object.values(lists).flat();
  for (const bad of ['Anita Lift', 'Old Timer', 'Shy Lock', 'Nowhere Man', 'Evil" Name']) assert.ok(!all.includes(bad), bad);
});
t('a record without a ruleset takes the account\'s (Dan, ACCOUNT1 = EU-PvE); without one at all it is skipped (Nowhere Man)', () => {
  assert.ok(lists['EU-PvE'].includes('Dan Driver'));
});
const text = fs.readFileSync(core, 'utf8');
t('Core.lua rewritten between the markers, the rest unchanged', () => {
  assert.ok(text.includes('\t["EU-PvE"] = { "Bob Stone", "Dan Driver" },'), text.slice(text.indexOf(B.BEGIN), text.indexOf(B.END)));
  assert.ok(text.includes('\t["EU-PvP"] = { "Pvp Lock" },'));
  assert.ok(text.includes('\t["US-HC"] = {},'), 'rulesets already listed stay, empty');
  for (const rs of ['EU-RPPvP', 'US-RPPvP']) assert.ok(text.includes('\t["' + rs + '"] = {},'), rs + ' stays: its Helper list is read only with a row here');
  const orig = fs.readFileSync(path.join(__dirname, '..', 'Wuber', 'Core', 'Base.lua'), 'utf8');
  assert.strictEqual(text.slice(0, text.indexOf(B.BEGIN)), orig.slice(0, orig.indexOf(B.BEGIN)));
  assert.strictEqual(text.slice(text.indexOf(B.END)), orig.slice(orig.indexOf(B.END)));
});
t('running it again changes nothing', () => {
  B.main([WTF, '--core', core, '--now', String(NOW)]);
  assert.strictEqual(fs.readFileSync(core, 'utf8'), text);
});
t('the opt-out wins when it is the newest record, and only then', () => {
  const f = path.join(tmp, 'Opt.lua');
  fs.writeFileSync(f, 'WuberDB = { ["seenDrivers"] = { ["x y"] = { ["name"] = "X Y", ["at"] = ' + (NOW - 10) + ', ["ruleset"] = "EU-PvE", ["unlisted"] = true } },'
    + ' ["directory"] = { ["x y"] = { ["name"] = "X Y", ["lastSeen"] = ' + (NOW - 100) + ', ["ruleset"] = "EU-PvE" }, ["z q"] = { ["name"] = "Z Q", ["lastSeen"] = ' + (NOW - 5) + ', ["ruleset"] = "EU-PvE" } } }');
  assert.deepStrictEqual(B.collect([f], { now: NOW }), { 'EU-PvE': ['Z Q'] });
});
t('a name on the never-list is left out even when heard yesterday', () => {
  const neverFile = path.join(tmp, 'never.txt');
  fs.writeFileSync(neverFile, '# comment\nBob Stone | EU-PvE\n');
  const res = B.main([WTF, '--core', core, '--now', String(NOW), '--never', neverFile, '--dry-run']);
  assert.ok(!res.lists['EU-PvE'].includes('Bob Stone'));
  assert.ok(res.lists['EU-PvE'].includes('Dan Driver'));
});
t('an asked name is added for its realm type', () => {
  const askFile = path.join(tmp, 'ask.txt');
  fs.writeFileSync(askFile, 'Fresh Ask | EU-PvE\nOther Realm | US-PvP\n');
  const res = B.main([WTF, '--core', core, '--now', String(NOW), '--ask', askFile, '--dry-run']);
  assert.ok(res.lists['EU-PvE'].includes('Fresh Ask'));
  assert.deepStrictEqual(res.lists['US-PvP'], ['Other Realm']);
});
t('an asked name whose newest record says opted out is left out', () => {
  const askFile = path.join(tmp, 'ask-optout.txt');
  fs.writeFileSync(askFile, 'Shy Lock | EU-PvE\nFresh Ask | EU-PvE\n');
  const res = B.main([WTF, '--core', core, '--now', String(NOW), '--ask', askFile, '--dry-run']);
  assert.ok(!res.lists['EU-PvE'].includes('Shy Lock'));
  assert.ok(res.lists['EU-PvE'].includes('Fresh Ask'));
});
t('never-list wins over ask-list and already-heard names are not duplicated', () => {
  const neverFile = path.join(tmp, 'never-both.txt');
  const askFile = path.join(tmp, 'ask-both.txt');
  fs.writeFileSync(neverFile, 'Fresh Ask | EU-PvE\n');
  fs.writeFileSync(askFile, 'Fresh Ask | EU-PvE\nBob Stone | EU-PvE\n');
  const res = B.main([WTF, '--core', core, '--now', String(NOW), '--never', neverFile, '--ask', askFile, '--dry-run']);
  assert.ok(!res.lists['EU-PvE'].includes('Fresh Ask'));
  assert.strictEqual(res.lists['EU-PvE'].filter((x) => x === 'Bob Stone').length, 1);
});
t('the 30 cap holds when asked names would exceed 30', () => {
  const askFile = path.join(tmp, 'ask-cap.txt');
  const names = [];
  for (let i = 0; i < 35; i++) {
    const a = String.fromCharCode(65 + Math.floor(i / 26));
    const b = String.fromCharCode(65 + (i % 26));
    names.push(`Ask${a}${b} Driver | EU-PvE`);
  }
  fs.writeFileSync(askFile, names.join('\n') + '\n');
  const res = B.main([WTF, '--core', core, '--now', String(NOW), '--ask', askFile, '--dry-run']);
  assert.strictEqual(res.lists['EU-PvE'].length, 30);
});
t('missing input files are empty lists, not an error', () => {
  const res = B.main([WTF, '--core', core, '--now', String(NOW), '--never', path.join(tmp, 'no-never.txt'), '--ask', path.join(tmp, 'no-ask.txt'), '--dry-run']);
  assert.deepStrictEqual(res.lists['EU-PvE'], ['Bob Stone', 'Dan Driver']);
});
t('--dry-run prints what each input changed', () => {
  const neverFile = path.join(tmp, 'never-dry.txt');
  const askFile = path.join(tmp, 'ask-dry.txt');
  fs.writeFileSync(neverFile, 'Bob Stone | EU-PvE\n');
  fs.writeFileSync(askFile, 'Dry Ask | EU-PvE\n');
  const logs = [];
  const origLog = console.log;
  console.log = (...args) => logs.push(args.join(' '));
  try {
    B.main([WTF, '--core', core, '--now', String(NOW), '--never', neverFile, '--ask', askFile, '--dry-run']);
  } finally {
    console.log = origLog;
  }
  const out = logs.join('\n');
  assert.ok(out.includes('never:') && out.includes('Bob Stone'), out);
  assert.ok(out.includes('ask:') && out.includes('Dry Ask'), out);
});
t('custom WTF folder uses its own starter-never.txt and starter-ask.txt when --never/--ask are omitted', () => {
  const customWtf = path.join(tmp, 'custom-wtf');
  fs.cpSync(WTF, customWtf, { recursive: true });
  fs.writeFileSync(path.join(customWtf, 'starter-never.txt'), 'Bob Stone | EU-PvE\n');
  fs.writeFileSync(path.join(customWtf, 'starter-ask.txt'), 'Custom Ask | EU-PvE\n');
  const res = B.main([customWtf, '--core', core, '--now', String(NOW), '--dry-run']);
  assert.ok(!res.lists['EU-PvE'].includes('Bob Stone'));
  assert.ok(res.lists['EU-PvE'].includes('Dan Driver'));
  assert.ok(res.lists['EU-PvE'].includes('Custom Ask'));
});
t('WUBER_SEEDS_NEVER and WUBER_SEEDS_ASK env vars apply when flags are omitted and are overridden by flags', () => {
  const envNever = path.join(tmp, 'env-never.txt');
  const envAsk = path.join(tmp, 'env-ask.txt');
  const flagNever = path.join(tmp, 'flag-never.txt');
  const flagAsk = path.join(tmp, 'flag-ask.txt');
  fs.writeFileSync(envNever, 'Bob Stone | EU-PvE\n');
  fs.writeFileSync(envAsk, 'Env Ask | EU-PvE\n');
  fs.writeFileSync(flagNever, '');
  fs.writeFileSync(flagAsk, 'Flag Ask | EU-PvE\n');
  process.env.WUBER_SEEDS_NEVER = envNever;
  process.env.WUBER_SEEDS_ASK = envAsk;
  try {
    const fromEnv = B.main([WTF, '--core', core, '--now', String(NOW), '--dry-run']);
    assert.ok(!fromEnv.lists['EU-PvE'].includes('Bob Stone'));
    assert.ok(fromEnv.lists['EU-PvE'].includes('Env Ask'));
    const fromFlags = B.main([WTF, '--core', core, '--now', String(NOW), '--never', flagNever, '--ask', flagAsk, '--dry-run']);
    assert.ok(fromFlags.lists['EU-PvE'].includes('Bob Stone'));
    assert.ok(!fromFlags.lists['EU-PvE'].includes('Env Ask'));
    assert.ok(fromFlags.lists['EU-PvE'].includes('Flag Ask'));
  } finally {
    delete process.env.WUBER_SEEDS_NEVER;
    delete process.env.WUBER_SEEDS_ASK;
  }
});
t('an entry carrying hours, hoursAt, and hoursFade gives the same output as without', () => {
  const withoutFile = path.join(tmp, 'no-hours.lua');
  const withFile = path.join(tmp, 'with-hours.lua');
  fs.writeFileSync(withoutFile, 'WuberDB = { ["seenDrivers"] = { ["h d"] = { ["name"] = "H D", ["at"] = ' + (NOW - 10) + ', ["ruleset"] = "EU-PvE" } } }');
  fs.writeFileSync(withFile, 'WuberDB = { ["seenDrivers"] = { ["h d"] = { ["name"] = "H D", ["at"] = ' + (NOW - 10) + ', ["ruleset"] = "EU-PvE", ["hours"] = "000000000000000000005000", ["hoursAt"] = "2025111720", ["hoursFade"] = 20400 } } }');
  assert.deepStrictEqual(B.collect([withFile], { now: NOW }), B.collect([withoutFile], { now: NOW }));
});
console.log(`\n${n} passed, 0 failed`);
