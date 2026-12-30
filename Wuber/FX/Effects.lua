-- Module: FX.Effects
-- Purpose: the effects engine: art tables, the shared driver frame, flipbooks, crowns and badges, layered
--   screen effects, optional models (FX.Play, FX.Fullscreen, FX.Crown, FX.Badge...), the portal (FX.Portal).
-- API: W.FX, FX.BADGE_IDS, FX.BadgeFirst, FX.TITLE_IDS, FX.TitleFirst, FX.TitleSheet, FX.TitleForRung,
--   FX.TitleEmblem, FX.MyTitle, FX.Clip, FX.SheetInfo, FX.BookInfo, FX.Hash, FX.Mode, FX.FrameCoords, FX.TryNative, FX.Crown, FX.Badge,
--   FX.Flipbook, FX.Has, Handle:Stop, Handle:IsPlaying, FX.Play, FX.Fullscreen, FX.StopAll, FX.Refresh,
--   FX.Stats, FX.Model, FX.Goldify (the *_gold effects: portal_open_gold, portal_loop_gold, arrival_gold),
--   FX.Variants, FX.Variant, FX.ResolveBook, FX.AD_VIOLET, FX.AD_GOLD (2.6.5: the after-dark moments),
--   FX.Portal (3.0.0)
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: listens On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/fx/effects_test.lua
-- Also tested in: tests/v3_foundation/portal_test.lua (FX.Portal)
-- From: FX.lua 1-1078 (Wuber 2.2.1)
--
-- Wuber: effects. Pre-rendered flipbooks (Media/fx, made by tools/make_fx.py: a Cycles-
-- rendered crown and badge tokens, numpy-shaded portal light) composited with sprite layers
-- (rune ring, rays, flares, rings) and particles (sparks, motes, coins), all moved here.
--
--   W.FX.Play(name, parent, opts) -> handle (:Stop(), :IsPlaying()) or nil
--       opts: size, loop, hold (seconds of loop before fading), alpha, scale, level, onDone, x, y
--   W.FX.Fullscreen(name, opts)   -> handle or nil: centred on the screen, click-through,
--       below Wuber's window and the game's popups, never in combat, nil on Light and Off; W.db.fx "full" | "light" | "off"
--       opts (both): gold = true plays the *_gold twin of a portal effect (FX.Goldify), name unchanged for
--       callers and hooks; ownRandom = true draws its particles from a private generator, so an effect
--       2.2.3 never played leaves the shared math.random sequence (ride ids) untouched
--   W.FX.Flipbook(parent, name, size) -> a looping flipbook frame
--   W.FX.Crown(parent, size, seed, look) -> the founder's or VIG's spinning crown (static when fx is off)
--   W.FX.Badge(parent, id, size, gold)   -> a driver badge token (static unless fx is "full")
--   W.FX.Portal(parent, size, opts) -> the portal: rune ring, swirl, clicker dots (its own chapter below)
--   W.FX.Has(name), W.FX.Mode(), W.FX.Refresh(), W.FX.StopAll()
--
-- One shared driver frame: flipbooks step at 20 fps (at most MAX_LIVE at once, crowns
-- first); screen effects move every frame while they play (two seconds or so). Nothing runs
-- while nothing is shown. FX.lua also plays the ride's screen moments itself (RIDE: portal,
-- arrived) and the driver's bursts (paid, a 5-star RATING).

local _, W = ...
local Mod = W.Module("FX.Effects", {})

local FX = {}
W.FX = FX

local MEDIA = "Interface\\AddOns\\Wuber\\Media\\fx\\"
local FPS = 20
local STEP = 1 / FPS
local MAX_LIVE = 12           -- flipbooks animating at once (cards, pins, plates)
local FULL_ALPHA = 0.7        -- screen effects never cover more than this
local pi, sin, cos, exp, floor, min, max, sqrt = math.pi, math.sin, math.cos, math.exp, math.floor, math.min, math.max, math.sqrt

---------------------------------------------------------------------------
-- Art: sheets, books (frame runs), sprites
---------------------------------------------------------------------------

