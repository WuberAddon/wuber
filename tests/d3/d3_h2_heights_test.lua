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
	local before = dial.extra
	local one = dial:Fit(324)
	dial:SetSize(324, 88)
	r.W.Mod("UI.Rider.Booking").Verdict = function() return "This is a long verdict that cannot possibly fit on one line of the dial, so it must go on a second line" end
	dial:Set(info)
	ok(dial.verdict.wuberMeasure.height > dial.verdict.wuberPx * 2, "control: the verdict wrapped")
	local px = dial.verdict.wuberPx
	-- (3.0.0) the short form keeps its even air and grows by the whole line; both lines and the small one stand inside it
	ok(dial.extra - before >= Th.DrawnSize(px), "the dial grew: " .. tostring(before) .. " -> " .. tostring(dial.extra))
	local _, _, _, _, top = dial.verdict:GetPoint(1)
	local _, _, _, _, under = dial.line:GetPoint(1)
	ok(dial.line:IsShown() and -under >= -top + dial.verdict.wuberMeasure.height - 0.5, "the small line starts under both lines")
	ok(-under + dial.line.wuberMeasure.height <= dial:GetHeight() + 0.5, "and its height holds them all: " .. dial:GetHeight())
	ok(dial:Fit(324) - one >= Th.DrawnSize(px) + Th.Spacing(px), "as tall as it likes, it grows by a whole line: " .. dial:GetHeight() .. " from " .. one)
	T.clean(w)
end))

test("d3 h2: the Tips card grows by one line of text for each extra line (1, 2 and 3+ lines)", function()
	local words = "Wuber only says what to type and the trade needs your own steps. "
	local first
	for rep = 1, 4 do
		local w, r = world()
		local Th, TM = r.W.Theme, r.W.Mod("UI.Tips")
		local tip = { id = "h2", icon = "star", text = string.rep(words, rep * 2) }
		r.W.Mod("UI.TipTexts").list = { tip }
		TM.Kept.tip, TM.Kept.place, TM.Kept.of = tip, 1, 1
		local wide, ht = TM.Layout()
		local c = TM.Card()
		local n = Th.ParaLines(c.line:GetText(), "body", "medium", c.line:GetWidth())
		first = first or { n = n, h = ht, wide = wide }
		eq(wide, first.wide, "the same width")
		ok(rep == 1 or n > first.n, "control: more lines")
		ok(math.abs(ht - first.h - (n - first.n) * (Th.DrawnSize("body") + Th.Spacing("body"))) < 1.01, "each extra line adds a line of body plus its spacing (" .. n .. " lines): " .. ht)
		T.clean(w)
	end
end)

test("d3 h2: done: the headline starts clear of the portal over it, and its row holds its lines", function()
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
	local ring, t = H.rect(s.hero.portal or s.hero), H.rect(s.title.row)
	local gap = (ring.b - (t.b + t.h)) / H.effScale(s.title)
	ok(gap >= 4, "the words start " .. gap .. " under the portal")
	local need = s.title:GetNumLines() * Th.DrawnSize("display")
	ok(s.title.row:GetHeight() >= need, "its lines fit the row: " .. s.title.row:GetHeight() .. " vs " .. need)
	T.clean(w)
end)
