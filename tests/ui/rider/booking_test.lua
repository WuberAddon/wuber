-- Tests of UI.Rider.Booking. Loaded by tests/run.lua with its helper table T.
-- The dial's score (sign, clamping, three knob fixtures), hidden with no data, "about" for
-- estimates, the knob moved along the arc without scale; the route header's names, truncation
-- at 324 px, the unknown origin, the zone-only fallback and ZONE_CHANGED.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function near(a, b, eps) return math.abs(a - b) <= (eps or 0.01) end

-- (3.0.0) a side's time and its price are two labels now: read together, "9 min · costing 23s"
local function said(time, cost) return cost:IsShown() and time.wuberText .. " · " .. cost.wuberText or time.wuberText end
-- (3.0.0) the whole price is written in the fare's colour (it was only its number, by a colour code)
local function inFare(W, fs)
	local r, g, b = W.Theme.RGB("fare")
	local x, y, z = fs:GetTextColor()
	return math.abs(r - x) + math.abs(g - y) + math.abs(b - z) < 0.01
end
-- (3.0.0) a part of the page measures its words itself: more than one line of them
local function wraps(fs) return fs.wuberMeasure.height > fs.wuberPx * 2 end

-- (the words wrap as in the game)
local function inRealWords(fn) return function() dofile(T.dir .. "/v3_riderparts/realwords.lua")(T, fn) end end

test("ui.rider.booking: contract (registered, deps, header, public names)", function()
	local W, w, r, Mod = T.contract("UI.Rider.Booking", "tests/ui/rider/booking_test.lua", {
		["Mod.Dial"] = "function", ["Mod.RouteHeader"] = "function", ["Mod.Score"] = "function",
		["Mod.DialInfo"] = "function", ["Mod.Verdict"] = "function", ["Mod.RouteFrom"] = "function", ["Mod.Via"] = "function",
	})
	ok(Mod, "W.Mod(\"UI.Rider.Booking\")")
	T.clean(w)
end)

test("ui.rider.booking: dial score (sign, clamping, three fixtures) and its words", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local Mod = r.W.Mod("UI.Rider.Booking")
	-- 10 min saved at 10g/h = 1g 66s 67c of time; fare 50s, flight 23s: summon wins
	local p, b = Mod.Score({ timeSaved = 600, fare = 5000, flightCost = 2300, rate = 100000 })
	ok(b > 0 and p > 0.95 and p <= 1, "summon wins: " .. p)
	ok(near(b, 600 / 3600 * 100000 - 2700, 0.5), "benefit maths: " .. b)
	-- no time saved, 27s dearer: flying wins
	p, b = Mod.Score({ timeSaved = 0, fare = 5000, flightCost = 2300, rate = 100000 })
	ok(b < 0 and near(p, 0.5 + 0.5 * math.tanh(-2700 / 5000), 0.001), "fly wins: " .. p)
	-- even
	p, b = Mod.Score({ timeSaved = 0, fare = 2300, flightCost = 2300 })
	eq(p, 0.5, "even: the middle")
	-- clamped
	p = Mod.Score({ timeSaved = 1e9, fare = 0, flightCost = 0 })
	ok(p <= 1 and p > 0.999, "clamped high")
	p = Mod.Score({ timeSaved = 0, fare = 1e9, flightCost = 0 })
	ok(p >= 0 and p < 0.001, "clamped low")
	eq(Mod.Score(nil), nil, "no info, no score")
	eq(Mod.Verdict({ timeSaved = 420 }, 9000), "Summon wins by 7 min", "verdict: summon")
	eq(Mod.Verdict({ timeSaved = 420, flyAbout = true }, 9000), "Summon wins by about 7 min", "verdict: about")
	eq(Mod.Verdict({ timeSaved = 420, fare = 5000, flightCost = 2300 }, -9000), "Flying is 27s cheaper, 7 min slower", "verdict: fly")
	eq(Mod.Verdict({ timeSaved = 0 }, 200), "About the same", "verdict: even")
	T.clean(w)
end)

