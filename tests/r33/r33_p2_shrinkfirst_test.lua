-- Round 33 group p2: shrink first, wrap only when the text would still be cut (HUNT-118, HUNT-100, HUNT-98 follow-up).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function find(f, text)
	for _, rg in ipairs({ f:GetRegions() }) do
		if rg.GetText and rg:GetText() == text then return rg end
	end
	for _, ch in ipairs({ f:GetChildren() }) do
		local got = find(ch, text)
		if got then return got end
	end
end

local function visibleText(r, text)
	for _, t in ipairs(r:visibleTexts()) do
		if t == text then return true end
	end
	return false
end

test("r33 p2: folded Confirm: the grey line under a long place is whole, and what is about the driver stays", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Thunder Bluff", price = 5000, state = "open",
		team = 1, service = "Mia's Rides", heard = r.env.GetTime() }
	W.UI.Show("confirm", "mia runner")
	w:advance(2)
	-- (3.0.0) the place is in the title and the line stands in the page's column, as tall as its words
	local s = W.UI.state.screens.confirm
	ok(s.title:GetText():find("Thunder Bluff", 1, true) and s.sub:GetText():find("Bring 2 clickers", 1, true), "the place and the grey line are there")
	for _, fs in ipairs({ s.title, s.sub }) do ok(fs:IsTruncated() ~= true, "whole: " .. fs:GetText()) end
	local tip = s.card.wuberTip.text
	tip = type(tip) == "function" and tip(s.card) or tip or ""
	ok(#r:findText("Bring clickers", false, true) > 0 or tip:find("Bring clickers", 1, true), "who clicks is said, on the page or in the driver's tooltip: "
		.. table.concat(r:visibleTexts(), "; "))
	T.clean(w)
end)

test("r33 p2: the dial at the folded width keeps (net 27s) on the summon side", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local Mod = W.Mod("UI.Rider.Booking")
	local d = { dest = "Undercity", price = 5000, queue = 3 }
	W.TravelSaved = function() return 540 end
	W.FlightCost = function() return 2300, 1 end
	local dial = Mod.Dial(r.env.UIParent, 324, 88)
	dial:SetPoint("CENTER", r.env.UIParent, "CENTER")
	dial:Set(Mod.DialInfo(d, 5000))
	-- (design 1) the amounts are gold inside the sentence: the words are the same with the colour codes taken off
	local plain = dial.summonText.wuberText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	ok(plain:find("(net 27s)", 1, true), "the net stays: " .. tostring(dial.summonText.wuberText))
	ok(not dial.summonText.wuberWrapped, "one line")
	ok(dial.summonText:IsTruncated() ~= true, "summon side not truncated")
	ok(not dial.flyText.wuberWrapped, "the fly side shrinks to one line: " .. tostring(dial.flyText.wuberText) .. " at " .. tostring(dial.flyText.wuberPx))
	ok(dial.flyText:IsTruncated() ~= true, "fly side not truncated")
	eq(dial:GetHeight(), 88, "the dial keeps its given height")
	T.clean(w)
end)

test("r33 p2: Home's own row with an ordinary place and price says both whole, and is as tall as its words", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = { ["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" } }
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.Bounty = { Mine = function() return nil end, Demand = function() return {} end }
	W.db.rides = {}
	W.DriverBeacon = function() return { dest = "Orgrimmar", destShown = "Orgrimmar", price = 5000, state = "open",
		service = "A", team = 1, seats = 0, queue = 0 } end
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(1.5)
	local chip = W.UI.state.screens.home.parts.own -- (3.0.0: a row: a title, and the place, the price and how open you are under it)
	ok(H.visible(chip), "the row is up")
	eq(chip.sub:GetText(), "Orgrimmar · 50s · open", "the place, the price and the state")
	for _, words in ipairs({ chip.title, chip.sub }) do
		eq(H.truncation(words), nil, "whole: " .. tostring(words:GetText()))
	end
	local th = chip.title:GetStringHeight() + chip.sub:GetStringHeight()
	ok(chip:GetHeight() >= th + 8 and chip:GetHeight() < th + 40, "the row holds its words: " .. tostring(chip:GetHeight()) .. " for text " .. tostring(th))
	T.clean(w)
end)
