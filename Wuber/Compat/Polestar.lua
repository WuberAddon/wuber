-- Module: Compat.Polestar
-- Purpose: optional bridge to Polestar's menu extension API (Polestar.RegisterMenuItem), off by default behind
--   W.db.polestarMenu. Adds one row ("Summon me to this step's place") that opens Wuber's place booking screen
--   when an open driver is available there, hidden otherwise and never shown or triggered in combat.
--   Feature-detects only public Polestar calls, wraps them in pcall, and never touches Polestar internals.
-- API: (none: internal module; W.db.polestarMenu is the saved switch, default false)
-- Internals: Mod.ITEM_ID, Mod.LABEL, Mod.Sync, Mod.ResolvePlace, Mod.HasOpenDriver, Mod.IsShown, Mod.Click
-- Uses: Core.Base, Core.Runtime, Core.Places
-- Later: (none)
-- Events: listens login, PLAYER_REGEN_ENABLED, ADDON_LOADED, SETTINGS; fires (none)
-- Standalone: yes
-- Test: tests/compat/polestar_test.lua
-- From: new (Polestar menu bridge, behind switch)

local _, W = ...
local Mod = W.Module("Compat.Polestar", { "Core.Base", "Core.Runtime", "Core.Places" })

local plain, num = W.Plain, W.Num

Mod.ITEM_ID = "wuber_summon_step"
Mod.LABEL = "Summon me to this step's place"

local registered = setmetatable({}, { __mode = "k" })
local failed = setmetatable({}, { __mode = "k" })
local pendingSync = false

local function debugLog(msg)
	if type(W.Debug) == "function" then
		pcall(W.Debug, "polestar", msg)
	end
end

local function rawField(tbl, key)
	return tbl[key]
end

local function safeGet(tbl, key)
	if type(tbl) ~= "table" then return nil end
	local ok, v = pcall(rawField, tbl, key)
	if not ok then return nil end
	return plain(v)
end

local function enabled()
	return type(W.db) == "table" and plain(W.db.polestarMenu) == true
end

local function inCombat()
	local fn = rawget(_G, "InCombatLockdown")
	if type(fn) == "function" then
		local ok, locked = pcall(fn)
		if ok and plain(locked) == true then return true end
	end
	if type(W.InCombat) == "function" then
		local ok, c = pcall(W.InCombat)
		if ok and plain(c) == true then return true end
	end
	return false
end

local function polestarLoaded()
	local ca = rawget(_G, "C_AddOns")
	local f = (type(ca) == "table" and safeGet(ca, "IsAddOnLoaded")) or rawget(_G, "IsAddOnLoaded")
	if type(f) ~= "function" then return false end
	local ok, a, b = pcall(f, "Polestar")
	if not ok then return false end
	if b ~= nil then return plain(a) == true and plain(b) == true end
	return plain(a) == true
end

local function validNum(v)
	v = plain(v)
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
	return v
end

local function validMap(v)
	local m = validNum(v)
	if m and m > 0 and math.floor(m) == m then return m end
	return nil
end

local function validUnit(v)
	local n = validNum(v)
	if n and n >= 0 and n <= 1 then return n end
	return nil
end

local function getPolestar()
	if not polestarLoaded() then return nil end
	local P = rawget(_G, "Polestar")
	if type(P) ~= "table" then return nil end
	return P
end

local function apiVersionOk(P)
	local api = safeGet(P, "API")
	return type(api) == "table" and safeGet(api, "version") == 1
end

local function maxCopper()
	local g = num(type(W.db) == "table" and W.db.bookMaxGold or nil)
	if not g or g ~= g then g = 10 end
	g = math.max(1, math.min(20, math.floor(g + 0.5)))
	return g * 10000
end

