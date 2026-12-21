#!/usr/bin/env node
// Wuber Lab (developer only, never ship): maps changed files since a release tag
// to Lab Auto check scene IDs so daily releases can run Quick Mode under 3 minutes.
//
//   node lab/tools/quick-scenes.js [repoDir] [--since <tag>] [--max <n>] [--emit-lua] [--json]
//
// Default repoDir: repository root (two levels above lab/tools).
// Default --since: latest v* tag using version ordering (v2.9.10 > v2.9.9).
// No npm packages.
'use strict';

const cp = require('child_process');
const path = require('path');

const CORE_SCENES = ['home', 'console_open'];
const DEFAULT_MAX = 12;
// Conservative per-scene estimate (seconds, folded + unfolded with one shot each)
const SECS_PER_SCENE = 5;

// Ordered prefix/exact rules mapping changed Wuber paths to real Lab Auto scene IDs.
// Every ID here exists in lab/WuberLab/PhotoShots.lua or lab/WuberLab/Auto*.lua.
const RULES = [
  { match: /^Wuber\/UI\/Rider\/Home/, scenes: ['home', 'home_search'] },
  { match: /^Wuber\/UI\/Rider\/ListBar/, scenes: ['home', 'home_search'] },
  { match: /^Wuber\/UI\/Rider\/Cards/, scenes: ['home', 'home_vig'] },
  { match: /^Wuber\/UI\/Rider\/HeardRows/, scenes: ['home_heard_few'] },
  { match: /^Wuber\/UI\/Rider\/Booking/, scenes: ['confirm'] },
  { match: /^Wuber\/UI\/Rider\/Confirm/, scenes: ['confirm', 'portal'] },
  { match: /^Wuber\/UI\/Rider\/Pay/, scenes: ['pay', 'pay_trade'] },
  { match: /^Wuber\/UI\/Rider\/Ride/, scenes: ['portal', 'pay'] },
  { match: /^Wuber\/UI\/Rider\/Done/, scenes: ['done_paid'] },
  { match: /^Wuber\/UI\/Rider\/Trips/, scenes: ['trips'] },
  { match: /^Wuber\/UI\/Rider\/Wrapped/, scenes: ['wrapped'] },
  { match: /^Wuber\/UI\/Rider\/WorldMap/, scenes: ['worldmap'] },
  { match: /^Wuber\/UI\/Rider\/FlightMap/, scenes: ['a270_flightmap'] },
  { match: /^Wuber\/UI\/Rider\/Shelf/, scenes: ['a270_stow_shelf'] },
  { match: /^Wuber\/UI\/Rider\//, scenes: ['home'] },

  { match: /^Wuber\/UI\/Driver\/Console/, scenes: ['console_open', 'console_closed'] },
  { match: /^Wuber\/UI\/Driver\/Wizard/, scenes: ['wizard_notlock'] },
  { match: /^Wuber\/UI\/Driver\/Crew/, scenes: ['crew'] },
  { match: /^Wuber\/UI\/Driver\/Messages/, scenes: ['messages'] },
  { match: /^Wuber\/UI\/Driver\/Earnings/, scenes: ['earnings'] },
  { match: /^Wuber\/UI\/Driver\/Demand/, scenes: ['demand'] },
  { match: /^Wuber\/UI\/Driver\/Customers/, scenes: ['customers'] },
  { match: /^Wuber\/UI\/Driver\/Raid/, scenes: ['raid'] },
  { match: /^Wuber\/UI\/Driver\//, scenes: ['console_open'] },

  { match: /^Wuber\/UI\/Settings\//, scenes: ['settings', 'a_set_window'] },
  { match: /^Wuber\/UI\/Window/, scenes: ['home', 'console_open', 'settings'] },
  { match: /^Wuber\/UI\/Phone/, scenes: ['home', 'settings'] },
  { match: /^Wuber\/UI\/Fold/, scenes: ['home', 'console_open'] },
  { match: /^Wuber\/UI\/Minimap/, scenes: ['a_minimap_tip'] },
  { match: /^Wuber\/UI\/Bird/, scenes: ['a_bird_card'] },
  { match: /^Wuber\/UI\/Bug/, scenes: ['bug_window'] },
  { match: /^Wuber\/UI\/WhatsNew/, scenes: ['whatsnew'] },
  { match: /^Wuber\/UI\/Coach/, scenes: ['a_coach_2'] },
  { match: /^Wuber\/UI\/Map\//, scenes: ['worldmap'] },
  { match: /^Wuber\/UI\/Eats\//, scenes: ['home_eats_order'] },
  { match: /^Wuber\/UI\//, scenes: ['home'] },

  { match: /^Wuber\/Eats\//, scenes: ['home_eats_order'] },
  { match: /^Wuber\/Stow\//, scenes: ['a270_stow_factions', 'a270_stow_shelf'] },
  { match: /^Wuber\/Drive\/Button/, scenes: ['button_waiting', 'console_open'] },
  { match: /^Wuber\/Drive\/Raid/, scenes: ['raid', 'console_open'] },
  { match: /^Wuber\/Drive\/Plan/, scenes: ['console_open'] },
  { match: /^Wuber\/Drive\/Careful/, scenes: ['a270_oops'] },
  { match: /^Wuber\/Drive\//, scenes: ['console_open'] },

  { match: /^Wuber\/Theme\//, scenes: ['home', 'settings'] },
  { match: /^Wuber\/FX\/Nameplates/, scenes: ['a_plates'] },
  { match: /^Wuber\/FX\//, scenes: ['a_set_sound'] },
  { match: /^Wuber\/Net\//, scenes: ['home', 'console_open'] },
  { match: /^Wuber\/Core\/Flights/, scenes: ['a270_flightmap'] },
  { match: /^Wuber\/Core\/Flight/, scenes: ['a270_flightmap'] },
  { match: /^Wuber\/Core\/Locale/, scenes: ['settings', 'home'] },
  { match: /^Wuber\/Core\//, scenes: ['home', 'console_open'] },
  { match: /^Wuber\/Locales\//, scenes: ['home', 'console_open', 'settings'] },
  { match: /^Wuber\/Wuber\.toc$/, scenes: ['home', 'console_open', 'settings'] },
];

function parseTagVersion(tag) {
  const s = String(tag || '').trim();
  const m = /^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:[-.](.+))?$/.exec(s);
  if (!m) return null;
  return {
    major: Number(m[1]),
    minor: Number(m[2] || 0),
    patch: Number(m[3] || 0),
    pre: m[4] || '',
    raw: s,
  };
}

// Descending version comparator (newest first): v2.9.10 sorts before v2.9.9.
function compareTagsDesc(a, b) {
  const pa = parseTagVersion(a);
  const pb = parseTagVersion(b);
  if (pa && pb) {
    if (pa.major !== pb.major) return pb.major - pa.major;
    if (pa.minor !== pb.minor) return pb.minor - pa.minor;
    if (pa.patch !== pb.patch) return pb.patch - pa.patch;
    // Release (no pre) sorts newer than prerelease (e.g. v2.9.10 before v2.9.10-rc1).
    if (!pa.pre && pb.pre) return -1;
    if (pa.pre && !pb.pre) return 1;
    if (pa.pre !== pb.pre) return pb.pre.localeCompare(pa.pre, 'en', { numeric: true });
    return 0;
  }
  if (pa) return -1;
  if (pb) return 1;
  return String(b).localeCompare(String(a), 'en', { numeric: true });
}

function sortTagsDesc(tags) {
  return tags.slice().filter(Boolean).sort(compareTagsDesc);
}

function git(repoDir, args) {
  const out = cp.execFileSync('git', args, { cwd: repoDir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  return out.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
}

function latestTag(repoDir) {
  try {
    const tags = git(repoDir, ['tag', '--list', 'v*', '--sort=-version:refname']);
    const sorted = sortTagsDesc(tags);
    return sorted.length ? sorted[0] : null;
  } catch (e) {
    return null;
  }
}

function changedFilesSince(repoDir, sinceTag) {
  const ref = sinceTag || latestTag(repoDir);
  if (!ref) return { since: null, files: [] };
  const files = git(repoDir, ['diff', '--name-only', `${ref}..HEAD`]);
  return { since: ref, files };
}

function mapFilesToScenes(files, opts) {
  const maxSecs = opts && Number(opts.maxSecs);
  const budgetMax = maxSecs ? Math.max(1, Math.floor((maxSecs - 3) / SECS_PER_SCENE)) : DEFAULT_MAX;
  const max = Math.max(1, (opts && Number(opts.max)) || budgetMax);
  const seen = new Set();
  const scenes = [];
  const add = (id) => {
    if (!seen.has(id)) {
      seen.add(id);
      scenes.push(id);
    }
  };
  for (const raw of files || []) {
    const f = String(raw || '').replace(/\\/g, '/').replace(/^\.\//, '');
    if (!f) continue;
    for (const rule of RULES) {
      if (rule.match.test(f)) {
        for (const id of rule.scenes) add(id);
        break;
      }
    }
  }
  const coreFallback = scenes.length === 0;
  if (coreFallback) {
    for (const id of CORE_SCENES) add(id);
  }
  const capped = scenes.length > max;
  const chosen = capped ? scenes.slice(0, max) : scenes;
  return {
    scenes: chosen,
    allScenes: scenes,
    capped,
    coreFallback,
    estimateSecs: 3 + chosen.length * SECS_PER_SCENE,
  };
}

function formatLua(scenes) {
  return `quick = { ${scenes.map((s) => `"${s}"`).join(', ')} },`;
}

function main(argv) {
  let repoDir = path.resolve(__dirname, '..', '..');
  let since = null;
  let explicitFiles = null;
  let max = null;
  let maxSecs = null;
  let emitLua = false;
  let asJson = false;
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--since') since = argv[++i];
    else if (a === '--files' && argv[i + 1]) explicitFiles = argv[++i].split(',').map((s) => s.trim()).filter(Boolean);
    else if (a === '--max') max = Number(argv[++i]) || DEFAULT_MAX;
    else if (a === '--max-secs') maxSecs = Number(argv[++i]) || 180;
    else if (a === '--emit-lua' || a === '--lua') emitLua = true;
    else if (a === '--json') asJson = true;
    else if (a === '--help' || a === '-h') {
      console.log('Usage: node lab/tools/quick-scenes.js [repoDir] [--since <tag>] [--files a,b,c] [--max <n>] [--max-secs <n>] [--emit-lua|--lua] [--json]');
      return 0;
    } else if (!a.startsWith('-')) {
      repoDir = path.resolve(a);
    }
  }
  const { since: baseTag, files } = explicitFiles
    ? { since: since || null, files: explicitFiles }
    : changedFilesSince(repoDir, since);
  const mapped = mapFilesToScenes(files, { max, maxSecs });
  if (asJson) {
    console.log(JSON.stringify({ since: baseTag, files, ...mapped }, null, 2));
  } else if (emitLua) {
    console.log(formatLua(mapped.scenes));
  } else {
    console.log(`Since: ${baseTag || '(none)'} (${files.length} changed file${files.length === 1 ? '' : 's'})`);
    console.log(`Quick scenes (${mapped.scenes.length}, ~${mapped.estimateSecs} s): ${mapped.scenes.join(', ')}`);
    if (mapped.capped) {
      console.log(`Note: capped at ${mapped.scenes.length} scenes (of ${mapped.allScenes.length} matched) to stay well under 3 minutes.`);
    }
    console.log(`Lua: ${formatLua(mapped.scenes)}`);
  }
  return 0;
}

module.exports = {
  CORE_SCENES,
  DEFAULT_MAX,
  RULES,
  parseTagVersion,
  compareTagsDesc,
  sortTagsDesc,
  latestTag,
  changedFilesSince,
  mapFilesToScenes,
  formatLua,
  main,
};

if (require.main === module) {
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (e) {
    console.error('quick-scenes: ' + e.message);
    process.exit(1);
  }
}
