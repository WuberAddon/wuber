-- Module: Stow.Here
-- Purpose: "am I at this spot?", the signal bars on the way, and why it cannot tell. Reads the client only; sends nothing
--   and keeps nothing running unless a screen is watching.
-- API: Stow.Here, Stow.Bars, Stow.Watch, Stow.InZone, Stow.Blocked, Stow.LabSpotOverride
-- Internals: call, truth, blocked, labPretends, zoneMatches, watchers, ticker, look, stop
-- Uses: Stow.Core, Stow.Data, Core.Places
-- Later: (none)
-- Events: listens ZONE_CHANGED, ZONE_CHANGED_NEW_AREA, ZONE_CHANGED_INDOORS; fires (none)
-- Standalone: no
-- Test: tests/stow/here_test.lua
-- From: new in Wuber 2.7.0
--
-- Stow.Here(spot) -> { here, reason, yards, bars }. The reasons, in this order: "instance" (step outside to look), "taxi"
-- (land first), "busy" (dead, a ghost or in a fight), "continent" (the other continent), "finding" (no position yet). A
-- place that cannot be told is never "here". A zone spot counts anywhere in the zone; a town or a door counts by the name
-- of where you stand, or within Stow.HERE_YARDS of its pin. Stow.Watch(fn) calls fn now and on every zone change and every
-- 2 seconds, until the function it returns is called: only an open shelf or stage watches.
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("Stow.Here", { "Stow.Core", "Stow.Data", "Core.Places" })
if not Stow.ENABLED then return end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok then return nil end
	return W.Plain(v)
end
local function truth(fn, ...) local v = call(fn, ...) return v == true or v == 1 end

-- what stops a look altogether, before any position is asked
local function blocked()
	if W.InInstance() then return "instance" end
	if truth(UnitOnTaxi, "player") then return "taxi" end
	if truth(rawget(_G, "UnitIsDeadOrGhost"), "player") or W.InCombat() or truth(UnitAffectingCombat, "player") then return "busy" end
	return nil
end

-- The developer Lab's "pretend this spot is here" switch. Stow.LabSpotOverride is one spot's place name, set by the Wuber
-- Lab addon's own code (never ships) and read here alone. It counts only while the Lab addon is loaded, is held in memory
-- only (gone after a /reload), and no Settings row, slash command or saved value sets it.
local function labPretends(name)
	if Stow.LabSpotOverride == nil or Stow.LabSpotOverride ~= name then return false end
	local C = rawget(_G, "C_AddOns")
	return truth(type(C) == "table" and C.IsAddOnLoaded or rawget(_G, "IsAddOnLoaded"), "WuberLab")
end

local function zoneMatches(place, mapID)
	if mapID == place.mapID then return true end
	local z = W.Str(call(GetRealZoneText)) or W.Str(call(GetZoneText))
	return z ~= nil and W.SamePlace(z, place.name)
end

-- 1 to 5 bars from the distance in yards
function Stow.Bars(yards)
	if not W.Num(yards) then return 1 end
	if yards <= 300 then return 5 end
	if yards <= 1000 then return 4 end
	if yards <= 2000 then return 3 end
	if yards <= 4000 then return 2 end
	return 1
end

function Stow.Here(spot)
	local out = { here = false, bars = 1 }
	local name = type(spot) == "table" and spot.place or nil
	local place = name and W.ExactPlace(name) or nil
	local pin = name and Stow.PINS[name] or nil -- a town the place table lacks, or has at another spot
	if pin and place and not Stow.ALWAYS[name] then pin = nil end
	if not (place or pin) then
		out.reason = "finding"
		return out
	end
	out.reason = blocked()
	if out.reason then return out end
	if labPretends(name) then
		out.here, out.bars = true, 5
		return out
	end
	local mapID, x, y = W.MyPosition()
	local cont, wx, wy = W.WorldPos(mapID, x, y)
	local pc, px, py
	if pin then pc, px, py = pin[1], pin[2], pin[3] else pc, px, py = W.PlaceWorld(place) end
	if cont and pc then
		if cont ~= pc then
			out.reason = "continent"
			return out
		end
		local dx, dy = wx - px, wy - py
		out.yards = math.sqrt(dx * dx + dy * dy)
		out.bars = Stow.Bars(out.yards)
	end
	if not cont then
		out.reason = "finding"
		return out
	end
	if place and place.kind == "zone" then
		out.here = zoneMatches(place, mapID)
	else
		out.here = W.SamePlace(W.DestHere(), name) or (out.yards ~= nil and out.yards <= Stow.HERE_YARDS)
	end
	if out.here then out.bars = 5 end
	return out
end

-- what stops a look altogether ("instance", "taxi", "busy"), or nil
function Stow.Blocked() return blocked() end

-- the character is in this zone spot's zone: names only, no position maths (for the one toast while Wuber is shut)
function Stow.InZone(spot)
	local place = type(spot) == "table" and spot.kind == "zone" and W.ExactPlace(spot.place) or nil
	if not place then return false end
	return zoneMatches(place, (W.MyPosition())) == true
end

local watchers, ticker = {}, nil

local function look()
	for fn in pairs(watchers) do Stow.Safe("watch", fn) end
end

local function stop(fn)
	watchers[fn] = nil
	if not next(watchers) and ticker then
		ticker:Cancel()
		ticker = nil
	end
end

function Stow.Watch(fn)
	if type(fn) ~= "function" or not Stow.IsOn() then return function() end end
	watchers[fn] = true
	ticker = ticker or W.Every(2, look)
	Stow.Safe("watch", fn)
	return function() stop(fn) end
end

for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }) do
	W.On(event, function() if next(watchers) then look() end end)
end
