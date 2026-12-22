-- Cases taken out of tests/round6_ui.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

local function anyFind(l, pattern)
	for _, t in ipairs(l) do if tostring(t):find(pattern, 1, true) then return true end end
	return false
end

---------------------------------------------------------------------------
-- coach (#22): paying and driving tips; done only on Got it / Skip; Replay in Settings
---------------------------------------------------------------------------

test("r6 ui: coach - the tips cover paying and driving, stay beside the window, survive closing it, and Replay brings them back", function()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	r.W.UI.Toggle(true)
	w:advance(3)
	ok(has(r, "Tip 1 of 5", true), "five tips: " .. texts(r))
	local titles = {}
	for _, c in ipairs(r.W.UI.COACH) do titles[#titles + 1] = c.title .. ": " .. c.text end
	ok(anyFind(titles, "your driver opens a trade. Type the fare in the gold box and click Trade"), "paying: " .. list(titles))
	ok(anyFind(titles, "Drive tab"), "driving: " .. list(titles))
	-- (3.0.0) the card is beside the window, whole on the screen
	local card = r.W.UI.state.coach
	local cr, wr = H.rect(card), H.rect(r.env.WuberFrame)
	local sr = H.rect(r.env.UIParent)
	ok(cr.l >= wr.l + wr.w - 0.5 or cr.l + cr.w <= wr.l + 0.5, "beside the window")
	ok(cr.l >= sr.l and cr.l + cr.w <= sr.l + sr.w and cr.b >= sr.b and cr.b + cr.h <= sr.b + sr.h, "whole on the screen")
	r:clickText("Next")
	w:advance(1)
	ok(has(r, "Tip 2 of 5", true), texts(r))
	-- closing the window: not "done"
	r.W.UI.Toggle(false)
	w:advance(1)
	ok(r.W.db.coach ~= true, "closing the window doesn't finish the tips")
	r.W.UI.Toggle(true)
	w:advance(3)
	ok(has(r, "Tip 2 of 5", true), "back where they were: " .. texts(r))
	-- another tab: hidden, not done
	r:clickText("Trips")
	w:advance(1)
	ok(not has(r, "Tip 2 of 5", true), "hidden on Trips")
	ok(r.W.db.coach ~= true, "still not done")
	r:clickText("Ride")
	w:advance(3)
	ok(has(r, "Tip 2 of 5", true), "back on Home: " .. texts(r))
	-- through to the end: Got it
	for i = 3, 5 do
		r:clickText("Next")
		w:advance(1)
		ok(has(r, "Tip " .. i .. " of 5", true), "tip " .. i .. ": " .. texts(r))
	end
	r:clickText("Got it")
	w:advance(1)
	eq(r.W.db.coach, true, "done on Got it")
	-- Settings > Riding > Tips > Replay (round 9, G1: one section at a time; the row lives in Riding, not This window)
	r.W.UI.OpenSettings("riding")
	w:advance(1)
	ok(has(r, "Replay", true), "the Settings row: " .. texts(r))
	r:clickText("Replay")
	w:advance(3)
	ok(has(r, "Tip 1 of 5", true), "replayed from the first: " .. texts(r))
	r:clickText("Skip tips")
	w:advance(1)
	eq(r.W.db.coach, true, "done on Skip")
	clean(w)
end)
