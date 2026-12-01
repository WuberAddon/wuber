-- Local trust notes, step 1: the store (Net.Notes). The player's own private notes on other players: facts with a date,
-- a typed note, limits, and a saved table that is missing or damaged. Nothing here is ever sent.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAY = 86400
local function fresh()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(5)
	return w, r
end

test("notes store: a fact is kept, shown with its date, and gone after 90 days", function()
	local w, r = fresh()
	local N = r.W.Notes
	ok(N, "W.Notes exists")
	eq(N.Get("dan miller"), nil, "no notes to begin with")
	local now = r.env.time()
	ok(N.AddFact("dan miller", "Dan Miller", "paidnoarrive", 10000, now - 2 * DAY, "r1"), "the fact is kept")
	local g = N.Get("dan miller")
	eq(g.name, "Dan Miller", "the name as last seen")
	eq(#g.facts, 1, "one fact")
	eq(g.facts[1].k, "paidnoarrive", "its kind")
	eq(g.facts[1].n, 10000, "its amount in copper")
	eq(g.facts[1].at, now - 2 * DAY, "and the day it happened")
	N.AddFact("old one", "Old One", "unfinished", 0, now - 91 * DAY)
	eq(N.Get("old one"), nil, "a fact older than 90 days is gone when read")
	ok(r.W.db.notes.list["old one"] == nil, "and the empty player is dropped from the saved list")
	T.clean(w)
end)

test("notes store: at most 5 facts a player and 200 players; a typed note is not dropped by the cap", function()
	local w, r = fresh()
	local N = r.W.Notes
	local now = r.env.time()
	for i = 1, 8 do N.AddFact("dan miller", "Dan Miller", "unfinished", 0, now - i * 3600, "r" .. i) end
	local g = N.Get("dan miller")
	eq(#g.facts, 5, "five facts at most")
	ok(g.facts[1].at > g.facts[5].at, "newest first, the oldest were dropped")
	ok(N.SetText("typed one", "Typed One", "my own words"), "a typed note is kept")
	for i = 1, 205 do N.AddFact("p" .. i, "P" .. i, "unfinished", 0, now - 10000 + i) end
	eq(#N.All(), 200, "200 players at most")
	eq(N.Get("typed one").text, "my own words", "the typed note is still there")
	ok(N.Get("p1") == nil, "the player with the oldest newest-fact went first")
	ok(N.Get("p205") ~= nil, "the newest stayed")
	eq(#N.Get("dan miller").facts, 5, "and an older player with facts is not harmed")
	T.clean(w)
end)

test("notes store: a damaged or empty saved table reads as no notes", function()
	local w, r = fresh()
	local N = r.W.Notes
	for _, bad in ipairs({ "text", 5, true, {}, { list = "x" }, { v = 1, list = { ["dan miller"] = "junk" } },
		{ v = 1, list = { ["dan miller"] = { facts = "no" } } },
		{ v = 1, list = { ["dan miller"] = { facts = { 3, { k = "nonsense", at = r.env.time() }, { k = "unfinished" } } } } } }) do
		r.W.db.notes = bad
		eq(N.Get("dan miller"), nil, "no notes from a damaged table")
		eq(#N.All(), 0, "and the list is empty")
	end
	r.W.db.notes = "text"
	ok(N.AddFact("dan miller", "Dan Miller", "unfinished", 0), "a new fact still writes over damaged data")
	ok(N.Get("dan miller") ~= nil, "and reads back")
	T.clean(w)
end)

test("notes store: no fact for the player's own characters or crew", function()
	local w, r = fresh()
	local N = r.W.Notes
	local mine = r.W.Key(r.W.Me())
	r.W.Char() -- this character's own record
	eq(N.AddFact(mine, r.W.Me(), "unfinished", 0), false, "not for the player's own character")
	eq(N.SetText(mine, r.W.Me(), "me"), false, "nor a typed note on it")
	r.W.db.chars["bea jones"] = { crew = {} }
	eq(N.AddFact("bea jones", "Bea Jones", "unfinished", 0), false, "nor for another of the player's own characters")
	eq(N.Get(mine), nil, "nothing is on record")
	ok(r.W.db.notes == nil or next(r.W.db.notes.list) == nil, "nothing was saved")
	T.clean(w)
end)

test("notes store: a typed note is cleaned, limited to 120 bytes, kept until removed, and Remove and Clear work", function()
	local w, r = fresh()
	local N = r.W.Notes
	N.SetText("dan miller", "Dan Miller", "  nice   one|cffff0000 red\n" .. string.rep("x", 200))
	local g = N.Get("dan miller")
	ok(#g.text <= 120, "at most 120 bytes")
	ok(not g.text:find("|", 1, true), "no colour codes")
	N.AddFact("bea jones", "Bea Jones", "removed", 40)
	eq(#N.All(), 2, "two players")
	ok(N.Remove("dan miller"), "remove one")
	eq(N.Get("dan miller"), nil, "gone")
	eq(N.Clear(), 1, "clear says how many players it took away")
	eq(#N.All(), 0, "nothing left")
	N.SetText("dan miller", "Dan Miller", "again")
	N.SetText("dan miller", "Dan Miller", "")
	eq(N.Get("dan miller"), nil, "an empty text takes the typed note away")
	T.clean(w)
end)

test("notes store: the switch hides notes but facts are still recorded", function()
	local w, r = fresh()
	local N = r.W.Notes
	eq(r.W.db.showNotes, true, "on by default")
	eq(r.W.db.askRemoved, true, "the removal question is on by default")
	r.W.db.showNotes = false
	N.AddFact("dan miller", "Dan Miller", "unfinished", 0)
	eq(N.Get("dan miller"), nil, "nothing shown while the switch is off")
	r.W.db.showNotes = true
	ok(N.Get("dan miller") ~= nil, "shown again when it is switched on")
	T.clean(w)
end)

test("notes store: the bug report holds nothing from W.db.notes", function()
	local w, r = fresh()
	r.W.Notes.AddFact("dan miller", "Dan Miller", "paidnoarrive", 5000, r.env.time(), "r1")
	r.W.Notes.SetText("dan miller", "Dan Miller", "secret words xyzzy")
	local text = r.W.UI.Bug.Report("")
	ok(type(text) == "string", "the bug report text can be built")
	ok(not text:find("xyzzy", 1, true), "the typed note is not in it")
	ok(not text:lower():find("dan miller", 1, true), "nor the name")
	T.clean(w)
end)
