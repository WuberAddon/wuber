-- Module: Eats.Items
-- Purpose: The Mage's conjured food and water (Wuber Eats, 2.6.0): the 14 item ids (design section 1, UNVERIFIED in the
--   real game), their names (asked of the game, retried on GET_ITEM_INFO_RECEIVED, "Conjured water" / "Conjured food"
--   until then), the stock counted from the bags, and the by-hand fallback (design U1): when no conjured id is ever found
--   in the bags this session the Mage sets Water ready / Food ready by hand and the menu says "Ready now", never a count.
--   Nothing about stock is ever saved (conjured items vanish after about 15 minutes logged out).
-- API: Eats.ITEMS, Eats.IsConjured, Eats.ItemName, Eats.ItemIcon, Eats.Stock, Eats.SetReady, Eats.Ready, Eats.StockText, Eats.StockField,
--   Eats.RankOf, Eats.MinLevel, Eats.MyLevel, Eats.CanMake, Eats.RankChoices, Eats.BestRank
-- Internals: KIND, KINDS, RANK, MIN_LEVEL, LEARN_LEVEL, CONJURE_SPELLS, BOOK_WAIT, BOOK_PROBE, names, minLevels, pending,
--   ready, seen, lastTotal, loginAt, bookSig, itemCall, count, isMage, bookReadable, askBookAgain, heardInfo, heardBags
-- Uses: Eats.Core, Eats.Switch
-- Later: Eats.Net (rows of an order), Eats.Mage (the beacon's stock), UI.Eats.Console (stock rows)
-- Events: listens login, SPELLS_CHANGED, GET_ITEM_INFO_RECEIVED, BAG_UPDATE_DELAYED; fires EATS ("stock": a name arrived, the stock changed)
-- Standalone: no
-- Test: tests/eats/stock_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Items", { "Eats.Core", "Eats.Switch" })
if not Eats.ENABLED then return end

-- (UNVERIFIED ids, design section 1) ranks 1-7, lowest first
Eats.ITEMS = {
	water = { 5350, 2288, 2136, 3772, 8077, 8078, 8079 },
	food = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 },
}
local KINDS = { "water", "food" }
local KIND = {} -- id -> "water" | "food"
local RANK = {} -- id -> 1..7
for _, kind in ipairs(KINDS) do
	for r, id in ipairs(Eats.ITEMS[kind]) do
		KIND[id] = kind
		RANK[id] = r
	end
end

-- (MIN_LEVEL verified 14/14 in-game on build 1.60.1 (71309), 2026-12-07; spell ids UNVERIFIED) fallback usable-from and learns-at tables
local MIN_LEVEL = { 1, 5, 15, 25, 35, 45, 55 }
local LEARN_LEVEL = {
	water = { 4, 10, 20, 30, 40, 50, 60 },
	food = { 6, 12, 22, 32, 42, 52, 60 },
}
local CONJURE_SPELLS = {
	water = { 5504, 5505, 5506, 6127, 10138, 10139, 10140 },
	food = { 587, 597, 990, 6129, 10144, 10145, 28612 },
}
local BOOK_WAIT, BOOK_PROBE = 10, 133 -- (133: Fireball, a Mage's first spell)

local names = {}     -- id -> the game's name (session)
local minLevels = {} -- id -> the game's minLevel (session)
local pending = {}   -- id -> true while the game fetches its name
local ready = { water = false, food = false } -- set by hand (session only)
local seen = false   -- a conjured id was in the bags this session: the bags count from then on
local lastTotal = nil
local loginAt, bookSig

-- "water" | "food" for one of the 14 ids, else nil
function Eats.IsConjured(id)
	return KIND[tonumber(id) or 0]
end

-- Eats.RankOf(id) -> 1..7, "water" | "food" for one of the 14 ids, else nil
function Eats.RankOf(id)
	id = tonumber(id)
	local r = id and RANK[id]
	if r then return r, KIND[id] end
	return nil
end

-- the item calls: C_Item's when the client has it, else the global (as the probe reads them)
local function itemCall(fname)
	local ci = W.Plain(rawget(_G, "C_Item"))
	local f = type(ci) == "table" and W.Plain(ci[fname]) or nil
	if type(f) == "function" then return f end
	f = W.Plain(rawget(_G, fname))
	return type(f) == "function" and f or nil
end

-- how many of an id are in the bags (a missing, failing or secret answer counts as 0)
local function count(id)
	local f = itemCall("GetItemCount")
	if not f then return 0 end
	local ok, n = pcall(f, id)
	n = ok and W.Plain(n) or nil
	if type(n) ~= "number" or n <= 0 then return 0 end
	return math.floor(n)
end

-- Eats.ItemIcon(id) -> the game's own picture of a conjured id ("w", "f": the plainest of its kind), nil when the game does not say
local icons = {}
function Eats.ItemIcon(id)
	id = id == "w" and Eats.ITEMS.water[1] or id == "f" and Eats.ITEMS.food[1] or tonumber(id)
	if not (id and KIND[id]) then return nil end
	if icons[id] then return icons[id] end
	local f = itemCall("GetItemIconByID")
	local ok, v = false, nil
	if f then ok, v = pcall(f, id) end
	v = ok and W.Plain(v) or nil
	if type(v) == "number" and v > 0 or type(v) == "string" and v ~= "" then icons[id] = v end
	return icons[id]
end

-- Eats.ItemName(id) -> the game's name for a conjured id, else "Conjured water" / "Conjured food" (and the name is asked
-- for: GET_ITEM_INFO_RECEIVED brings it later). nil for an id that is not conjured food or water.
function Eats.ItemName(id)
	id = tonumber(id)
	local kind = id and KIND[id]
	if not kind then return nil end
	if names[id] then return names[id] end
	local f = itemCall("GetItemInfo")
	if f then
		local ok, n = pcall(f, id)
		n = ok and W.Plain(n) or nil
		if type(n) == "string" and n ~= "" then
			names[id] = n
			return n
		end
		pending[id] = true
	end
	return kind == "water" and W.L["Conjured water"] or W.L["Conjured food"] -- drawn by the console's T.Para stock line (wraps; the console grows)
