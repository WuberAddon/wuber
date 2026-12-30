-- Tests of 2.6.3 step 03b: "Where to?" tiles, gold Summon me button, W.Booking.ON = true, and Coach full-list switch.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA = T.ANA, T.BEA

local function clickGlobal(r, name)
	local b = r.env[name]
	ok(b ~= nil, name .. " exists")
	ok(b:IsShown(), name .. " is shown")
	r:clickOn(b)
	return b
end

local function makeDriver(w, name, dest, price, state)
	local d = T.driver(w, name, { spot = dest, netOnly = true })
	T.goOnline(d, { price = price })
	if state == "paused" then d.W.Drive.Pause(true); w:advance(1) end
	return d
end

local function openSimpleHome(w, r)
	local W = r.W
	W.db.coach = true
	W.db.advanced = false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	return W.UI.state.screens.home
end

test("ui.rider.where_to: Simple mode opens on Where to? with switch on; Advanced mode and switch off show full list", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	eq(W.Booking.ON, true, "W.Booking.ON is true in 03b")
	local home = openSimpleHome(w, r)
	ok(home.where and home.where:IsShown(), "Simple mode with switch on opens on Where to?")
	ok(not home.search:IsVisible(), "search box is hidden on Where to?")
	ok(not home.chips:IsVisible(), "filter chips are hidden on Where to?")

	-- Advanced mode shows today's list
	W.SetAdvanced(true)
	W.UI.RefreshNow()
	ok(not home.where:IsShown(), "Advanced mode hides Where to?")
	ok(home.search:IsShown(), "Advanced mode shows search box")

	-- Switch off in Simple mode shows today's list
	W.SetAdvanced(false)
	W.Booking.ON = false
	W.UI.RefreshNow()
	ok(not home.where:IsShown(), "Booking.ON = false hides Where to? in Simple mode")
	ok(home.search:IsShown(), "Booking.ON = false shows today's list in Simple mode")
	W.Booking.ON = true
	T.clean(w)
end)

test("ui.rider.where_to: tile order (usual, served by open drivers, faction capitals, max 3 + Somewhere else, no duplicates)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde" })
	local W = r.W
	W.Booking.ON = true
	-- Two open drivers to Booty Bay, one to Ratchet, one over limit to Gadgetzan, and usual = Undercity (not served)
	makeDriver(w, ANA, "Booty Bay", 10000)
	makeDriver(w, BEA, "Booty Bay", 20000)
	local c = T.driver(w, T.CAL, { spot = "Ratchet", netOnly = true }); T.goOnline(c, { price = 15000 })
	local d = T.driver(w, T.DAN, { spot = "Gadgetzan", netOnly = true }); T.goOnline(d, { price = 150000 })
	T.settle(w)
	W.db.bookMaxGold = 1 -- (3.0.0: saved by an older Wuber, and read no more)
	W.Usual = function() return { dest = "Undercity", driverKey = "old", count = 3 } end

	local home = openSimpleHome(w, r)
	local tiles = home.where.tiles
	eq(#tiles, 4, "3 place tiles + Somewhere else")
	eq(tiles[1].place, "Undercity", "tile 1 is usual place")
	ok(tiles[1].grey == true, "unserved usual place is grey")
	eq(tiles[1].sub:GetText(), "no driver yet", "grey tile says no driver yet")
	eq(tiles[2].place, "Booty Bay", "tile 2 is most-served open place (2 drivers)")
	ok(tiles[2].grey == false, "served place is not grey")
	ok((tiles[2].sub:GetText() or ""):find("from 1g", 1, true) ~= nil, "tile 2 shows lowest price from 1g")
	eq(tiles[3].place, "Gadgetzan", "tile 3 is next served place (1 driver)")
	ok(tiles[3].grey == false and (tiles[3].sub:GetText() or ""):find("from 15g", 1, true) ~= nil, "(3.0.0) a dear one too: it says its fare")
	eq(tiles[4].somewhere, true, "tile 4 is Somewhere else")
	eq(tiles[4].title:GetText(), "Somewhere else", "tile 4 title")
	eq(tiles[4].sub:GetText(), "search", "tile 4 sub")

	-- With no usual and no served places: 3 Horde capitals, no duplicates
	W.Usual = function() return nil end
	W.UI.Drivers = function() return {} end
	W.UI.RefreshNow()
	eq(tiles[1].place, "Orgrimmar", "capital 1 Horde")
	eq(tiles[2].place, "Undercity", "capital 2 Horde")
	eq(tiles[3].place, "Thunder Bluff", "capital 3 Horde")
	ok(tiles[1].grey and tiles[2].grey and tiles[3].grey, "all grey when nobody open")
	T.clean(w)
end)

