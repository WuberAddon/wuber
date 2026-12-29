-- Module: Eats.Portals
-- Purpose: Mage portals as a Wuber Eats delivery: the six capitals' portal spells (three a side), which of them this Mage
--   knows and can cast now (spellbook, Rune of Portals), the Mage's own switch (off until turned on) and fee per portal,
--   and the item letters an order row carries ("pS" ... "pT", always one row of one). The Mage comes to the buyer, takes
--   the fee in the trade window and opens the portal with their own click; the buyer clicks it.
-- API: Eats.PORTALS, Eats.PORTAL_RUNE, Eats.DEFAULT_PORTAL_FEE, Eats.PortalOf, Eats.PortalRow, Eats.PortalKeys,
--   Eats.PortalCity, Eats.PortalCities, Eats.PortalText, Eats.PortalSpell, Eats.KnownPortals, Eats.PortalReagent,
--   Eats.PortalsOn, Eats.SetPortalsOn, Eats.PortalsReady, Eats.PortalFee, Eats.SetPortalFee, Eats.CourierHasPortal, Eats.RowsFee
-- Internals: BY_KEY, char, beaconSoon
-- Uses: Eats.Core, Eats.Switch
-- Later: Eats.Net (the beacon's portal fields, the order row), Eats.Mage (beaconSoon), Eats.Order, Eats.PortalRun, UI.Eats.*
-- Events: listens (none); fires EATS ("mage": the switch or the fee changed)
-- Standalone: no
-- Test: tests/eats/portals_test.lua
-- From: new
--
-- Saved (this character, W.Char()): eatsPortals (true while on) and eatsPortalFee (copper, only when not the default).
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Portals", { "Eats.Core", "Eats.Switch" })
if not Eats.ENABLED then return end

-- key: the letter on the wire; map: the capital's map id (its name in the client's language, and the proof of arrival)
Eats.PORTALS = {
	{ key = "S", side = "A", name = "Stormwind", spell = 10059, map = 1453 },
	{ key = "I", side = "A", name = "Ironforge", spell = 11416, map = 1455 },
	{ key = "D", side = "A", name = "Darnassus", spell = 11419, map = 1457 },
	{ key = "O", side = "H", name = "Orgrimmar", spell = 11417, map = 1454 },
	{ key = "U", side = "H", name = "Undercity", spell = 11418, map = 1458 },
	{ key = "T", side = "H", name = "Thunder Bluff", spell = 11420, map = 1456 },
}
Eats.PORTAL_RUNE = 17032 -- Rune of Portals (one a cast; a talent can take that away: Eats.PortalReagent)
Eats.DEFAULT_PORTAL_FEE = 10000 -- 1g
local MAX_FEE = 99999999 -- as EATS.MAX_FEE

local on = false -- Portals: on (session only)
local BY_KEY = {}
for _, p in ipairs(Eats.PORTALS) do BY_KEY[p.key] = p end

local function char()
	local ok, c = pcall(W.Char)
	return ok and type(c) == "table" and c or nil
end

-- the next beacon goes in a moment (Eats.Mage): buyers see the change
local function beaconSoon()
	local fn = W.modules["Eats.Mage"] and W.Mod("Eats.Mage").beaconSoon or nil
	if type(fn) == "function" then fn() end
end

-- Eats.PortalOf(item) -> the portal of an order row's item ("pS"), else nil
function Eats.PortalOf(item)
	local k = type(item) == "string" and item:match("^p(%u)$")
	return k and BY_KEY[k] or nil
end

-- Eats.PortalRow(rows) -> the portal of an order (its only row, one of it), else nil
function Eats.PortalRow(rows)
	if type(rows) ~= "table" or #rows ~= 1 or tonumber(rows[1].stacks) ~= 1 then return nil end
	return Eats.PortalOf(rows[1].item)
end

-- Eats.PortalKeys(text, side) -> the known letters of that side in text, once each, in the order of Eats.PORTALS ("SID")
function Eats.PortalKeys(text, side)
	if type(text) ~= "string" then return "" end
	local out = ""
	for _, p in ipairs(Eats.PORTALS) do
		if p.side == side and text:find(p.key, 1, true) then out = out .. p.key end
	end
	return out
end