-- file, sheet size, cell size, columns, origin of the grid
local SHEETS = {
	crown = { file = "crown", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
	crown_gold = { file = "crown_gold", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
	crown_gold_big = { file = "crown_gold_big", w = 1024, h = 512, cell = 96, cols = 10, blend = "BLEND" },
	badges = { file = "badges", w = 512, h = 512, cell = 64, cols = 8, blend = "BLEND" },
	portal_loop = { file = "portal_loop", w = 512, h = 512, cell = 128, cols = 4, blend = "ADD" },
	portal_loop_gold = { file = "portal_loop_gold", w = 512, h = 512, cell = 128, cols = 4, blend = "ADD" },
	-- (2.6.5) the portal's opening, arrival, milestone and paid art are the "after dark" sheets below (AD): white light
	-- tinted in the game, the gold version the same sheet in gold
	marks_gold = { file = "marks_gold", w = 512, h = 128, cell = 64, cols = 8, blend = "BLEND" },
	coins = { file = "parts", w = 512, h = 256, cell = 64, cols = 8, y0 = 192, blend = "BLEND" },
	-- the arcane pack (tools/make_fx.py --arcane: rift, wisps, hourglass, title emblems, portal key;
	-- tools/fx_arcane.py --arcane2: summon, soulshard). Cell sizes include the 2 px gutter; lazy like the rest
	summon = { file = "summon", w = 1024, h = 512, cell = 96, cols = 10, blend = "ADD" },
	dimensional_rift = { file = "dimensional_rift", w = 512, h = 512, cell = 84, cols = 6, blend = "ADD" },
	wisp_swarm = { file = "wisp_swarm", w = 512, h = 256, cell = 84, cols = 6, blend = "ADD" },
	hourglass = { file = "hourglass", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
	title_emblems = { file = "title_emblems", w = 512, h = 512, cell = 64, cols = 8, blend = "BLEND" },
	title_emblems_top = { file = "title_emblems_top", w = 1024, h = 512, cell = 64, cols = 16, blend = "BLEND" },
	title_emblems_top_gold = { file = "title_emblems_top_gold", w = 1024, h = 512, cell = 64, cols = 16, blend = "BLEND" },
	portal_key = { file = "portal_key", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
	soulshard = { file = "soulshard", w = 512, h = 256, cell = 64, cols = 8, blend = "BLEND" },
}

-- Badge ids (W.BADGES, NET) -> their run of ten frames in badges.tga (row-major)
local BADGE_FIRST = { bolt = 0, star = 10, flame = 20, moon = 30, crystal = 40, skull = 50 }
FX.BADGE_IDS = { "bolt", "star", "flame", "moon", "crystal", "skull" }
function FX.BadgeFirst(id) return BADGE_FIRST[id] end

local BOOKS = {
	crown = { sheet = "crown", first = 0, count = 32, fps = 16, loop = true },
	crown_gold = { sheet = "crown_gold", first = 0, count = 32, fps = 16, loop = true },
	crown_gold_big = { sheet = "crown_gold_big", first = 0, count = 32, fps = 16, loop = true },
	portal_loop = { sheet = "portal_loop", first = 0, count = 16, fps = 20, loop = true },
	portal_loop_gold = { sheet = "portal_loop_gold", first = 0, count = 16, fps = 20, loop = true },
	coin = { sheet = "coins", first = 0, count = 8, fps = 16, loop = true },
}
for id, first in pairs(BADGE_FIRST) do
	BOOKS["badge_" .. id] = { sheet = "badges", first = first, count = 10, fps = 12, loop = true, badge = id }
end
-- the VIG look: one still gold frame per badge and per rank medal (marks_gold.tga; its cell 6 is the gold milestone tile)
for n, id in ipairs(FX.BADGE_IDS) do
	BOOKS["badge_" .. id .. "_gold"] = { sheet = "marks_gold", first = n - 1, count = 1, fps = 1, loop = true, badge = id }
end

-- 2.6.5 "after dark": the round-2 moments (tools/make_fx_after_dark.py makes Media/fx/ad_<moment>_<letter>.tga). Each
-- sheet is 1024 x 512, 32 frames in an 8 x 4 grid of cell px played at 18 fps, white light in alpha (ADD), tinted here:
-- violet, and gold only where it means money, the founder or a VIG (the rider's own moments: FX.RiderGold).
-- still: the frame shown face-on under Reduce motion.
local AD_VIOLET = { 0.663, 0.455, 0.961 } -- #A974F5
local AD_GOLD = { 0.976, 0.773, 0.243 } -- C.gold (C is defined below)
local AD_FRAMES, AD_FPS, AD_STILL = 32, 18, 16
local AD = {
	summon = { cell = 128 }, booking = { cell = 96 }, found = { cell = 96 }, arrival = { cell = 96 },
	complete = { cell = 96, gold = true },
	bigfare = { cell = 96, gold = true }, fivestar = { cell = 96 }, goal = { cell = 96, gold = true },
	milestone = { cell = 96 }, plate = { cell = 64 }, -- plate: the warlock's portal (FX.Nameplates)
}
-- the variations shipped, one line per moment: a later release adds letters here (and PICKS in the converter), and
-- FX.Variant then draws one at random each play
local AD_ORDER = {
	summon = "c",
	booking = "c",
	found = "a",
	arrival = "a",
	complete = "d",
	bigfare = "d",
	fivestar = "b",
	goal = "b",
	milestone = "c",
	plate = "a",
}
-- slot (the book name an effect asks for) -> its variations, parallel lists (index n is the same letter in each)
local VARIANTS = {}
local function adBooks(moment, slot, extra)
	local m = AD[moment]
	local list = {}
	for x in AD_ORDER[moment]:gmatch("%a") do
		local sheet = "ad_" .. moment .. "_" .. x
		if not SHEETS[sheet] then
			SHEETS[sheet] = { file = sheet, w = 1024, h = 512, cell = m.cell, cols = 8, blend = "ADD" }
		end
		local name = slot and (sheet .. "_" .. slot) or sheet
		local b = { sheet = sheet, first = 0, count = AD_FRAMES, fps = AD_FPS, still = AD_STILL,
			tint = m.gold and AD_GOLD or AD_VIOLET }
		for k, v in pairs(extra or {}) do b[k] = v end
		BOOKS[name] = b
		list[#list + 1] = name
	end
	return list
end
for moment in pairs(AD) do VARIANTS[moment] = adBooks(moment) end
-- the summon's opening, once; held open (the rider's summon) it hands off to the turning portal loop (portal_loop below)
VARIANTS.portal_open = adBooks("summon", "open")
VARIANTS.portal_open_gold = VARIANTS.portal_open
VARIANTS.arrival_gold, VARIANTS.milestone_gold = VARIANTS.arrival, VARIANTS.milestone
VARIANTS.paid, VARIANTS.coins = VARIANTS.complete, VARIANTS.bigfare
VARIANTS.plate = adBooks("plate", "loop", { loop = true }) -- one seamless cycle, repeating while the cast lasts
FX.AD_GOLD = AD_GOLD
FX.AD_VIOLET = AD_VIOLET
-- (2.6.5, moment 12) "Beamed up": a column of light comes down onto the rider as their summon arrives: on the
-- rider's nameplate, for the driver's crew (FX.Nameplates; 3.0.0: no card on the rider's own screen any more). The maintainer's pick
-- 12-c (no other variation shipped; a later release may add more). tools/make_fx_beam.py: 32 tall frames (96 x 192)
-- in a 10-column grid, 18 fps; the beam's top is the frame's top, the rider's feet at FX.BEAM_FOOT of its height.
SHEETS.ad_beam_c = { file = "ad_beam_c", w = 1024, h = 1024, cell = 96, cellH = 192, cols = 10, blend = "ADD" }
BOOKS.beam = { sheet = "ad_beam_c", first = 0, count = 32, fps = 18, still = 18, tint = AD_VIOLET }
FX.BEAM_FOOT = 0.879
-- (the tests and the preview) the moments, each one's variation books in play order
function FX.Variants(slot)
	local list = VARIANTS[slot]
	if not list then return nil end
	local out = {}
	for i, n in ipairs(list) do out[i] = n end
	return out
end

-- one of n variations: random, never the same one twice in a row for a slot (forced: 1..n, for the tests and previews)
local variantSeed, lastVariant = nil, {}
function FX.Variant(slot, forced)
	local list = VARIANTS[slot]
	local n = list and #list or 0
	if n == 0 then return nil end
	forced = W.Num(forced)
	if forced and forced >= 1 and forced <= n then
		lastVariant[slot] = floor(forced)
		return lastVariant[slot]
	end
	if not variantSeed then variantSeed = (floor((W.Num(GetTime and GetTime()) or 0) * 1000) % 2147483646) + 1 end
	variantSeed = (variantSeed * 16807) % 2147483647
	local pick = (variantSeed % n) + 1
	if n > 1 and pick == lastVariant[slot] then pick = pick % n + 1 end
	lastVariant[slot] = pick
	return pick
end
-- a variation's book for a slot (n: 1..#list), or the name itself when it is not a moment slot
local function resolveBook(name, n)
	local list = VARIANTS[name]
	if not list then return name end
	return list[math.max(1, math.min(#list, n or 1))]
end
FX.ResolveBook = resolveBook

-- The arcane pack. fullOnly: moves only on "full" (Light and Off hold the rest frame, face-on);
-- overlay: a pure light accent, not drawn at all unless "full" (its sheet is never loaded then).
BOOKS.summon_build = { sheet = "summon", first = 0, count = 24, fps = 20, fullOnly = true }
BOOKS.summon_loop = { sheet = "summon", first = 24, count = 16, fps = 16, loop = true, fullOnly = true }
BOOKS.dimensional_rift = { sheet = "dimensional_rift", first = 0, count = 32, fps = 20 }
BOOKS.wisp_swarm = { sheet = "wisp_swarm", first = 0, count = 16, fps = 18, loop = true, overlay = true }
BOOKS.hourglass = { sheet = "hourglass", first = 0, count = 24, fps = 12, loop = true, fullOnly = true }
BOOKS.portal_key = { sheet = "portal_key", first = 0, count = 24, fps = 16, loop = true, fullOnly = true }
BOOKS.soulshard = { sheet = "soulshard", first = 0, count = 32, fps = 16, loop = true, fullOnly = true }

-- Driver titles (W.RANKS rung 1..5 + founder in title_emblems.tga; rungs 6..16 in title_emblems_top.tga)
local TITLE_FIRST = {
	learner = 0, cabbie = 10, black_cab = 20, chauffeur = 30, knowledge = 40, founder = 50,
	night_shift = 0, surge_pricing = 10, five_stars = 20, rift_captain = 30,
	shard_baron = 40, portal_tycoon = 50, closet_captain = 60, grand_summoner = 70,
	rift_lord = 80, astral_cablord = 90, owns_fleet = 100,
}
local TOP_TITLES = {
	night_shift = true, surge_pricing = true, five_stars = true, rift_captain = true,
	shard_baron = true, portal_tycoon = true, closet_captain = true, grand_summoner = true,
	rift_lord = true, astral_cablord = true, owns_fleet = true,
}
FX.TITLE_IDS = {
	"learner", "cabbie", "black_cab", "chauffeur", "knowledge",
	"night_shift", "surge_pricing", "five_stars", "rift_captain",
	"shard_baron", "portal_tycoon", "closet_captain", "grand_summoner",
	"rift_lord", "astral_cablord", "owns_fleet",
	"founder",
}
function FX.TitleFirst(id) return TITLE_FIRST[id] end
function FX.TitleSheet(id) return id and TITLE_FIRST[id] and (TOP_TITLES[id] and "title_emblems_top" or "title_emblems") or nil end
-- the emblem for a rank rung; founder = true (the caller checked W.IsCreator) gives the founder's crest
function FX.TitleForRung(rung, founder)
	if founder then return "founder" end
	rung = W.Num(rung)
	if not rung then return nil end
	local cap = #FX.TITLE_IDS - 1 -- founder sits last and is never reached by numeric rung
	if type(W.RANKS) == "table" and #W.RANKS > 0 and #W.RANKS < cap then cap = #W.RANKS end
	return FX.TITLE_IDS[math.max(1, math.min(cap, math.floor(rung)))]
end
for id, first in pairs(TITLE_FIRST) do
	local sheet = TOP_TITLES[id] and "title_emblems_top" or "title_emblems"
	BOOKS["title_" .. id] = { sheet = sheet, first = first, count = 10, fps = 12, loop = true, badge = id, still = 0 }
	if TOP_TITLES[id] then -- (3.0.0) the same medal and frames in gold
		BOOKS["title_" .. id .. "_gold"] = { sheet = "title_emblems_top_gold", first = first, count = 10, fps = 12, loop = true, badge = id, still = 0 }
	end
end
for n = 1, 5 do -- rungs 1..5 have VIG gold twins in marks_gold, rungs 6..16 in title_emblems_top_gold (above); the founder's crest keeps its own art
	BOOKS["title_" .. FX.TITLE_IDS[n] .. "_gold"] = { sheet = "marks_gold", first = 7 + n, count = 1, fps = 1, loop = true, badge = FX.TITLE_IDS[n] }
end
-- (for the tests) a sheet's grid and a book's frame run, copied
function FX.SheetInfo(name)
	local s = SHEETS[name]
	if not s and VARIANTS[name] then s = SHEETS[BOOKS[resolveBook(name, 1)].sheet] end -- (2.6.5) a moment: its first variation's sheet
	if not s then return nil end
	return { file = s.file, w = s.w, h = s.h, cell = s.cell, cellH = s.cellH, cols = s.cols, blend = s.blend }
end
function FX.BookInfo(name)
	local b = BOOKS[name] or (VARIANTS[name] and BOOKS[resolveBook(name, 1)]) -- (2.6.5) a moment: its first variation
	if not b then return nil end
	return { sheet = b.sheet, first = b.first, count = b.count, fps = b.fps, loop = b.loop == true,
		fullOnly = b.fullOnly == true, overlay = b.overlay == true, badge = b.badge, still = b.still, tint = b.tint }
end

-- parts.tga (512x256): x, y, w, h. runes and rays are files of their own (they turn).
local PARTS = {
	glow = { 0, 0, 128, 128 }, ring = { 128, 0, 128, 128 }, flare = { 256, 0, 128, 128 }, star = { 384, 0, 128, 128 },
	spark = { 0, 128, 64, 64 }, mote = { 64, 128, 64, 64 }, streak = { 128, 128, 64, 64 }, twinkle = { 192, 128, 64, 64 },
}
local LONE = { runes = true, rays = true, runes_gold = true }

-- the author's colours
local C = {
	violet = { 0.533, 0.247, 0.855 }, bright = { 0.804, 0.490, 0.961 }, magenta = { 0.894, 0.404, 0.988 },
	gold = { 0.976, 0.773, 0.243 }, deepgold = { 0.694, 0.529, 0.247 }, white = { 1, 1, 1 }, hot = { 1, 0.86, 1 },
}

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function now() return (W.Num(GetTime and GetTime()) or 0) end

local function call(obj, m, ...)
	if obj == nil then return nil end
	local f = obj[m]
	if type(f) ~= "function" then return nil end
	local ok, a, b = pcall(f, obj, ...)
	if ok then return a, b end
	return nil
end

local function clamp01(x) if x < 0 then return 0 elseif x > 1 then return 1 end return x end
local function easeOut(t) t = clamp01(t) return 1 - (1 - t) ^ 3 end

-- 0..1: rises over fin after t0, falls over fout before t1 (t1 nil = forever)
local function envelope(t, t0, t1, fin, fout)
	if t < t0 or (t1 and t > t1) then return 0 end
	local a = 1
	if fin and fin > 0 then a = min(a, (t - t0) / fin) end
	if t1 and fout and fout > 0 then a = min(a, (t1 - t) / fout) end
	return clamp01(a)
end

-- A small stable number from a name or number (spreads crowns' start frames).
local function hash(seed)
	if type(seed) == "number" then return floor(math.abs(seed)) % 997 end
	local s, h = tostring(seed or ""), 0
	for i = 1, #s do h = (h * 31 + s:byte(i)) % 100003 end
	return h % 997
end
FX.Hash = hash

function FX.Mode()
	local TH, m = W.Theme, W.db and W.db.fx -- (#305) Reduce motion reads "off": no moving effects
	if (TH and TH.ReduceMotion and TH.ReduceMotion()) or m == "off" then return "off" end
	return m == "light" and m or "full"
end

local function setTex(tex, file, blend, wrapH)
	local path = MEDIA .. file
	-- outside its edges a texture is clear: a turned sprite never shows a smeared border (wrapH: a sheet that repeats across)
	local ok = pcall(tex.SetTexture, tex, path, wrapH or "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	if not ok then pcall(tex.SetTexture, tex, path) end
	if blend and tex.SetBlendMode then pcall(tex.SetBlendMode, tex, blend) end
end

local function frameCoords(sheet, index)
	local col = index % sheet.cols
	local row = floor(index / sheet.cols)
	local ch = sheet.cellH or sheet.cell -- (2.6.5) a tall frame (the beam): cell is its width
	local l = ((sheet.x0 or 0) + col * sheet.cell) / sheet.w
	local t = ((sheet.y0 or 0) + row * ch) / sheet.h
	return l, l + sheet.cell / sheet.w, t, t + ch / sheet.h
end
FX.FrameCoords = function(sheetName, index)
	local sh = SHEETS[sheetName]
	if not sh and VARIANTS[sheetName] then sh = SHEETS[BOOKS[resolveBook(sheetName, 1)].sheet] end -- (2.6.5) a moment: its first variation's grid
	return frameCoords(sh, index)
end

local function partCoords(name)
	local p = PARTS[name]
	if not p then return 0, 1, 0, 1 end
	return p[1] / 512, (p[1] + p[3]) / 512, p[2] / 256, (p[2] + p[4]) / 256
end

-- A turned whole texture: the four corners turned round the middle.
local function turn(tex, a)
	local c, s = cos(a), sin(a)
	local function at(u, v) return 0.5 + u * c - v * s, 0.5 + u * s + v * c end
	local ulx, uly = at(-0.5, -0.5)
	local llx, lly = at(-0.5, 0.5)
	local urx, ury = at(0.5, -0.5)
	local lrx, lry = at(0.5, 0.5)
	tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
end

local function tint(tex, col, a)
	col = col or C.white
	tex:SetVertexColor(col[1], col[2], col[3], a or 1)
end

---------------------------------------------------------------------------
-- The shared driver
---------------------------------------------------------------------------

local driver
local driverShown = false        -- what driverOn last asked of the frame (created hidden)
local others = false             -- more than portals moves: flipbooks or screen effects
local live, liveCount = {}, 0   -- flipbooks animating now
local waiting = {}               -- flipbooks that want to animate (over the cap): shown static
local playing = {}               -- screen effects running
local turning, turningN = {}, 0  -- portals on screen that move now (FX.Portal)
local acc = 0
local stepList = {} -- the flipbooks to step this frame (a copy of `live`, reused)

local function driverOn()
	if not driver then return end
	others = liveCount > 0 or next(playing) ~= nil
	local want = others or turningN > 0
	if want == driverShown then return end -- every frame asks; the frame is only told of a change
	driverShown = want
	if want then driver:Show() else driver:Hide() end
end

local stepBook, applyFrame, updateEffect, releaseEffect, loadSprites, stepPortals, refreshPortals, dropFailed

local function onUpdate(_, elapsed)
	if turningN > 0 then
		stepPortals(elapsed)
		if not others then return end
	end
	elapsed = W.Num(elapsed) or 0
	local t = now()
	for fx in pairs(playing) do
		local ok, err = pcall(updateEffect, fx, t)
		if not ok then
			W.Error("fx " .. tostring(fx.name), err)
			playing[fx] = nil
			pcall(releaseEffect, fx)
		end
	end
	acc = acc + elapsed
	if acc >= STEP then
		local steps = min(3, floor(acc / STEP))
		acc = acc - steps * STEP
		if acc > STEP then acc = 0 end
		-- walk a copy: stepBook may unregister a book, and promote() then adds a key to `live`; adding a key
		-- while pairs() walks a table is undefined in Lua 5.1 (a book skipped or stepped twice, or "invalid key to 'next'")
		local n = 0
		for book in pairs(live) do n = n + 1; stepList[n] = book end
		for i = n + 1, #stepList do stepList[i] = nil end
		for i = 1, n do
			local book = stepList[i]
			stepList[i] = nil
			if live[book] then -- an earlier book's step may have taken it off already
				local ok, err = pcall(stepBook, book, steps, t)
				if not ok then
					W.Error("fx flipbook", err)
					if live[book] then
						live[book] = nil
						liveCount = liveCount - 1
					end
				end
			end
		end
	end
	driverOn()
end

local function ensureDriver()
	if driver then return driver end
	driver = CreateFrame("Frame", nil, UIParent)
	driver:Hide()
	driver:SetScript("OnUpdate", function(self, elapsed)
		local ok, err = pcall(onUpdate, self, elapsed)
		if not ok then
			W.Error("fx driver", err)
			dropFailed()
		end
	end)
	return driver
end

---------------------------------------------------------------------------
-- Flipbooks: frames whose texture steps through a run of cells
---------------------------------------------------------------------------

local books = setmetatable({}, { __mode = "k" }) -- every flipbook made (for Refresh)

local function wantsMotion(book)
	if book.def.count == 1 then return false end
	local mode = FX.Mode()
	if mode == "off" then return false end
	if book.still then return false end -- (round 13, I2) held face-on (SetStill)
	if book.badge and mode ~= "full" then return false end
	if (book.def.fullOnly or book.def.overlay) and mode ~= "full" then return false end -- (arcane pack) still on Light
	return book.def.loop == true or not book.done
end

applyFrame = function(book)
	local def = book.def
	if not book.texSet then
		local sh = SHEETS[def.sheet]
		setTex(book.tex, sh.file, book.blend or sh.blend, sh.wrapH)
		book.texSet = true
		if (book.tintOverride or def.tint) and book.kind ~= "layer" then tint(book.tex, book.tintOverride or def.tint) end -- (2.6.5) white art on its own: its tint
	end
	if book.nativeOn then return end -- the FlipBook animation turns the pages
	local idx = def.first + (floor(book.pos) % def.count)
	if idx ~= book.shown then
		book.shown = idx
		book.tex:SetTexCoord(frameCoords(SHEETS[def.sheet], idx))
	end
end

local function promote()
	while liveCount < MAX_LIVE do
		local best
		for b in pairs(waiting) do
			if not best or (b.priority or 1) > (best.priority or 1) then best = b end
		end
		if not best then return end
		waiting[best] = nil
		live[best] = true
		liveCount = liveCount + 1
	end
end

local function unregister(book)
	waiting[book] = nil
	if live[book] then
		live[book] = nil
		liveCount = liveCount - 1
		promote()
	end
	driverOn()
end

local function register(book)
	if live[book] then return end
	if liveCount >= MAX_LIVE then
		-- full: a crown may take the place of a lower-priority flipbook
		local victim
		for b in pairs(live) do
			if (b.priority or 1) < (book.priority or 1) and (not victim or (b.priority or 1) < (victim.priority or 1)) then victim = b end
		end
		if victim then
			live[victim] = nil
			liveCount = liveCount - 1
			waiting[victim] = true
		else
			waiting[book] = true
			return
		end
	end
	waiting[book] = nil
	live[book] = true
	liveCount = liveCount + 1
	ensureDriver()
	driverOn()
end

-- Whether the flipbook should move now; registers or unregisters it, and shows its rest frame.
local function refreshBook(book)
	local visible = W.Plain(call(book, "IsVisible")) == true
	if not visible and not book.texSet then
		unregister(book)
		return -- lazy: no texture until it is first seen
	end
	if book.def.overlay then
		-- a light accent: drawn only on "full"; otherwise hidden and its sheet left unloaded
		if FX.Mode() ~= "full" then
			unregister(book)
			book.tex:Hide()
			return
		end
		book.tex:Show()
	else
		book.tex:Show()
	end
	if visible and book.glow then loadSprites(book) end
	local moving = visible and wantsMotion(book)
	if moving then
		register(book)
	else
		unregister(book)
		if not wantsMotion(book) and not book.done then book.pos = book.restFrame or 0 end
	end
	if book.nativeGroup then
		if moving and not book.nativeOn then
			if not book.texSet then applyFrame(book) end
			book.tex:SetTexCoord(0, 1, 0, 1)
			book.nativeOn = true
			if not pcall(book.nativeGroup.Play, book.nativeGroup) then
				book.nativeOn, book.nativeGroup = false, nil
				book.shown = nil
			end
		elseif not moving and book.nativeOn then
			pcall(book.nativeGroup.Stop, book.nativeGroup)
			book.nativeOn = false
			book.shown = nil
		end
	end
	applyFrame(book)
	if book.extra then pcall(book.extra, book, now(), 0) end
end

stepBook = function(book, steps, t)
	if W.Plain(call(book, "IsVisible")) ~= true then
		unregister(book)
		return
	end
	local def = book.def
	if book.nativeOn then
		if book.extra then book.extra(book, t, steps) end
		return
	end
	book.pos = book.pos + steps * (def.fps / FPS) * (book.rate or 1)
	if book.pos >= def.count then
		if def.loop then
			book.pos = book.pos % def.count
		else
			book.pos = def.count - 1
			book.done = true
			unregister(book)
			if book.onDone then pcall(book.onDone, book) end
		end
	end
	applyFrame(book)
	if book.extra then book.extra(book, t, steps) end
end

local function newBook(parent, name, size, kind)
	if VARIANTS[name] and kind ~= "layer" then name = resolveBook(name, FX.Variant(name)) end -- (2.6.5) a moment on its own: one variation
	local def = BOOKS[name] or BOOKS[resolveBook(name, 1)]
	if not def then return nil end
	local f = CreateFrame("Frame") f:SetParent(parent or UIParent) -- no parent first, then parented (PST-01: one line, alpha-known.txt)
	size = W.Num(size) or 32
	f:SetSize(size, size)
	call(f, "EnableMouse", false)
	local tex = f:CreateTexture(nil, "ARTWORK")
	tex:SetAllPoints(f)
	f.tex = tex
	f.def = def
	f.name = name
	f.kind = kind or "flipbook"
	f.badge = def.badge
	f.pos = 0
	f.restFrame = 0
	f.priority = 1
	f.wuberFX = true
	f:SetScript("OnShow", function(self)
		local ok, err = pcall(refreshBook, self)
		if not ok then W.Error("fx show", err) end
	end)
	-- (3.0.0) The game's own animation ends with the picture. It cuts one picture out of the whole sheet, and stops when its frame is hidden:
	-- one that still counted as running was not started again, and the whole sheet stood there
	local function stopNative(self)
		if not self.nativeOn then return end
		if self.nativeGroup then pcall(self.nativeGroup.Stop, self.nativeGroup) end
		self.nativeOn, self.shown = false, nil
	end
	f:SetScript("OnHide", function(self) pcall(unregister, self) stopNative(self) end)
	-- methods
	f.SetSeed = function(self, seed)
		local n = hash(seed)
		self.pos = n % self.def.count
		self.rate = 0.92 + (n % 17) / 100 -- a touch faster or slower: never in step for long
	end
	f.Stop = function(self)
		unregister(self)
		stopNative(self)
		self.pos = self.restFrame or 0
		self.done = true
		applyFrame(self)
	end
	f.Play = function(self)
		self.done = false
		self.pos = 0
		pcall(refreshBook, self)
	end
	f.Refresh = function(self) pcall(refreshBook, self) end
	-- (round 13, I2) SetStill(true): stands still on its rest frame (a badge face-on); false: moves again
	f.SetStill = function(self, on)
		on = on and true or false
		if self.still == on then return end
		self.still = on
		if on then self.pos = self.restFrame or 0 end
		pcall(refreshBook, self) -- (draws the rest frame once seen; no sheet is loaded before that)
	end
	f.SetBook = function(self, other)
		local d = BOOKS[other]
		if not d then return false end
		self.def, self.name, self.badge, self.shown = d, other, d.badge, nil
		self.texSet = false
		self.pos = 0
		self.done = false
		pcall(refreshBook, self)
		return true
	end
	books[f] = true
	return f
end

-- A native FlipBook animation for a whole-sheet loop (the crown), when the client has one.
-- Tried once; if anything about it fails, the shared driver does the work from then on.
local nativeFailed = false
local function tryNative(book)
	if nativeFailed or FX.noNative or (book.def.sheet ~= "crown" and book.def.sheet ~= "crown_gold") then return false end
	local sheet = SHEETS[book.def.sheet]
	local ok = pcall(function()
		local ag = book.tex:CreateAnimationGroup()
		local a = ag:CreateAnimation("FlipBook")
		if type(a.SetFlipBookRows) ~= "function" or type(a.SetFlipBookColumns) ~= "function"
			or type(a.SetFlipBookFrames) ~= "function" then
			error("no flipbook")
		end
		a:SetFlipBookRows(sheet.h / sheet.cell)
		a:SetFlipBookColumns(sheet.cols)
		a:SetFlipBookFrames(book.def.count)
		call(a, "SetFlipBookFrameWidth", 0)
		call(a, "SetFlipBookFrameHeight", 0)
		a:SetDuration(book.def.count / book.def.fps / (book.rate or 1))
		ag:SetLooping("REPEAT")
		book.nativeGroup = ag
		book.nativeAnim = a
	end)
	if not ok then
		nativeFailed = true
		return false
	end
	return true
end
FX.TryNative = tryNative

---------------------------------------------------------------------------
-- Crowns and badges
---------------------------------------------------------------------------

-- Spots on the crown where a glint flashes (x, y as parts of the frame size)
local GLINTS = { { 0.18, 0.08 }, { -0.2, -0.18 }, { 0.05, 0.3 }, { 0.26, -0.2 }, { -0.08, 0.02 } }

local function crownExtra(book, t, steps)
	local size = book.size or 32
	local mode = book.still and "off" or FX.Mode() -- (held still: no glint and no mote stands frozen on it)
	local ph = book.phase or 0
	-- the glow breathing behind it
	if book.glow then
		local a = 0.42
		if mode ~= "off" then a = 0.36 + 0.14 * sin(t * 2.1 + ph) end
		book.glow:SetAlpha(a)
	end
	-- a glint flashing on a gem every few seconds
	-- (crownExtra alone anchors, shows and hides the glint and the motes: each has the one CENTER anchor, so SetPoint
	-- replaces it with no ClearAllPoints first, and Show or Hide is called only when it changes what is on screen)
	if book.glint then
		local on = false
		if mode ~= "off" then
			local period = 2.6
			local u = ((t + ph) % period) / period
			local cyc = floor((t + ph) / period)
			if u < 0.16 then
				on = true
				local spot = GLINTS[(cyc + floor(ph)) % #GLINTS + 1]
				local k = sin(u / 0.16 * pi)
				local s = size * (0.25 + 0.35 * k)
				book.glint:SetSize(s, s)
				local x, y = spot[1] * size, spot[2] * size
				if book.glintX ~= x or book.glintY ~= y then -- one spot for a whole flash
					book.glint:SetPoint("CENTER", book, "CENTER", x, y)
					book.glintX, book.glintY = x, y
				end
				book.glint:SetAlpha(k)
			end
		end
		if book.glintShown ~= on then
			if on then book.glint:Show() else book.glint:Hide() end
			book.glintShown = on
		end
	end
	-- motes circling the crown (full effects only)
	if book.motes then
		local on = mode == "full"
		local change = book.motesShown ~= on
		for i, m in ipairs(book.motes) do
			if on then
				local a = t * 1.4 + ph + i * 2.094
				local depth = sin(a)                 -- in front when positive
				m:SetPoint("CENTER", book, "CENTER", cos(a) * size * 0.56, -0.08 * size + depth * size * 0.12 + sin(t * 3 + i) * size * 0.05)
				local s = size * (0.12 + 0.05 * depth)
				m:SetSize(s, s)
				m:SetAlpha(0.35 + 0.45 * (depth + 1) / 2)
			end
			if change then
				if on then m:Show() else m:Hide() end
			end
		end
		book.motesShown = on
	end
end

local function loadSprite(tex)
	local want = tex.wuberSprite
	if not want then return end
	tex.wuberSprite = nil
	if LONE[want.part] then
		setTex(tex, want.part, want.blend)
	else
		setTex(tex, "parts", want.blend)
		tex:SetTexCoord(partCoords(want.part))
	end
end

-- A sprite texture; lazy ones get their file only when first shown (loadSprites).
local function addSprite(frame, part, layer, sub, col, blend, lazy)
	local tex = frame:CreateTexture(nil, layer or "OVERLAY", nil, sub or 0)
	tex.wuberSprite = { part = part, blend = blend or "ADD" }
	if not lazy then loadSprite(tex) end
	tint(tex, col)
	return tex
end

loadSprites = function(book)
	if book.glow then loadSprite(book.glow) end
	if book.glint then loadSprite(book.glint) end
	for _, m in ipairs(book.motes or {}) do loadSprite(m) end
end

-- The founder's or VIG's crown: glow behind, the Cycles-rendered crown turning, a glint on its gems
-- and motes circling it. seed (name or number) sets where in the turn it starts. look: nil (founder),
-- "gold" (VIG), or "goldBig" (VIG celebration, no native FlipBook).
function FX.Crown(parent, size, seed, look)
	local ok, res = pcall(function()
		size = W.Num(size) or 32
		local gold = look == "gold" or look == "goldBig"
		local bname = look == "goldBig" and "crown_gold_big" or (look == "gold" and "crown_gold" or "crown")
		local book = newBook(parent, bname, size, "crown")
		if not book then return nil end
		book.size = size
		book.priority = 2
		book:SetSeed(seed or 0)
		book.phase = (hash(seed or 0) % 100) / 100 * 2.6
		book.restFrame = 0
		if look ~= "goldBig" and not (W.db and W.db.fxNoNative) then tryNative(book) end
		local glow = addSprite(book, "glow", "BACKGROUND", -1, gold and { 1, 0.72, 0.20 } or C.violet, "ADD", true)
		glow:SetPoint("CENTER", book, "CENTER", 0, -size * 0.04)
		glow:SetSize(size * 1.7, size * 1.45)
		book.glow = glow
		book.glint = addSprite(book, "star", "OVERLAY", 3, { 1, 0.95, 0.8 }, "ADD", true)
		book.glint:Hide()
		book.glintShown = false
		book.motes = {}
		for i = 1, 3 do
			local col = gold and (i == 2 and { 1, 0.93, 0.70 } or C.gold) or (i == 2 and C.gold or C.magenta)
			local m = addSprite(book, "spark", "OVERLAY", 2, col, "ADD", true)
			m:Hide()
			book.motes[i] = m
		end
		book.motesShown = false
		book.extra = crownExtra
		book.SetCrownSize = function(self, s)
			s = W.Num(s) or self.size
			self.size = s
			self:SetSize(s, s)
			self.glow:SetSize(s * 1.7, s * 1.45)
		end
		pcall(refreshBook, book)
		return book
	end)
	if ok then return res end
	W.Error("fx crown", res)
	return nil
end

-- A driver's badge token (W.BADGES id). Unknown ids: nil (nothing shows). gold: VIG gold cell when true.
function FX.Badge(parent, id, size, gold)
	id = W.Str(id)
	if not id or not BADGE_FIRST[id] then return nil end
	local ok, res = pcall(function()
		local useGold = gold == true
		local book = newBook(parent, "badge_" .. id .. (useGold and "_gold" or ""), W.Num(size) or 20, "badge")
		if not book then return nil end
		book.gold = useGold
		book.restFrame = 0
		book.SetBadge = function(self, other, g)
			other = W.Str(other)
			if not other or not BADGE_FIRST[other] then return false end
			if g ~= nil then self.gold = g == true end
			return self:SetBook("badge_" .. other .. (self.gold and "_gold" or ""))
		end
		pcall(refreshBook, book)
		return book
	end)
	if ok then return res end
	W.Error("fx badge", res)
	return nil
end

-- (arcane pack, driver side) A plain click-through host that cuts its children off at its edges (SetClipsChildren):
-- an accent laid on a card goes inside it, so a sprite can never hang over the card's edge. No text, no mouse.
function FX.Clip(parent)
	local f = CreateFrame("Frame") f:SetParent(parent or UIParent) -- no parent first, then parented (PST-01: one line, alpha-known.txt)
	call(f, "EnableMouse", false)
	call(f, "SetClipsChildren", true)
	return f
end

-- (arcane pack, driver side) A title emblem on a plain click-through host with no text: host:SetTitle(id) shows the
-- emblem for an FX.TITLE_IDS id (nil hides the host). The emblem turns on Full only (the badge rule). ringSize only
-- sizes the host (the star ring once drawn behind the emblem is gone since 2.6.0). Nothing loads before it is seen.
function FX.TitleEmblem(parent, size, ringSize)
	local ok, res = pcall(function()
		size = W.Num(size) or 30
		ringSize = W.Num(ringSize) or floor(size * 1.75)
		local host = CreateFrame("Frame") host:SetParent(parent or UIParent)
		host:SetSize(max(size, ringSize), max(size, ringSize))
		call(host, "EnableMouse", false)
		host.SetTitle = function(self, id, gold)
			if not (id and TITLE_FIRST[id]) then
				self:Hide()
				return
			end
			local bname = (gold == true and BOOKS["title_" .. id .. "_gold"]) and ("title_" .. id .. "_gold") or ("title_" .. id)
			if not self.emblem then
				self.emblem = FX.Flipbook(self, bname, size)
				if self.emblem then
					self.emblem:SetPoint("CENTER", self, "CENTER", 0, 0)
				end
			elseif self.titleBook ~= bname then
				self.emblem:SetBook(bname)
			end
			self.titleId = id
			self.titleBook = bname
			self:Show()
		end
		return host
	end)
	if ok then return res end
	W.Error("fx title emblem", res)
	return nil
end

-- The player's own driver title id (W.Drive.RankInfo's rung; the founder's crest on the founder's character), or nil.
-- needDriven: nil unless this character has a verified summon (for rider pages: a rider who never drove has no title).
function FX.MyTitle(needDriven)
	local DRv = W.Drive
	if type(DRv) ~= "table" or type(DRv.RankInfo) ~= "function" then return nil end
	local okI, info = pcall(DRv.RankInfo)
	if not okI or type(info) ~= "table" then return nil end
	local founder = false
	if type(W.IsCreator) == "function" and type(W.Me) == "function" then
		local okF, yes = pcall(function() return W.IsCreator(W.Me()) end)
		founder = okF and yes == true
	end
	if needDriven and not founder and (W.Num(info.n) or 0) <= 0 then return nil end
	return FX.TitleForRung(info.rung, founder)
end

-- Any looping flipbook by name ("crown", "badge_star", "portal_loop", "coin", ...)
function FX.Flipbook(parent, name, size)
	if name == "crown" then return FX.Crown(parent, size) end
	local ok, res = pcall(function()
		local book = newBook(parent, name, size, "flipbook")
		if book then pcall(refreshBook, book) end
		return book
	end)
	if ok then return res end
	W.Error("fx flipbook", res)
	return nil
end

---------------------------------------------------------------------------
-- Screen effects: layered compositions
---------------------------------------------------------------------------
-- Layer kinds:
--   book:   the pre-rendered flipbook core (w: size as a part of the effect's size)
--   sprite: part, w (and h), colour, a (peak alpha), t0/t1, fin/fout, s0 -> s1 over sdur,
--           spin (degrees a second; runes and rays only), pulse
--   burst:  particles: part, n, at, life, speed, drag, grav, colours, size, spread, r0, line

local EFFECTS = {}

-- (2.6.5) the new opening once (32 frames at 18 fps, fading itself out); held open (the rider's summon), the turning
-- portal loop fades in under its last part and keeps turning until the summon lands (held: drawn only while looping)
EFFECTS.portal_open = {
	size = 260, dur = 32 / 18, held = true,
	layers = {
		{ kind = "sprite", part = "glow", w = 1.25, col = C.violet, a = 0.55, t0 = 0, fin = 0.5, s0 = 0.2, s1 = 1, sdur = 0.7 },
		{ kind = "sprite", part = "runes", w = 1.12, col = C.bright, a = 0.9, t0 = 0.12, fin = 0.45, s0 = 0.6, s1 = 1, sdur = 0.8, spin = -22 },
		{ kind = "sprite", part = "runes", w = 0.82, col = C.magenta, a = 0.45, t0 = 0.3, fin = 0.5, s0 = 0.5, s1 = 1, sdur = 0.9, spin = 34 },
		{ kind = "book", book = "portal_open", w = 1.0, t0 = 0, col = AD_VIOLET },
		{ kind = "book", book = "portal_loop", w = 1.0, t0 = 1.11, fin = 0.56, loop = true, held = true },
		{ kind = "sprite", part = "rays", w = 1.2, col = C.magenta, a = 0.55, t0 = 0.24, t1 = 1.1, fin = 0.08, fout = 0.6, s0 = 0.5, s1 = 1.3, sdur = 0.8, spin = 40 },
		{ kind = "sprite", part = "flare", w = 1.6, h = 0.4, col = C.hot, a = 0.9, t0 = 0.26, t1 = 0.8, fin = 0.05, fout = 0.45, s0 = 0.4, s1 = 1.2, sdur = 0.5 },
		{ kind = "burst", part = "spark", n = 26, at = 0.3, life = { 0.6, 1.0 }, speed = { 0.5, 1.2 }, drag = 2.4, grav = 0,
			cols = { C.magenta, C.gold, C.bright }, size = { 0.025, 0.05 }, a = 1 },
	},
}

-- (arcane pack) the rift tearing open and zipping shut once, over the portal when it opens (UI.Rider.Ride)
EFFECTS.dimensional_rift = {
	size = 144, dur = 1.6,
	layers = {
		{ kind = "book", book = "dimensional_rift", w = 1.0, t0 = 0 },
	},
}

EFFECTS.portal_loop = {
	size = 220, dur = 0.8, loop = true,
	layers = {
		{ kind = "sprite", part = "glow", w = 1.25, col = C.violet, a = 0.5, t0 = 0, fin = 0.3, pulse = 0.1 },
		{ kind = "sprite", part = "runes", w = 1.12, col = C.bright, a = 0.85, t0 = 0, fin = 0.3, spin = -22 },
		{ kind = "book", book = "portal_loop", w = 1.0, t0 = 0, loop = true },
	},
}

-- (2.6.5) the after-dark moments: each is its book alone, one of the moment's variations at random (FX.Variant), the
-- whole sheet once (32 frames). The gold twins (arrival_gold, milestone_gold) are the same sheets tinted gold.
local function adEffect(slot, size, col)
	return { size = size, dur = AD_FRAMES / AD_FPS, layers = { { kind = "book", book = slot, w = 1.0, t0 = 0, col = col } } }
end
-- the rider: the booking taken (W.Booking), a driver found (the ride accepted), the arrival
EFFECTS.booking = adEffect("booking", 260, AD_VIOLET)
EFFECTS.found = adEffect("found", 260, AD_VIOLET)
EFFECTS.arrival = adEffect("arrival", 260, AD_VIOLET)
-- the milestone pop (UI.ShowNextPop), and the VIG look: the same pop in gold
EFFECTS.milestone = adEffect("milestone", 220, AD_VIOLET)
EFFECTS.milestone_gold = adEffect("milestone", 220, C.gold)
EFFECTS.milestone_gold.layers[1].book = "milestone_gold"
-- the driver: a ride paid (ride complete), a tip (the big fare), five stars, Tonight's goal reached. Money is gold.
EFFECTS.paid = adEffect("complete", 130, C.gold)
EFFECTS.paid.layers[1].book = "paid"
EFFECTS.coins = adEffect("bigfare", 260, C.gold)
EFFECTS.coins.layers[1].book = "coins"
EFFECTS.fivestar = adEffect("fivestar", 260, AD_VIOLET)
EFFECTS.goal = adEffect("goal", 260, C.gold)
-- The VIG celebration's light round the crown as it lands at 0.55 s (FX.Moments plays it once; the crown and the words
-- are its card's, not layers here).
EFFECTS.vig = {
	size = 500, dur = 3.6,
	layers = {
		{ kind = "sprite", part = "glow", w = 1.35, col = C.gold, a = 0.50, t0 = 0.05, t1 = 3.4, fin = 0.45, fout = 0.6, pulse = 0.08 },
		{ kind = "sprite", part = "rays", w = 1.55, col = C.gold, a = 0.42, t0 = 0.55, t1 = 3.3, fin = 0.12, fout = 0.7, s0 = 0.6, s1 = 1.0, sdur = 0.9, spin = 18 },
		{ kind = "sprite", part = "rays", w = 1.05, col = { 1, 0.93, 0.70 }, a = 0.26, t0 = 0.60, t1 = 3.2, fin = 0.2, fout = 0.7, s0 = 0.6, s1 = 1.0, sdur = 0.9, spin = -12 },
		{ kind = "sprite", part = "ring", w = 1.9, col = { 1, 0.93, 0.70 }, a = 0.95, t0 = 0.55, t1 = 1.25, fin = 0.03, fout = 0.55, s0 = 0.12, s1 = 1.0, sdur = 0.6 },
		{ kind = "sprite", part = "ring", w = 2.3, col = C.gold, a = 0.40, t0 = 0.67, t1 = 1.45, fin = 0.03, fout = 0.6, s0 = 0.12, s1 = 1.0, sdur = 0.7 },
		{ kind = "sprite", part = "flare", w = 2.4, h = 0.42, col = { 1, 0.93, 0.70 }, a = 0.95, t0 = 0.55, t1 = 1.05, fin = 0.03, fout = 0.42, s0 = 0.3, s1 = 1.2, sdur = 0.4 },
		{ kind = "sprite", part = "star", w = 1.0, col = { 1, 0.93, 0.70 }, a = 0.9, t0 = 0.55, t1 = 0.95, fin = 0.03, fout = 0.35, s0 = 0.3, s1 = 1.1, sdur = 0.3 },
		{ kind = "burst", part = "coin", n = 20, at = 0.55, life = { 1.1, 1.6 }, speed = { 0.9, 1.9 }, drag = 1.1, grav = -2.6,
			dir = 90, spread = 150, r0y = -0.05, size = { 0.085, 0.125 }, a = 1 },
		{ kind = "burst", part = "spark", n = 28, at = 0.55, life = { 0.5, 1.0 }, speed = { 0.8, 2.0 }, drag = 2.2, grav = 0,
			cols = { C.gold, { 1, 0.93, 0.70 }, C.deepgold }, size = { 0.02, 0.045 }, a = 1 },
		{ kind = "burst", part = "twinkle", n = 14, at = 0.7, spawn = 1.6, life = { 0.6, 1.0 }, speed = { 1.2, 3.6 }, drag = 5, grav = 0,
			cols = { C.white, C.gold }, size = { 0.035, 0.06 }, a = 1, twinkle = true },
	},
}

-- Founder gold: each portal effect again with the gold flipbooks and rune ring, and its
-- violets mapped to golds, so it reads as the same effect in gold. Built once at load from the
-- definitions above (no texture is touched until first play).
local GOLD_MAP = {
	[AD_VIOLET] = C.gold, -- (2.6.5) the after-dark art: the same sheet in gold
	[C.violet] = C.deepgold, [C.bright] = C.gold, [C.magenta] = C.gold, [C.hot] = { 1, 0.93, 0.7 },
}
local function goldOf(def)
	local g = {}
	for k, v in pairs(def) do g[k] = v end
	g.layers = {}
	for i, L in ipairs(def.layers) do
		local n = {}
		for k, v in pairs(L) do n[k] = v end
		if L.book then n.book = L.book .. "_gold" end
		if L.part == "runes" then n.part = "runes_gold" end
		if L.col then n.col = GOLD_MAP[L.col] or L.col end
		if L.cols then
			n.cols = {}
			for j, c in ipairs(L.cols) do n.cols[j] = GOLD_MAP[c] or c end
		end
		g.layers[i] = n
	end
	return g
end
EFFECTS.portal_open_gold = goldOf(EFFECTS.portal_open)
EFFECTS.portal_loop_gold = goldOf(EFFECTS.portal_loop)
EFFECTS.arrival_gold = goldOf(EFFECTS.arrival)

-- The name to play for a portal moment: the gold twin for a genuine founder's summon.
function FX.Goldify(name, gold)
	if gold and (name == "portal_open" or name == "portal_loop" or name == "arrival") then return name .. "_gold" end -- (milestone_gold: UI.ShowNextPop names it)
	return name
end

local LOOPS = { portal_open = true, portal_loop = true, portal_open_gold = true, portal_loop_gold = true }

function FX.Has(name)
	if type(name) ~= "string" then return false end
	if name == "crown" or EFFECTS[name] or BOOKS[name] then return true end
	return false
end

-- Pools of finished effects, by name
local pool = {}

-- Particles draw from math.random, except while an ownRandom effect is seeded: then from a private
-- Park-Miller generator (exact in doubles), so new effects never shift anyone else's random numbers.
local ownRng = nil
local function newRng(seed)
	local s = floor(math.abs(seed or 1)) % 2147483647
	if s == 0 then s = 1 end
	return function(a, b)
		s = (s * 16807) % 2147483647
		local x = (s - 1) / 2147483646
		if a == nil then return x end
		if b == nil then return floor(x * a) + 1 end
		return a + floor(x * (b - a + 1))
	end
end
local function rnd(a, b)
	if ownRng then return ownRng(a, b) end
	if a == nil then return math.random() end
	return math.random(a, b)
end

local function rand(r, seedState)
	return r[1] + (r[2] - r[1]) * rnd()
end

local function buildEffect(name, parent)
	local def = EFFECTS[name]
	local box = CreateFrame("Frame", nil, parent or UIParent)
	call(box, "EnableMouse", false)
	local fx = { name = name, def = def, box = box, layers = {} }
	for i, L in ipairs(def.layers) do
		local layer = { def = L }
		if L.kind == "book" then
			local b = newBook(box, L.book, 64, "layer")
			b:SetScript("OnShow", nil)
			b:SetScript("OnHide", nil)
			b:SetPoint("CENTER", box, "CENTER", 0, 0)
			call(b, "SetFrameLevel", (W.Num(call(box, "GetFrameLevel")) or 1) + 1)
			layer.book = b
		elseif L.kind == "sprite" then
			layer.tex = addSprite(box, L.part, "ARTWORK", i - 8 + 1, L.col)
			layer.tex:SetPoint("CENTER", box, "CENTER", 0, 0)
			layer.tex:Hide()
		elseif L.kind == "burst" then
			layer.p = {}
			local n = L.n
			for k = 1, n do
				local p = {}
				if L.part == "coin" then
					local cf = box:CreateTexture(nil, "OVERLAY", nil, 2)
					setTex(cf, "parts", "BLEND")
					p.tex = cf
				else
					p.tex = addSprite(box, L.part, "OVERLAY", 4, C.white)
				end
				p.tex:Hide()
				layer.p[k] = p
			end
		end
		fx.layers[i] = layer
	end
	return fx
end

local function seedBurst(fx, layer, scaleN)
	local L = layer.def
	local n = #layer.p
	local use = max(1, floor(n * scaleN + 0.5))
	for k, p in ipairs(layer.p) do
		p.on = k <= use
		if p.on then
			local spread = (L.spread or 360) * pi / 180
			local dir = (L.dir or 0) * pi / 180
			p.a = dir + (rnd() - 0.5) * spread
			if (L.spread or 360) >= 360 then p.a = rnd() * 2 * pi end
			p.v = rand(L.speed)
			p.life = rand(L.life)
			p.size = rand(L.size)
			p.delay = (L.spawn or 0) * rnd()
			p.x0 = L.line and (rnd() - 0.5) * 2 * L.line or 0
			p.y0 = L.r0y or 0
			p.frame = rnd(0, 7)
			p.fspd = 10 + rnd() * 10
			p.tw = rnd() * 6.28
			local cols = L.cols or { C.white }
			p.col = cols[(k - 1) % #cols + 1]
			if L.part ~= "coin" then tint(p.tex, p.col, 1) end
		end
		p.tex:Hide()
	end
end

local function resetEffect(fx, opts)
	opts = opts or {}
	fx.opts = opts
	fx.start = now()
	fx.stopAt, fx.fadeAt = nil, nil
	fx.looping = opts.loop == true and (EFFECTS[fx.name].loop or EFFECTS[fx.name].held) and true or false
	local def = EFFECTS[fx.name]
	if def.loop then fx.looping = true end
	if fx.looping and opts.hold then
		fx.stopAt = fx.start + (def.loop and 0 or def.dur) + opts.hold
	end
	local scaleN = FX.Mode() == "light" and 0.4 or 1
	ownRng = opts.ownRandom == true and newRng(hash(fx.name) * 1000 + (fx.gen or 0)) or nil
	fx.variant = nil
	for _, layer in ipairs(fx.layers) do
		if layer.book then
			local b = layer.book
			-- (2.6.5) a moment with variations: one drawn now and kept for the whole play (the summon's loop too)
			if VARIANTS[layer.def.book] and not fx.variant then fx.variant = FX.Variant(layer.def.book, opts.variant) end
			b.name = resolveBook(layer.def.book, fx.variant)
			b.def = BOOKS[b.name]
			tint(b.tex, layer.def.col or b.def.tint)
			b.texSet, b.shown, b.pos, b.done = false, nil, 0, false
			b:Show()
			applyFrame(b)
			b.tex:SetAlpha(0)
		elseif layer.p then
			seedBurst(fx, layer, scaleN)
		elseif layer.tex then
			layer.tex:Hide()
		end
	end
	ownRng = nil
end

local function sizeOf(fx) return fx.size or EFFECTS[fx.name].size end

updateEffect = function(fx, tnow)
	local def = fx.def
	local t = tnow - fx.start
	local size = sizeOf(fx)
	-- the end: fade out, then release
	if not fx.looping and t >= def.dur then
		playing[fx] = nil
		releaseEffect(fx, true)
		return
	end
	if fx.stopAt and tnow >= fx.stopAt and not fx.fadeAt then fx.fadeAt = tnow end
	local fade = 1
	if fx.fadeAt then
		fade = 1 - (tnow - fx.fadeAt) / 0.45
		if fade <= 0 then
			playing[fx] = nil
			releaseEffect(fx, true)
			return
		end
	end
	fx.box:SetAlpha(clamp01(fade) * (fx.alpha or 1))
	for _, layer in ipairs(fx.layers) do
		local L = layer.def
		if layer.book then
			local b = layer.book
			local bd = b.def
			local lt = t - (L.t0 or 0)
			local want = resolveBook(L.book, fx.variant)
			if b.name ~= want then
				b.name = want
				b.def = BOOKS[want]
				b.texSet, b.shown = false, nil
				bd = b.def
			end
			local fr = floor(lt * bd.fps)
			if bd.loop or L.loop then
				fr = fr % bd.count
			elseif fr >= bd.count then
				fr = bd.count - 1
			end
			b.pos = max(0, fr)
			local w = size * (L.w or 1)
			b:SetSize(w, w)
			applyFrame(b)
			local a = lt >= 0 and (L.a or 1) or 0
			if L.fin then a = a * clamp01(lt / L.fin) end
			if L.held and not fx.looping then a = 0 end
			b.tex:SetAlpha(a)
		elseif layer.tex then
			local a = envelope(t, L.t0 or 0, L.t1, L.fin, L.fout)
			if L.pulse then a = a * (1 - L.pulse + L.pulse * sin(t * 3.2)) end
			a = a * (L.a or 1)
			if a <= 0.003 then
				layer.tex:Hide()
			else
				local s = 1
				if L.s0 then s = L.s0 + (L.s1 - L.s0) * easeOut((t - (L.t0 or 0)) / (L.sdur or 0.5)) end
				local w = size * (L.w or 1) * s
				layer.tex:SetSize(w, size * (L.h or L.w or 1) * s)
				if L.spin and LONE[L.part] then turn(layer.tex, (L.spin * t) * pi / 180) end
				layer.tex:SetAlpha(a)
				layer.tex:Show()
			end
		elseif layer.p then
			for _, p in ipairs(layer.p) do
				local lt = p.on and (t - (L.at or 0) - p.delay) or -1
				if not p.on or lt <= 0 or lt >= p.life then
					p.tex:Hide()
				else
					local k = L.drag or 0
					local d = (k > 0) and (p.v * (1 - exp(-k * lt)) / k) or (p.v * lt)
					local x = p.x0 + d * cos(p.a)
					local y = p.y0 + d * sin(p.a) + 0.5 * (L.grav or 0) * lt * lt
					local u = lt / p.life
					local a = (L.a or 1) * (1 - u) ^ 1.2
					if u < 0.08 then a = a * u / 0.08 end
					if L.twinkle then a = a * (0.55 + 0.45 * sin(p.tw + lt * 22)) end
					local s = size * p.size
					p.tex:SetSize(s, s)
					p.tex:SetPoint("CENTER", fx.box, "CENTER", x * size * 0.5, y * size * 0.5)
					if L.part == "coin" then
						local f = floor(p.frame + lt * p.fspd) % 8
						p.tex:SetTexCoord(frameCoords(SHEETS.coins, f))
						p.tex:SetAlpha(min(1, a * 1.6))
					else
						p.tex:SetAlpha(a)
					end
					p.tex:Show()
				end
			end
		end
	end
end

releaseEffect = function(fx, finished)
	playing[fx] = nil
	fx.box:Hide()
	fx.box:ClearAllPoints()
	pcall(fx.box.SetParent, fx.box, UIParent)
	local done = fx.opts and fx.opts.onDone
	fx.opts = nil
	pool[fx.name] = pool[fx.name] or {}
	table.insert(pool[fx.name], fx)
	driverOn()
	if finished and type(done) == "function" then
		local ok, err = pcall(done)
		if not ok then W.Error("fx onDone", err) end
	end
end

local Handle = {}
Handle.__index = Handle
function Handle:Stop(now_)
	local fx = self.fx
	if not fx or self.gen ~= fx.gen or not playing[fx] then return end
	if now_ then
		releaseEffect(fx, false)
	elseif not fx.fadeAt then
		fx.fadeAt = now()
	end
end
function Handle:IsPlaying()
	local fx = self.fx
	return fx ~= nil and self.gen == fx.gen and playing[fx] == true
end

local function start(name, parent, opts, fullscreen)
	opts = opts or {}
	local def = EFFECTS[name]
	if not def then return nil end
	local list = pool[name]
	local fx = list and table.remove(list)
	if not fx then
		-- none free: take over the oldest of this effect that is already fading out
		local oldest
		for other in pairs(playing) do
			if other.name == name and other.fadeAt and (not oldest or other.fadeAt < oldest.fadeAt) then oldest = other end
		end
		if oldest then
			releaseEffect(oldest, false)
			fx = table.remove(pool[name])
		end
	end
	fx = fx or buildEffect(name, parent)
	fx.gen = (fx.gen or 0) + 1
	local box = fx.box
	pcall(box.SetParent, box, parent or UIParent)
	box:ClearAllPoints()
	box:SetPoint("CENTER", parent or UIParent, "CENTER", W.Num(opts.x) or 0, W.Num(opts.y) or 0)
	fx.size = W.Num(opts.size) or def.size
	box:SetSize(fx.size, fx.size)
	call(box, "SetScale", W.Num(opts.scale) or 1)
	if fullscreen then
		call(box, "SetFrameStrata", "LOW")
		call(box, "SetFrameLevel", 1)
		fx.alpha = min(FULL_ALPHA, W.Num(opts.alpha) or FULL_ALPHA)
	else
		local pl = W.Num(call(parent, "GetFrameLevel")) or 1
		call(box, "SetFrameLevel", pl + (W.Num(opts.level) or 3))
		fx.alpha = clamp01(W.Num(opts.alpha) or 1)
	end
	call(box, "EnableMouse", false)
	resetEffect(fx, opts)
	box:SetAlpha(0)
	box:Show()
	playing[fx] = true
	ensureDriver()
	driverOn()
	return setmetatable({ fx = fx, gen = fx.gen, name = name }, Handle)
end

-- Plays an effect on a frame. Crown/badge names give their persistent frame instead.
function FX.Play(name, parent, opts)
	if type(name) ~= "string" then return nil end
	local ok, res = pcall(function()
		opts = type(opts) == "table" and opts or {}
		if name == "crown" then
			local c = FX.Crown(parent, opts.size or 32, opts.seed)
			if c then c:SetPoint("CENTER", parent or UIParent, "CENTER", 0, 0) end
			return c
		end
		local bid = name:match("^badge_(%w+)$")
		if bid then
			local b = FX.Badge(parent, bid, opts.size or 20)
			if b then b:SetPoint("CENTER", parent or UIParent, "CENTER", 0, 0) end
			return b
		end
		if FX.Mode() == "off" then return nil end
		if opts.gold then name = FX.Goldify(name, true) end
		if not EFFECTS[name] then return nil end
		return start(name, parent or UIParent, opts, false)
	end)
	if ok then return res end
	W.Error("fx play", res)
	return nil
end

local function screenHeight()
	local h = W.Num(call(UIParent, "GetHeight"))
	if not h or h <= 0 then h = 768 end
	return h
end

local fullscreen = {} -- running screen effects, so a new one replaces the old

-- a cinematic or a movie plays (the game hides the whole interface for it): a screen moment would play under it, unseen. Read only; the
-- same signs UI.MayOpen reads (this layer loads before the UI, so it cannot ask it).
local function cinematicPlaying()
	for _, name in ipairs({ "CinematicFrame", "MovieFrame" }) do
		local f = rawget(_G, name)
		if type(f) == "table" and type(f.IsShown) == "function" then
			local ok, shown = pcall(f.IsShown, f)
			if ok and W.Plain(shown) == true then return true end
		end
	end
	for _, name in ipairs({ "InCinematic", "IsInCinematicScene" }) do
		local fn = rawget(_G, name)
		if type(fn) == "function" then
			local ok, yes = pcall(fn)
			if ok and W.Plain(yes) == true then return true end
		end
	end
	return false
end

FX.CinematicPlaying = cinematicPlaying -- (FX.MomentHeld asks it too)

-- A screen moment, centred and click-through, under Wuber's window and the game's popups.
function FX.Fullscreen(name, opts)
	if type(name) ~= "string" then return nil end
	local ok, res = pcall(function()
		opts = type(opts) == "table" and opts or {}
		local mode = FX.Mode()
		if mode == "off" or mode == "light" or W.InCombat() or cinematicPlaying() then return nil end -- Light: no full-screen effects
		if opts.gold then name = FX.Goldify(name, true) end
		local def = EFFECTS[name]
		if not def then return nil end
		local o = {}
		for k, v in pairs(opts) do o[k] = v end
		local h = screenHeight()
		o.size = W.Num(opts.size) or min(def.size * 1.9, h * 0.55)
		if name == "paid" then o.size = W.Num(opts.size) or h * 0.24 end
		if o.loop and not o.hold then o.hold = 3 end
		o.y = W.Num(opts.y) or h * 0.06 -- (2.6.5: the big fare is a moment like the rest, no longer a screen-wide shower)
		for h_ in pairs(fullscreen) do
			if h_:IsPlaying() then h_:Stop(true) end
			fullscreen[h_] = nil
		end
		local handle = start(name, UIParent, o, true)
		if handle then fullscreen[handle] = true end
		return handle
	end)
	if ok then return res end
	W.Error("fx fullscreen", res)
	return nil
end

function FX.StopAll(fast)
	for h in pairs(fullscreen) do
		pcall(h.Stop, h, fast)
		fullscreen[h] = nil
	end
end

---------------------------------------------------------------------------
-- (3.0.0) The portal: rune ring, swirl and clicker dots
---------------------------------------------------------------------------
--   p = W.FX.Portal(parent, size, opts): a frame, placed, sized, shown and hidden like any other. It never takes the mouse,
--       never moves another frame and never scales anything with words in it.
--     size: how wide the whole portal is (with a ring: the ring; else the dark disc, or the swirl when it has no disc)
--     opts.ring   true: the rune ring, the light round it and (Full) the sparks. Else only the swirl: the island, a map pin
--     opts.disc   the dark disc under the swirl (as opts.ring unless given: on a black island it needs none)
--     opts.turn   seconds the swirl takes for one turn (26 with a ring, else 5); false: it never turns
--     opts.dots   how many clicker dots (true: 2). They stand on p.dotRow, under the portal: anchor that frame elsewhere for
--                 a portal whose dots belong in a row of words
--   p:Set{ open=, dots=, of= }: how it is now. open 0 shut .. 1 open; dots of the of clickers have tapped. What is not given
--       stays. More, for the Riding screen: sweep (true while a driver is looked for: a light runs round the ring), dim (0 .. 1,
--       it steps back behind the player's own character), colour (a colour role such as "founder" in place of the theme's
--       accent), and hot (0 .. 1, 1 the moment the summon can be accepted: Full plays the burst once), power, rune, spin (its
--       light, the ring's strength and its speed), which follow open and the dots unless they are given.
--       false puts colour, hot, power, rune or spin back to what it is by itself. A nil in the table says nothing at all (Lua
--       leaves it out), so a portal that serves one ride after another is told colour = isFounder and "founder" or false.
--   p:Stop(): it stands still, at its end. p:Play(): it moves again (it does from the start).
-- It moves only on screen: hidden, in a fight, with Reduce motion or Effects off it is one still picture and no script runs for
-- it. All portals share the driver frame above and leave nothing behind in memory while they turn. A turn is drawn when its rim
-- has moved half a screen pixel, a light when its strength has changed by a step the eye can see: that keeps it as cheap on a
-- fast screen as on a slow one. What cannot be seen (the specks of a shut portal) is not turned.
-- Until the game was restarted the grey pictures are not there (T.HasArt): the old violet portal, in its own colours.
do
	local OLD = "Interface\\AddOns\\Wuber\\Media\\"
	local V3 = OLD .. "v3\\"
	local RING, DISC, SWIRL = 220, 146, 146 * 1.16 -- the drawing's sizes, in its own units
	local TURN, abs = pi * 2, math.abs
	local RUNES_TURN, SWEEP_SPEED = 60, TURN / 3.2 -- seconds for one turn of the ring; the light runs round it in 3.2
	local FAR_SHARE = 26 / 44 -- how fast the deeper swirl turns, beside the swirl
	local SOFT = 1 / 8 -- the lights breathe this often (no step of it can be seen)
	local SPARKS = 18
	local QUICK = 1 / 60 -- a swirl that moves half a pixel this soon (a large screen, an open portal) moves in every frame

	-- what glides, and how fast each gets where it is going
	local KEYS = { "open", "power", "rune", "sweep", "spin", "hot", "dim" }
	local RATE = { open = 2.6, power = 3.2, rune = 4.0, sweep = 4.0, spin = 2.4, hot = 3.6, dim = 2.6 }
	local OWN = { "power", "rune", "spin" } -- (they follow the others unless they are given)

	local all = setmetatable({}, { __mode = "k" })
	local fighting = false
	local dice -- a private one: the game's own is left alone (ride ids are drawn from it)

	-- Colours. Every shade is worked out from one colour, the theme's accent or the role asked for: the accent's own hue at the
	-- strength of the drawing's violet. Kept per role and worked out again only when that colour changed.
	local palettes = {}
	local function toHSV(r, g, b)
		local hi, lo = max(r, g, b), min(r, g, b)
		local d, h = hi - lo, 0
		if d > 0 then
			if hi == r then h = ((g - b) / d) % 6 elseif hi == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
		end
		return h / 6, hi > 0 and d / hi or 0
	end
	local function shade(h, s, v)
		local i = floor(h * 6)
		local f = h * 6 - i
		local p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
		i = i % 6
		if i == 0 then return { v, t, p } elseif i == 1 then return { q, v, p } elseif i == 2 then return { p, v, t }
		elseif i == 3 then return { p, q, v } elseif i == 4 then return { t, p, v } end
		return { v, p, q }
	end
	local function palette(role)
		local TH = W.Theme
		local r, g, b, light = 0.663, 0.455, 0.961, false
		local lr, lg, lb = 0.08, 0.07, 0.16
		if TH and TH.RGB then
			r, g, b = TH.RGB(role)
			light = type(TH.IsLight) == "function" and TH.IsLight() == true
			lr, lg, lb = TH.RGB(light and "black" or "nightTop")
		end
		local P = palettes[role]
		if P and P[1] == r and P[2] == g and P[3] == b and P.light == light and P.under == lr + lg + lb then return P end
		P = P or {}
		palettes[role] = P
		P[1], P[2], P[3], P.light, P.under = r, g, b, light, lr + lg + lb
		local h, s = toHSV(r, g, b)
		local rich = min(1, s / 0.526)
		local strong = max(0, s - 0.6)
		-- the lights lie a little further round the colour wheel than the body, the shade a little less; but gold's lights go
		-- to pale yellow and never on to green, and a blue portal is dark blue inside, not dark green
		local up, down = (h + 0.08) % 1, (h - 0.06) % 1
		if h > 0.06 and h < 0.24 then up = h + (0.15 - h) * 0.6 end
		if h > 0.47 and h < 0.66 then down = h + (0.64 - h) * 0.5 end
		P.mid = shade((h + 0.012) % 1, min(0.72, 0.573 * (0.45 + 0.55 * rich) + strong * 0.45), 0.855)
		P.hot = shade(up, 0.03 + 0.16 * rich, 1)
		P.deep = shade(down, 0.82 * (0.5 + 0.5 * rich), 0.20)
		P.glow = shade(h, min(0.72, 0.57 * (0.45 + 0.55 * rich) + strong * 0.4), 1)
		local k = light and 0.32 or 0.38 -- a dot that is not lit
		P.off = { r * k + lr * (1 - k), g * k + lg * (1 - k), b * k + lb * (1 - k) }
		return P
	end

	-- Pictures. The new ones are white and come in several sizes: the step nearest above the size on screen is taken (T.ART).
	local function art()
		local TH = W.Theme
		if TH and type(TH.ART) == "table" and type(TH.HasArt) == "function" and TH.HasArt() == true then return TH.ART end
		return nil
	end
	local function setFile(t, path, wrap)
		if t.wuberFile == path then return end
		t.wuberFile = path
		pcall(t.SetTexture, t, path, wrap or "CLAMP", wrap or "CLAMP")
	end
	-- gives how much larger the picture's square is than what is drawn on it
	local function ladder(t, steps, name, px, wrap)
		local best, square = steps[1], steps[2]
		for i = 1, #steps, 2 do
			if steps[i] >= px * 0.88 then best, square = steps[i], steps[i + 1] end
		end
		setFile(t, V3 .. name .. "_" .. best, wrap)
		return square / best
	end
	local function free(t) -- what turns or glides must not jump from pixel to pixel
		call(t, "SetSnapToPixelGrid", false)
		call(t, "SetTexelSnappingBias", 0)
		return t
	end
	local function piece(p, layer, sub, blend, cut)
		local t = free(p:CreateTexture(nil, layer, nil, sub))
		t:SetPoint("CENTER", p, "CENTER", 0, 0)
		if blend then t:SetBlendMode(blend) end
		if cut and p.hole then t:AddMaskTexture(p.hole) end
		return t
	end
	local function colour(t, c) t:SetVertexColor(c[1], c[2], c[3], 1) end
	-- a strength, told to the game only when it changed enough to be seen
	-- (held: while the page of a portal fades in the game takes none. They are kept here, and told when it is over. waiting: the
	-- portals that were drawn meanwhile; what only Full shows is made and thrown then.)
	-- (held.longer: how often it went on because another page with a portal on it still faded)
	local held
	local waiting = {}
	local look
	local function letGo()
		local all, on = held or {}, nil
		if (all.longer or 0) < 3 then
			for i = 1, turningN do if W.Theme.Fades(turning[i]) then on = turning[i] break end end
			for p in pairs(waiting) do if not on and W.Theme.Fades(p) then on = p end end
		end
		if on then
			held, all.longer = all, (all.longer or 0) + 1
			W.Theme.AfterFade(on, letGo, letGo)
			return
		end
		all.longer = nil
		held = nil
		for t, a in pairs(all) do
			t.wuberA = a
			t:SetAlpha(a)
		end
		local again = waiting
		waiting = {}
		for p in pairs(again) do
			p.level = "off"
			look(p)
		end
	end
	local function hold(p)
		if not held then
			local TH = W.Theme
			if not (TH and TH.Fades and TH.Fades(p)) then return end
			held = {}
			TH.AfterFade(p, letGo, letGo)
		end
		waiting[p] = true
	end
	local function fade(t, a, coarse)
		if a < 0 then a = 0 elseif a > 1 then a = 1 end
		local was = t.wuberA
		if was then
			local d = a - was
			if d < 0 then d = -d end
			if d < (coarse or 0.004) and (d == 0 or a > 0 and a < 1) then return end
		end
		if held then
			held[t] = a
			return
		end
		t.wuberA = a
		t:SetAlpha(a)
	end
	local function show(t, on)
		if t.wuberOn == on then return end
		t.wuberOn = on
		t:SetShown(on)
	end
	-- a picture that turns: one that cannot be seen is not turned either, and comes back at the angle of now
	local function showTurned(t, on, angle)
		if on and not t.wuberOn then t:SetRotation(angle) end
		show(t, on)
		return on
	end
	local function width(t, w)
		if t.wuberW and w - t.wuberW < 0.05 and t.wuberW - w < 0.05 then return end
		t.wuberW = w
		t:SetSize(w, w)
	end

	-- How it may move now: "full", "calm" or "off" (T.MayMove counts the setting, Reduce motion, hidden and a fight; until it is
	-- there, the same from here).
	local function level(p)
		if p.stopped or fighting then return "off" end
		local TH = W.Theme
		if TH and type(TH.MayMove) == "function" then
			local ok, v = pcall(TH.MayMove, p)
			if ok and (v == "full" or v == "calm" or v == "off") then return v end
		end
		if W.InCombat() then return "off" end
		local mode = FX.Mode()
		return mode == "light" and "calm" or mode
	end

	local function build(p)
		p.built = true
		local A = art()
		p.art = A
		if A and p.disced then p.hole = free(p:CreateMaskTexture()) p.hole:SetPoint("CENTER", p, "CENTER", 0, 0) end
		if p.ringed then
			p.glow = piece(p, "BACKGROUND", 0)
			setFile(p.glow, A and V3 .. "discglow" or OLD .. "glow")
			if A then
				p.runeGlow = piece(p, "BORDER", 0)
				setFile(p.runeGlow, V3 .. "runes_glow")
				p.comet = piece(p, "BORDER", 1)
				setFile(p.comet, V3 .. "sweep")
				show(p.comet, false)
			end
			p.runes = piece(p, "BORDER", 2)
			if not A then setFile(p.runes, OLD .. "fx\\runes") end
		end
		if p.disced then
			p.dark = piece(p, "ARTWORK", 0)
			if not A then setFile(p.dark, OLD .. "circle") end
		end
		p.swirl = piece(p, "ARTWORK", 2, nil, true)
		if not A then
			setFile(p.swirl, OLD .. "portal_still")
			return
		end
		p.streak = piece(p, "ARTWORK", 3, nil, true)
		if p.ringed then
			p.dust = piece(p, "ARTWORK", 4, nil, true)
			setFile(p.dust, V3 .. "dust")
			p.dust:SetVertexColor(249 / 255, 197 / 255, 62 / 255, 1) -- gold in every theme
			p.rim = piece(p, "ARTWORK", 5)
			setFile(p.rim, V3 .. "vig")
			p.core = piece(p, "ARTWORK", 6, "ADD", true)
			setFile(p.core, V3 .. "glow")
			p.heart = piece(p, "ARTWORK", 7, "ADD")
			setFile(p.heart, V3 .. "spark")
		end
	end

	-- What only Full draws is made the first time it is wanted.
	-- A spark flies off the disc in a straight line, as from a turning wheel, brightens at once and fades out on the way. The
	-- game itself moves it (an animation of its own, with no scale in it), so it costs Wuber nothing until it has landed. Every
	-- flight has another way; a spark keeps its size and its pace, so that the game is told only what is new.
	local function throw(p, i, wait)
		local s, v, k = p.sparks[i], p.v, p.k
		local strength = 0.35 + 0.65 * v.open * min(1.4, v.power)
		local from, a = 40 + dice() * 26, dice() * TURN
		local x, y = cos(a) * from, sin(a) * from
		a = a - math.acos(from / 118) * (0.75 + 0.25 * dice())
		local dx, dy = (cos(a) * 118 - x) * k, (sin(a) * 118 - y) * k
		s:SetPoint("CENTER", p, "CENTER", x * k, y * k)
		width(s, s.size * k)
		if not s.strength or abs(strength - s.strength) > 0.01 then
			s.strength = strength
			local seconds = s.slow / (0.8 + 0.7 * strength)
			s.seconds = seconds
			s.up:SetDuration(seconds * 0.17)
			s.out:SetDuration(seconds * 0.17)
			s.on:SetDuration(seconds * 0.83)
			s.down:SetStartDelay(seconds * 0.2)
			s.down:SetDuration(seconds * 0.63)
			local seen = min(1, strength)
			s.up:SetToAlpha(seen)
			s.down:SetFromAlpha(seen)
		end
		wait = wait and dice() * s.seconds or 0
		if wait ~= s.wait then
			s.wait = wait
			s.up:SetStartDelay(wait)
			s.out:SetStartDelay(wait)
		end
		s.out:SetOffset(dx * 0.31, dy * 0.31)
		s.on:SetOffset(dx * 0.69, dy * 0.69)
		s.fly:Play()
	end
	local function sparkColour(s, i, P)
		if i % 3 == 0 then s:SetVertexColor(249 / 255, 197 / 255, 62 / 255, 1) else colour(s, P.light and P or P.hot) end
	end
	-- First the deeper swirl, the wave and the flash; then a spark with each call, and one call with each turn of the disc: a page with a
	-- portal on it does not make all the sparks, and their ninety parts, in the moment it opens. (p.owed: there are some to come)
	local function buildFull(p)
		if not p.far then
			p.far = piece(p, "ARTWORK", 1, nil, true)
			p.far.wuberA = 0 -- (not to be seen before it is told how strong it is, which must wait while its page fades in)
			p.far:SetAlpha(0)
			p.wave = piece(p, "BACKGROUND", 1)
			setFile(p.wave, V3 .. "wave")
			show(p.wave, false)
			p.flash = piece(p, "OVERLAY", 0)
			setFile(p.flash, V3 .. "glow")
			show(p.flash, false)
			dice = dice or newRng(11)
			p.sparks, p.owed = {}, true
			return
		end
		local i, s = #p.sparks + 1, piece(p, "OVERLAY", 1)
		p.owed = i < SPARKS or nil
		setFile(s, V3 .. "spark")
		s:SetAlpha(0) -- (between two flights)
		sparkColour(s, i, p.P)
		s.size, s.slow = 7 + dice() * 8, 1.5 + dice() * 1.9
		s.fly = s:CreateAnimationGroup()
		local function part(kind, order, smooth)
			local a = s.fly:CreateAnimation(kind)
			a:SetOrder(order)
			if smooth then a:SetSmoothing(smooth) end
			return a
		end
		s.out, s.up = part("Translation", 1), part("Alpha", 1)
		s.on, s.down = part("Translation", 2, "OUT"), part("Alpha", 2)
		s.up:SetFromAlpha(0)
		s.down:SetToAlpha(0)
		s.fly:SetScript("OnFinished", function()
			if p.extrasOn then throw(p, i) end
		end)
		p.sparks[i] = s
		throw(p, i, true)
	end

	local function paint(p)
		local P = palette(p.role)
		p.P = P
		for i = 1, p.dotsMade do
			local d = p.dotRow[i]
			colour(d.off, P.off)
			colour(d.on, P)
			colour(d.glow, P)
		end
		if not p.built then return end
		if p.runes then
			colour(p.glow, P.glow)
			colour(p.runes, P)
			p.whiteAt = nil
		end
		if p.runeGlow then colour(p.runeGlow, P) end
		if p.comet then colour(p.comet, P.light and P or P.hot) end
		if p.dark then colour(p.dark, P.deep) end
		if p.art then
			colour(p.swirl, P.mid)
			colour(p.streak, P.hot)
		else
			-- the old picture has its own colours: only a founder's gold is drawn over it, as before 3.0
			local gold = p.role ~= "accent"
			call(p.swirl, "SetDesaturated", gold)
			colour(p.swirl, gold and P or C.white)
		end
		if p.rim then
			local d = P.deep
			p.rim:SetVertexColor(d[1] * 0.4, d[2] * 0.4, d[3] * 0.4, 1)
			fade(p.rim, 0.10)
			colour(p.core, P.glow)
			colour(p.heart, C.white)
		end
		if p.far then
			colour(p.far, P.glow)
			colour(p.wave, P.light and P or P.glow)
			colour(p.flash, P.light and P.glow or P.hot)
			p.flash:SetBlendMode(P.light and "BLEND" or "ADD")
			for i, s in ipairs(p.sparks) do sparkColour(s, i, P) end
		end
	end

	-- Sizes and picture steps, for the portal's size and the screen's pixels now.
	local function pixels(p)
		local tall
		if type(GetPhysicalScreenSize) == "function" then
			local _, h = GetPhysicalScreenSize()
			tall = W.Num(h)
		end
		if not tall or tall <= 0 then tall = 768 end
		return (W.Num(call(p, "GetEffectiveScale")) or 1) * tall / 768
	end
	local function shape(p)
		local A = p.art
		local px = pixels(p)
		p.px = px
		local w = W.Num(p:GetWidth()) or 0
		if w <= 0 then w = p.asked end
		local k = w / (p.ringed and RING or p.disced and DISC or SWIRL)
		p.k = k
		if p.dark then
			local more = A and ladder(p.dark, A.disc, "disc", DISC * k * px) or 1
			width(p.dark, DISC * k * more)
			if p.hole then
				more = ladder(p.hole, A.disc, "disc", DISC * k * px, "CLAMPTOBLACKADDITIVE")
				width(p.hole, DISC * k * more)
			end
		end
		-- the old picture is the whole disc: it stands in the dark one, where the new swirl is wider and cut off
		p.wide = (A or not p.disced) and SWIRL * k or DISC * k
		p.more = 1
		if A then
			p.more = ladder(p.swirl, A.swirl, "swirl", p.wide * px)
			ladder(p.streak, A.streak, "streak", p.wide * px)
			if p.far then p.farMore = ladder(p.far, A.swirl, "swirl", p.wide * 1.35 * px) end
		end
		if p.runes then
			width(p.runes, RING * k * (A and ladder(p.runes, A.runes, "runes", RING * k * px) or 1))
			width(p.glow, 212 * k)
		end
		if p.runeGlow then width(p.runeGlow, RING * k) width(p.comet, RING * k) end
		if p.rim then width(p.rim, DISC * k) end
		-- radians the rim has to turn to move half a pixel (the swirl is seen as far as the disc). A screen with smaller pixels
		-- needs no finer steps: at most as on one 1080 high
		local seen = min(px, (W.Num(call(p, "GetEffectiveScale")) or 1) * 1080 / 768)
		p.swirlStep = 0.5 / max(1, (p.disced and DISC or SWIRL) * k * seen / 2)
		p.runeStep = 0.5 / max(1, RING * k * seen / 2)
	end

	-- the dots
	local function dotFile(t, A, px)
		if A then return ladder(t, A.disc, "disc", px) end
		setFile(t, OLD .. "circle")
		return 1
	end
	local function layDots(p)
		local row, n = p.dotRow, p.t.of
		if not row then return end
		local A, px = art(), pixels(p)
		for i = p.dotsMade + 1, n do
			local d = { v = 0, pulse = 0 }
			d.glow = free(row:CreateTexture(nil, "ARTWORK", nil, 0))
			setFile(d.glow, A and V3 .. "glow" or OLD .. "glow")
			d.off, d.on = row:CreateTexture(nil, "ARTWORK", nil, 1), row:CreateTexture(nil, "ARTWORK", nil, 2)
			d.off:SetPoint("CENTER", row, "LEFT", 4 + (i - 1) * 18, 0)
			d.on:SetPoint("CENTER", d.off, "CENTER", 0, 0)
			d.glow:SetPoint("CENTER", d.off, "CENTER", 0, 0)
			show(d.glow, false)
			fade(d.on, 0)
			row[i] = d
			p.dotsMade = i
		end
		for i = 1, p.dotsMade do
			local d = row[i]
			local more = dotFile(d.off, A, 8 * px)
			dotFile(d.on, A, 8 * px)
			width(d.off, 8 * more)
			width(d.on, 8 * more)
			show(d.off, i <= n)
			show(d.on, i <= n)
			if i > n then
				d.pulse = 0
				show(d.glow, false)
			end
		end
		row:SetSize(max(1, n * 18 - 10), 8)
	end
	local function drawDots(p)
		for i = 1, p.dotsMade do
			local d = p.dotRow[i]
			fade(d.on, d.v)
			if d.pulse > 0.01 then
				width(d.glow, 14 + 26 * (1 - d.pulse))
				fade(d.glow, 0.9 * d.pulse)
			end
			show(d.glow, d.pulse > 0.01)
		end
	end

	-- The lights swell and sink a little, slowly: at 1, or a little to either side of it.
	local function breathe(p, at)
		if not p.runes then return end
		fade(p.glow, p.glowA * at)
		if p.runeGlow then
			fade(p.runeGlow, p.runeGlowA * at)
			fade(p.core, p.coreA * at)
			fade(p.heart, p.heartA * at)
		end
	end
	-- The strengths and widths for the values now in p.v.
	local function lights(p)
		local v, k, P = p.v, p.k, p.P
		local open, power, hot = v.open, v.power, v.hot
		local w = p.wide * (0.62 + 0.38 * open) * (1 + 0.05 * hot)
		width(p.swirl, w * p.more)
		local a = min(1, 0.50 + 0.50 * open) * (1 - 0.30 * v.dim)
		fade(p.swirl, a)
		if p.streak then
			width(p.streak, w * p.more)
			fade(p.streak, a)
		end
		if p.far then
			p.farOn = showTurned(p.far, p.extrasOn == true and open > 0.004, p.farAt)
			if p.farOn then
				width(p.far, w * 1.35 * p.farMore)
				fade(p.far, 0.26 * a * open)
			end
		end
		if p.runes then
			p.glowA = (0.20 + 0.15 * open) * power
			fade(p.runes, v.rune)
			local white = P.light and 0 or 0.55 * hot -- the ring glows white-hot when the summon is ready
			if not p.whiteAt or abs(white - p.whiteAt) > 0.01 or white == 0 and p.whiteAt ~= 0 then
				p.whiteAt = white
				p.runes:SetVertexColor(P[1] + (1 - P[1]) * white, P[2] + (1 - P[2]) * white, P[3] + (1 - P[3]) * white, 1)
			end
		end
		if p.runeGlow then
			p.dustOn = showTurned(p.dust, open > 0.004, p.swirlAt)
			width(p.dust, w)
			fade(p.dust, a * open)
			width(p.core, (64 + 46 * power + 90 * (1 - open)) * k)
			p.coreA = (0.16 + 0.30 * (1 - open) + 0.40 * hot) * power * (1 - 0.5 * v.dim)
			width(p.heart, (13 + 4 * hot) * k)
			p.heartA = (0.35 + 0.45 * open) * (1 - v.dim)
			p.runeGlowA = v.rune * (0.42 + 0.45 * hot)
			fade(p.comet, v.sweep * (P.light and 0.75 or 0.60))
			show(p.comet, v.sweep > 0.004)
		end
		breathe(p, p.breath)
	end

	-- Turns the ring on by the seconds given, and the light that runs round it.
	local function turnRing(p, dt)
		local a = (p.runeAt - dt * p.runeSpeed) % TURN
		p.runeAt = a
		p.runes:SetRotation(a)
		if p.runeGlow then
			if p.runeEven then p.runeGlow:SetRotation(a) end -- (a soft light: every other time)
			p.runeEven = not p.runeEven
		end
	end
	-- How fast it turns now, and how long it may wait before the next picture: until the swirl's rim (tick) or the ring's
	-- (ringTick) has moved half a pixel; no time at all while anything glides or bursts. The light that runs round the ring is
	-- fast: it alone is turned in every frame, the rest keeps its own step.
	local function pace(p)
		local spin = p.v.spin
		p.swirlSpeed, p.runeSpeed = (p.rate or 0) * spin, TURN / RUNES_TURN * spin
		p.cometOn = p.comet and p.v.sweep > 0.004
		p.lively = p.busy or p.extrasOn
		p.ringTick = p.runes and min(SOFT, p.runeStep / max(0.001, p.runeSpeed)) or SOFT
		local step = p.rate and min(SOFT, p.swirlStep / max(0.001, p.swirlSpeed)) or SOFT
		p.tick = (p.busy or p.burst) and 0 or step
		p.quick = step < QUICK
		p.farTick = step / FAR_SHARE -- (slower, so it has moved its half pixel later)
	end

	-- The ring that runs outwards and the flash, once, as the summon can be accepted (Full).
	local function drawBurst(p, dt)
		local b = p.burst + dt
		local k = min(1, b / 1.1)
		local out = 1 - (1 - k) ^ 3
		width(p.wave, (150 + 150 * out) * p.k)
		fade(p.wave, 0.85 * (1 - k) ^ 1.5)
		show(p.wave, k < 1)
		local f = min(1, b / 0.12) * max(0, 1 - b / 0.75)
		width(p.flash, (170 + 130 * out) * p.k)
		fade(p.flash, 0.75 * f * f)
		show(p.flash, f > 0)
		p.burst = b <= 1.5 and b or nil
	end

	-- Every value glides to where it is going. False when all are there.
	local function glide(p, dt)
		local v, t, busy = p.v, p.t, false
		for i = 1, #KEYS do
			local key = KEYS[i]
			local d = t[key] - v[key]
			if d ~= 0 then
				if d < 0.0015 and d > -0.0015 then
					v[key] = t[key]
				else
					v[key] = v[key] + d * (1 - exp(-dt * RATE[key]))
					busy = true
				end
			end
		end
		for i = 1, p.dotsMade do
			local d = p.dotRow[i]
			local to = i <= t.dots and 1 or 0
			local by = to - d.v
			if by ~= 0 then
				if by < 0.0015 and by > -0.0015 then d.v = to else d.v = d.v + by * (1 - exp(-dt * 9)) busy = true end
			end
			if d.pulse > 0 then
				d.pulse = max(0, d.pulse - dt / 0.9)
				busy = true
			end
		end
		return busy
	end
	local function settle(p)
		for i = 1, #KEYS do p.v[KEYS[i]] = p.t[KEYS[i]] end
		for i = 1, p.dotsMade do
			local d = p.dotRow[i]
			d.v, d.pulse = i <= p.t.dots and 1 or 0, 0
		end
		p.busy = false
	end

	local function drop(p)
		local at = p.turningAt
		if not at then return end
		local last = turning[turningN]
		turning[at], last.turningAt = last, at
		turning[turningN] = nil
		turningN = turningN - 1
		p.turningAt = nil
	end
	-- What only Full shows: the deeper swirl and the sparks (the burst only while it runs).
	local function extras(p, on)
		if not p.far or p.extrasOn == on then return end
		p.extrasOn = on -- (the deeper swirl: lights)
		for i, s in ipairs(p.sparks) do
			s.fly:Stop()
			show(s, on)
			if on then throw(p, i, true) end
		end
		if not on then
			p.burst, p.farOn = nil, false
			show(p.far, false)
			show(p.wave, false)
			show(p.flash, false)
		end
	end
	-- One still picture, at its end: upright, no light running round, no sparks.
	local function rest(p)
		drop(p)
		driverOn()
		p.level = "off"
		settle(p)
		p.burst = nil
		if not p.built then return end
		hold(p)
		p.swirlAt, p.farAt, p.runeAt, p.cometAt = 0, 0, 0, 0
		p.breath = 1
		p.swirl:SetRotation(0)
		if p.streak then p.streak:SetRotation(0) end
		if p.dust then p.dust:SetRotation(0) end
		if p.runes then p.runes:SetRotation(0) end
		if p.runeGlow then p.runeGlow:SetRotation(0) end
		extras(p, false)
		lights(p)
		if p.comet then show(p.comet, false) end -- a light that stands still looks like a smudge
		drawDots(p)
	end

	-- Looks again at whether it is on screen, how it may move and how large a pixel is; true while it moves.
	function look(p)
		if W.Plain(call(p, "IsVisible")) ~= true then
			drop(p)
			driverOn()
			settle(p)
			extras(p, false) -- (the game drops the flight of a hidden spark without a word: they are thrown anew)
			p.level = "off" -- (drawn again when it is next seen)
			return false
		end
		if not p.built then
			hold(p)
			build(p)
			shape(p)
			paint(p)
		elseif abs(pixels(p) - p.px) > 0.001 then
			shape(p)
			lights(p)
			layDots(p)
		end
		local lv = level(p)
		if lv == "off" then
			rest(p)
			return false
		end
		if lv == "full" and p.art and p.ringed then
			if not p.far then
				hold(p)
				if not held then
					buildFull(p)
					shape(p)
					paint(p)
				end
			end
		end
		if p.level ~= lv then
			hold(p)
			p.level = lv
			extras(p, lv == "full")
			lights(p)
			drawDots(p)
		end
		pace(p)
		if not p.turningAt then
			turningN = turningN + 1
			turning[turningN] = p
			p.turningAt = turningN
			p.fresh = true
			ensureDriver()
			driverOn()
		end
		return true
	end

	-- eight times a second: the lights breathe; every half second it looks round again
	-- (fresh: before the first strength it changes while it turns. A page is shown first and begins to fade a moment later, so only now can
	-- it be seen that it does)
	local function soften(p, gone)
		if p.fresh then
			p.fresh = nil
			hold(p)
		end
		p.sinceSoft = 0
		p.swirlAt, p.cometAt = p.swirlAt % TURN, p.cometAt % TURN
		p.age = p.age + gone
		p.breath = 1 + 0.07 * sin(p.age * 1.15)
		breathe(p, p.breath)
		p.sinceLook = p.sinceLook + 1
		if p.sinceLook >= 4 then
			p.sinceLook = 0
			look(p)
		end
	end
	-- what does not go on all the time: values that glide, and Full's own
	local function extra(p, gone)
		if p.fresh then
			p.fresh = nil
			hold(p)
		elseif p.owed and p.extrasOn and not held then
			buildFull(p)
		end
		if p.busy then
			p.busy = glide(p, gone)
			lights(p)
			drawDots(p)
			pace(p)
		end
		if p.farOn then
			local owed = p.farGone + gone
			if owed < p.farTick then
				p.farGone = owed
			else
				p.farGone = 0
				p.farAt = (p.farAt + owed * p.swirlSpeed * FAR_SHARE) % TURN
				p.far:SetRotation(p.farAt)
			end
		end
		if p.burst then
			drawBurst(p, gone)
			if not p.burst then pace(p) end
		end
	end

	-- (Theme.Anim says so before it fades a frame in or out) A portal that is alive on it keeps its strengths until that is over: it goes on
	-- breathing, and the game would take none of them.
	-- (speed: most portals hang on the same few frames, and what one climb has passed the next need not climb again)
	local function hangsOn(on, frame, passed)
		while on ~= nil and on ~= frame and not passed[on] do
			passed[on] = true
			on = on:GetParent()
		end
		return on == frame
	end
	W.Theme.BeforeFade = function(frame)
		local passed = turningN > 0 and {}
		for i = 1, turningN do
			local ok, on = pcall(hangsOn, turning[i], frame, passed)
			if ok and on then
				held = held or {}
				W.Theme.AfterFade(turning[i], letGo, letGo)
				return
			end
		end
	end

	local current -- the one that is drawn now (should it fail)
	stepPortals = function(dt)
		if dt > 0.1 then dt = 0.1 end
		local list = turning
		for i = turningN, 1, -1 do
			local p = list[i]
			current = p
			if p.cometOn then
				local a = p.cometAt - dt * SWEEP_SPEED
				p.cometAt = a
				p.comet:SetRotation(a)
			end
			local gone = p.gone + dt
			if gone < p.tick then
				p.gone = gone
			else
				p.gone = 0
				local a = p.swirlAt + gone * p.swirlSpeed
				p.swirlAt = a
				p.swirl:SetRotation(a)
				-- what lies on it, the bright streak and the specks: when it moves in every frame they take turns
				local even = not p.even
				p.even = even
				if p.streak and (even or not p.quick) then p.streak:SetRotation(a) end
				if p.dustOn and not (even and p.quick) then p.dust:SetRotation(a) end
				if p.lively then extra(p, gone) end
				gone = p.ringGone + gone
				if gone < p.ringTick then
					p.ringGone = gone
				else
					p.ringGone = 0
					if p.runes then turnRing(p, gone) end
					gone = p.sinceSoft + gone
					p.sinceSoft = gone
					if gone >= SOFT then soften(p, gone) end
				end
			end
		end
		current = nil
	end
	-- one that failed stands still for good: never the same error every frame
	dropFailed = function()
		if not current then return end
		current.stopped = true
		drop(current)
		current = nil
		driverOn()
	end
	local function lookSafe(p)
		local ok, err = pcall(look, p)
		if not ok then W.Error("fx portal", err) drop(p) end
	end
	local function repaint(p) -- the theme changed
		paint(p)
		if p.built and not p.turningAt then lookSafe(p) end
	end
	refreshPortals = function()
		for p in pairs(all) do lookSafe(p) end
		driverOn()
	end

	-- where the light, the ring and the speed go when nobody says otherwise: they follow how far it is open and the dots
	local function follow(p)
		local t, own = p.t, p.own
		local open, done = t.open, t.of > 0 and t.dots >= t.of
		local power = open < 0.12 and 0.75 + 0.15 * open / 0.12 or 0.9 + 0.1 * max(0, open - 0.35) / 0.65
		local rune = open < 0.12 and 0.55 + 0.30 * open / 0.12 or min(1, 0.85 + 0.15 * (open - 0.12) / 0.5)
		if done then power = power + 0.25 end
		t.hot = own.hot or (done and 0.35 or 0)
		t.power = own.power or power + max(0, 1.5 - power) * (own.hot or 0)
		t.rune = own.rune or rune
		t.spin = own.spin or 1 + (done and 0.8 or 0) + 0.4 * (own.hot or 0)
	end
	local function share(x) -- 0 .. 1, or a switch
		if x == true then return 1 elseif x == false then return 0 end
		return clamp01(W.Num(x) or 0)
	end
	local function Set(p, o)
		if type(o) ~= "table" then return p end
		local t, own = p.t, p.own
		local litWas, hotWas = t.dots, t.hot
		if o.open ~= nil then t.open = share(o.open) end
		if o.sweep ~= nil then t.sweep = share(o.sweep) end
		if o.dim ~= nil then t.dim = share(o.dim) end
		if o.hot ~= nil then own.hot = o.hot and share(o.hot) or nil end
		for _, key in ipairs(OWN) do
			if o[key] ~= nil then own[key] = o[key] and max(0, min(3, W.Num(o[key]) or 1)) or nil end
		end
		if o.of ~= nil then
			local n = max(0, min(10, floor(W.Num(o.of) or 0)))
			if n ~= t.of then
				t.of = n
				layDots(p)
				paint(p)
			end
		end
		if o.dots ~= nil then t.dots = max(0, floor(W.Num(o.dots) or 0)) end
		if o.colour ~= nil then
			local role = type(o.colour) == "string" and o.colour or "accent"
			if role ~= p.role then
				p.role = role
				paint(p)
			end
		end
		follow(p)
		p.busy, p.lively, p.tick = true, true, 0
		if p.turningAt then
			for i = litWas + 1, min(t.dots, p.dotsMade) do p.dotRow[i].pulse = 1 end
			if t.hot >= 1 and hotWas < 1 and p.extrasOn then p.burst = 0 end -- (once)
		else
			settle(p)
			if p.built and p:IsVisible() then rest(p) elseif p.dotsMade > 0 then drawDots(p) end
		end
		return p
	end

	function FX.Portal(parent, size, opts)
		opts = type(opts) == "table" and opts or {}
		local ok, res = pcall(function()
			local p = CreateFrame("Frame") p:SetParent(parent or UIParent) -- (made bare, then parented, as the flipbooks are)
			p.asked = W.Num(size) or 32
			p:SetSize(p.asked, p.asked)
			call(p, "EnableMouse", false)
			p.wuberFX, p.kind = true, "portal"
			p.ringed = opts.ring and true or false
			p.disced = opts.disc == nil and p.ringed or opts.disc and true or false
			local seconds = opts.turn == nil and (p.ringed and 26 or 5) or opts.turn and W.Num(opts.turn) or nil
			p.rate = seconds and seconds > 0 and TURN / seconds or nil
			p.role = "accent"
			p.level = "off"
			p.v = { open = 1, power = 1, rune = 1, sweep = 0, spin = 1, hot = 0, dim = 0 }
			p.t = { open = 1, power = 1, rune = 1, sweep = 0, spin = 1, hot = 0, dim = 0, dots = 0, of = 0 }
			p.own = {}
			p.swirlAt, p.farAt, p.runeAt, p.cometAt = 0, 0, 0, 0
			p.breath, p.ringGone, p.ringTick, p.farGone, p.farTick = 1, 0, 0, 0, 0
			p.gone, p.tick, p.sinceLook, p.sinceSoft, p.age = 0, 0, 0, 0, 0
			p.dotsMade = 0
			if opts.dots then
				local row = CreateFrame("Frame", nil, p)
				call(row, "EnableMouse", false)
				row:SetPoint("TOP", p, "BOTTOM", 0, -8)
				p.dotRow = row
				p.t.of = opts.dots == true and 2 or max(0, min(10, floor(W.Num(opts.dots) or 0)))
			end
			follow(p)
			settle(p)
			p.Set = Set
			p.Play = function(self)
				self.stopped = nil
				lookSafe(self)
			end
			p.Stop = function(self)
				self.stopped = true
				lookSafe(self)
			end
			p:SetScript("OnShow", lookSafe)
			p:SetScript("OnHide", lookSafe)
			p:SetScript("OnSizeChanged", function(self)
				if self.built and pcall(shape, self) then pcall(lights, self) lookSafe(self) end
			end)
			all[p] = true
			layDots(p)
			local TH = W.Theme
			if TH and type(TH.OnTheme) == "function" then
				TH.OnTheme(p, repaint)
			end
			paint(p)
			lookSafe(p)
			return p
		end)
		if ok then return res end
		W.Error("fx portal", res)
		return nil
	end

	if type(W.On) == "function" then
		-- (said just before the fight locks the secure buttons: whoever asks the game then still hears "no fight")
		W.On("PLAYER_REGEN_DISABLED", function()
			fighting = true
			refreshPortals()
		end)
		W.On("PLAYER_REGEN_ENABLED", function()
			fighting = false
			refreshPortals()
		end)
	end
end

-- Settings changed: every flipbook re-checks whether it moves; "off" ends all effects, "light" ends full-screen ones.
function FX.Refresh()
	local mode = FX.Mode()
	if mode == "off" then
		FX.StopAll(true)
		local live = {}
		for fx in pairs(playing) do live[#live + 1] = fx end -- snapshot: release edits playing
		for _, fx in ipairs(live) do pcall(releaseEffect, fx, false) end
	elseif mode == "light" then
		FX.StopAll(true)
	end
	for book in pairs(books) do
		if book.kind ~= "layer" then pcall(refreshBook, book) end
	end
	refreshPortals()
end

-- Counts, for the self-test and the tests.
function FX.Stats()
	local n = 0
	for _ in pairs(playing) do n = n + 1 end
	local w = 0
	for _ in pairs(waiting) do w = w + 1 end
	return { live = liveCount, waiting = w, playing = n, portals = turningN, driver = driver ~= nil and W.Plain(call(driver, "IsShown")) == true }
end

---------------------------------------------------------------------------
-- Optional: a real game model in a ModelScene (hidden flag W.db.fxModels, off by default)
---------------------------------------------------------------------------

local modelFailed = false
function FX.Model(parent, size, fileID)
	if modelFailed or not (W.db and W.db.fxModels == true) then return nil end
	fileID = W.Num(fileID)
	if not fileID then return nil end
	local ok, res = pcall(function()
		local scene = CreateFrame("ModelScene", nil, parent or UIParent)
		scene:SetSize(W.Num(size) or 128, W.Num(size) or 128)
		call(scene, "EnableMouse", false)
		local actor = scene:CreateActor()
		if not actor or not actor:SetModelByFileID(fileID) then error("no model") end
		return scene
	end)
	if ok and res then return res end
	modelFailed = true -- never tried again this session
	return nil
end
