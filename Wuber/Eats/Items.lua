-- Module: Eats.Items
-- Purpose: The Mage's conjured food and water (Wuber Eats, 2.6.0): the 14 item ids (design section 1, UNVERIFIED in the
--   real game), their names (asked of the game, retried on GET_ITEM_INFO_RECEIVED, "Conjured water" / "Conjured food"
--   until then), the stock counted from the bags, and the by-hand fallback (design U1): when no conjured id is ever found
--   in the bags this session the Mage sets Water ready / Food ready by hand and the menu says "Ready now", never a count.
--   Nothing about stock is ever saved (conjured items vanish after about 15 minutes logged out).
-- API: Eats.ITEMS, Eats.IsConjured, Eats.ItemName, Eats.Stock, Eats.SetReady, Eats.Ready, Eats.StockText, Eats.StockField
-- Internals: KIND, KINDS, names, pending, ready, seen, lastTotal, itemCall, count, heardInfo, heardBags
-- Uses: Eats.Core, Eats.Switch
-- Later: Eats.Net (rows of an order), Eats.Mage (the beacon's stock), UI.Eats.Console (stock rows)
-- Events: listens GET_ITEM_INFO_RECEIVED, BAG_UPDATE_DELAYED; fires EATS ("stock": a name arrived, the stock changed)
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
for _, kind in ipairs(KINDS) do
	for _, id in ipairs(Eats.ITEMS[kind]) do KIND[id] = kind end
end

local names = {}     -- id -> the game's name (session)
local pending = {}   -- id -> true while the game fetches its name
local ready = { water = false, food = false } -- set by hand (session only)
local seen = false   -- a conjured id was in the bags this session: the bags count from then on
local lastTotal = nil

-- "water" | "food" for one of the 14 ids, else nil
function Eats.IsConjured(id)
	return KIND[tonumber(id) or 0]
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

local function heardInfo(id)
	id = tonumber(W.Plain(id))
	if not (id and pending[id]) then return end
	pending[id] = nil
	if Eats.ItemName(id) and names[id] then W.Fire("EATS", "stock") end
end

local function heardBags()
	local s = Eats.Stock()
	local total = s.water * 1000 + s.food
	if total ~= lastTotal then
		lastTotal = total
		W.Fire("EATS", "stock")
	end
end

W.On("GET_ITEM_INFO_RECEIVED", function(id) Eats.Safe("names", heardInfo, id) end)
W.On("BAG_UPDATE_DELAYED", function() Eats.Safe("bags", heardBags) end)