local function resolvePlace()
	if not enabled() or inCombat() then return nil end
	local P = getPolestar()
	if not P then return nil end
	local nav = safeGet(P, "Nav")
	local navApi = safeGet(nav, "API")
	if type(navApi) ~= "table" then return nil end
	if safeGet(navApi, "version") ~= 1 then return nil end
	local minor = validNum(safeGet(navApi, "minor"))
	if not minor or minor < 1 then return nil end
	local targetFn = safeGet(navApi, "Target")
	if type(targetFn) ~= "function" then return nil end

	local ok, rawT = pcall(targetFn)
	if not ok then
		debugLog("Target error: " .. tostring(rawT))
		return nil
	end
	local t = plain(rawT)
	if type(t) ~= "table" then return nil end

	local kind = safeGet(t, "kind")
	local hasNext = type(safeGet(t, "next")) == "table"
	if kind == "fly" and not hasNext then return nil end

	local mapID = validMap(safeGet(t, "map"))
	local x = validUnit(safeGet(t, "x"))
	local y = validUnit(safeGet(t, "y"))
	if not (mapID and x and y) then return nil end

	if type(W.PlaceAt) ~= "function" then return nil end
	local okP, place = pcall(W.PlaceAt, mapID, x, y)
	if not okP or type(place) ~= "table" then return nil end
	local name = safeGet(place, "name")
	if type(name) ~= "string" or name == "" then return nil end

	if type(W.PlaceUsable) == "function" then
		local okU, usable = pcall(W.PlaceUsable, place)
		if not okU or plain(usable) ~= true then return nil end
	end
	return place
end

local function hasOpenDriver(placeName)
	if type(placeName) ~= "string" or placeName == "" then return false end
	if type(W.AlreadyAt) == "function" then
		local okAt, here = pcall(W.AlreadyAt, placeName)
		if okAt and plain(here) then return false end
	end
	local booking = rawget(W, "Booking")
	if type(booking) ~= "table" or plain(booking.ON) ~= true then return false end
	if type(booking.Plan) ~= "function" then return false end
	local ok, plan = pcall(booking.Plan, placeName, maxCopper())
	if not ok or type(plan) ~= "table" then return false end
	local drivers = safeGet(plan, "drivers")
	if type(drivers) ~= "table" then return false end
	return safeGet(drivers, 1) ~= nil
end

function Mod.ResolvePlace()
	return resolvePlace()
end

function Mod.HasOpenDriver(placeName)
	return hasOpenDriver(placeName)
end

function Mod.IsShown()
	if not enabled() or inCombat() then return false end
	local place = resolvePlace()
	if not place then return false end
	return hasOpenDriver(safeGet(place, "name"))
end

function Mod.Click()
	if not enabled() or inCombat() then return false end
	local place = resolvePlace()
	if not place then return false end
	local name = safeGet(place, "name")
	if not hasOpenDriver(name) then return false end
	local ui = rawget(W, "UI")
	local show = type(ui) == "table" and safeGet(ui, "Show") or nil
	if type(show) ~= "function" then return false end
	local ok, res = pcall(show, "place", name)
	if not ok then
		debugLog("open place error: " .. tostring(res))
		return false
	end
	return res ~= false
end

local function safeShown()
	local ok, show = pcall(Mod.IsShown)
	if not ok then
		debugLog("shown error: " .. tostring(show))
		return false
	end
	return show == true
end

local function safeClick()
	local ok, res = pcall(Mod.Click)
	if not ok then
		debugLog("onClick error: " .. tostring(res))
		return false
	end
	return res == true
end

function Mod.Sync()
	if not enabled() then
		pendingSync = false
		return false
	end
	if inCombat() then
		pendingSync = true
		return false
	end
	pendingSync = false
	local P = getPolestar()
	if not P then return false end
	if registered[P] then return true end
	if failed[P] then return false end
	if not apiVersionOk(P) then return false end
	local reg = safeGet(P, "RegisterMenuItem")
	if type(reg) ~= "function" then return false end

	local text = (type(W.L) == "table" and W.L[Mod.LABEL]) or Mod.LABEL
	local ok, res = pcall(reg, {
		id = Mod.ITEM_ID,
		addon = "Wuber",
		text = text,
		shown = safeShown,
		onClick = safeClick,
	})
	if not ok then
		failed[P] = true
		debugLog("RegisterMenuItem error: " .. tostring(res))
		return false
	end
	if res == false then
		failed[P] = true
		return false
	end
	registered[P] = true
	return true
end

W.OnLogin(function()
	W.Safe("polestar", Mod.Sync)
end)

W.On("PLAYER_REGEN_ENABLED", function()
	if pendingSync then
		W.Safe("polestar", Mod.Sync)
	end
end)

W.On("ADDON_LOADED", function(name)
	if plain(name) == "Polestar" then
		W.Safe("polestar", Mod.Sync)
	end
end)

W.Listen("SETTINGS", function(key)
	if key == nil or key == "polestarMenu" then
		W.Safe("polestar", Mod.Sync)
	end
end)
