-- Module: Eats.PortalRun
-- Purpose: a portal order after the accept. The Mage: the cast (a secure button's "/cast <spell>", armed only by the
--   Mage's own click, out of combat, with the buyer in the group: the game lets nobody else through) and the word "it is
--   open" (p) to the buyer once the game says the cast succeeded. The buyer: a toast to click it, and the proof of
--   delivery: this client stands in that capital after the word came. Only then is it delivered and the Mage told (g).
-- API: Eats.PortalOpen, Eats.PortalOpened, Eats.PortalOrder, Eats.PortalMacro, Eats.PortalClicked, Eats.PortalDone, Eats.PortalLeaveWait
-- Internals: openAt, opened, onCast, heardP, arrived, here
-- Uses: Eats.Core, Eats.Switch, Eats.Portals, Eats.Net, Eats.Order, Eats.Handover
-- Later: UI.Secure (WuberEatsPortalButton), UI.Eats.Handover (the pill), Eats.Track (PortalLeaveWait)
-- Events: listens login, UNIT_SPELLCAST_SUCCEEDED, ZONE_CHANGED_NEW_AREA, Listen EATS; fires EATS ("trade", id: the portal opened)
-- Standalone: no
-- Test: tests/eats/portals_test.lua
-- From: new
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.PortalRun", { "Eats.Core", "Eats.Switch", "Eats.Portals", "Eats.Net", "Eats.Order", "Eats.Handover" })
if not Eats.ENABLED then return end

Eats.TUNE.portalLife = 60    -- seconds a portal stands
Eats.TUNE.portalArrive = 120 -- the buyer's arrival counts this long after the word that it is open (a loading screen)

local openAt = {} -- order id -> clock() the portal opened (the Mage: the cast; the buyer: the word); memory only

local function clock() return W.Num(GetTime and GetTime()) or 0 end

-- Eats.PortalOpen(id) -> true while the order's portal stands
function Eats.PortalOpen(id)
	local at = openAt[W.Plain(id) or ""]
	return at ~= nil and clock() - at < Eats.TUNE.portalLife
end

-- Eats.PortalOpened(id) -> true once it was opened, standing or not
function Eats.PortalOpened(id) return openAt[W.Plain(id) or ""] ~= nil end

-- Eats.PortalOrder(o) -> the portal of an accepted order (Eats.Order's copy), else nil
function Eats.PortalOrder(o)
	if type(o) ~= "table" or o.state ~= "accepted" then return nil end
	return Eats.PortalRow(o.rows)
end

-- noted now, and the screens drawn again when it is gone
local function opened(id)
	openAt[id] = clock()
	W.Fire("EATS", "trade", id)
	W.After(Eats.TUNE.portalLife + 0.1, function() Eats.Safe("portal-gone", W.Fire, "EATS", "trade", id) end)
end

-- Eats.PortalMacro() -> "/cast <portal spell>" for the order in hand; nil and why: "order", "combat", "group", "rune"
function Eats.PortalMacro()
	if not Eats.IsOn() then return nil, "order" end
	local o = Eats.ActiveOrder("portal")
	local p = Eats.PortalOrder(o)
	if not p then return nil, "order" end
	if W.InCombat() then return nil, "combat" end
	if not W.InGroupWith(o.buyer) then return nil, "group" end
	if not Eats.PortalReagent(p) then return nil, "rune" end
	local spell = Eats.PortalSpell(p)
	if #spell > 100 or spell:find("[%c|;/\\%[%]]") then return nil, "order" end
	return "/cast " .. spell
end

-- after a click on the secure button (armed or not): the screens say where it stands
function Eats.PortalClicked()
	if type(Eats.RefreshConsole) == "function" then Eats.RefreshConsole() end
end

-- the Mage: the cast went through: every accepted order for that city whose buyer is in the group hears it
local function onCast(unit, _, spell)
	if W.Plain(unit) ~= "player" then return end
	spell = W.Num(spell)
	if not spell then return end
	for _, o in ipairs(Eats.Offers()) do
		local p = Eats.PortalOrder(o)
		if p and p.spell == spell and W.InGroupWith(o.buyer) then
			Eats.Send(o.buyerName, "p", { id = o.id })
			opened(o.id)
		end
	end
end

-- Eats.PortalDone(id) -> true: the Mage ends an order whose portal was opened (the buyer's Wuber never said it arrived)
function Eats.PortalDone(id)
	id = W.Plain(id) or ""
	local o = Eats.Order(id)
	if not (Eats.PortalOrder(o) and o.role == "mage" and openAt[id]) or W.InCombat() then return false end
	return Eats.MarkDelivered(id, "mage")
end

-- this client's map, plainly
local function here()
	local ok, m = pcall(W.MyPosition)
	return ok and W.Num(m) or nil
end

-- the buyer: standing in the city soon after the portal opened is the delivery
local function arrived()
	local o = Eats.MyOrder()
	local p = Eats.PortalOrder(o)
	local at = p and openAt[o.id]
	if at and clock() - at <= Eats.TUNE.portalArrive and here() == p.map then
		W.Mod("Eats.Handover").proveBuyer(o.id, "portal")
	end
end
Mod.arrived = arrived

-- the buyer: the order's own Mage says it is open
local function heardP(msg, sender)
	local o = Eats.Order(msg.id)
	local p = Eats.PortalOrder(o)
	if not (p and o.role == "buyer" and o.mage == sender.key) then return end
	local again = Eats.PortalOpen(o.id)
	opened(o.id)
	if not again then
		local ui = W.UI
		if type(ui) == "table" and type(ui.Toast) == "function" then
			ui.Toast(W.Lf("Your portal to %s is open. Click it within a minute.", Eats.PortalCity(p)), "found", nil, true) -- a toast (T.Para: wraps)
		end
		if W.Sound then W.Sound("found") end
	end
end
Eats.On("p", heardP)

-- Eats.PortalLeaveWait(id) -> seconds the buyer stays in the Mage's group after the order ended, when that must be longer
-- than usual: "I got it" was tapped while the portal still stands (out of the group it lets nobody through)
function Eats.PortalLeaveWait(id)
	local o = Eats.Order(id)
	local p = o and Eats.PortalRow(o.rows)
	if not p or o.state ~= "delivered" or here() == p.map or not Eats.PortalOpen(id) then return nil end
	return Eats.TUNE.portalLife - (clock() - openAt[id])
end

W.On("UNIT_SPELLCAST_SUCCEEDED", function(...)
	if Eats.IsOn() then Eats.Safe("portal-cast", onCast, ...) end
end)
local function look() if next(openAt) and Eats.IsOn() then Eats.Safe("portal-arrive", arrived) end end
W.On("ZONE_CHANGED_NEW_AREA", look)
W.OnLogin(function() W.Every(2, look) end)

W.Listen("EATS", function(what, id)
	if what == "ended" and id then
		-- (kept while a portal may still stand: Eats.PortalLeaveWait)
		W.After(Eats.TUNE.portalLife, function() openAt[id] = nil end)
	elseif what == "off" then
		openAt = {}
	end
end)
