-- Version 3, Ride home as a player meets it: what is in sight, what a click does, what comes and goes. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local PLACES = { "Undercity", "Ratchet", "Booty Bay", "Thunder Bluff", "Gadgetzan", "Everlook" }

-- a rider in Orgrimmar with the window open. o.drivers: how many; o.usual: the first is the usual one; o.simple, o.wide, o.saved
local function open(o)
	o = o or {}
	local w = T.newWorld()
	local saved = { coach = true, advanced = o.simple ~= true, suggestions = false, groupFinder = false, heardSellers = false, openMapHint = true, tipsOn = false }
	for k, v in pairs(o.saved or {}) do saved[k] = v end
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", class = "PRIEST", screenW = 1365, screenH = 768, saved = { Wuber = saved } })
	r.wide = o.wide
	T.settle(w)
	w:advance(20)
	local W = r.W
	W.SetAdvanced(o.simple ~= true)
	W.db.flightMapCard, W.db.stowOff, W.db.eatsOff = false, true, true
	W.Usual = function() return o.usual and { dest = "Undercity", driverKey = "driver1", count = 3 } or nil end
	local function drivers(n)
		W.drivers = {}
		for i = 1, n do
			W.drivers["driver" .. i] = { name = "Driver" .. i, key = "driver" .. i, dest = PLACES[(i - 1) % #PLACES + 1], price = 10000 + i * 100, -- (1g and more: a lower fare is shown quietly)
				state = "open", team = 3, crew = 3, queue = 0, service = "Driver" .. i, heard = r.env.GetTime() }
		end
		W.Fire("DRIVERS")
		W.UI.Refresh(true)
		w:advance(1)
	end
	W.UI.Toggle(true)
	w:advance(2)
	if W.UI.state.coaching then W.UI.EndCoach() end
	W.UI.Show("home")
	drivers(o.drivers or 0)
	return w, r, W, W.UI.state.screens.home, drivers
end
local function done(w)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end
-- the rows that stand whole in the page's view
local function rowsInSight(W, s)
	local top, bottom, n, first = s.clip:GetTop(), s.clip:GetBottom(), 0, nil
	for _, row in pairs(W.UI.state.cards) do
		if row:IsVisible() and row:GetAlpha() > 0.99 and row:GetTop() <= top + 0.5 and row:GetBottom() >= bottom - 0.5 then
			n = n + 1
			first = math.max(first or 0, row:GetTop())
		end
	end
	return n, first
end

test("v3 home: with many drivers the page is their list: no map over it, and only the head above the first one", function()
	local w, r, W, s = open({ drivers = 14 })
	eq(s.map, nil, "no map is even made for the narrow window")
	eq(s.header:GetText(), "Drivers online")
	eq(s.count:GetText(), "14 open · 14 online")
	local n, first = rowsInSight(W, s)
	ok(n >= 5, "rows in sight: " .. n)
	ok(s.head:GetBottom() - first <= 24, "the first driver stands right under the head: " .. (s.head:GetBottom() - first))
	ok(not s.main:IsVisible(), "no gold button with nothing to say")
	-- the last one can be reached, and so can everything under it
	s.clip:ScrollTo(s.clip.max, true)
	w:advance(1)
	ok(s.clip.offset > 0 and math.abs(s.clip.offset - s.clip.max) < 1, "to the end")
	ok(s.content:GetBottom() >= s.clip:GetBottom() - 1, "and the end is in sight")
	done(w)
end)

test("v3 home: the usual ride is one gold button, and its click opens that driver's page as the player's own pick", function()
	local w, r, W, s = open({ drivers = 3, usual = true })
	ok(H.visible(s.main), "the button shows")
	eq(s.main.label:GetText(), "Ride again · Undercity · 1g 1s")
	eq(#s.data.list, 3, "their row stays in the list")
	local picked = {}
	local real = W.UI.Picked
	W.UI.Picked = function(what, ...) picked[#picked + 1] = what return real(what, ...) end
	r:clickOn(s.main)
	W.UI.Picked = real
	w:advance(1)
	eq(picked[1], "request", "the player's own click opened it: the button there counts from the first one")
	eq(W.UI.state.screen, "confirm")
	eq(W.UI.state.confirmKey, "driver1")
	done(w)
end)

test("v3 home: nobody online: one gold button, the portal, and More for the rest", function()
	local w, r, W, s, drivers = open()
	local e = s.parts.empty
	ok(H.visible(e), "the page says so")
	eq(e.title:GetText(), "No drivers online")
	ok(H.visible(e.portal), "the portal stands over it")
	eq(s.main.label:GetText(), "Tell me when a driver opens")
	local place = s.data.main.arg
	r:clickOn(s.main)
	w:advance(0.5)
	eq(W.IsWatched(place), true)
	eq(s.main.label:GetText(), "We'll tell you when one's online")
	r:clickOn(s.main)
	w:advance(0.5)
	eq(W.IsWatched(place), false, "and off again")
	local more = s.parts.more
	ok(not H.visible(more.list), "More is closed")
	r:clickOn(more.link)
	w:advance(0.5)
	ok(H.visible(more.list:Row("pin")) and H.visible(more.list:Row("ping")) and H.visible(more.list:Row("why")), "More is open")
	local asked = 0
	W.Ping = function() asked = asked + 1 return true end
	r:clickOn(more.list:Row("ping"))
	w:advance(0.5)
	eq(asked, 1, "the drivers are asked")
	r:clickOn(more.list:Row("pin"))
	w:advance(1)
	ok(s.parts.empty:IsVisible() and s.data.ask, "a bounty can be set")
	W.UI.SetSearch("")
	drivers(2)
	ok(not e:IsVisible() and not more:IsVisible() and not s.main:IsVisible(), "a driver comes: the list again")
	done(w)
end)

test("v3 home: the rows More opens line up: icons in one line, words in one line, the edges too, and each icon clear of its words", function()
	local w, r, W, s = open()
	r:clickOn(s.parts.more.link)
	w:advance(0.5)
	local first
	for _, id in ipairs({ "pin", "ping", "why" }) do
		local row = s.parts.more.list:Row(id)
		local icon, words = row.lead.icon, row.title
		ok(H.visible(row) and H.visible(icon) and H.visible(words), id .. " shows its icon and its words")
		local at = { row = row:GetLeft(), wide = row:GetWidth(), icon = (icon:GetLeft() + icon:GetRight()) / 2, words = words:GetLeft() }
		first = first or at
		for k, x in pairs(at) do ok(math.abs(x - first[k]) < 0.6, ("%s: its %s at %.1f, the first row's at %.1f"):format(id, k, x, first[k])) end
		local gap = words:GetLeft() - icon:GetRight()
		ok(gap >= 4 and gap <= 24, ("%s: %.1f between the icon and the words"):format(id, gap))
		eq(H.truncation(words), nil, id .. ": whole words")
	end
	done(w)
end)

-- (3.0.0) A dim portal stood behind the window's cog and cross, cut off by both and by the search field.
test("v3 home: nothing is drawn behind the window's own buttons, with drivers and without, also after the page went and came back", function()
	for _, n in ipairs({ 0, 2 }) do
		local w, _, W, s = open({ drivers = n })
		local win = W.UI.state.win
		local function clear(when)
			eq(s.corner, nil)
			for _, f in ipairs({ win:GetChildren() }) do ok(f.noEdgeFade ~= "portal", when .. ": a portal in the window's own frame") end
		end
		clear("at first")
		W.UI.SelectTab("Trips")
		w:advance(1)
		W.UI.SelectTab("Ride")
		w:advance(1)
		clear("back again")
		done(w)
	end
end)

test("v3 home: a search starts at the top; what another part of Wuber asks the list to show is shown", function()
	local w, r, W, s = open({ drivers = 14 })
	local ui = W.UI.state
	s.clip:ScrollTo(200, true)
	w:advance(1)
	ok(math.abs(ui.scroll - s.clip.offset) < 1 and ui.scroll > 100, "others can read where the list stands: " .. tostring(ui.scroll))
	W.UI.SetSearch("Undercity")
	w:advance(1)
	eq(s.clip.offset, 0, "a search starts at its top")
	eq(s.header:GetText(), "Drivers to Undercity")
	W.UI.SetSearch("")
	w:advance(1)
	ui.scrollTarget = 120
	w:advance(2)
	ok(math.abs(s.clip.offset - 120) < 1, "asked from outside: " .. s.clip.offset)
	-- a new driver does not move what the player is reading
	W.drivers.late = { name = "Late", key = "late", dest = "Ratchet", price = 10050, state = "open", team = 3, crew = 3, queue = 0, service = "Late", heard = r.env.GetTime() }
	W.Fire("DRIVERS")
	W.UI.Refresh(true)
	w:advance(1)
	ok(math.abs(s.clip.offset - 120) < 1, "the list stays where it was: " .. s.clip.offset)
	done(w)
end)

test("v3 home: the wide window has the map beside the list, the narrow one never", function()
	local w, r, W, s = open({ drivers = 3, wide = true })
	ok(W.UI.Fold.IsUnfolded(), "wide")
	ok(s.map and s.map:GetParent() ~= s.frame, "the map stands in the side pane")
	r:clickOn(W.UI.state.phone.fold)
	w:advance(1)
	ok(not W.UI.Fold.IsUnfolded(), "narrow")
	ok(not s.map:IsVisible(), "the map is put away")
	local n = rowsInSight(W, s)
	eq(n, 3, "all three drivers in sight")
	done(w)
end)

test("v3 home: the raid leader's summons have the gold button; asked once, it can be taken back", function()
	local w, r, W, s = open({ drivers = 2, usual = true })
	local info = { runner = "Rae Holt", place = "Molten Core" }
	W.Drive.RaidHere = function() return info end
	local asked, gone = 0, 0
	local C = W.Mod("UI.Rider.Confirm")
	local real = C.Acts.raidAsk
	C.Acts.raidAsk = function(...) asked = asked + 1 return true end
	W.UI.Refresh(true)
	w:advance(1)
	eq(s.main.label:GetText(), "Summon me to Molten Core")
	ok(H.visible(s.parts.raid), "and a card says whose")
	r:clickOn(s.main)
	w:advance(0.5)
	eq(asked, 1)
	info.queued, info.position, info.pos = true, 2, 2
	W.UI.Refresh(true)
	w:advance(1)
	eq(s.main.label:GetText(), "Ride again · Undercity · 1g 1s", "asked: the usual ride has the button again")
	eq(s.parts.raid.item.offer.label, "Cancel request")
	C.Acts.raidAsk = real
	eq(gone, 0)
	done(w)
end)

test("v3 home: Ask for a summon with no place: the player types one, and then the page asks for the amount, in Simple mode too", function()
	local w, r, W, s = open({ simple = true })
	W.UI.state.homeList = true -- (See all drivers)
	W.UI.Refresh(true)
	W.UI.SetSearch("Orgrimmar") -- (the rider stands there: no bounty for it)
	w:advance(1)
	r:clickOn(s.parts.more.link)
	w:advance(1)
	r:clickOn(s.parts.more.list:Row("pin"))
	w:advance(1)
	ok(s.search.edit:HasFocus(), "the caret is in the search")
	eq(W.UI.state.filter.place, "Orgrimmar", "the words there are kept")
	ok(not s.data.ask, "no amounts yet")
	W.UI.SetSearch("Gadgetzan")
	w:advance(1)
	ok(s.parts.empty:IsVisible() and s.data.ask and s.data.ask.place == "Gadgetzan", "Gadgetzan: what would you pay?")
	W.UI.SelectTab("Trips")
	w:advance(1)
	W.UI.SelectTab("Ride")
	W.UI.state.homeList = true -- (See all drivers)
	W.UI.Refresh(true)
	W.UI.SetSearch("Everlook")
	w:advance(1)
	-- (3.0.0, slots-request: "Ask for a summon" is there for everybody who types a place nobody serves, without the Advanced setting too)
	ok(r:button("Ask for a summon · 1g"), "another day it asks at once")
	done(w)
end)

test("v3 home: a page left with More open is closed again the next time", function()
	local w, r, W, s = open()
	r:clickOn(s.parts.more.link)
	w:advance(0.5)
	eq(s.empty.moreOpen, true)
	W.UI.SelectTab("Trips")
	w:advance(1)
	W.UI.SelectTab("Ride")
	w:advance(1)
	eq(s.empty.moreOpen, false)
	ok(not H.visible(s.parts.more.list))
	done(w)
end)

-- (24 Dec) Wuber Eats has its own tab: Ride home has one row of it, for an order on its way or for a Mage who delivers, and nothing else
local function mages(W, n, order)
	local E, names, list = W.Eats, { "Ida", "Tal", "Bram" }, {}
	for i = 1, n do list[i] = { key = names[i]:lower(), name = names[i], map = 1454, sameZone = true, water = 20, food = 20, fee = 1500, rank = i, age = 2 } end
	E.Couriers = function() return list end
	E.OpenCourierCount = function() return #list end
	E.MyOrder = function() return order end
	W.Fire("EATS", "couriers")
end

test("v3 home: Mages who deliver are no matter of Ride home: no words, no button, and it is not drawn again for them", function()
	for _, simple in ipairs({ true, false }) do
		local w, r, W, s, drivers = open({ simple = simple })
		W.db.eatsOff = false
		drivers(6)
		w:advance(1)
		local draws, real = 0, W.UI.Refresh
		W.UI.Refresh = function(...) draws = draws + 1 return real(...) end
		for _, n in ipairs({ 1, 3, 0 }) do
			mages(W, n)
			eq(draws, 0, n .. " Mages: nothing is drawn")
			w:advance(1)
			eq(#r:findText("Mage", false, true) + #r:findText("Order water", false, true) + #r:findText("Searching", false, true), 0, n .. " Mages: not a word")
		end
		W.UI.Refresh = real
		done(w)
	end
end)

test("v3 home: an order on its way is one row on Where to?, which leads to the Eats tab and is gone with the order", function()
	local w, r, W, s, drivers = open({ simple = true })
	W.db.eatsOff = false
	drivers(6)
	eq(W.UI.HomeView(), "where", "Simple mode opens on Where to?")
	mages(W, 1)
	w:advance(1)
	local card = s.content.wuberEatsCard
	ok(not (card and H.visible(card)), "a Mage and no order: nothing")
	mages(W, 1, { id = "o", role = "buyer", state = "accepted", mage = "ida", mageName = "Ida", rows = {}, fee = 1500, at = 0, acceptedAt = 0 })
	w:advance(1)
	card = s.content.wuberEatsCard
	ok(card and card.live:IsVisible() and card.live.title:GetText():find("Ida", 1, true), "an order on its way: one row says so")
	ok(not H.visible(card.orderWater), "and no other button of Wuber Eats")
	r:clickOn(s.where.tiles[1]) -- (3.0.0: the player picks the town)
	w:advance(1)
	ok(H.visible(s.where.go) and s.where.go.place ~= nil, "the way to a summon is as it was")
	r:clickOn(card.live)
	w:advance(1)
	eq(W.UI.state.tab, "Eats", "the row leads to the Eats tab")
	r:clickOn(W.UI.state.tabs[1].button)
	w:advance(1)
	eq(W.UI.HomeView(), "where", "the Ride tab: back on Where to?")
	ok(H.visible(card.live), "with the row as it was")
	mages(W, 1)
	w:advance(1)
	ok(not H.visible(card), "the order is over: the row has gone")
	done(w)
end)

test("v3 home: a look at Home during a ride has the way back to it, on Where to? as on the list", function()
	for _, simple in ipairs({ true, false }) do
		local w, r, W, s = open({ simple = simple, drivers = 3 })
		W.ride = { id = "r1", driver = "Driver1", driverKey = "driver1", dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
		W.UI.state.peek = "r1"
		W.UI.Show("home")
		w:advance(1)
		eq(W.UI.HomeView(), simple and "where" or "list")
		local way = simple and s.shelf.way or s.parts.way
		ok(H.visible(way), "the way back shows")
		r:clickOn(way)
		w:advance(1)
		eq(W.UI.state.screen, "found", "and leads to the ride")
		done(w)
	end
end)

test("v3 home: opening Home asks for no Mages (24 Dec: only the Eats tab does)", function()
	for _, simple in ipairs({ true, false }) do
		local w, r, W, s = open({ simple = simple, drivers = 2 })
		W.UI.Toggle(false)
		w:advance(2)
		local asked = 0
		W.db.eatsOff = false
		W.Eats.AskMages = function() asked = asked + 1 return true end
		W.UI.Toggle(true)
		w:advance(3)
		eq(W.UI.HomeView(), simple and "where" or "list")
		for _ = 1, 40 do W.UI.Refresh(true) w:advance(1) end
		eq(asked, 0, simple and "Simple" or "Advanced")
		done(w)
	end
end)

test("v3 home: nobody online: the bare strip over the words gives way before the last line of the page goes out of sight", function()
	local w, r, W, s = open()
	W.UI.Share.Hears = function() return "GUILD" end -- (somebody to tell: the page's last line)
	W.UI.Refresh(true)
	w:advance(0.5)
	local both, last, high = 0, s.parts.recruit, 0
	ok(last and last:IsVisible(), "the page's last words")
	function last.Fit(self, wide) -- (words of this height in their place)
		self:SetSize(wide, high)
		return high
	end
	for n = 20, 400, 6 do
		high = n
		W.UI.Refresh(true)
		w:advance(0.2)
		local spot, over = s.parts.empty.spot:GetHeight(), s.clip.max or 0
		ok(over < 0.5 or spot <= 1.5, ("%d more: the page is %.1f too tall, and %.1f stand empty"):format(n, over, spot))
		if spot > 1.5 and spot < 11.5 then both = both + 1 end
	end
	ok(both > 0, "the strip gave a part of itself somewhere on the way")
	ok((s.clip.max or 0) > 1, "and in the end the page scrolls")
	done(w)
end)

test("v3 home: a list that is scrolled away ends a little under the head, and at rest its first block stands no lower than before", function()
	local w, _, W, s = open({ drivers = 14 })
	local _, first = rowsInSight(W, s)
	ok(s.head:GetBottom() - s.clip:GetTop() >= 5, "clear of the head: " .. (s.head:GetBottom() - s.clip:GetTop()))
	ok(s.clip:GetTop() - first <= 18, "the first row: " .. (s.clip:GetTop() - first))
	done(w)
end)

test("v3 home: words in the middle of the page break into even lines: none ends in a word by itself", function()
	local w, _, W, s = open({ drivers = 2 })
	W.UI.state.filter = { place = "Gadgetzan", text = "Gadgetzan" }
	W.UI.Refresh(true)
	w:advance(1)
	local fs = s.parts.empty.line
	ok(fs:IsVisible(), "the line shows")
	local was = H.textMetrics
	H.textMetrics = dofile((H.root or T.root or "."):gsub("\\", "/") .. "/tools/preview/textlayout.lua") -- (words wrap as in the game)
	fs:SetText("Nobody goes there yet. Drivers see what you'd like to pay, and the first one who opens tells you.")
	local full = s.parts.empty:GetWidth()
	s.parts.empty.words:Fit(full)
	local wide, high, lines = fs:GetWidth(), fs:GetStringHeight(), fs:GetNumLines()
	fs:SetWidth(full)
	local least = fs:GetNumLines()
	fs:SetWidth(wide - 6)
	local narrower = fs:GetNumLines()
	H.textMetrics = was
	ok(least > 1, "on more than one line")
	ok(high > 0 and lines == least, "no line more than it needs: " .. lines .. " for " .. least)
	eq(({ fs:GetPoint(1) })[1], "TOP", "it stands in the middle")
	ok(narrower > lines, "and no wider than its lines: " .. wide .. " of " .. full)
	done(w)
end)
