-- Cases taken out of tests/mutation/b5_ui_rider_home_guards_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function openHome(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = c.W
	local UI = W.UI
	W.db.coach = true
	if opts.withDriver then
		W.drivers["dan driver"] = {
			name = "Dan Driver",
			key = "dan driver",
			dest = "Gadgetzan",
			price = 5000,
			state = "open",
			team = 1,
			service = "Dan's Rides",
			heard = c.env.GetTime(),
		}
	end
	UI.Toggle(true)
	w:advance(2.5)
	local s = UI.state and UI.state.screens and UI.state.screens.home
	return w, c, W, UI, s
end

local function hoverBody(c, region)
	local enter = region:GetScript("OnEnter")
	if enter then enter(region) end
	local fs = c.env.GameTooltipTextLeft2
	local text = fs and fs:GetText()
	local leave = region:GetScript("OnLeave")
	if leave then leave(region) end
	return text
end

-- guards Wuber/UI/Rider/Home.lua:192 (return -> nil: Your usual tooltip body missing)
test("mutation b5 ui rider home: Your usual card tooltip shows its description", function()
	local w, c, W, UI, s = openHome()
	ok(s and s.usual, "usual card exists")
	s.usual:Show()
	local text = hoverBody(c, s.usual)
	ok(type(text) == "string" and text:find("frequent ride", 1, true) ~= nil, "usual tooltip describes one-click booking")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Home.lua:469 (cmp ==->~=: clicking own pill fails to open Drive tab)
-- guards Wuber/UI/Rider/Home.lua:482 (return -> nil: own pill/chip tooltip missing)
test("mutation b5 ui rider home: own driver pill opens Drive tab and shows tooltip", function()
	local w, c, W, UI, s = openHome()
	local switchedTo
	local origSelect = UI.SelectTab
	local origBeacon = W.DriverBeacon
	UI.SelectTab = function(tab) switchedTo = tab end
	W.DriverBeacon = function() return { dest = "Orgrimmar", price = 5000, state = "open", service = "Test Rides", team = 1 } end
	s.update()
	ok(H.visible(s.empty.own), "own pill is visible when open as driver with no other drivers")
	local body = hoverBody(c, s.empty.own)
	ok(type(body) == "string" and body:find("Drive tab", 1, true) ~= nil, "own pill tooltip mentions Drive tab")

	c:clickOn(s.empty.own)
	eq(switchedTo, "Drive", "clicking own pill switches to Drive tab")
	UI.SelectTab = origSelect
	W.DriverBeacon = origBeacon
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Home.lua:622 (drop statement: bountyGo icon not anchored)
-- guards Wuber/UI/Rider/Home.lua:633 (return -> nil: bountyGo tooltip missing)
test("mutation b5 ui rider home: empty watch and bountyGo pills anchor cleanly and bountyGo tooltip describes bounty", function()
	local w, c, W, UI, s = openHome()
	s.empty.watch:SetMode(false)
	local lpt, lrel = s.empty.watch.label:GetPoint(1)
	eq(lpt, "LEFT", "watch label anchored LEFT")
	eq(lrel, s.empty.watch.icon, "watch label anchored to watch icon after ClearAllPoints")
	s.empty.watch:SetMode(true)
	local pt, rel, relPt, x = s.empty.bountyGo.icon:GetPoint(1)
	eq(pt, "RIGHT", "bountyGo coin anchored by its right side")
	eq(rel, s.empty.bountyGo.label, "bountyGo coin stands by its words")
	ok(x < 0, "bountyGo coin left of the words' centre")
	s.empty.bountyGo.place = "Winterspring"
	local body = hoverBody(c, s.empty.bountyGo)
	ok(type(body) == "string" and body:find("30 minutes", 1, true) ~= nil, "bountyGo tooltip mentions 30 minutes")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Home.lua:750 (return -> nil: place chip tooltip body missing)
test("mutation b5 ui rider home: place chip tag does not intercept mouse and chip tooltip names destination", function()
	local w, c, W, UI, s = openHome({ withDriver = true })
	UI.Refresh(true)
	w:advance(1)
	local chip = s.chips and s.chips.list and s.chips.list[2]
	ok(chip and chip.place == "Gadgetzan", "place chip for Gadgetzan built")
	eq(chip.tag:IsMouseEnabled(), false, "chip tag does not intercept mouse clicks")
	local body = hoverBody(c, chip)
	ok(type(body) == "string" and body:find("Gadgetzan", 1, true) ~= nil, "chip tooltip names destination")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Home.lua:874 (swap or->and: mousewheel scroll delta ignored)
-- guards Wuber/UI/Rider/Home.lua:875 (drop statement: mousewheel scrollTarget not clamped)
test("mutation b5 ui rider home: mousewheel scrolls and clamps scrollTarget", function()
	local w, c, W, UI, s = openHome()
	UI.state.scrollMax = 100
	UI.state.scrollTarget = 0
	local wheel = s.clip:GetScript("OnMouseWheel")
	ok(type(wheel) == "function", "clip has OnMouseWheel")
	wheel(s.clip, -1)
	eq(UI.state.scrollTarget, 64, "scrolling down advances scrollTarget by 64")
	wheel(s.clip, -5)
	eq(UI.state.scrollTarget, 100, "scrollTarget clamped to scrollMax")
	wheel(s.clip, 5)
	eq(UI.state.scrollTarget, 0, "scrollTarget clamped to 0")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Home.lua:903 (cmp ==->~=: clicking OpenMap hint does not open help)
-- guards Wuber/UI/Rider/Home.lua:932 (drop statement: s.main Ride again button not created)
test("mutation b5 ui rider home: OpenMap hint opens help and main Ride again button exists", function()
	local w, c, W, UI, s = openHome({ withDriver = true })
	ok(s.main ~= nil, "s.main Ride again button is created")
	local opened
	local origHelp = UI.OpenHelp
	UI.OpenHelp = function(page) opened = page end
	UI.Refresh(true)
	w:advance(1)
	ok(H.visible(s.mapHint), "OpenMap hint row is visible")
	c:clickOn(s.mapHint)
	eq(opened, "home", "clicking OpenMap hint opens home help")
	UI.OpenHelp = origHelp
	T.clean(w)
end)
