-- Cases taken out of tests/r28/r28_o_why_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local clean = T.clean

local MIA = "Mia Runner"
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H)
local function usual(s) return H.visible(s.main) and s.main.mode == "usual" end -- (3.0.0: Your usual is the page's gold button)

-- a rider on Home (folded), Mia open to Undercity, the rider standing elsewhere
local function riderHome()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.AlreadyAt = function() return nil end
	W.Bounty = { Mine = function() return nil end, Demand = function() return {} end }
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(1.5)
	return w, r, W, W.UI.state.screens.home
end

local function rides(r, n)
	local W = r.W
	W.db.rides = {}
	for i = 1, n do
		W.db.rides[i] = { dest = "Undercity", driver = MIA, driverKey = "mia runner", price = 5000, at = r.env.time() - i * 3600, saved = 600 }
	end
	if W.RebuildTotals then W.RebuildTotals() end
end

local function redraw(w, W)
	W.UI.Refresh(true)
	w:advance(1)
end

test("r28 REC-01: /wuber why says why Your usual is not on Home, rule by rule, and nothing while it shows", function()
	local w, r, W, s = riderHome()
	local Home = W.Mod("UI.Rider.Home")
	ok(type(Home.WhyUsual) == "function", "UI.Rider.Home.WhyUsual")
	-- no rides: no usual
	rides(r, 0)
	redraw(w, W)
	ok(not usual(s), "no card without rides")
	eq(Home.WhyUsual(), "Your usual: no rides yet, so no usual place.", "no rides")
	-- rides with Mia, Mia open there: the card shows, nothing to say
	rides(r, 3)
	redraw(w, W)
	ok(usual(s), "the card shows")
	eq(Home.WhyUsual(), nil, "shown: nil")
	-- a search hides it
	W.UI.SetSearch("Undercity")
	w:advance(1)
	ok(not usual(s), "no card while searching")
	eq(Home.WhyUsual(), "Your usual: hidden while you search.", "searching")
	W.UI.SetSearch("")
	w:advance(1)
	ok(usual(s), "back after the search")
	-- Mia paused: named as paused (round 46, REV-r28-4)
	W.drivers["mia runner"].state = "paused"
	redraw(w, W)
	ok(not usual(s), "no card while Mia is paused")
	eq(Home.WhyUsual(), "Your usual: Mia Runner is paused right now.", "Mia paused")
	-- Mia open somewhere else: the same
	W.drivers["mia runner"].state, W.drivers["mia runner"].dest = "open", "Orgrimmar"
	redraw(w, W)
	ok(not usual(s), "no card while Mia serves Orgrimmar")
	eq(Home.WhyUsual(), "Your usual: nobody is open at Undercity.", "Mia moved")
	-- standing in Undercity: no card and no line
	W.AlreadyAt = function() return "Undercity" end
	redraw(w, W)
	ok(not usual(s) and #r:findText("Your usual") == 0, "no card or line where you stand")
	eq(Home.WhyUsual(), "Your usual: you are already there.", "already there")
	clean(w)
end)

test("r28 REC-01: /wuber why says why no bounty is offered on Home, rule by rule, and nothing while one shows", function()
	local w, r, W, s = riderHome()
	local Home = W.Mod("UI.Rider.Home")
	local e = parts(r.env)(s)
	local function place() return H.visible(e.bountyGo) and e.bountyGo.wuberShown.arg or nil end
	ok(type(Home.WhyBounty) == "function", "UI.Rider.Home.WhyBounty")
	rides(r, 3)
	-- Mia online: no empty state, no offer
	redraw(w, W)
	ok(not H.visible(e.bountyGo), "no bounty pill with a driver online")
	eq(Home.WhyBounty(), "Ask for a summon: drivers are online right now.", "drivers online")
	-- nobody online: the pill for the usual place shows under More
	W.drivers = {}
	redraw(w, W)
	if W.UI.EndCoach then W.UI.EndCoach(); w:advance(0.5) end
	r:clickOn(e.more)
	w:advance(0.5)
	ok(place() == "Undercity", "the bounty pill for Undercity")
	eq(Home.WhyBounty(), nil, "shown: nil")
	-- one pinned already
	W.Bounty.Mine = function() return { place = "Gadgetzan", copper = 5000, at = 0, sends = 0, left = 600 } end
	redraw(w, W)
	ok(place() == nil, "no bounty target with one pinned")
	eq(Home.WhyBounty(), "Ask for a summon: you already did.", "pinned")
	W.Bounty.Mine = function() return nil end
	-- open as a driver yourself
	local beacon = W.DriverBeacon
	W.DriverBeacon = function()
		return { dest = "Orgrimmar", mapID = 1454, price = 5000, service = "Wuber's Rides", state = "open", team = 1, seats = 1, queue = 0 }
	end
	redraw(w, W)
	ok(not H.visible(e.bountyGo), "no pill while you are open")
	eq(Home.WhyBounty(), "Ask for a summon: you are an open driver.", "own beacon")
	W.DriverBeacon = beacon
	-- standing in the usual place
	W.AlreadyAt = function() return "Undercity" end
	redraw(w, W)
	ok(place() == nil, "no bounty target where you stand")
	eq(Home.WhyBounty(), "Ask for a summon: you are already there.", "already there")
	W.AlreadyAt = function() return nil end
	redraw(w, W)
	if not H.visible(e.bountyGo) then r:clickOn(e.more); w:advance(0.5) end
	ok(place() == "Undercity", "the pill again")
	-- a search for a place a driver serves: listed, no bounty card
	W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	W.UI.SetSearch("Undercity")
	w:advance(1)
	ok(not H.visible(e.bounty), "no bounty card for a served place")
	eq(Home.WhyBounty(), "Ask for a summon: a driver already serves that place.", "served")
	W.UI.SetSearch("")
	w:advance(1)
	clean(w)
end)