test("ui.rider.booking: the dial hides with no data, says about for estimates, moves its knob without scale", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local Mod = W.Mod("UI.Rider.Booking")
	local d = { dest = "Undercity", price = 5000, queue = 0 }
	W.TravelSaved = function() return nil end
	W.FlightCost = function() return nil end
	eq(Mod.DialInfo(d, 5000), nil, "nothing known about flying: no dial")
	W.TravelSaved = function() return 540 end
	W.FlightCost = function() return 2300, 1 end
	local info = Mod.DialInfo(d, 5000)
	ok(info and info.flyAbout, "the speed model is an estimate")
	eq(info.wait, W.SUMMON_SECS, "an empty queue: a ready driver, W.SUMMON_SECS")
	local dial = Mod.Dial(r.env.UIParent, 324, 88)
	dial:SetPoint("CENTER", r.env.UIParent, "CENTER")
	dial:Set(info)
	ok(H.visible(dial), "shown")
	eq(said(dial.flyText, dial.flyCost), "9 min · costing 23s", "fly label")
	ok(inFare(W, dial.flyCost) and inFare(W, dial.sumCost), "the prices in the fare's colour")
	eq(said(dial.summonText, dial.sumCost), "30 sec · costing 50s", "summon label: no room for the net")
	ok(not H.truncation(dial.summonText), "not cut")
	eq(dial.verdict.wuberText, "Summon wins by about 9 min", "verdict")
	-- the knob sits on the scale where p says (a page that keeps a low height for the card shows no scale)
	ok(not H.visible(dial.scale), "88 high: the short form")
	dial:Fit(324)
	ok(H.visible(dial.scale) and H.visible(dial.knob), "as tall as it likes: the scale")
	eq(said(dial.summonText, dial.sumCost), "30 sec · costing 50s (net 27s)", "and the net")
	local p = Mod.Score(info)
	local kr, sr = H.rect(dial.knob), H.rect(dial.scale)
	ok(near(kr.l - sr.l, p * (sr.w - kr.w), 0.6), "knob x on the scale")
	-- measured flight: no "about"
	W.TravelSaved = function() return 540, "same continent", true end
	W.FlightTime = function() return 480, "own" end
	info = Mod.DialInfo(d, 5000)
	eq(info.flyAbout, false, "own time: no about")
	-- a busy driver: the wait isn't shown
	info = Mod.DialInfo({ dest = "Undercity", price = 5000, queue = 3 }, 5000)
	dial:Set(info)
	eq(said(dial.summonText, dial.sumCost), "50s (net 27s)", "no wait we can't back")
	ok(not H.truncation(dial.summonText), "the net fits without the wait")
	w:advance(1)
	for _, f in ipairs({ dial, dial.knob }) do
		local sc = H.state[f].scale
		ok(sc == nil or sc == 1, "no scale on the dial")
	end
	dial:Set(nil)
	ok(not dial:IsShown(), "hidden again")
	-- the unfolded size keeps every text inside
	dial:SetSize(324, 120)
	dial:Set(Mod.DialInfo(d, 5000))
	for _, fs in ipairs({ dial.flyHead, dial.flyText, dial.sumHead, dial.summonText, dial.verdict }) do
		local fr = H.rect(fs)
		local rr = H.rect(dial)
		ok(fr.b >= rr.b - 0.5 and fr.b + fr.h <= rr.b + rr.h + 0.5, "inside the wide dial: " .. tostring(fs.wuberText))
	end
	eq(said(dial.summonText, dial.sumCost), "30 sec · costing 50s (net 27s)", "wide: the net where it has room")
	ok(not H.truncation(dial.sumCost), "nor the price")
	-- (2.3.2) where it would need a line more, "(net 27s)" steps aside
	dial:Fit(200)
	eq(dial.sumCost.wuberText, "costing 50s", "narrow: no (net) on the summon side")
	dial:SetSize(324, 120)
	ok(not H.truncation(dial.summonText), "not cut")
	dial:Set(Mod.DialInfo({ dest = "Undercity", price = 5000, queue = 3 }, 5000))
	ok(not H.truncation(dial.summonText), "wide, no wait: not cut (" .. tostring(dial.summonText.wuberText) .. ")")
	T.clean(w)
end)

