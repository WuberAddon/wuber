-- Taxi ideas C (2.6.0): the driver's price sheet shows what open drivers ask now (lowest, middle, highest; nothing is
-- sent), and the usual summon time is the median of the last 20 timed summons (DR.SummonAvg; D field 21 as before).
-- Loaded by tests/run.lua with its helper table T (tests/taxi260/ is found by name).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "15000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[7] = tostring(o.price or 15000)
	f[9] = o.state or "open"
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(15)
	return w, r
end

test("taxi C price: PriceRange: open drivers only, lowest, middle and highest, and how many", function()
	local w, r = rider()
	local DL = r.W.DriverList
	eq(DL.PriceRange(), nil, "nobody heard: nil")
	beacon(w, "Aye One", { price = 19000 })
	local lo, mid, hi, n = DL.PriceRange()
	eq(lo, 19000) eq(mid, 19000) eq(hi, 19000) eq(n, 1, "one driver")
	beacon(w, "Bee Two", { price = 15000 })
	beacon(w, "Cee Three", { price = 17000 })
	beacon(w, "Busy Cheap", { price = 15000, state = "busy" })
	beacon(w, "Paused Dear", { price = 90000, state = "paused" })
	lo, mid, hi, n = DL.PriceRange()
	eq(lo, 15000, "lowest") eq(mid, 17000, "middle of three") eq(hi, 19000, "highest") eq(n, 3, "busy and paused drivers left out")
	beacon(w, "Dee Four", { price = 16050 })
	lo, mid, hi, n = DL.PriceRange()
	eq(mid, 16500, "four: the mean of the two middle prices (16050, 17000), to whole silver") eq(n, 4)
	T.clean(w)
end)

test("taxi C price: PriceRange leaves out this character's own crew; nothing is sent", function()
	local w, r = rider()
	beacon(w, "Aye One", { price = 15000 })
	beacon(w, "Bee Two", { price = 19000 })
	r.W.Drive = r.W.Drive or {}
	local real = r.W.Drive.IsCrewKey
	r.W.Drive.IsCrewKey = function(k) return k == "aye one" end
	local sends = 0
	local W = r.W
	local realCh, realTo = W.SendChannel, W.SendTo
	W.SendChannel = function(...) sends = sends + 1 return realCh(...) end
	W.SendTo = function(...) sends = sends + 1 return realTo(...) end
	local lo, mid, hi, n = r.W.DriverList.PriceRange()
	eq(lo, 19000, "the crew's own price is left out") eq(n, 1)
	eq(sends, 0, "nothing sent")
	W.SendChannel, W.SendTo = realCh, realTo
	r.W.Drive.IsCrewKey = real
	T.clean(w)
end)

test("taxi C price: the words: one driver, several, none", function()
	local w, r = rider()
	local D = r.W.Driver
	eq(D.MarketText(), nil, "none heard: no line")
	beacon(w, "Aye One", { price = 15000 })
	eq(D.MarketText(), "One open driver asks 1g 50s now")
	beacon(w, "Bee Two", { price = 17000 })
	beacon(w, "Cee Three", { price = 25000 })
	eq(D.MarketText(), "Open drivers now: lowest 1g 50s, middle 1g 70s, highest 2g 50s")
	T.clean(w)
end)

test("taxi C price: the Price and place sheet shows the line under My price, and a driver's price is not changed by it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	beacon(w, "Aye One", { price = 15000 })
	beacon(w, "Bee Two", { price = 17000 })
	beacon(w, "Cee Three", { price = 25000 })
	local priceBefore = d.W.Drive.char().price
	if d.W.UI.WindowWide then d.W.UI.WindowWide(false) end
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	ok(d.W.Driver.ShowSheet("sheet"), "the sheet opens")
	w:advance(1)
	local s = d.W.UI.drive and d.W.UI.drive.screens and d.W.UI.drive.screens.sheet
	eq(s and s.market and s.market:GetText(), "No other open drivers in Undercity. Across all places: lowest 1g 50s, middle 1g 70s, highest 2g 50s", "the market line's words")
	ok(#d:findText("No other open drivers in Undercity. Across all places: lowest 1g 50s, middle 1g 70s, highest 2g 50s", nil, true) > 0, "the line shows: " .. T.list(d:visibleTexts()):sub(1, 500))
	eq(d.W.Drive.char().price, priceBefore, "the driver's own price is untouched")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