test("ui.rider.where_to: Summon me clicks WuberRequestButton -> W.Booking.Start -> Finding; tile tap changes place; grey tile sets bell", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde" })
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	makeDriver(w, BEA, "Booty Bay", 30000)
	local c = T.driver(w, T.CAL, { spot = "Ratchet", netOnly = true }); T.goOnline(c, { price = 20000 })
	T.settle(w)
	W.db.bookMaxGold = 10

	local home = openSimpleHome(w, r)
	local wh = home.where
	-- (3.0.0) No tile is selected on open; the button asks for the choice and books nothing
	eq(wh.selectedPlace, nil, "no tile selected on open")
	eq(wh.go.title:GetText(), "Choose a place")
	r:clickOn(wh.go)
	eq(W.Booking.State().active == true, false, "nothing is booked by it")
	-- First tile (Booty Bay): price 1g..3g -> up to 3g
	r:clickOn(wh.tiles[1])
	W.UI.RefreshNow()
	eq(wh.selectedPlace, "Booty Bay", "tapping tile 1 selects Booty Bay")
	eq(wh.go.title:GetText(), "Summon me", "gold button reads Summon me")
	ok((wh.go.sub:GetText() or ""):find("to Booty Bay", 1, true) ~= nil, "second line names Booty Bay")
	ok((wh.go.sub:GetText() or ""):find("up to 3g", 1, true) ~= nil, "second line shows up to 3g")
	eq(wh.pay1:GetText(), "Wuber picks the best open driver.", "pay line 1")
	ok((wh.pay2:GetText() or ""):find("Pay up to 3g when you land", 1, true) ~= nil, "pay line 2")

	-- Select second tile (Ratchet): single price 2g
	r:clickOn(wh.tiles[2])
	W.UI.RefreshNow()
	eq(wh.selectedPlace, "Ratchet", "tapping tile 2 selects Ratchet")
	ok((wh.go.sub:GetText() or ""):find("to Ratchet", 1, true) ~= nil, "second line updates to Ratchet")
	ok((wh.go.sub:GetText() or ""):find("up to", 1, true) == nil, "single price has no 'up to'")
	ok((wh.go.sub:GetText() or ""):find("2g", 1, true) ~= nil, "single price 2g")

	-- Click the REAL named secure button WuberRequestButton
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	w:advance(0.5) -- (3.0.0: Request takes no click in its first 0.4 s on the screen)
	clickGlobal(r, "WuberRequestButton")
	W.UI.RefreshNow()
	local bs = W.Booking.State()
	eq(bs.active, true, "W.Booking.Start ran")
	eq(bs.place, "Ratchet", "booked selected place Ratchet")
	eq(bs.maxCopper, 20000, "up to the 2g the button said")
	eq(W.UI.state.screen, "finding", "transitioned straight to 03a Finding screen")
	W.Booking.Cancel()
	W.UI.Dismiss(true)

	-- Select grey tile (tile 3, Orgrimmar): button reads "Tell me when a driver opens" and sets bell
	openSimpleHome(w, r)
	W.UI.state.animUntil = 0
	w:advance(0.1)
	r:clickOn(wh.tiles[3])
	W.UI.RefreshNow()
	eq(wh.tiles[3].grey, true, "tile 3 is grey")
	eq(wh.go.title:GetText(), "Tell me when a driver opens", "grey tile button reads Tell me when a driver opens")
	eq(W.UI.IsWatching(wh.tiles[3].place), false, "not watching before click")
	r:clickOn(wh.go)
	eq(W.UI.IsWatching(wh.tiles[3].place), true, "clicking grey tile gold button sets the bell")
	T.clean(w)
end)

