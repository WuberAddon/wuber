-- Module: Stow.Core
-- Purpose: Stowaways (2.7.0, little portal creatures to pick up at places around the world), the fail-safe core: the code
--   switch (Stow.ENABLED, the first code line), the Stow table (published as W.Stow only when the switch is on), the error
--   budget (Stow.Safe), the saved switches (WuberDB.stowOff, WuberDB.stowEasy), the server clock and the player's side.
--   Nothing is ever sent: there is no net kind, no chat line and no message of any sort.
-- API: Stow.ENABLED, Stow.Safe, Stow.IsOn, Stow.State, Stow.SetOn, Stow.Easy, Stow.SetEasy, Stow.Now, Stow.Side, Stow.Built,
--   Stow.TUNE, Stow.errors, Stow.broken, W.Stow
-- Internals: count
-- Uses: (none: Core via W)
-- Later: Net.Base (W.Faction), UI.Stow.Card / Stage / List (the screens)
-- Events: listens (none); fires STOW ("on" / "off"), SETTINGS ("stowOff" / "stowEasy")
-- Standalone: no
-- Test: tests/stow/silent_test.lua
-- From: new in Wuber 2.7.0
--
-- Containment (as Eats.Core): every Stow event handler, timer and UI script runs through Stow.Safe(where, fn, ...). An
-- error goes to Wuber's error log and counts; after TUNE.errorBudget errors in one session Stowaways is off for the session
-- and STOW "off" is fired. That is never saved. Outside Stow it is looked up guarded (type(W.Stow) == "table").
local _, W = ...
local Stow = W.Module("Stow.Core", {}) -- the Stow table: W.Mod("Stow.Core") in every Stow file
Stow.ENABLED = true -- THE CODE SWITCH: false = Stowaways is not built into this Wuber (nothing of it registers or runs)

Stow.TUNE = {
	errorBudget = 3, -- Lua errors inside Stow in one session before it turns itself off for the session
}
Stow.errors = 0      -- Lua errors inside Stow this session (never saved)
Stow.broken = false  -- true once the budget is spent: off until the next login (never saved)

function Stow.Built() return Stow.ENABLED == true end

local function count(ok, ...)
	if not ok then
		Stow.errors = Stow.errors + 1
		if Stow.errors >= Stow.TUNE.errorBudget and not Stow.broken then
			Stow.broken = true
			W.Fire("STOW", "off")
		end
	end
	return ok, ...
end

-- Stow.Safe(where, fn, ...) -> ok, results: fn(...) under W.Safe. Once Stowaways is off for the session (or not built)
-- nothing runs: returns false.
function Stow.Safe(where, fn, ...)
	if Stow.broken or not Stow.Built() then return false end
	return count(W.Safe("stow " .. tostring(where), fn, ...))
end

-- "on", "off" (the Settings switch) or "broken" (the error budget is spent).
function Stow.State()
	if Stow.broken then return "broken" end
	local db = W.db
	if type(db) == "table" and db.stowOff == true then return "off" end
	return "on"
end

function Stow.IsOn() return Stow.Built() and Stow.State() == "on" end

-- The saved switch (nil is on, the default; true in WuberDB.stowOff is off). Fires STOW when Stowaways really turns on or
-- off and SETTINGS when the saved value changed.
function Stow.SetOn(on)
	on = on and true or false
	local db = W.db or W.InitDB()
	if (db.stowOff ~= true) == on then return end
	local was = Stow.IsOn()
	db.stowOff = (not on) and true or nil
	local now = Stow.IsOn()
	if was ~= now then W.Fire("STOW", now and "on" or "off") end
	W.Fire("SETTINGS", "stowOff")
end

-- "Easy pickups" (off by default): every game starts in its easier form.
function Stow.Easy()
	local db = W.db
	return type(db) == "table" and db.stowEasy == true
end

function Stow.SetEasy(on)
	local db = W.db or W.InitDB()
	if Stow.Easy() == (on and true or false) then return end
	db.stowEasy = on and true or nil
	W.Fire("SETTINGS", "stowEasy")
end

-- The server's clock in seconds (the PC's only where the client lacks GetServerTime).
function Stow.Now()
	local fn = rawget(_G, "GetServerTime")
	if type(fn) ~= "function" then fn = rawget(_G, "time") end
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn)
	return ok and W.Num(v) or nil
end

-- "H", "A", or nil while the game has not said.
function Stow.Side()
	local side = W.Faction and W.Faction() or ""
	if side == "H" or side == "A" then return side end
	return nil
end

if Stow.ENABLED then W.Stow = Stow end -- the one public door: callers outside Stow look it up guarded
