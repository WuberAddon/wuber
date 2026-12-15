-- Module: Stow.List
-- Purpose: the Passenger list (account-wide) and the "picked up here today" marks (per character). Saved data only.
-- API: Stow.Got, Stow.PickUp, Stow.Entry, Stow.Count, Stow.Visible, Stow.Prune
-- Internals: key, got, list
-- Uses: Stow.Core, Stow.Timetable
-- Later: (none)
-- Events: listens (none); fires STOW ("got")
-- Standalone: no
-- Test: tests/stow/list_test.lua
-- From: new in Wuber 2.7.0
--
-- WuberDB.stow.list[id] = { n = times, first = server time, where = place, best = seconds, clean = true once ever }.
-- W.Char().stow.got[day .. ":" .. slot] = true. Days older than yesterday are dropped at login. Nothing is written until a
-- pickup, so a player who never picks one up has no saved key.
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("Stow.List", { "Stow.Core", "Stow.Timetable" })
if not Stow.ENABLED then return end

local function key(day, slot) return tostring(day) .. ":" .. tostring(slot) end

local function got(make)
	local c = W.Char()
	local s = c.stow
	if type(s) ~= "table" then
		if not make then return nil end
		s = {}
		c.stow = s
	end
	if type(s.got) ~= "table" then
		if not make then return nil end
		s.got = {}
	end
	return s.got
end

local function list(make)
	local db = W.db or W.InitDB()
	local s = db.stow
	if type(s) ~= "table" then
		if not make then return nil end
		s = {}
		db.stow = s
	end
	if type(s.list) ~= "table" then
		if not make then return nil end
		s.list = {}
	end
	return s.list
end

function Stow.Got(day, slot)
	local t = got(false)
	return t ~= nil and t[key(day, slot)] == true
end

function Stow.Entry(id)
	local t = list(false)
	local e = t and t[id]
	return type(e) == "table" and e or nil
end

-- How many different creatures are on the Passenger list, and how many there are.
function Stow.Count()
	local n = 0
	for _, c in ipairs(Stow.CREATURES) do
		if Stow.Entry(c.id) then n = n + 1 end
	end
	return n, #Stow.CREATURES
end

-- A pickup: spot (a timetable slot), its day, and { seconds, clean } from the game. Returns the creature's list entry and
-- whether it is new, or nil when this spot was already picked up here today (or is no slot).
function Stow.PickUp(spot, day, result)
	if type(spot) ~= "table" or not Stow.BY_ID[spot.creature] or not W.Num(day) or Stow.Got(day, spot.id) then return nil end
	result = type(result) == "table" and result or {}
	got(true)[key(day, spot.id)] = true
	local t = list(true)
	local e, new = t[spot.creature], false
	if type(e) ~= "table" then
		e, new = { n = 0, first = Stow.Now(), where = spot.place }, true
		t[spot.creature] = e
	end
	e.n = (W.Num(e.n) or 0) + 1
	local secs = W.Num(result.seconds)
	if secs and secs > 0 and (not W.Num(e.best) or secs < e.best) then e.best = secs end
	if result.clean then e.clean = true end
	W.Fire("STOW", "got")
	return e, new
end

-- The spots a player sees at server time t: the open ones, the surprise only once its first one is picked up.
function Stow.Visible(spots, t)
	local out = {}
	if type(spots) ~= "table" then return out end
	for _, s in ipairs(Stow.Open(spots, t)) do
		if not s.surprise or Stow.Got(spots.day, s.after) then out[#out + 1] = s end
	end
	return out
end

-- Forgets the marks of days before yesterday.
function Stow.Prune(today)
	local t = got(false)
	if not t or not W.Num(today) then return end
	for k in pairs(t) do
		local day = tonumber(tostring(k):match("^(%d+):"))
		if not day or day < today - 1 then t[k] = nil end
	end
end

W.OnLogin(function()
	Stow.Safe("prune", function() Stow.Prune(Stow.Day(Stow.Now())) end)
end)