test("ui.rider.where_to: See all drivers, Back, Somewhere else focus, Ride here, and nonet fallback", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde" })
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)

	local home = openSimpleHome(w, r)
	ok(home.where:IsShown(), "starts on Where to?")
	r:clickOn(home.where.allBtn)
	W.UI.RefreshNow()
	ok(not home.where:IsShown(), "See all drivers opens today's list")
	ok(home.search:IsShown(), "search box shown in full list")
	ok(home.chips:IsShown(), "place chips shown in full list")
	ok(home.back and home.back:IsShown(), "Back button shown in Simple full list")

	r:clickOn(home.back)
	W.UI.RefreshNow()
	ok(home.where:IsShown(), "Back returns to Where to?")

	-- Somewhere else opens list with search box focused
	r:clickOn(home.where.tiles[4])
	W.UI.RefreshNow()
	ok(not home.where:IsShown(), "Somewhere else opens full list")
	eq(W.UI.state.searchFocus, true, "search box is focused")

	-- UI.Show("book", place) fills search box
	W.UI.Show("book", "Booty Bay")
	W.UI.RefreshNow()
	ok(not home.where:IsShown(), "Show('book', place) shows filtered list")
	eq(home.search.edit:GetText(), "Booty Bay", "search box filled with place")

	-- nonet: Where to? still shows; its button says that it opens the whole list (3.0.0), and why nobody can be asked
	r:clickOn(home.back)
	W.UI.RefreshNow()
	ok(home.where:IsShown(), "back on Where to?")
	W.net.cantSend = true
	W.UI.RefreshNow()
	W.UI.SyncSecure()
	eq(W.UI.state.armedPlace, nil, "WuberRequestButton is disarmed when cantSend is true")
	ok(home.where:IsShown(), "Where to? still shows when cantSend is true")
	eq(home.where.go.title:GetText(), "See all drivers", "no Summon me while nobody can be asked")
	ok((home.where.pay1:GetText() or ""):find("Wuber can't send messages right now.", 1, true), "and the page says why")
	r:clickOn(home.where.go)
	W.UI.RefreshNow()
	ok(not home.where:IsShown(), "See all drivers with cantSend opens today's list")
	eq(home.search.edit:GetText(), "", "all of it")
	W.net.cantSend = false
	T.clean(w)
end)

test("ui.rider.where_to: Coach and ReplayCoach open full list so targets are visible", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)
	W.Booking.ON = true
	W.db.coach = true
	local home = openSimpleHome(w, r)
	ok(home.where:IsShown(), "starts on Where to?")

	W.UI.ReplayCoach()
	w:advance(1)
	ok(not home.where:IsShown(), "ReplayCoach switches to full list")
	ok(home.search:IsVisible(), "Coach tip 1 target (search) is visible")
	ok(W.UI.state.coaching, "coach marks are running")
	T.clean(w)
end)

test("ui.rider.where_to: open driver count pluralization for n = 0, 1, 2, 5, 21", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	T.settle(w)
	w:advance(12) -- (3.0.0: until Wuber has listened it says "Searching...")
	local home = openSimpleHome(w, r)
	local list = {}
	W.UI.Drivers = function() return list end

	W.UI.RefreshNow()
	eq(home.where.count:GetText(), "No driver is open right now.", "n=0")

	local function setN(n)
		list = {}
		for i = 1, n do
			list[i] = { key = "d" .. i, name = "D" .. i, dest = "Undercity", price = 10000, state = "open", team = 3 }
		end
		W.UI.RefreshNow()
	end
	setN(1); eq(home.where.count:GetText(), "1 driver open right now", "n=1")
	setN(2); eq(home.where.count:GetText(), "2 drivers open right now", "n=2")
	setN(5); eq(home.where.count:GetText(), "5 drivers open right now", "n=5")
	setN(21); eq(home.where.count:GetText(), "21 drivers open right now", "n=21")
	T.clean(w)
end)

