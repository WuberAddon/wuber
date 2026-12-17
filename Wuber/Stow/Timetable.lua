-- Module: Stow.Timetable
-- Purpose: the daily timetable, a pure function of the date and the side. Its own Park-Miller generator (never math.random,
--   never the effects' one), so nothing else in Wuber or the game can move a spot.
-- API: Stow.Rng, Stow.Seed, Stow.Day, Stow.Spots, Stow.Open
-- Internals: M, A, mulmod, fifth, SALT, ROWS, byRow, draw, town, point, city, zone, COMMON, CITIES, cityRow
-- Uses: Stow.Core, Stow.Data
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/stow/timetable_test.lua
-- From: new in Wuber 2.7.0
--
-- Stow.Spots(day, side) -> { day, side, slots = { { id, creature, rarity, row, place, kind, from, to, surprise, after }, ... } }
--   The date picks the creatures, rarities, hours, the double-booking slot and the rows of the pool; a side only reads its
--   own spot of each row, so both factions get the same day. id names the slot for "picked up today": "c1".."c4" common
--   (c1: the first stop, one of the side's own capitals), "u<block>-<n>" uncommon (n = 1: a capital), "r" rare
--   (both windows), "x" the surprise (it is at the same place as slot `after`, and shows only after that one is picked up).
--   At least half of a day's spots are in the side's own capitals: c1, the first uncommon spot of every block and the second
--   one of Stow.TIMES.cityBoth blocks (10 of 19). No other row is given twice in one day (a capital may come again, at
--   another creature or hours; the surprise is by design a second one at a common spot).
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

-- a * b mod M, exact: no product passes 2^53
local function mulmod(a, b)
	return ((a * math.floor(b / 65536)) % M * 65536 + a * (b % 65536)) % M
end

local function fifth(x)
	local x2 = mulmod(x, x)
	return mulmod(mulmod(x2, x2), x)
end

-- Stow.Seed(day, stream) -> the seed of one of the day's number streams (1: creatures and hours, 2: rows). The date goes
-- through fifth powers with a salt for the stream, so no stream is another one shifted by a fixed amount (Park-Miller is
-- linear: seeds a fixed step apart give numbers a fixed step apart, every day).
local SALT = { 104729, 1299709 }
function Stow.Seed(day, stream)
	local x = fifth((day * 48271 + SALT[stream]) % M)
	return fifth((x + SALT[stream] * 1009) % M)
end

function Stow.Day(serverTime)
	local t = W.Num(serverTime)
	if not t then return nil end
	return math.floor(t / Stow.TIMES.day)
end

-- the pool's rows, in pool order: { id, kind, band, guards, has = { creature = true }, H = spot, A = spot }
local ROWS, byRow = {}, {}
for _, p in ipairs(Stow.POOL) do
	local r = byRow[p.row]
	if not r then
		r = { id = p.row, kind = p.kind, band = p.band, guards = p.guards, has = {} }
		for _, c in ipairs(p.creatures) do r.has[c] = true end
		byRow[p.row], ROWS[#ROWS + 1] = r, r
	end
	if p.side ~= "A" then r.H = p end
	if p.side ~= "H" then r.A = p end
end

-- one unused row for a slot, evenly out of those that fit and list the creature (any that fits, should none list it)
local function draw(rng, used, creature, fits)
	local list, spare = {}, {}
	for _, r in ipairs(ROWS) do
		if not used[r.id] and fits(r) then
			spare[#spare + 1] = r
			if r.has[creature.id] then list[#list + 1] = r end
		end
	end
	if #list == 0 then list = spare end
	if #list == 0 then return nil end
	local r = list[rng(#list)]
	used[r.id] = true
	return r
end

local function town(r) return r.kind == "town" end
local function point(r) return r.kind == "town" or r.kind == "dungeon" end
local function city(r) return r.kind == "city" end
local function zone(r) return r.kind == "zone" end
-- the common slots (c1 is a capital: see cityRow): c2 a low or mid zone, c3 a high zone, c4 any zone
local COMMON = {
	city,
	function(r) return r.kind == "zone" and r.band ~= "high" end,
	function(r) return r.kind == "zone" and r.band == "high" end,
	zone,
}

-- A capital row for a slot: the capital of the side used the fewest times so far today (a tie by the draw), so a day's
-- capital spots are spread over the three capitals. Capital rows may come again in one day (at other creatures or hours).
local CITIES = {}
for _, r in ipairs(ROWS) do
	if city(r) then CITIES[#CITIES + 1] = r end
end
local function cityRow(rng, tally, apart)
	local least, list = nil, {}
	for _, r in ipairs(CITIES) do
		local n = tally[r.id] or 0
		if r ~= apart then -- (apart: the capital of the block's other uncommon spot, so a block's two are in two capitals)
			if not least or n < least then least, list = n, {} end
			if n == least then list[#list + 1] = r end
		end
	end
	local r = list[rng(#list)]
	tally[r.id] = (tally[r.id] or 0) + 1
	return r
end

-- (memory and speed pass) the timetable is a pure function of the day and the side, and the Ride page, the Explore page and
-- the minimap ask for today's many times a minute: the last one of each side is kept. Callers only read it.
local kept = {}
local spotsOf
function Stow.Spots(day, side)
	day = W.Num(day)
	if not day or (side ~= "H" and side ~= "A") then return nil end
	local k = kept[side]
	if k and k.day == day then return k end
	k = spotsOf(day, side)
	kept[side] = k
	return k
end

function spotsOf(day, side)
	local T = Stow.TIMES
	local start = day * T.day

	-- which creature is in which slot, and when
	local shared = Stow.Rng(Stow.Seed(day, 1))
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

	-- the rows: one stream for both sides, drawn in this order, and each side reads its own spot of a row
	local rng = Stow.Rng(Stow.Seed(day, 2))
	local used, slots = {}, {}
	local function slot(id, c, row, from, to)
		local p = row[side]
		local s = { id = id, creature = c.id, rarity = c.rarity, row = row.id, place = p.name, kind = p.kind, from = from, to = to }
		slots[#slots + 1] = s
		return s
	end
	-- which blocks have both their uncommon spots in a capital (the first one always is)
	local both, pick = {}, {}
	for b = 1, blocks do pick[b] = b end
	for i = #pick, 2, -1 do
		local j = rng(i)
		pick[i], pick[j] = pick[j], pick[i]
	end
	for i = 1, T.cityBoth do both[pick[i]] = true end
	local tally = {}
	local rare = rares[1]
	local rareRow = draw(rng, used, rare, town) -- only neutral towns with guards list it
	local commonRows = { cityRow(rng, tally) }
	for b = 1, blocks do
		local from = start + (b - 1) * T.blockHours * 3600
		local first
		for n = 1, T.perBlock do
			local c = uncommons[(firsts[b] + n - 2) % #uncommons + 1]
			local r
			if n == 1 or both[b] then r = cityRow(rng, tally, first) else r = draw(rng, used, c, point) end
			if n == 1 then first = r end
			if r then slot("u" .. b .. "-" .. n, c, r, from, from + T.blockHours * 3600) end
		end
	end
	for i = 2, T.commons do commonRows[i] = draw(rng, used, order[i], COMMON[i]) end
	local commonSlots = {}
	for i = 1, T.commons do
		if commonRows[i] then commonSlots[i] = slot("c" .. i, order[i], commonRows[i], start, start + T.day) end
	end
	local base = commonSlots[after]
	local extra = order[T.commons + 1]
	if base and extra then
		local s = slot("x", extra, byRow[base.row], start, start + T.day)
		s.surprise, s.after = true, base.id
	end
	if rareRow then
		for k = 0, 1 do
			local from = start + (hour + k * T.rareGap) * 3600
			slot("r", rare, rareRow, from, from + T.rareWindow)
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
