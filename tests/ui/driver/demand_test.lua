-- Tests of UI.Driver.Demand. Loaded by tests/run.lua with its helper table T.
-- The contract, then what the driver sees of riders' bounties: the folded console's line, the
-- sheet with "Serve it" (only where the driver stands), the unfolded "Wanted nearby" card, and
-- the Driving setting "Show what riders want". W.Bounty.Demand (Net.Bounty) is stubbed here.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("ui.driver.demand: contract (registered, deps, header, public names); idle with no demand", function()
	local W, w, r, Mod = T.contract("UI.Driver.Demand", "tests/ui/driver/demand_test.lua", {
		["D.screens.demand"] = "function", ["D.DemandCard"] = "function",
		["Mod.List"] = "function", ["Mod.Range"] = "function", ["Mod.drawLine"] = "function", ["Mod.hideLine"] = "function",
	})
	ok(Mod, "W.Mod(\"UI.Driver.Demand\")")
	eq(#Mod.List(), 0, "no demand while Net.Bounty has none")
	T.clean(w)
end)

-- a selling driver standing in Undercity with the console open and riders wanting places
local function driverWith(demand, o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = o.spot or "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.IsOpen = function() return true end
	DR.Sorted = function() return {} end
	W.Bounty.Demand = function() return demand end
	-- (2.3) the folded console (the harness screen is wide enough to unfold it)
	if not o.wide and W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	W.Driver.RefreshNow()
	return w, a, W, DR
end

test("ui.driver.demand: the list is most riders first, at most five, with the pledge range", function()
	local w, a, W = driverWith({})
	local Mod = W.Mod("UI.Driver.Demand")
	-- (round 9, C5) newest is W.Bounty.Demand's age in seconds: the smaller, the newer
	W.Bounty.Demand = function()
		return {
			{ place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = 120 },
			{ place = "Booty Bay", riders = 1, low = 7500, high = 7500, newest = 30 },
			{ place = "Ratchet", riders = 2, low = 5000, high = 6000, newest = 600 },
			{ place = "Tarren Mill", riders = 1, newest = 10 },
			{ place = "Everlook", riders = 1, low = 5000, high = 5000 },
			{ place = "Moonglade", riders = 1, low = 5000, high = 5000 },
			{ place = "", riders = 4 }, { place = "Bad", riders = 0 },
		}
	end
	local l = Mod.List()
	eq(#l, 5, "at most five places")
	eq(l[1].place, "Gadgetzan", "most riders first")
	eq(l[2].place, "Ratchet", "then the next")
	eq(l[3].place, "Tarren Mill", "ties: the newest first")
	eq(Mod.Range(l[1]), "50s–1g", "a range")
	eq(Mod.Range({ low = 7500, high = 7500 }), "75s", "one price")
	eq(Mod.Range({}), nil, "no pledge known")
	-- off: the Driving setting "Show what riders want"
	W.Drive.opts().watchBounty = false
	eq(#Mod.List(), 0, "nothing with the setting off")
	W.Drive.opts().watchBounty = true
	-- raid summons and helpers never see it
	W.Drive.Mode = function() return "raid" end
	eq(#Mod.List(), 0, "raid summons: nothing")
	W.Drive.Mode = function() return "sell" end
	W.Drive.Role = function() return "helper" end
	eq(#Mod.List(), 0, "a helper: nothing")
	T.clean(w)
end)

test("ui.driver.demand: the folded console shows one line above the queue (round 13, I9); a tap opens the sheet", function()
	local t0 = os.time()
	local w, a, W = driverWith({ { place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = t0 } })
	local D = W.Driver
	local v = D.ui.console
	ok(v.demand and T.H.visible(v.demand), "the line shows")
	eq(v.demand.text.wuberText, "3 riders want Gadgetzan", "its words")
	-- (round 13, I9) it sits above the queue (under three riders it was out of sight)
	local qCard = (v.stayCard and v.stayCard:IsShown()) and v.stayCard or v.empty
	ok(v.demand:GetBottom() > qCard:GetTop(), "above the queue")
	ok(a:scrollIntoView(v.demand), "the line scrolls into view")
	a:clickOn(v.demand)
	w:advance(1)
	local s = W.UI.drive.screens.demand
	ok(s and s.frame.open, "the sheet opened")
	ok(T.H.visible(s.rows[1]), "one row")
	eq(s.rows[1].place.wuberText, "Gadgetzan", "the place")
	eq(s.rows[1].asks.wuberText, "3 riders", "how many")
	ok(s.rows[1].rest.wuberText:find("50s–1g · newest ", 1, true), s.rows[1].rest.wuberText)
	-- one rider: "1 rider wants"
	W.Bounty.Demand = function() return { { place = "Ratchet", riders = 1 } } end
	D.RefreshNow()
	eq(v.demand.text.wuberText, "1 rider wants Ratchet", "singular")
	-- none: the line goes
	W.Bounty.Demand = function() return {} end
	D.RefreshNow()
	ok(not v.demand:IsShown(), "gone with no demand")
	T.clean(w)
end)

test("ui.driver.demand: Serve it opens the price and place sheet with the place, only where the driver stands", function()
	local w, a, W = driverWith({ { place = "Undercity", riders = 2 }, { place = "Gadgetzan", riders = 1 } })
	local D = W.Driver
	D.ShowSheet("demand")
	w:advance(1)
	local s = W.UI.drive.screens.demand
	local uc, gz = s.rows[1], s.rows[2]
	eq(uc.place.wuberText, "Undercity", "first row")
	eq(uc.serve.style, "primary", "Serve it is the strong button where I stand")
	-- not here: the pill is quiet and its click doesn't open the sheet
	eq(gz.place.wuberText, "Gadgetzan", "second row")
	eq(gz.serve.style, "dark", "not where I stand: a quiet one")
	a:clickOn(gz.serve)
	w:advance(1)
	ok(not (W.UI.drive.screens.sheet and W.UI.drive.screens.sheet.frame.open), "no price sheet from elsewhere")
	-- here: the price and place sheet, that place chosen
	D.ShowSheet("demand")
	w:advance(1)
	a:clickOn(uc.serve)
	w:advance(1)
	local ps = W.UI.drive.screens.sheet
	ok(ps and ps.frame.open, "the price and place sheet opened")
	eq(ps.mode, "choose", "Choose a place")
	eq(ps.search:Text(), "Undercity", "that place")
	T.clean(w)
end)

test("ui.driver.demand: the Wanted nearby card (unfolded console) lists up to five places", function()
	local w, a, W = driverWith({ { place = "Gadgetzan", riders = 3, low = 5000, high = 10000 }, { place = "Ratchet", riders = 1 } })
	local D = W.Driver
	local host = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	host:SetSize(360, 544)
	local card = D.DemandCard(host, 340)
	local h = card:Update()
	ok(h > 0 and card:IsShown(), "it shows")
	eq(card.rows[1].place.wuberText, "Gadgetzan", "the top place")
	eq(card.rows[2].place.wuberText, "Ratchet", "the next")
	W.Bounty.Demand = function() return {} end
	eq(card:Update(), 0, "nothing: height 0")
	ok(not card:IsShown(), "hidden")
	T.clean(w)
end)

-- (round 9, C5) the real W.Bounty.Demand gives the newest bounty's AGE in seconds: a bounty pinned
-- ten minutes ago reads "newest 10 min ago" (not the game's uptime); ties: the newest first
test("ui.driver.demand: newest is an age (round 9 C5): the real demand reads minutes ago, newest first", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.IsOpen = function() return true end
	DR.Sorted = function() return {} end
	local t = W.Mod("Net.Base").now()
	W.bounties = W.bounties or {}
	W.bounties["Gadgetzan"] = { ["wuber testcharacter"] = { copper = 5000, at = t - 600, untilAt = t + 900, name = "Wuber TestCharacter" } }
	W.bounties["Ratchet"] = { ["bob stone"] = { copper = 5000, at = t - 30, untilAt = t + 900, name = "Bob Stone" } }
	local Mod = W.Mod("UI.Driver.Demand")
	local l = Mod.List()
	eq(#l, 2, "two places")
	eq(l[1].place, "Ratchet", "ties: the newest (smallest age) first")
	eq(l[2].place, "Gadgetzan", "then the older")
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.ShowSheet("demand")
	w:advance(1)
	local s = W.UI.drive.screens.demand
	local sub = s.rows[2].rest.wuberText
	ok(sub:find("newest 10 min ago", 1, true), "ten minutes ago: " .. sub)
	ok(not sub:find(" h ago", 1, true), "never hours: " .. sub)
	ok(s.rows[1].rest.wuberText:find("newest just now", 1, true), s.rows[1].rest.wuberText)
	T.clean(w)
end)

local PLACE_BEACON = { "D", "1", "Thunder Bluff", "1456", "500", "500", "20000", "Svc", "open", "1", "4", "", "2.9.0", "", "3", "1", "", "1" }
local function injectDriver(w, name, dest, price, queue)
	if not (w.byName and w.byName[name]) then pcall(w.addBot, w, name, { spot = "Orgrimmar" }) end
	local f = {}
	for i, v in ipairs(PLACE_BEACON) do f[i] = v end
	f[3] = dest
	f[7] = tostring(price or 20000)
	f[15] = tostring(queue or 0)
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.2)
end

test("ui.driver.demand 2.9.2: open Kargath driver in Simple mode with active riders sees Places pill below riders and Places row in Your business", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.DestHere = function() return "Kargath" end
	W.SetAdvanced(false)
	DR.IsOpen = function() return true end
	local bob = { name = "Bob Stone", key = "bob stone", state = "invited", source = "whisper", at = 1, price = 30000, paid = 0 }
	local cal = { name = "Cal Brown", key = "cal brown", state = "in", source = "whisper", at = 2, price = 30000, paid = 0 }
	DR.Sorted = function() return { bob, cal } end
	DR.customers = { [bob.key] = bob, [cal.key] = cal }
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	injectDriver(w, "Tb1 Lock", "Thunder Bluff", 20000, 3)
	injectDriver(w, "Tb2 Lock", "Thunder Bluff", 30000, 2)
	injectDriver(w, "Kar1 Lock", "Kargath", 30000, 0)
	w:advance(1)
	D.RefreshNow()

	local v = D.ui.console
	ok(v.placesPill and v.placesPill:IsShown(), "compact Places pill shows while Open in Simple mode with riders in queue")
	ok(v.placesPill.sub.wuberText:find("Thunder Bluff", 1, true), "pill names Thunder Bluff: " .. tostring(v.placesPill.sub.wuberText))
	-- Must sit strictly BELOW active riders (never shifting riders or D.Slot())
	local lastRider = v.rows and v.rows[2]
	ok(lastRider and T.H.visible(lastRider), "two active riders shown")
	ok(v.placesPill:GetTop() <= lastRider:GetBottom() + 1, "Places pill sits below active riders")
	-- D.Slot() top never shifts when pill appears or hides
	local slotTop = v.slot and v.slot:GetTop()
	-- Permanent "Places" row under Your business in Simple mode
	ok(v.links and v.links.places and v.links.places:IsShown(), "Places row shows in Your business in Simple mode")
	ok(tostring(v.links.places.valueText or ""):find("busy", 1, true), "Places row has quiet busy subtitle: " .. tostring(v.links.places.valueText))

	-- Clicking Places pill opens the lazy-built pushed Places screen
	ok(W.UI.drive.screens.places == nil, "Places screen was not built before first open")
	ok(a:scrollIntoView(v.placesPill), "pill scrolls into view")
	a:clickOn(v.placesPill)
	w:advance(1)
	eq(D.CurrentScreen(), "places", "opened Places right now screen")
	local ps = W.UI.drive.screens.places
	ok(ps and ps.frame:IsShown(), "Places screen is visible")
	ok(#ps.rows >= 2, "rows built for heard places")
	ok(ps.rows[1].place.wuberText:find("Thunder Bluff", 1, true), "Thunder Bluff ranked first: " .. tostring(ps.rows[1].place.wuberText))
	-- Zero mentions of VIG or "free" anywhere in visible Places text
	local allVis = table.concat(a:visibleTexts(), " | "):lower()
	ok(not allVis:find("vig", 1, true), "never mentions VIG on Places screen")
	ok(not allVis:find("free", 1, true), "never says free on Places screen")
	-- Test sort chips: "Most waiting" and "No driver yet"
	a:clickOn(ps.chips[2])
	w:advance(0.2)
	eq(W.Mod("UI.Driver.Demand").page.sort, "waiting", "switched to Most waiting sort")
	a:clickOn(ps.chips[3])
	w:advance(0.2)
	eq(W.Mod("UI.Driver.Demand").page.sort, "nodriver", "switched to No driver yet filter")
	ok(ps.empty and ps.empty:IsShown(), "no unserved places shows calm empty message")
	-- Back to default sort: clicking Serve it on Kargath (standing there) opens Price & place sheet without overwriting saved price
	a:clickOn(ps.chips[1])
	w:advance(0.6) -- (rows that just came take no click for half a second)
	local savedPrice = 35000
	DR.char().price = savedPrice
	local karRow
	for _, r in ipairs(ps.rows) do
		if r:IsShown() and r.wuberShown and r.wuberShown.place == "Kargath" then karRow = r break end
	end
	ok(karRow and karRow.serve and T.H.visible(karRow.serve), "Kargath row has Serve it button")
	eq(karRow.serve.label:GetText(), "Serve it", "Serve it label when standing there")
	a:clickOn(karRow.serve)
	w:advance(0.5)
	local sheet = W.UI.drive.screens.sheet
	ok(sheet and sheet.frame and sheet.frame.open == true, "Serve it opens Price and place sheet")
	eq(sheet.search:Text(), "Kargath", "Serve it pre-selects place")
	eq(DR.char().price, savedPrice, "Serve it never overwrites driver price")
	if sheet.frame.Close then sheet.frame:Close() end
	w:advance(1)
	-- Return to console, clear drivers so pill hides, verify D.Slot() did not shift
	D.ShowScreen("console")
	W.drivers = {}
	W.Fire("DRIVERS")
	D.RefreshNow()
	ok(not v.placesPill:IsShown(), "pill hides when no places")
	if slotTop then eq(v.slot:GetTop(), slotTop, "D.Slot() top never shifts when pill toggles") end
	T.clean(w)
end)

test("ui.driver.demand 2.9.2: zero toasts or sounds while Open or in combat; Go there is strictly read-only", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.DestHere = function() return "Kargath" end
	DR.IsOpen = function() return true end
	DR.Sorted = function() return {} end
	local toasts, sounds, alertSounds = 0, 0, 0
	local origToast, origSound = W.UI.Toast, W.Sound
	W.UI.Toast = function(...) toasts = toasts + 1 return origToast(...) end
	W.Sound = function(kind, ...)
		sounds = sounds + 1
		if kind ~= "click" then alertSounds = alertSounds + 1 end
		return origSound(kind, ...)
	end

	injectDriver(w, "Tb1 Lock", "Thunder Bluff", 20000, 5)
	W.Bounty.Demand = function() return { { place = "Gadgetzan", riders = 3, low = 10000, high = 20000, newest = 30 } } end
	W.Fire("BOUNTY", "demand")
	W.BusyZones.Heard("ana smith", "Undercity")
	W.Fire("DRIVERS")
	w:advance(1)
	eq(toasts, 0, "zero toasts while Open")
	eq(sounds, 0, "zero sounds while Open")

	-- Open Places screen and click "Go there" on Thunder Bluff while standing in Kargath
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	injectDriver(w, "Tb1 Lock", "Thunder Bluff", 20000, 5)
	D.ShowScreen("places")
	w:advance(1)
	local ps = W.UI.drive.screens.places
	local destBefore = DR.char().dest
	local priceBefore = DR.char().price
	local sentBefore = #w.addonLog
	local tbRow
	for _, r in ipairs(ps.rows) do
		if r:IsShown() and r.wuberShown and r.wuberShown.place == "Thunder Bluff" then tbRow = r break end
	end
	ok(tbRow and tbRow.serve and T.H.visible(tbRow.serve), "Thunder Bluff row has Go there button")
	alertSounds = 0
	a:clickOn(tbRow.serve)
	w:advance(0.5)
	ok(ps.travelNote and ps.travelNote:IsShown(), "calm inline travel note shows")
	ok(ps.travelNote.text.wuberText:find("Travel to Thunder Bluff first", 1, true), "travel note explains Wuber summons where you stand")
	eq(DR.char().dest, destBefore, "Go there never changes dest")
	eq(DR.char().price, priceBefore, "Go there never changes price")
	eq(#w.addonLog, sentBefore, "Go there sends 0 wire messages")
	eq(toasts, 0, "Go there triggers 0 toasts while Open")
	eq(alertSounds, 0, "Go there triggers 0 alert sounds while Open")

	-- In combat: also 0 toasts
	DR.IsOpen = function() return false end
	w:enterCombat(a)
	W.Fire("BOUNTY", "demand")
	W.Fire("BUSYZONES")
	eq(toasts, 0, "zero toasts in combat")

	W.UI.Toast, W.Sound = origToast, origSound
	T.clean(w)
end)

test("ui.driver.demand 2.9.2: D.MarketText(dest) shows per-place prices first, falls back to across all places, never pre-fills price", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.DestHere = function() return "Kargath" end
	injectDriver(w, "Kar1 Lock", "Kargath", 20000, 0)
	injectDriver(w, "Kar2 Lock", "Kargath", 30000, 0)
	injectDriver(w, "Tb1 Lock", "Thunder Bluff", 40000, 1)

	local karText = D.MarketText("Kargath")
	ok(karText and karText:find("Open drivers in Kargath now (2):", 1, true), "Kargath prices first: " .. tostring(karText))
	ok(karText:find("lowest 2g", 1, true) and karText:find("highest 3g", 1, true), "Kargath range: " .. tostring(karText))

	local ucText = D.MarketText("Undercity")
	ok(ucText and ucText:find("No other open drivers in Undercity", 1, true) and ucText:find("Across all places", 1, true), "fallback clearly labelled across all places: " .. tostring(ucText))

	-- Price and place sheet never pre-fills or changes price when switching place
	local priceBefore = DR.char().price
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	injectDriver(w, "Kar1 Lock", "Kargath", 20000, 0)
	injectDriver(w, "Kar2 Lock", "Kargath", 30000, 0)
	injectDriver(w, "Tb1 Lock", "Thunder Bluff", 40000, 1)
	D.ShowSheet("sheet", { dest = "Kargath" })
	w:advance(1)
	local sh = W.UI.drive.screens.sheet
	-- (3.0.0: one short line on the sheet)
	eq(sh.market:GetText(), "Others in Kargath ask 2g to 3g", "sheet shows Kargath market line")
	eq(DR.char().price, priceBefore, "saved price untouched")
	-- Picking a different place from search hits refreshes s.market dynamically without touching price
	local origSearch = W.SearchPlaces
	W.SearchPlaces = function() return { "Undercity" } end
	sh.results("und")
	a:clickOn(sh.hits[1])
	w:advance(0.3)
	ok(sh.market:GetText():find("No other open drivers in Undercity", 1, true), "search hit refreshes market line to Undercity fallback")
	eq(DR.char().price, priceBefore, "saved price still untouched after picking new place")
	W.SearchPlaces = origSearch
	T.clean(w)
end)

test("ui.driver.demand 2.9.2: Mages, helpers, and raid mode never see Places pill, row, or card", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.DestHere = function() return "Kargath" end
	DR.IsOpen = function() return true end
	DR.Sorted = function() return {} end
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	injectDriver(w, "Tb1 Lock", "Thunder Bluff", 20000, 4)
	w:advance(1)
	D.RefreshNow()
	local v = D.ui.console
	ok(v.placesPill and v.placesPill:IsShown(), "control: Warlock driver sees pill")
	ok(v.links.places and v.links.places:IsShown(), "control: Warlock driver sees row")

	-- Helper
	D.Role = function() return "helper" end
	D.RefreshNow()
	ok(not v.placesPill:IsShown(), "helper: no pill")
	ok(not v.links.places:IsShown(), "helper: no Places row")

	-- Raid mode
	D.Role = function() return "driver" end
	DR.Mode = function() return "raid" end
	D.RefreshNow()
	ok(not v.placesPill:IsShown(), "raid mode: no pill")
	ok(not v.links.places:IsShown(), "raid mode: no Places row")

	-- Mage (via DR.Class / DR.IsWarlock, W.Eats.IsMage, and W.IsWarlock)
	DR.Mode = function() return "sell" end
	local origEatsMage = W.Eats and W.Eats.IsMage
	W.Eats = W.Eats or {}
	W.Eats.IsMage = function() return true end
	D.RefreshNow()
	ok(not v.placesPill:IsShown(), "W.Eats.IsMage: no pill")
	ok(not v.links.places:IsShown(), "W.Eats.IsMage: no Places row")
	W.Eats.IsMage = origEatsMage
	local origLock = W.IsWarlock
	W.IsWarlock = function() return false end
	D.RefreshNow()
	ok(not v.placesPill:IsShown(), "W.IsWarlock=false: no pill")
	ok(not v.links.places:IsShown(), "W.IsWarlock=false: no Places row")
	W.IsWarlock = origLock
	DR.Class = function() return "MAGE" end
	DR.IsWarlock = function() return false end
	D.RefreshNow()
	ok(not v.placesPill:IsShown(), "Mage: no pill")
	ok(not v.links.places:IsShown(), "Mage: no Places row")
	local host = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	host:SetSize(360, 544)
	local card = D.DemandCard(host, 340)
	eq(card:Update(), 0, "Mage: DemandCard hidden (height 0)")
	T.clean(w)
end)

test("ui.driver.demand 2.9.5: the place I am online at never says Serve it or Go there", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, D = a.W, a.W.Driver
	local here = "Undercity"
	W.DestHere = function() return here end -- stub: the real one names where I stand; the scene walks a few steps away
	W.DriverBeacon = function() return { dest = "Undercity", state = "open", queue = 0 } end -- stub: the real one is nil until a crew stands here (place_board_test plays the real one)
	W.Bounty.Demand = function() return { { place = "Undercity", riders = 3, low = 10000, high = 20000, newest = 30 } } end
	W.Fire("BOUNTY", "demand")
	T.openDrive(a)
	local card = D.DemandCard(a.env.UIParent, 300)
	card:SetFrameStrata("TOOLTIP")
	card:SetPoint("TOPLEFT", a.env.UIParent, "TOPLEFT", 10, -10)
	card:Update()
	local r = card.rows[1]
	eq(r.wuberShown.place, "Undercity", "my place is on the card")
	eq(r.word.wuberText, "Open", "its status word")
	ok(not r.serve:IsShown(), "and no Serve it")
	local sheets = 0
	local realSheet = D.ShowSheet
	D.ShowSheet = function(...) sheets = sheets + 1 return realSheet(...) end
	a:clickOn(r)
	w:advance(1)
	eq(sheets, 0, "a tap opens no price sheet")
	D.ShowScreen("places")
	w:advance(1)
	local ps = W.UI.drive.screens.places
	ok(ps and not ps.travelNote:IsShown(), "and no 'Travel to'")
	local row
	for _, x in ipairs(ps.rows) do if x:IsShown() and x.wuberShown.place == "Undercity" then row = x end end
	ok(row and not row.serve:IsShown(), "no button on its row in the list")
	here = "Kargath"
	card:Update()
	ps.update()
	eq(r.word.wuberText, "Open", "a few steps away: the same")
	ok(not r.serve:IsShown() and not row.serve:IsShown(), "and never Go there")
	W.DriverBeacon = function() return nil end
	here = "Undercity"
	W.Fire("DRIVERS")
	card:Update()
	ps.update()
	ok(r.serve:IsShown(), "offline: a button again")
	eq(r.serve.label:GetText(), "Serve it", "offline: Serve it is back")
	ok(row.serve:IsShown(), "and the button in the list")
	D.ShowSheet = realSheet
	T.clean(w)
end)