test("ui.rider.booking: route header (names, truncation, unknown origin, zone fallback, ZONE_CHANGED)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local Mod = W.Mod("UI.Rider.Booking")
	local h = Mod.RouteHeader(r.env.UIParent, 324)
	h:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 10, -10)
	h:Set("Brill", "Undercity")
	eq(h.from.wuberText, "Brill", "from")
	eq(h.to.wuberText, "Undercity", "to")
	ok(H.rect(h).w <= 324, "fits")
	h:Set("The Stranglethorn Vale Rebel Camp Of The Long Name", "Undercity", "zeppelin")
	eq(h.from.wuberText, "The Stranglethorn Vale Rebel Camp Of The Long Name", "the origin wraps whole, never cut (2.4 fix round 3)")
	eq(h.to.wuberText, "Undercity", "the destination stays whole")
	ok(H.rect(h).w <= 324.5, "still 324 at most: " .. H.rect(h).w)
	ok(h.via:IsShown() and h.via.label.wuberText == "zeppelin", "the zeppelin tag")
	-- origin from where the rider stands
	W.DestHere = function() return "Brill", { name = "Brill", kind = "town" } end
	eq(Mod.RouteFrom(), "Brill", "the subzone place")
	W.DestHere = function() return "Tirisfal Glades", nil end
	W.ZoneHere = function() return "Tirisfal Glades" end
	eq(Mod.RouteFrom(), "Tirisfal Glades", "zone only")
	W.ZoneHere = function() return "Unknown" end
	eq(Mod.RouteFrom(), "Here", "unknown: Here")
	h:Update("Undercity")
	eq(h.from.wuberText, "Here", "Here -> Undercity")
	W.DestHere = function() return "Brill", { name = "Brill", kind = "town" } end
	r:fire("ZONE_CHANGED")
	w:advance(0.1)
	eq(h.from.wuberText, "Brill", "follows ZONE_CHANGED")
	T.clean(w)
end)

test("ui.rider.booking: round 9 S18 - W.MoneyIcons: the game's coin icons for money next to times", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
	local GI = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
	local CI = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
	eq(W.MoneyIcons(2300), "23" .. SILVER_ICON, "23 silver: a coin, never '23s'")
	eq(W.MoneyIcons(12345), "1" .. GI .. " 23" .. SILVER_ICON .. " 45" .. CI, "gold, silver, copper")
	eq(W.MoneyIcons(0), "0" .. GI, "nothing: 0 gold")
	eq(W.Money(2300), "23s", "W.Money keeps the game's normal s")
	T.clean(w)
end)

test("ui.rider.booking 2.3.2 C8: the route header tooltip has a title, one text and the default anchor", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local Mod = r.W.Mod("UI.Rider.Booking")
	local h = Mod.RouteHeader(r.env.UIParent, 324)
	h:Set("Orgrimmar", "Undercity", nil)
	local tip = h.wuberTip
	ok(tip, "has a tooltip")
	eq(tip.title, "Your trip", "title")
	eq(tip.anchor, nil, "anchor is not a function")
	eq(type(tip.text), "function", "text")
	ok(tip.text():find("Orgrimmar to Undercity", 1, true), "route in the text: " .. tostring(tip.text()))
	ok(tip.text():find("summons you", 1, true), "plain wording")
	h:Set("Orgrimmar", "Undercity", "zeppelin")
	ok(tip.text():find("zeppelin", 1, true), "via in the text: " .. tostring(tip.text()))
	T.clean(w)
end)

test("ui.rider.booking: a long verdict (Flying is 49s 50c cheaper, about 3 min slower) is plain money and wraps to two full lines", inRealWords(function()
	local w = T.newWorld()
	local r = T.rider(w)
	local Mod = r.W.Mod("UI.Rider.Booking")
	local info = { timeSaved = 180, fare = 9000, flightCost = 4050, flyAbout = true, flySecs = 600, wait = 120, rate = 1, line = "about 1 min back" }
	local text = Mod.Verdict(info, -9000)
	eq(text, "Flying is 49s 50c cheaper, about 3 min slower", "two amounts read as one money, no coin icons")
	for _, size in ipairs({ { 324, 88 }, { 324, 96 }, { 324, 62 } }) do
		local tag = size[1] .. "x" .. size[2]
		local dial = Mod.Dial(r.env.UIParent, size[1], size[2])
		dial:SetPoint("CENTER", r.env.UIParent, "CENTER")
		dial:SetSize(size[1], size[2])
		dial:Set(info)
		eq(dial.verdict.wuberText, text, "verdict at " .. tag)
		ok(not H.truncation(dial.verdict), "verdict not cut at " .. tag)
		ok(wraps(dial.verdict), "wraps rather than shrinks at " .. tag)
		ok(dial.verdict.wuberPx >= 11, "not shrunk below 11 at " .. tag)
		ok((dial.extra > 0 or size[2] <= 88) and near(dial:GetHeight(), size[2] + dial.extra, 0.01), "the dial is as tall as its words need (the full form grew for the second line) at " .. tag)
		local dr, vr, lr = H.rect(dial), H.rect(dial.verdict), H.rect(dial.line)
		ok(vr.b >= dr.b - 0.5 and (not dial.line:IsShown() or lr.b >= dr.b - 0.5), "verdict and line inside the dial at " .. tag .. ": " .. vr.b .. " / " .. lr.b .. " vs " .. dr.b .. " (verdict h " .. vr.h .. ")")
		-- (the fake game draws a label one line tall: work out where two lines of verdict end)
		local _, _, _, _, top = dial.verdict:GetPoint(1)
		ok(-top + dial.verdict.wuberMeasure.height <= dial:GetHeight() + 0.5, "two verdict lines fit the dial at " .. tag .. ": " .. -top .. " + " .. dial.verdict.wuberMeasure.height .. " vs " .. dial:GetHeight())
		-- (3.0.0) the short card says it once: "Flying is ... cheaper, ... slower"; the full form and the tooltip keep the other side of it
		eq(dial.line:IsShown(), size[2] > 88, "the small line only repeats the verdict: on the full form alone, at " .. tag)
		if dial.line:IsShown() then
			local _, _, _, _, under = dial.line:GetPoint(1)
			ok(-under >= -top + dial.verdict.wuberMeasure.height - 0.5, "the small line starts under both verdict lines at " .. tag)
			ok(-under + dial.line.wuberMeasure.height <= dial:GetHeight() + 0.5, "two verdict lines and the small line fit the dial at " .. tag .. ": " .. -under .. " + " .. dial.line.wuberMeasure.height .. " vs " .. dial:GetHeight())
		end
	end
	T.clean(w)
end))

