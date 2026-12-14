-- Module: Stow.Timetable
-- Purpose: the daily timetable, a pure function of the date and the side. Its own Park-Miller generator (never math.random,
--   never the effects' one), so nothing else in Wuber or the game can move a spot.
-- API: Stow.Rng, Stow.Day, Stow.Spots, Stow.Open
-- Internals: M, A, seed, habitat, draw
-- Uses: Stow.Core, Stow.Data
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/stow/timetable_test.lua
-- From: new in Wuber 2.7.0
--
-- Stow.Spots(day, side) -> { day, side, slots = { { id, creature, rarity, place, kind, from, to, surprise, after }, ... } }
--   The creatures, rarities, hours and the double-booking slot come from the date alone, so both factions get the same;
--   the places come from a stream of their own for each side, out of that side's pool (its own places and the shared ones).
--   id names the slot for "picked up today": "c1".."c4" common, "u<block>-<n>" uncommon, "r" rare (both windows), "x" the
--   surprise (it is at the same place as slot `after`, and shows only after that one is picked up). No place is given
--   twice in one day to one side (the surprise is by design a second one at a common spot).
-- No clock and no game call in here: the day and the side are passed in.
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("Stow.Timetable", { "Stow.Core", "Stow.Data" })
if not Stow.ENABLED then return end

local M, A = 2147483647, 16807 -- Park-Miller: every product stays under 2^53, exact in Lua 5.1

-- Stow.Rng(seed) -> fn(k): a whole number 1..k (fn() with no k: 0 <= x < 1).
function Stow.Rng(seed)
	local s = math.floor(seed) % (M - 1) + 1
	for _ = 1, 8 do s = (s * A) % M end
	return function(k)
		s = (s * A) % M
		local u = (s - 1) / (M - 1)
		if k then return math.floor(u * k) + 1 end
		return u
	end
end

local function seed(day, stream) return day * day * 31 + day * 48271 + stream * 104729 end

function Stow.Day(serverTime)
	local t = W.Num(serverTime)
	if not t then return nil end
	return math.floor(t / Stow.TIMES.day)
end

-- a pool entry's weight for a creature: 2, and 3 more for every habitat word they share. A home zone is next to its side's
-- capitals, so it weighs 1 whatever the words: without that one side's spots would be nearer than the other's.
local function habitat(entry, creature)
	if entry.why == "home" then return 1 end
	local w = 2
	for _, word in ipairs(creature.words) do
		for _, have in ipairs(entry.words) do
			if have == word then w = w + 3 end
		end
	end
	return w
end

-- one place for a slot: by weight, out of the entries that fit and are not used yet
local function draw(rng, list, used, creature, fits)
	local total, w = 0, {}
	for i, p in ipairs(list) do
		if not used[p.name] and fits(p) then
			w[i] = habitat(p, creature)
			total = total + w[i]
		end
	end
	if total == 0 then return nil end
	local at = rng(total)
	for i, p in ipairs(list) do
		if w[i] then
			at = at - w[i]
			if at <= 0 then
				used[p.name] = true
				return p
			end
		end
	end
	return nil
end

local function zone(p) return p.kind == "zone" end
local function point(p) return p.kind ~= "zone" end

function Stow.Spots(day, side)
	day = W.Num(day)
	if not day or (side ~= "H" and side ~= "A") then return nil end
	local T = Stow.TIMES
	local start = day * T.day

	-- the shared part (same for both sides): which creature is in which slot, and when
	local shared = Stow.Rng(seed(day, 1))
	local commons, uncommons, rares = {}, {}, {}
	for _, c in ipairs(Stow.CREATURES) do
		local list = c.rarity == "common" and commons or c.rarity == "uncommon" and uncommons or rares
		list[#list + 1] = c
	end
	local order = {}
	for i, c in ipairs(commons) do order[i] = c end
	for i = #order, 2, -1 do
		local j = shared(i)
		order[i], order[j] = order[j], order[i]
	end
	local after = shared(T.commons)            -- the common spot that is a double booking
	local hour = shared(T.rareGap) - 1         -- the first rare window's hour; the second is rareGap later
	local firsts = {}
	local blocks = math.floor(24 / T.blockHours)
	for b = 1, blocks do firsts[b] = shared(#uncommons) end

	-- the places: this side's own stream over this side's pool
	local rng = Stow.Rng(seed(day, side == "H" and 2 or 3))
	local pool = {}
	for _, p in ipairs(Stow.POOL) do
		if p.side == "B" or p.side == side then pool[#pool + 1] = p end
	end
	local used, slots = {}, {}
	local function slot(id, c, place, from, to)
		local s = { id = id, creature = c.id, rarity = c.rarity, place = place.name, kind = place.kind, from = from, to = to }
		slots[#slots + 1] = s
		return s
	end
	-- the rare one first (its pool is the smallest: never next to the side's own capitals)
	local rare = rares[1]
	local rp = draw(rng, pool, used, rare, function(p) return point(p) and not p.near:find(side, 1, true) end)
	for b = 1, blocks do
		local from = start + (b - 1) * T.blockHours * 3600
		for n = 1, T.perBlock do
			local c = uncommons[(firsts[b] + n - 2) % #uncommons + 1]
			local p = draw(rng, pool, used, c, point)
			if p then slot("u" .. b .. "-" .. n, c, p, from, from + T.blockHours * 3600) end
		end
	end
	local commonSlots = {}
	for i = 1, T.commons do
		local c = order[i]
		local p = draw(rng, pool, used, c, zone)
		if p then commonSlots[i] = slot("c" .. i, c, p, start, start + T.day) end
	end
	local base = commonSlots[after]
	local extra = order[T.commons + 1]
	if base and extra then
		local s = slot("x", extra, { name = base.place, kind = base.kind }, start, start + T.day)
		s.surprise, s.after = true, base.id
	end
	if rp then
		for k = 0, 1 do
			local from = start + (hour + k * T.rareGap) * 3600
			slot("r", rare, rp, from, from + T.rareWindow)
		end
	end
	return { day = day, side = side, slots = slots }
end

-- The slots of a timetable open at server time t (the surprise too; Stow.List hides it until its first is picked up).
function Stow.Open(spots, t)
	local out = {}
	if type(spots) ~= "table" or not W.Num(t) then return out end
	for _, s in ipairs(spots.slots) do
		if t >= s.from and t < s.to then out[#out + 1] = s end
	end
	return out
end
