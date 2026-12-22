-- Design round 3, group H2: heights that follow the text. The Fly or summon dial grows by one line of its verdict's own
-- size and spacing, the Tips card and the coach bubble by one line of "sub" per extra line, and the Done headline
-- keeps clear of the pulse ring round the tick badge (shot done_paid).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	return w, r
end

-- (the words wrap as in the game)
local function inRealWords(fn) return function() dofile(T.dir .. "/v3_riderparts/realwords.lua")(T, fn) end end

test("d3 h2: the dial's second verdict line adds the drawn size plus the line spacing", inRealWords(function()
	local w, r = world()
	local Th = r.W.Theme
	local dial = r.W.Mod("UI.Rider.Booking").Dial(r.env.UIParent, 324, 88)
	dial:SetPoint("CENTER", r.env.UIParent, "CENTER")
	local info = { fare = 5000, wait = 30, waitKnown = true, flySecs = 600, timeSaved = 570, line = "Net 27s vs flying" }
	dial:Set(info)
	eq(dial.extra, 0, "control: one line fits the height the page keeps")
	local one = dial:Fit(324)
	dial:SetSize(324, 88)
	r.W.Mod("UI.Rider.Booking").Verdict = function() return "This is a long verdict that cannot possibly fit on one line of the dial, so it must go on a second line" end
	dial:Set(info)
	ok(dial.verdict.wuberMeasure.height > dial.verdict.wuberPx * 2, "control: the verdict wrapped")
	local px = dial.verdict.wuberPx
	-- (3.0.0) the short form gives up some air first, so it grows by less than the line; both lines and the small one stand inside it
	ok(dial.extra > 0, "the dial grew: " .. tostring(dial.extra))
	local _, _, _, _, top = dial.verdict:GetPoint(1)
	local _, _, _, _, under = dial.line:GetPoint(1)
	ok(dial.line:IsShown() and -under >= -top + dial.verdict.wuberMeasure.height - 0.5, "the small line starts under both lines")
	ok(-under + dial.line.wuberMeasure.height <= dial:GetHeight() + 0.5, "and its height holds them all: " .. dial:GetHeight())
	ok(dial:Fit(324) - one >= Th.DrawnSize(px) + Th.Spacing(px), "as tall as it likes, it grows by a whole line: " .. dial:GetHeight() .. " from " .. one)
	T.clean(w)
end))

test("d3 h2: the Tips card grows by one line of text for each extra line (1, 2 and 3+ lines)", function()
	local w, r = world()
	local Th = r.W.Theme
	local TM = r.W.Mod("UI.Tips")
	local c = TM.Card()
	local words = "Wuber only says what to type and the trade needs your own steps. "
	local first
	for rep = 1, 4 do
		c.text:SetText(string.rep(words, rep * 2))
		local _, ht = TM.Layout(c)
		local n = Th.ParaLines(c.text:GetText(), "sub", "regular", r.W.Mod("UI.Kit").WIN_W - 32)
		first = first or { n = n, h = ht }
		eq(ht - first.h, (n - first.n) * (Th.DrawnSize("sub") + Th.Spacing("sub")), "each extra line adds a line of sub plus its spacing (" .. n .. " lines)")
	end
	T.clean(w)
end)

test("d3 h2: done: the headline starts clear of the pulse ring round the badge, and its row holds two lines", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local ride = { id = "d3h2", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "done",
		at = r.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides", paid = 6000 }
	r.W.ride = ride
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show("done")
	w:advance(3)
	local s = r.W.UI.state.screens.done
	local Th = r.W.Theme
	local b, t = H.rect(s.badge), H.rect(s.title)
	-- (2.6.5) in the window's own units (the ring is measured in them): this short screen draws the phone at about 0.91
	local gap = (t.l - (b.l + b.w)) / H.effScale(s.title)
	ok(gap >= (70 - 32) / 2 + 4, "the words start " .. gap .. " from the badge: the ring reaches 19 past it")
	local need = 2 * Th.DrawnSize("heading") + Th.Spacing("heading")
	ok(s.title:GetNumLines() < 2 or s.top:GetHeight() >= need, "two lines fit the row: " .. s.top:GetHeight() .. " vs " .. need)
	T.clean(w)
end)