test("ui.rider.booking 2.8.2: a long German dial head (Auf eigene Faust) on a narrow dial shrinks or wraps whole, never cut", inRealWords(function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local Mod = W.Mod("UI.Rider.Booking")
	local Th = W.Theme
	W.TravelSaved = function() return 540 end
	W.FlightCost = function() return 2300, 1 end
	for _, size in ipairs({ { 324, 96 }, { 240, 96 }, { 240, 88 } }) do
		local tag = size[1] .. "x" .. size[2]
		local dial = Mod.Dial(r.env.UIParent, size[1], size[2])
		dial:SetPoint("CENTER", r.env.UIParent, "CENTER")
		local info = Mod.DialInfo({ dest = "Undercity", price = 5000, queue = 0 }, 5000)
		info.flyHead = "Auf eigene Faust"
		dial:Set(info)
		dial.sumHead:SetText("Beschwören")
		dial:SetSize(size[1], size[2])
		for _, fs in ipairs({ dial.flyHead, dial.sumHead }) do
			local need = Th.MeasureText(fs.wuberText, fs.wuberPx, fs.wuberWeight)
			ok(wraps(fs) or need <= fs:GetWidth() + 0.5, tag .. ": '" .. fs.wuberText .. "' fits its " .. fs:GetWidth() .. " (needs " .. need .. ") or wraps")
		end
		local dr = H.rect(dial)
		for _, fs in ipairs({ dial.flyHead, dial.flyText, dial.sumHead, dial.summonText, dial.verdict }) do
			local fr = H.rect(fs)
			ok(fr.b >= dr.b - 0.5 and fr.b + fr.h <= dr.b + dr.h + 0.5, tag .. ": inside the dial: " .. tostring(fs.wuberText))
		end
	end
	T.clean(w)
end))

test("ui.rider.booking 2.8.2: a destination that wraps onto two lines makes the route pill as tall as its lines", inRealWords(function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local B = r.W.Mod("UI.Rider.Booking")
	local Th = r.W.Theme
	local h = B.RouteHeader(r.env.UIParent, 324)
	h:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	h:SetMaxWidth(204)
	h:Set("Orgrimmar", "Bloodhoof Village")
	w:advance(0.1)
	ok(wraps(h.to), "the narrow pill wraps 'Feathermoon Stronghold' (px " .. tostring(h.to.wuberPx) .. ", width " .. tostring(h.to:GetWidth()) .. ")")
	local toH = Th.TextHeight(h.to)
	local rr, tr = H.rect(h), H.rect(h.to)
	local mid = tr.b + tr.h / 2
	ok(mid - toH / 2 >= rr.b + 2 - 0.01 and mid + toH / 2 <= rr.b + rr.h - 2 + 0.01, string.format("both lines (%.1f tall) inside the pill (%.1f tall) with 2 px to spare", toH, rr.h))
	T.clean(w)
end))
