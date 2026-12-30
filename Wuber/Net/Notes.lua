-- Module: Net.Notes
-- Purpose: the player's own private notes on other players (local trust notes, first step). The store only:
--   facts Wuber saw in the player's own rides (paid and did not arrive, ride did not finish) and a typed note
--   per player. Nothing here is shown yet, and nothing is ever sent: no message, no whisper, no chat line.
-- API: W.Notes (alias Mod), Mod.On, Mod.Get, Mod.AddFact, Mod.Count, Mod.SetText, Mod.Remove, Mod.All,
--   Mod.Clear, Mod.NOTES.{MAX,KEEP,FACTS,TEXT,REMOVED_WINDOW,UNFINISHED_SHOW,UNFINISHED_DAYS}
-- Internals: store, entry, prune, endedFact, seen
-- Uses: Net.Base
-- Later: Drive.Core (DR.IsCrewKey, reached through DR at run time)
-- Events: listens Listen RIDE; fires (none)
-- Standalone: no
-- Test: tests/notes/a_store_test.lua, tests/notes/a_ride_test.lua
-- From: new (local trust notes, step 1)
--
-- Saved data (account-wide, the player's own): W.db.notes = { v = 1, list = { [player key] = rec } }, made the first time
-- something is written. rec = { name, text, textAt, facts = { { k, n, at, id } } }. k is "paidnoarrive" (n = copper),
-- "unfinished" (n = 0) or "removed" (n = seconds); at is time(); id is the ride id (so a ride counts once). A fact is
-- dropped NOTES.KEEP after it happened; a typed note stays until the player removes it. At most NOTES.FACTS facts a
-- player (oldest dropped) and NOTES.MAX players (the one whose newest fact is oldest goes first; a player with a typed
-- note is never dropped by the cap). A missing or damaged table reads as no notes. Never written for the player's own
-- characters or crew.

local _, W = ...
local Mod = W.Module("Net.Notes", { "Net.Base" })
local BaseMod = W.Mod("Net.Base")
local clock, RANK, ENDED = BaseMod.clock, BaseMod.RANK, BaseMod.ENDED
local num = W.Num

W.Notes = Mod

local NOTES = {
	MAX = 200,                 -- players
	KEEP = 90 * 86400,         -- seconds a fact is kept
	FACTS = 5,                 -- facts a player
	TEXT = 120,                -- bytes in a typed note
	REMOVED_WINDOW = 120,      -- seconds after a summon cast (the removal watch, a later step)
	UNFINISHED_SHOW = 2,       -- "did not finish" is shown from this many rides ...
	UNFINISHED_DAYS = 30,      -- ... inside this many days
}
Mod.NOTES = NOTES

local KINDS = { paidnoarrive = true, unfinished = true, removed = true }

local function store(make)
	local db = W.db
	if type(db) ~= "table" then return nil end
	local s = db.notes
	if type(s) ~= "table" or type(s.list) ~= "table" then
		if not make then return nil end
		s = { v = 1, list = {} }
		db.notes = s
	end
	return s
end

-- Facts older than NOTES.KEEP, and anything not shaped as written, go (checked when read, as DR.ServeHold does).
local function prune(rec)
	local keep, facts = {}, type(rec.facts) == "table" and rec.facts or {}
	local t = clock()
	for _, f in ipairs(facts) do
		if type(f) == "table" and KINDS[f.k] and num(f.at) and t - f.at < NOTES.KEEP then keep[#keep + 1] = f end
	end
	rec.facts = keep
	if type(rec.text) ~= "string" or rec.text == "" then rec.text, rec.textAt = nil, nil end
	return rec
end

local function entry(key)
	local s = store(false)
	local rec = s and type(key) == "string" and s.list[key]
	if type(rec) ~= "table" then return nil end
	prune(rec)
	if #rec.facts == 0 and not rec.text then
		s.list[key] = nil
		return nil
	end
	return rec
end

-- Whether the player wants their notes used at all (the switch only hides; facts are recorded either way).
function Mod.On()
	return not (W.db and W.db.showNotes == false)
end

-- What is on record for a player: { name, text, textAt, facts = newest first } or nil (nil too when the switch is off).
function Mod.Get(key)
	if not Mod.On() then return nil end
	local rec = entry(key)
	if not rec then return nil end
	local facts = {}
	for i = #rec.facts, 1, -1 do facts[#facts + 1] = rec.facts[i] end
	return { name = rec.name, text = rec.text, textAt = rec.textAt, facts = facts }
end

local function own(key)
	if W.db and type(W.db.chars) == "table" and W.db.chars[key] then return true end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.IsCrewKey) == "function" then
		local ok, yes = pcall(DR.IsCrewKey, key)
		return ok and yes and true or false
	end
	return false
end

local function newest(rec)
	local at = 0
	for _, f in ipairs(rec.facts) do if f.at > at then at = f.at end end
	return at
end

-- Keeps the list at NOTES.MAX players: the one with the oldest newest-fact goes first, never one with a typed note.
local function trim(s)
	while true do
		local n, worst, worstAt = 0, nil, nil
		for k, rec in pairs(s.list) do
			n = n + 1
			if type(rec) ~= "table" then
				s.list[k] = nil
			elseif not rec.text then
				local at = newest(rec)
				if not worstAt or at < worstAt then worst, worstAt = k, at end
			end
		end
		if n <= NOTES.MAX then return true end
		if not worst then return false end
		s.list[worst] = nil
	end
end

-- Adds one fact. kind: "paidnoarrive", "unfinished" or "removed"; n: copper or seconds; at: time() (default now);
-- id: the ride id (a ride is counted once). Returns whether it was kept.
function Mod.AddFact(key, name, kind, n, at, id)
	if type(key) ~= "string" or key == "" or not KINDS[kind] or own(key) then return false end
	local s = store(true)
	if not s then return false end
	at = num(at) or clock()
	local rec = s.list[key]
	if type(rec) ~= "table" then
		rec = { facts = {} }
		s.list[key] = rec
	end
	prune(rec)
	if id ~= nil then
		for _, f in ipairs(rec.facts) do
			if f.id == id and f.k == kind then return false end
		end
	end
	rec.name = W.CleanName(name) or rec.name or key
	rec.facts[#rec.facts + 1] = { k = kind, n = math.max(0, math.floor(num(n) or 0)), at = at, id = id }
	table.sort(rec.facts, function(a, b) return a.at < b.at end)
	while #rec.facts > NOTES.FACTS do table.remove(rec.facts, 1) end
	if not trim(s) then
		if not rec.text then s.list[key] = nil end
		return false
	end
	return s.list[key] ~= nil
end

-- How many facts of one kind a player has, newer than "within" seconds (default: all that are kept).
function Mod.Count(key, kind, within)
	local rec = entry(key)
	if not rec then return 0 end
	local t, n = clock(), 0
	for _, f in ipairs(rec.facts) do
		if f.k == kind and (not within or t - f.at <= within) then n = n + 1 end
	end
	return n
end

-- The player's own typed note ("" removes it). Returns whether the note is kept.
function Mod.SetText(key, name, text)
	if type(key) ~= "string" or key == "" or own(key) then return false end
	text = W.Clean(text, NOTES.TEXT)
	local s = store(text ~= "")
	if not s then return false end
	local rec = s.list[key]
	if text == "" then
		if type(rec) == "table" then
			rec.text, rec.textAt = nil, nil
			entry(key)
		end
		return false
	end
	if type(rec) ~= "table" then
		rec = { facts = {} }
		s.list[key] = rec
	end
	rec.name = W.CleanName(name) or rec.name or key
	rec.text, rec.textAt = text, clock()
	prune(rec)
	trim(s)
	return true
end

-- Takes everything on one player away. Returns whether there was anything.
function Mod.Remove(key)
	local s = store(false)
	if not s or type(key) ~= "string" or s.list[key] == nil then return false end
	s.list[key] = nil
	return true
end

-- Every player with something on record: a list of { key, name, text, textAt, facts }, newest activity first.
function Mod.All()
	local s = store(false)
	local out = {}
	if not s then return out end
	local keys = {}
	for k in pairs(s.list) do keys[#keys + 1] = k end
	for _, k in ipairs(keys) do
		local rec = entry(k)
		if rec then
			out[#out + 1] = { key = k, name = rec.name or k, text = rec.text, textAt = rec.textAt, facts = rec.facts,
				at = math.max(newest(rec), num(rec.textAt) or 0) }
		end
	end
	table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
	return out
end

-- Takes every note away. Returns how many players had one.
function Mod.Clear()
	local n = #Mod.All()
	if W.db then W.db.notes = nil end
	return n
end

---------------------------------------------------------------------------
-- Facts from the player's own rides (the rider's Wuber saw them; never a verdict)
---------------------------------------------------------------------------

local top = setmetatable({}, { __mode = "k" }) -- ride table -> the furthest state rank it reached (memory only)
local seen = setmetatable({}, { __mode = "k" }) -- ride tables already looked at when ended

-- (3.0.0) a ride that ended because the rider was in another group, left the driver's, or is one of the driver's own crew: nobody's fault
local RIDERS_OWN = { group = true, left = true, helper = true, crew = true }

-- paid in full and never arrived -> "paidnoarrive"; accepted, not cancelled by the rider, never arrived -> "unfinished".
-- When Wuber cannot tell, it writes nothing: a missing fact is better than a wrong one.
local function endedFact(r)
	if type(r) ~= "table" or seen[r] or not ENDED[r.state] then return end
	local rank = RANK[r.state] or 0
	if rank > (top[r] or 0) then top[r] = rank end
	seen[r] = true
	if r.arrivedAt then return end -- it arrived
	if r.state == "done" and not r.removed then return end -- ended after arriving (or by the rider's own hand)
	if r.state == "cancelled" or r.endedBy == "rider" or r.endedBy == "auto" then return end
	local key = type(r.driverKey) == "string" and r.driverKey or nil
	if not key then return end
	local price, paid = num(r.price) or 0, num(r.paidSoFar) or 0
	local at = num(r.endedAt) or clock()
	if r.paid and price > 0 and paid >= price then
		Mod.AddFact(key, r.driver, "paidnoarrive", price, at, r.id)
	elseif (top[r] or 0) >= RANK.accepted and not (r.state == "declined" and RIDERS_OWN[r.reason]) then
		Mod.AddFact(key, r.driver, "unfinished", 0, at, r.id)
	end
end

W.Listen("RIDE", function(r)
	if type(r) ~= "table" or r.crewRide then return end
	local rank = RANK[r.state] or 0
	if not ENDED[r.state] then
		if rank > (top[r] or 0) then top[r] = rank end
		return
	end
	endedFact(r)
end)