test("ui.rider.where_to: excludes self, non-blank price & real block toast out of combat, synchronous Somewhere else focus", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde", spot = "Orgrimmar" })
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)

	local home = openSimpleHome(w, r)
	local wh = home.where

	-- 1. Self-only open driver in UI.Drivers() is excluded (tile grey, count 0)
	local origDrivers = W.UI.Drivers
	W.UI.Drivers = function()
		return { { key = W.myKey, name = r.player.name, dest = "Booty Bay", price = 10000, state = "open" } }
	end
	W.UI.RefreshNow()
	eq(wh.count:GetText(), "No driver is open right now.", "self driver not counted in openTotal")
	eq(wh.tiles[1].grey, true, "self-only driver does not light up a tile")
	W.UI.Drivers = origDrivers
	W.UI.RefreshNow()
	w:advance(1.5) -- (a tap on a tile that has only just changed counts for what stood there)
	r:clickOn(wh.tiles[1])
	W.UI.RefreshNow()

	-- 2. In another group: the tile stays priced, and (3.0.0) the big button is the one that helps, Leave group: it asks nobody
	local origInGroup = W.InGroup
	W.InGroup = function() return true end
	W.UI.RefreshNow()
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	eq(wh.selectedPlace, "Booty Bay", "Booty Bay selected")
	eq(wh.tiles[1].sub:GetText(), "from 1g", "the tile still shows the price")
	eq(wh.go.title:GetText(), "Leave group") eq(wh.go.style, "primary")
	ok(#r:findText("Leave it so the driver can invite you", nil, true) > 0 and not H.visible(wh.help), "why, and no second button for it: " .. T.list(r:visibleTexts()):sub(1, 400))
	local left = 0
	local origLeave = W.Mod("UI.Rider.Confirm").Acts.leaveGroup
	W.Mod("UI.Rider.Confirm").Acts.leaveGroup = function() left = left + 1 return true end
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(msg, kind) toasts[#toasts + 1] = { msg = msg, kind = kind }; return origToast(msg, kind) end
	w:advance(0.5) -- (3.0.0: Request takes no click in its first 0.4 s on the screen)
	r:clickOn(wh.go)
	eq(left, 1, "one click leaves the group")
	eq(W.ride, nil, "and asks nobody")
	W.Mod("UI.Rider.Confirm").Acts.leaveGroup = origLeave
	W.InGroup = origInGroup

	-- 3. Just arrived at the place, the page not drawn anew yet: clicking Summon me out of combat toasts You're already there
	local origAlreadyAt = W.AlreadyAt
	W.UI.RefreshNow()
	W.UI.SyncSecure()
	W.AlreadyAt = function(p) return p == "Booty Bay" and p or nil end
	r:clickOn(wh.go)
	eq(toasts[#toasts] and toasts[#toasts].msg, "You're already there", "already-at-place out-of-combat click toasts here block")
	W.UI.RefreshNow()
	ok(wh.selectedPlace ~= "Booty Bay", "(3.0.0) and drawn anew the place is no choice any more")
	W.AlreadyAt = origAlreadyAt
	W.UI.Toast = origToast

	-- 4. Clicking Somewhere else shows s.search synchronously BEFORE SetFocus runs
	local shownAtFocus = nil
	local origSetFocus = home.search.edit.SetFocus
	home.search.edit.SetFocus = function(self, ...)
		shownAtFocus = home.search:IsShown()
		return origSetFocus(self, ...)
	end
	r:clickOn(wh.tiles[4])
	home.search.edit.SetFocus = origSetFocus
	eq(shownAtFocus, true, "s.search is already shown when SetFocus runs on Somewhere else click")
	T.clean(w)
end)
