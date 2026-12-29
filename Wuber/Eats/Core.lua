-- Module: Eats.Core
-- Purpose: Wuber Eats (2.6.0, Mages deliver conjured food and water), the fail-safe core: the Eats table (published as
--   W.Eats only when the code switch in Eats/Switch.lua is on), the error budget (Eats.Safe), the state for this session
--   (Eats.State, Eats.IsOn, Eats.CardState), the tunables in one table and the protocol letter.
-- API: Eats.Safe, Eats.State, Eats.IsOn, Eats.CardState, Eats.Built, Eats.TUNE, Eats.PROTO, Eats.errors, Eats.broken
-- Internals: count, none, empty
-- Uses: (none: Core via W)
-- Later: Eats.Switch (Eats.ENABLED, W.Eats), Eats.Probe (Eats.probe), UI.Eats.Card (Eats.RefreshCard)
-- Events: listens (none); fires EATS ("off" once the error budget is spent)
-- Standalone: no
-- Test: tests/eats/contain_test.lua
-- From: new in Wuber 2.6.0
--
-- Containment (the Eats design, "Answer 1" D): every Eats event handler, net handler, timer and UI script runs through
-- Eats.Safe(where, fn, ...). An error goes to Wuber's error log (W.Safe -> W.Error) and counts; after TUNE.errorBudget
-- errors in one session Eats is off for the session ("Wuber Eats is unavailable on this client (it hit an error)") and
-- EATS "off" is fired so the other Eats modules stop. That is never saved: the next login tries again. Nothing outside
-- Eats calls into it except through a guarded lookup (type(W.Eats) == "table"). With the code switch off this file
-- registers nothing: it only defines functions.
local _, W = ...
local Mod = W.Module("Eats.Core", {})
local Eats = Mod -- the Eats table: W.Mod("Eats.Core") in every Eats file

-- every tunable of Eats in one table (later jobs add theirs here)
Eats.TUNE = {
	errorBudget = 3, -- Lua errors inside Eats in one session before it turns itself off for the session
	probeDelay = 5,  -- seconds after PLAYER_LOGIN before the read-only probe (Eats/Probe.lua)
}
-- the protocol letter every Eats message and code path carries (unknown or malformed messages are dropped)
Eats.PROTO = "e1"

Eats.errors = 0      -- Lua errors inside Eats this session (never saved)
Eats.broken = false  -- true once the budget is spent: off until the next login (never saved)

-- a /reload right after the update keeps the old file list: without Eats/Portals.lua and Eats/PortalRun.lua (which replace
-- these) nobody offers or orders a portal and the rest of Wuber Eats works as before
local function none() return nil end
local function empty() return "" end
Eats.PortalOf, Eats.PortalRow, Eats.PortalOrder, Eats.PortalFee, Eats.CourierHasPortal = none, none, none, none, none
Eats.PortalKeys, Eats.PortalsReady, Eats.KnownPortals = empty, empty, empty
function Eats.PortalsOn() return false end
-- Eats.KindOf(o) -> "portal" for a portal order (ordered on Ride, answered on Drive), else "food" (Wuber Eats)
function Eats.KindOf(o) return type(o) == "table" and Eats.PortalRow(o.rows) and "portal" or "food" end
function Eats.RowsFee(c) return tonumber(c.fee) end

-- the code switch is on (Eats/Switch.lua): Eats is built into this Wuber
function Eats.Built() return Eats.ENABLED == true end

local function count(ok, ...)
	if not ok then
		Eats.errors = Eats.errors + 1
		if Eats.errors >= Eats.TUNE.errorBudget and not Eats.broken then
			Eats.broken = true
			W.Fire("EATS", "off")
		end
	end
	return ok, ...
end

-- Eats.Safe(where, fn, ...) -> ok, results: fn(...) under W.Safe; an error is logged and counts toward the budget.
-- Once Eats is off for the session (or not built) nothing runs: returns false.
function Eats.Safe(where, fn, ...)
	if Eats.broken or not Eats.Built() then return false end
	return count(W.Safe("eats " .. tostring(where), fn, ...))
end

-- Eats.State() -> "on" | "off" | "unavailable", and for "unavailable" why: "error" (the budget is spent) or the probe's
-- reason id ("addon", "item", "class"). Unavailable wins over off: it is a fact about this client, off is a choice.
function Eats.State()
	if Eats.broken then return "unavailable", "error" end
	local p = Eats.probe
	if type(p) == "table" and p.state == "unavailable" then return "unavailable", p.reason end
	local db = W.db
	if type(db) == "table" and db.eatsOff == true then return "off" end
	return "on"
end

function Eats.IsOn() return Eats.Built() and Eats.State() == "on" end

-- the Ride home card's state: "hidden" (the card setting WuberDB.eatsCard == false) or Eats.State()
function Eats.CardState()
	local db = W.db
	if type(db) == "table" and db.eatsCard == false then return "hidden" end
	return (Eats.State())
end