end

-- Eats.Stock() -> { water = n, food = n, rows = { { id, kind, count }, ... } (ids in the bags, water first, lowest rank
-- first), byHand = true while no conjured id was ever found this session }
function Eats.Stock()
	local s = { water = 0, food = 0, rows = {} }
	for _, kind in ipairs(KINDS) do
		for _, id in ipairs(Eats.ITEMS[kind]) do
			local n = count(id)
			if n > 0 then
				s[kind] = s[kind] + n
				s.rows[#s.rows + 1] = { id = id, kind = kind, count = n }
				seen = true
			end
		end
	end
	s.byHand = not seen
	return s
end

-- Eats.SetReady(kind, on) -> true; false when the bags count (a conjured id was found) or kind is not water / food
function Eats.SetReady(kind, on)
	if kind ~= "water" and kind ~= "food" then return false end
	if not Eats.Stock().byHand then return false end
	on = on and true or false
	if ready[kind] ~= on then
		ready[kind] = on
		W.Fire("EATS", "stock")
	end
	return true
end

function Eats.Ready(kind) return ready[kind] == true end

-- the menu's words for one kind: the count from the bags ("40"), or by hand "Ready now" / "" (never a count)
function Eats.StockText(kind)
	local s = Eats.Stock()
	if s.byHand then return ready[kind] and W.L["Ready now"] or "" end -- drawn by the console's T.Para stock line (wraps; the console grows)
	return tostring(s[kind] or 0)
end

-- the beacon's field for one kind: the count (999 at most), or by hand "r" (ready) / 0
function Eats.StockField(kind)
	local s = Eats.Stock()
	if s.byHand then return ready[kind] and "r" or 0 end
	return math.min(999, s[kind] or 0)
end

-- Eats.MinLevel(id) -> the game's level needed for a conjured id when it is a plain number, else the A.2 table
function Eats.MinLevel(id)
	id = tonumber(id)
	local r = id and RANK[id]
	if not r then return nil end
	if minLevels[id] then return minLevels[id] end
	local f = itemCall("GetItemInfo")
	if f then
		local ok, _, _, _, _, minLv = pcall(f, id)
		minLv = ok and W.Plain(minLv) or nil
		if type(minLv) == "number" and minLv >= 0 then
			minLv = math.max(1, math.floor(minLv))
			minLevels[id] = minLv
			return minLv
		end
	end
	return MIN_LEVEL[r]
end

-- Eats.MyLevel() -> UnitLevel("player") through pcall and W.Plain, or nil when the game does not say
function Eats.MyLevel()
	local f = W.Plain(rawget(_G, "UnitLevel"))
	if type(f) ~= "function" then return nil end
	local ok, lv = pcall(f, "player")
	lv = ok and W.Plain(lv) or nil
	if type(lv) == "number" and lv >= 1 then return math.floor(lv) end
	return nil
end

local function isMage()
	local f = W.Plain(rawget(_G, "UnitClass"))
	if type(f) ~= "function" then return false end
	local ok, _, cls = pcall(f, "player")
	return ok and W.Plain(cls) == "MAGE"
end

local function bookReadable(known)
	local ok, yes = pcall(known, BOOK_PROBE)
	return ok and W.Plain(yes) == true
end

-- Eats.CanMake(kind[, noBags]) -> rank (0..7, or nil when not sure yet), doubt (true while the spellbook is still loading)
function Eats.CanMake(kind, noBags)
	if (kind ~= "water" and kind ~= "food") or not isMage() then return 0 end
	local bagMax = 0
	if not noBags then
		for r, id in ipairs(Eats.ITEMS[kind]) do
			if count(id) > 0 then bagMax = r end
		end
	end
	local known = W.Plain(rawget(_G, "IsPlayerSpell")) or W.Plain(rawget(_G, "IsSpellKnown"))
	if type(known) == "function" then
		local spellMax, spellErr = 0, false
		for r, spellId in ipairs(CONJURE_SPELLS[kind]) do
			local ok, yes = pcall(known, spellId)
			if not ok then
				spellErr = true
				break
			end
			local plain = W.Plain(yes)
			if yes ~= nil and plain == nil then
				spellErr = true
				break
			end
			if plain == true then spellMax = r end
		end
		if not spellErr then
			if spellMax > 0 then return math.max(spellMax, bagMax) end
			if bookReadable(known) then return bagMax end
			if loginAt ~= nil and GetTime() - loginAt < BOOK_WAIT then
				return bagMax > 0 and bagMax or nil, true
			end
		end
	end
	local lv = Eats.MyLevel()
	if not lv then return bagMax > 0 and bagMax or nil end
	local levelMax = 0
	for r, req in ipairs(LEARN_LEVEL[kind]) do
		if lv >= req then levelMax = r end
	end
	return math.max(levelMax, bagMax)
end

local function readyAt(readySet, rank, id)
	if type(readySet) == "table" then return readySet[rank] == true or readySet[id] == true end
	if type(readySet) == "number" and readySet > 0 then
		return math.floor(readySet / (2 ^ (rank - 1))) % 2 == 1
	end
	return false
end

-- Eats.RankChoices(kind, level, mage) -> list of { rank, id, minLevel, best, ready }, highest rank first
function Eats.RankChoices(kind, level, mage)
	if kind ~= "water" and kind ~= "food" then return {} end
	if type(level) ~= "number" or level < 1 then return {} end
	local mageMax, readySet
	if type(mage) == "number" then
		mageMax = mage
	elseif type(mage) == "table" then
		if kind == "water" then
			mageMax, readySet = mage.maxWater, mage.readyWater
		else
			mageMax, readySet = mage.maxFood, mage.readyFood
		end
		if mageMax == nil then mageMax = mage.max end
		if readySet == nil then readySet = mage.ready end
	end
	if mageMax ~= nil and mageMax <= 0 then return {} end
	local out = {}
	for r = #Eats.ITEMS[kind], 1, -1 do
		if mageMax == nil or r <= mageMax then
			local id = Eats.ITEMS[kind][r]
			local minLv = Eats.MinLevel(id)
			if minLv and level >= minLv then
				out[#out + 1] = { rank = r, id = id, minLevel = minLv, best = (#out == 0), ready = readyAt(readySet, r, id) }
			end
		end
	end
	return out
end

-- Eats.BestRank(kind, level, mageMax) -> first entry of Eats.RankChoices, or nil
function Eats.BestRank(kind, level, mageMax)
	return Eats.RankChoices(kind, level, mageMax)[1]
end

local function askBookAgain()
	local w, dw = Eats.CanMake("water")
	local f, df = Eats.CanMake("food")
	local sig = tostring(w) .. ":" .. tostring(dw) .. "/" .. tostring(f) .. ":" .. tostring(df)
	if sig ~= bookSig then
		bookSig = sig
		W.Fire("EATS", "stock")
	end
end

W.On("SPELLS_CHANGED", function() Eats.Safe("spells", function() if isMage() then askBookAgain() end end) end)

W.OnLogin(function()
	Eats.Safe("login", function()
		if not isMage() then return end
		loginAt = GetTime()
		local w, dw = Eats.CanMake("water")
		local f, df = Eats.CanMake("food")
		bookSig = tostring(w) .. ":" .. tostring(dw) .. "/" .. tostring(f) .. ":" .. tostring(df)
		for _, s in ipairs({ 2, 5, BOOK_WAIT + 0.1 }) do W.After(s, function() Eats.Safe("spells", askBookAgain) end) end
	end)
end)

-- (3.0.0) known: false when the game has no such item. Asked again at once it would say so again, for ever.
local function heardInfo(id, known)
	id = tonumber(W.Plain(id))
	if not (id and pending[id]) then return end
	pending[id] = nil
	if W.Plain(known) == false then return end
	if Eats.ItemName(id) and names[id] then W.Fire("EATS", "stock") end
end

local function heardBags()
	local s = Eats.Stock()
	local parts = { s.byHand and "h" or "b" }
	for _, r in ipairs(s.rows) do parts[#parts + 1] = r.id .. ":" .. r.count end
	local sig = table.concat(parts, ",")
	if sig ~= lastTotal then
		lastTotal = sig
		W.Fire("EATS", "stock")
	end
end

W.On("GET_ITEM_INFO_RECEIVED", function(id, known) Eats.Safe("names", heardInfo, id, known) end)
W.On("BAG_UPDATE_DELAYED", function() Eats.Safe("bags", heardBags) end)
