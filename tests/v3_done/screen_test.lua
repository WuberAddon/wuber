-- Version 3, UI.Rider.Done: the pages themselves - one portal that takes the room the words leave, buttons that stand clear in the foot,
-- and a page that scrolls rather than cuts. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local MIA = "Mia Runner"

local function page(state, screen, o, setup)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.db.tipPct = 0
	local ride = { id = "r9", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = state, at = r.env.GetTime(),
		payee = MIA, payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(o or {}) do ride[k] = v end
	W.ride = ride
	if setup then setup(r, W) end
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.Show(screen)
	w:advance(3)
	return w, r, W, W.UI.state.screens[screen]
end
local function rect(f) local b = H.rect(f) return { left = b.l, right = b.l + b.w, bottom = b.b, top = b.b + b.h } end
local function apart(a, b) return a.right <= b.left + 0.5 or b.right <= a.left + 0.5 or a.top <= b.bottom + 0.5 or b.top <= a.bottom + 0.5 end

test("v3 done page: the portal takes the room the words leave, and nothing lies over anything", function()
	local rings = {}
	for i, o in ipairs({ { crewRide = true, price = 0 }, { paid = 5000, saved = 840 }, { paid = 5000, saved = 840, flightCost = 8730, flightExact = 1, glow = { tier = 3 } } }) do
		local w, _, _, s = page("done", "done", o)
		rings[i] = s.hero.ring
		local parts = { s.hero, s.title.row, s.paid.row, s.thanks.row, s.habit.row, s.glowPill, s.savedPill, s.flightPill, s.done }
		for a = 1, #parts do
			for b = a + 1, #parts do
				if parts[a]:IsVisible() and parts[b]:IsVisible() then
					ok(apart(rect(parts[a]), rect(parts[b])), ("state %d: part %d lies on part %d"):format(i, a, b))
				end
			end
		end
		eq(s.column.scroll.max, 0, "all of it is in view")
		T.clean(w)
	end
	eq(rings[1], 168, "few words: as large as it gets")
	ok(rings[1] >= rings[2] and rings[2] >= rings[3] and rings[3] >= 72, table.concat(rings, " "))
end)

test("v3 done page: with more to say than fits it scrolls, begins under the window's buttons, and keeps its buttons in view", function()
	local long = "Bartholomewx Strongarm"
	local w, r, W, s = page("done", "done", { dest = "Zul'Farrak, behind the Sunken Temple", driver = long, payto = "Bartholomewx", paid = 1234567, saved = 5400,
		flightCost = 8730, flightExact = 1, glow = { tier = 4, up = true } }, function(r, W)
		r.env.IsInGroup = function() return true end
		W.InGroupWith = function() return false end
		for i = 1, 5 do -- (the line of a rider who rides every day)
			W.db.rides[i] = { dest = "Undercity", driver = long, at = r.env.GetServerTime() - (5 - i) * 86400, saved = 600, price = 5000 }
		end
		W.RebuildTotals()
	end)
	eq(s.share:IsShown(), true, "in a group")
	ok(rect(s.share).bottom >= rect(s.done).top, "Share stands over Done")
	local frame = rect(s.frame)
	eq(s.column.scroll.max, 0, "without the stars all that a ride can say fits")
	-- so one more thing stands in for what does not (a language with longer words, a page that says more one day)
	local more = r.env.CreateFrame("Frame", nil, s.column.body)
	more:SetHeight(200)
	s.column:Add(more, { gap = 14 })
	W.UI.RefreshNow()
	w:advance(1)
	ok(s.column.scroll.max > 0, "more than fits: it scrolls")
	eq(s.hero.ring, 72, "with the smallest portal")
	ok(s.top >= W.UI.HEAD_ROW and rect(s.view).top < frame.top, "it scrolls under the buttons, not behind them")
	s.column.scroll:ScrollTo(s.column.scroll.max, true)
	w:advance(1)
	ok(rect(more).bottom >= rect(s.view).bottom - 0.5, "its last line can be reached")
	r.env.IsInGroup = function() return false end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.share:IsShown(), false)
	eq(s.shareStands, false, "the page took its room back")
	T.clean(w)
end)

test("v3 done page: no victory for a ride that was not paid, also when that is known a moment later", function()
	local w, _, W, s = page("done", "done", { paid = 5000 })
	eq(s.hero.look, "won")
	s.enter()
	ok(s.hero.token, "the light")
	W.ride.unpaid = true
	W.UI.RefreshNow()
	eq(s.hero.token, nil, "stops at once")
	eq(s.hero.look, "shut")
	eq(s.thanks:IsVisible(), false)
	eq(s.title.wuberText, "Ride ended")
	w:advance(3)
	T.clean(w)
end)

test("v3 done page: the next driver is picked in the click, before the page is drawn", function()
	local w, r, W, s = page("declined", "sorry", { reason = "busy" }, function(r, W)
		W.drivers["bea jones"] = { name = "Bea Jones", key = "bea jones", dest = "Undercity", price = 20000, state = "open", team = 3, service = "Bea's Rides", heard = r.env.GetTime() }
	end)
	eq(s.hero.look, "shut")
	eq(s.alt.price.wuberText, "2g")
	local order, picked, show = {}, W.UI.Picked, W.UI.Show
	W.UI.Picked = function(what, ...) order[#order + 1] = "picked " .. what return picked(what, ...) end
	W.UI.Show = function(what, key) order[#order + 1] = what .. " " .. tostring(key) return show(what, key) end
	r:clickOn(s.alt)
	w:advance(2)
	eq(order[1] .. ", " .. order[2], "picked request, confirm bea jones")
	W.UI.Picked, W.UI.Show = picked, show
	eq(W.UI.state.screen, "confirm")
	T.clean(w)
end)

test("v3 done page: words too long for one line break in the middle, or between their two halves", function()
	local w, _, W, s = page("done", "done", { paid = 5000, saved = 840 })
	eq(s.savedPill.words, "You saved about 14 min of flying · saved to your trips")
	eq(s.saved.wuberText, "You saved about 14 min of flying\nsaved to your trips")
	W.ride.saved = 0
	W.UI.RefreshNow()
	eq(s.saved.wuberText, "Saved to your trips")
	T.clean(w)
end)

test("v3 sorry page: two sentences get a line each, and come back whole when others follow", function()
	local w, _, W, s = page("declined", "sorry", {})
	W.Theme.FitWidth = function(_, words) return 10 * #words end -- (10 units to a letter, 324 to a line)
	local function lines(words)
		s.sub:SetText(words)
		s.sub.row:Fit(324)
		return s.sub.wuberText
	end
	eq(lines("Drivers sometimes step away. Try another one."), "Drivers sometimes step away.\nTry another one.")
	eq(lines("Try another one."), "Try another one.")
	s.sub:SetText("Nothing to pay. Pick another driver right here.")
	s.sub.row:Fit(324)
	s.sub.row:Fit(600)
	eq(s.sub.wuberText, "Nothing to pay. Pick another driver right here.", "a wider page has room for both in one line")
	T.clean(w)
end)