-- the capital's name in the client's language (the game's map name), else the English one
function Eats.PortalCity(p)
	local fn = W.modules["Eats.Order"] and W.Mod("Eats.Order").zoneName or nil
	return type(fn) == "function" and fn(p.map) or p.name
end

-- Eats.PortalCities("SI") -> "Stormwind, Ironforge"
function Eats.PortalCities(keys)
	local parts = {}
	for k in tostring(keys or ""):gmatch("%u") do
		if BY_KEY[k] then parts[#parts + 1] = Eats.PortalCity(BY_KEY[k]) end
	end
	return table.concat(parts, ", ")
end

function Eats.PortalText(p) return W.Lf("Portal to %s", Eats.PortalCity(p)) end -- drawn by T.Para lines and on full-width T.Pills (both wrap)

-- the spell's name in the client's language (what /cast needs), else the English one
function Eats.PortalSpell(p)
	local cs = W.Plain(rawget(_G, "C_Spell"))
	local f = type(cs) == "table" and W.Plain(cs.GetSpellName) or nil
	if type(f) == "function" then
		local ok, n = pcall(f, p.spell)
		n = ok and W.Str(n) or nil
		if n and n ~= "" then return n end
	end
	return "Portal: " .. p.name
end

-- Eats.KnownPortals() -> the letters of the portals this Mage has learned ("" for any other class)
function Eats.KnownPortals()
	if type(Eats.IsMage) == "function" and not Eats.IsMage() then return "" end
	local known = W.Plain(rawget(_G, "IsPlayerSpell")) or W.Plain(rawget(_G, "IsSpellKnown"))
	if type(known) ~= "function" then return "" end
	local out, side = "", W.Faction()
	for _, p in ipairs(Eats.PORTALS) do
		if p.side == side then
			local ok, yes = pcall(known, p.spell)
			if ok and W.Plain(yes) == true then out = out .. p.key end
		end
	end
	return out
end

-- Eats.PortalReagent(p) -> true when the cast has what it uses up: a rune in the bags, or the game says the spell is usable
-- without one (a talent)
function Eats.PortalReagent(p)
	local ci = W.Plain(rawget(_G, "C_Item"))
	local f = type(ci) == "table" and W.Plain(ci.GetItemCount) or nil
	if type(f) ~= "function" then f = W.Plain(rawget(_G, "GetItemCount")) end
	if type(f) == "function" then
		local ok, n = pcall(f, Eats.PORTAL_RUNE)
		if ok and (W.Num(n) or 0) > 0 then return true end
	end
	local cs = W.Plain(rawget(_G, "C_Spell"))
	local u = type(cs) == "table" and W.Plain(cs.IsSpellUsable) or nil
	if type(u) ~= "function" then return false end
	local ok, yes = pcall(u, p.spell)
	return ok and W.Plain(yes) == true
end

-- the switch (Drive's "Portals: on"): off after every login, as Delivering is, and on its own: a Mage may bring only food
-- and water, only portals, or both
function Eats.PortalsOn() return on end

-- Eats.SetPortalsOn(on) -> true, or false and why: "off" (Eats is not on), "class" (not a Mage), "spell" (none learned),
-- "combat". Going off always works.
function Eats.SetPortalsOn(want)
	want = want and true or false
	if want == on then return true end
	if want then
		if not Eats.IsOn() then return false, "off" end
		if not Eats.IsMage() then return false, "class" end
		if Eats.KnownPortals() == "" then return false, "spell" end
		if W.InCombat() then return false, "combat" end
		if not Eats.SignUp() then return false, "off" end
	end
	on = want
	local fn = W.modules["Eats.Mage"] and W.Mod("Eats.Mage").portalsChanged or nil
	if type(fn) == "function" then fn() end
	W.Fire("EATS", "portals")
	return true
end
-- (Eats.Mage: Wuber Eats went off) no beacon, no word: the caller says it
function Mod.reset() on = false end

-- Eats.PortalsReady() -> the letters of the portals this Mage offers now: switched on, learned, and a rune in the bags
function Eats.PortalsReady()
	if not Eats.PortalsOn() then return "" end
	local out = ""
	for k in Eats.KnownPortals():gmatch("%u") do
		if Eats.PortalReagent(BY_KEY[k]) then out = out .. k end
	end
	return out
end

function Eats.PortalFee()
	local c = char()
	local f = c and tonumber(W.Plain(c.eatsPortalFee))
	if f and f >= 1 and f <= MAX_FEE then return math.floor(f) end
	return Eats.DEFAULT_PORTAL_FEE
end

-- Eats.SetPortalFee(copper) -> true, or false for no fee, a negative one or one over the limit
function Eats.SetPortalFee(copper)
	copper = tonumber(copper)
	if not copper or copper < 1 or copper > MAX_FEE then return false end
	local c = char()
	if not c then return false end
	copper = math.floor(copper)
	c.eatsPortalFee = copper ~= Eats.DEFAULT_PORTAL_FEE and copper or nil
	W.Fire("EATS", "mage")
	beaconSoon()
	return true
end

-- Eats.CourierHasPortal(c[, p]) -> true when a Mage heard (a row of Eats.Couriers) offers that portal (no p: any)
function Eats.CourierHasPortal(c, p)
	local keys = type(c) == "table" and c.portals or nil
	if type(keys) ~= "string" or keys == "" or not tonumber(c.portalFee) then return false end
	return p == nil or keys:find(p.key, 1, true) ~= nil
end

-- Eats.RowsFee(c, rows) -> what that Mage asks for an order of these rows (a portal has its own fee)
function Eats.RowsFee(c, rows)
	if Eats.PortalRow(rows) then return tonumber(c.portalFee) end
	return tonumber(c.fee)
end
