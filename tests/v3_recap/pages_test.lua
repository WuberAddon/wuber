-- Version 3, UI.Rider.Wrapped and UI.Weekly as pages: one large number, a portal that stands still, whose x is on the screen, what the
-- second click of a double click does, and a week that fits on its card. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function at(y, m, d, h) return os.time({ year = y, month = m, day = d, hour = h or 12, min = 0, sec = 0 }) end
local PLACES = { "Ratchet", "Undercity", "Gadgetzan" }

-- the Trips tab open for a rider and driver with an October behind them (the clock stands on 17 November 2026). o: wide
local function october(o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.db.coach = true
	r.wide = o.wide
	W.db.fold = { v = 1, pages = {}, narrow = not o.wide }
	W.db.rides, W.db.milestones, W.db.wrapped = {}, {}, nil
	for i = 1, 14 do
		W.db.rides[i] = { at = at(2026, 10, i), dest = PLACES[i % 3 + 1], driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600 }
	end
	W.db.drive = W.db.drive or {}
	W.db.drive.log = { rides = { at(2026, 10, 5, 20) .. ",5000,Kim Lee,Ratchet,t,5000" } }
	W.RebuildTotals()
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(1)
	return w, r, W, W.Mod("UI.Rider.Wrapped")
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function words(fs) return fs:IsVisible() and (fs.wuberText or fs:GetText()) or nil end

test("v3 recap page: every slide has one large number and Wuber's name; the portal stands still until the last", function()
	local w, _, W, Mod = october()
	ok(Mod.Open(2026, 10))
	w:advance(1)
	local st = Mod.Story()
	local top, ring
	for i, e in ipairs(st.slides) do
		eq(st.index, i)
		eq(words(st.slide.big), e.hero, "slide " .. i)
		eq(words(st.slide.unit), e.unit, "slide " .. i .. ": what it counts")
		local shown = 0
		for _, fs in ipairs(st.slide.number.sizes) do if fs:IsVisible() then shown = shown + 1 end end
		eq(shown, 1, "one of its two sizes")
		ok(st.brand.crest:IsVisible() and st.brand.word:IsVisible(), "Wuber's crest and name")
		eq(words(st.brand.site), "wuber.io")
		if not e.summary then
			eq(st.slide.emblem:GetTop(), top or st.slide.emblem:GetTop(), "slide " .. i .. ": the portal's place")
			eq(st.slide.emblem:GetWidth(), ring or st.slide.emblem:GetWidth(), "slide " .. i .. ": its size")
			top, ring = st.slide.emblem:GetTop(), st.slide.emblem:GetWidth()
		end
		for _, row in ipairs(st.slide.rows) do
			if row:IsVisible() then ok(row:GetBottom() >= st.share:GetTop() or not e.summary and row:GetBottom() >= st:GetBottom(), "slide " .. i .. ": over the button's place") end
		end
		Mod.Next()
		w:advance(1)
	end
	ok(ring >= 160, "a portal that fills the page: " .. ring)
	done(w)
end)

test("v3 recap page: another tab with the story open: the window has its own x again, and the clock waits", function()
	local w, _, W, Mod = october()
	Mod.Open(2026, 10)
	w:advance(1)
	local x, st = W.UI.state.close, Mod.Story()
	ok(not x:IsVisible() and st.close:IsVisible(), "the story's x alone")
	W.UI.SelectTab("Ride")
	w:advance(20)
	eq(Mod.Shown(), false, "not on the screen")
	ok(x:IsVisible(), "the window can be closed from the other tab")
	eq(st.index, 1, "nobody saw a slide, so none went by")
	W.UI.SelectTab("Trips")
	w:advance(1)
	ok(Mod.Shown() and st.close:IsVisible() and not x:IsVisible(), "back again: one x")
	Mod.Close()
	w:advance(1)
	ok(x:IsVisible())
	done(w)
end)

test("v3 recap page: the second click of a double click on the row does not turn the first slide away", function()
	local w, r, W, Mod = october()
	Mod.Open(2026, 10)
	local st = Mod.Story()
	w:advance(0.1)
	r:clickOn(st.right)
	eq(st.index, 1, "a tenth of a second after it came")
	w:advance(0.6)
	r:clickOn(st.right)
	eq(st.index, 2, "then a tap is a tap")
	r:clickOn(st.left)
	eq(st.index, 1)
	done(w)
end)

test("v3 recap page: wide: the list shows the slides, its row brings one, and the header's buttons stay free", function()
	local w, r, W, Mod = october({ wide = true })
	Mod.Open(2026, 10)
	w:advance(1)
	local st, list = Mod.Story(), Mod.Summary()
	ok(list and list:IsVisible(), "the list")
	for i, e in ipairs(st.slides) do
		eq(words(list.rows[i].title), e.big, "row " .. i)
		eq(words(list.rows[i].sub), e.kicker)
		eq(list.rows[i].cardKind, i == 1 and "picked" or "plain")
	end
	r:clickOn(list.rows[4])
	w:advance(1)
	eq(st.index, 4)
	eq(list.rows[4].cardKind, "picked")
	ok(list.close:IsVisible() and not st.close:IsVisible(), "one x")
	local fold = W.UI.state.phone.fold
	eq(r:frameAt((fold:GetLeft() + fold:GetRight()) / 2, (fold:GetTop() + fold:GetBottom()) / 2), fold, "nothing lies over the button that folds the window")
	r:clickOn(fold)
	w:advance(1.5)
	ok(Mod.Shown() and not list:IsVisible() and st.close:IsVisible(), "narrow: the slide alone, with its x")
	eq(st.index, 4, "still the same slide")
	done(w)
end)

test("v3 recap page: shared once, offered again after a minute", function()
	local w, _, W, Mod = october()
	W.InGroup = function() return true end
	Mod.Open(2026, 10)
	local st = Mod.Story()
	for _ = 2, #st.slides do Mod.Next() end
	w:advance(1)
	ok(st.share:IsVisible(), "Share")
	W.UI.Share.Shared(st.share, st.shareLine)
	w:advance(1)
	ok(not st.share:IsVisible(), "shared: gone")
	Mod.Prev()
	Mod.Next()
	w:advance(1)
	ok(not st.share:IsVisible(), "not twice within a minute")
	w:advance(61)
	Mod.Prev()
	Mod.Next()
	w:advance(1)
	ok(st.share:IsVisible(), "a minute later")
	done(w)
end)

local BOTH = { week = { rides = 12, saved = 5400, about = true, topDriver = "Mia", medals = { "5 Rides", "Explorer", "Weekend Warrior" }, summons = 23,
	riders = 17, gold = 247500, from = at(2026, 11, 9, 0), to = at(2026, 11, 16, 0) }, rank = { label = "Cabbie", n = 41, nextAt = 50, nextLabel = "Black Cab", gained = 9 } }
local function alone()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.db.weeklyRecap = false
	return w, r, r.W, r.W.Mod("UI.Weekly")
end

test("v3 recap week: a rider's and a driver's full week fits on the card without a scroll", function()
	local w, _, W, Mod = alone()
	ok(Mod.Show("last", BOTH, true))
	w:advance(1)
	local c = Mod.Card()
	eq(c.column.scroll.max, 0, "nothing below the edge, at the game's largest scale")
	ok(c:GetBottom() >= 0 and c:GetTop() <= 768, "whole on the screen")
	eq(words(c.heading), "Your week on Wuber")
	eq(words(c.top.value), "23")
	eq(words(c.top.label), "Summons done")
	eq(words(c.brand.site), "wuber.io")
	local shown = 0
	for _, m in ipairs(c.medals) do if m:IsVisible() then shown = shown + 1 end end
	eq(shown, 3, "three medals")
	Mod.Hide()
	-- more medals than stand side by side
	BOTH.week.medals[4], BOTH.week.medals[5] = "Loyal", "Night Owl"
	ok(Mod.Show("last", BOTH, true))
	w:advance(1)
	eq(words(c.medals[4].name), "+2 more")
	BOTH.week.medals[4], BOTH.week.medals[5] = nil, nil
	done(w)
end)

test("v3 recap week: a double click on See my week does not close the week it opened", function()
	local w, r, W, Mod = alone()
	ok(Mod.Show("last", BOTH))
	w:advance(1)
	local c = Mod.Card()
	eq(words(c.top.value), nil, "the number waits")
	c.got:GetScript("OnClick")(c.got, "LeftButton")
	c.got:GetScript("OnClick")(c.got, "LeftButton")
	w:advance(1)
	ok(Mod.Shown() and c.expanded, "opened, and still there")
	r:clickOn(c.got)
	w:advance(1)
	eq(Mod.Shown(), false, "Got it")
	done(w)
end)

test("v3 recap week: the pop-up waits while there is no room beside the window; the player's own click brings the card over it", function()
	local w, r, W, Mod = alone()
	W.UI.Toggle(true)
	w:advance(1)
	local win = W.UI.state.win
	r.env.UIParent:SetSize(760, 768)
	win:ClearAllPoints()
	win:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	eq(Mod.Show("last", BOTH), false, "no room")
	eq(Mod.Shown(), false)
	ok(Mod.Show("this", BOTH), "asked for")
	w:advance(1)
	ok(Mod.Card():IsVisible())
	done(w)
end)
