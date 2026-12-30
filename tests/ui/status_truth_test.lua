-- Status words that can be untrue (the status words truth hunt, 17 Dec 2026). A status word a player acts on must
-- not claim more than Wuber knows: say nothing, or less, instead of a false certainty.
-- 1. A busy driver whose queue is unknown (a row told by another player's list carries no queue) said
--    "Busy · about 2 min": an invented wait. It now says "Busy". A first-hand 0 waiting keeps its words.
-- 2. A rider first in a line whose countdown ran out long ago (the driver is still busy and keeps sending the same
--    place) read "You're next · any moment now" with the clock at 0:00 for as long as it took. A minute after the
--    countdown ends the line says only where they are, with no clock.
-- Before the fix tests 1 and 2 failed. The driver's "YOU ARE OPEN" header words are in tests/front/you_are_open_test.lua.
local T = ...
local Old = dofile(T.dir .. "/lib/old_ways.lua")
local test, eq, ok = T.test, T.eq, T.ok

test("status truth 1: a busy driver with no known queue says Busy, with no invented wait", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local M = r.W.Mod("UI.Rider.Cards")
	eq((M.chipFor({ state = "busy" })), "Busy", "queue unknown: no wait promised")
	eq((M.chipFor({ state = "busy", queue = 0 })), "Busy · about 2 min", "a first-hand 0 waiting keeps its words")
	eq((M.chipFor({ state = "busy", queue = 2 })), "Busy · 2 waiting", "a known queue keeps its count")
	T.clean(w)
end)

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function shows(c, text)
	for _, t in ipairs(c:visibleTexts()) do
		if tostring(t):find(text, 1, true) then return true end
	end
	return false
end

test("status truth 2: a countdown that ran out a minute ago no longer says any moment now", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local first = T.rider(w, T.TESTCHAR)
	local bob = T.rider(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	Old.oneRide(d)
	w:advance(2)
	T.requestVia(first, "anita lift")
	w:advance(8)
	T.requestVia(bob, "anita lift")
	w:advance(6)
	local r = bob.W.ride
	ok(r and r.state == "accepted" and r.position == 1 and r.etaAt, "setup: Bob is next in the line with a countdown")
	-- (a 3.0.0 driver counts the rider they are summoning too, for a 3.0.0 rider: Drive/Net.lua)
	local place = d.W.VerAtLeast(bob.W.VERSION, "3.0.0") and "You're 2nd in line" or "You're next"
	bob.W.UI.Toggle(true)
	w:advance(1)
	ok(shows(bob, place), "setup: Bob's screen shows his place")
	local left = r.etaAt - w.time
	w:advance(math.max(0, left) + 5)
	ok(shows(bob, "any moment now"), "just after the countdown ends: any moment now")
	w:advance(90)
	r = bob.W.ride
	eq(r and r.position, 1, "setup: the driver still says Bob is next")
	ok(shows(bob, place), "his place is still shown")
	ok(not shows(bob, "any moment now"), "no any moment now a minute and a half after the countdown ran out")
	ok(not shows(bob, "0:00"), "no clock stuck at 0:00")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
