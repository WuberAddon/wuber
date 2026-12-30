-- #920: Last ride closed the service the moment the last rider paid, before the thank-you whisper (and the
-- "remove right after thank you" uninvite) had had their click. The whole finish runs first, then it closes.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, DAN, SPOT = "Ana Smith", "Dan Rider", "Orgrimmar"

-- A driver with one rider who was invited, joined and summoned here, then Last ride on.
local function lastRide(setup)
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10 })
	w:addBot(DAN, { spot = "Thunder Bluff", acceptsInvites = true })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	if setup then setup(DR) end
	ok(DR.SetOpen(true), "driver open")
	w:advance(2)
	w:botWhisper(DAN, a, "summon pls")
	w:advance(3)
	local c = DR.Find(DAN)
	ok(c and c.state == "joined", "Dan joined")
	return w, a, DR, c
end

local function arrive(w, c)
	c.tries = 1
	w:move(DAN, SPOT)
	w:advance(3)
	eq(c.state, "arrived", "Dan arrived")
end

local function pays(w, a, copper)
	ok(w:openTrade(w:player(DAN), a), "trade opened")
	w:advance(0.3)
	w:typeTradeMoney(w:player(DAN), math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100)
	w:tradeAccept(w:player(DAN))
	w:advance(0.3)
	local b = a.env.WuberDriveButton
	if a.W.Drive.Find(DAN).state == "arrived" then a:clickOn(b) end -- the trade's Accept, on the big button
	w:advance(2)
end

local function press(w, a)
	local b = a.env.WuberDriveButton
	ok(b and H.visible(b), "the big button")
	a:clickOn(b)
	w:advance(2)
end

-- The whispers Ana sent Dan from now on.
local function newWhispers(w, before)
	return #w:whispersTo(DAN) - before
end

test("#920 last ride: the thank-you goes out and the rider is removed before the service closes", function()
	local w, a, DR, c = lastRide(function(DR) DR.opts().kickNow = true end)
	arrive(w, c)
	ok(DR.SetLastRide(true), "Last ride on")
	local before = #w:whispersTo(DAN)
	pays(w, a, c.price)
	eq(c.state, "paid", "Dan paid")
	ok(DR.IsOpen(), "still open: the thank-you is owed")
	press(w, a)
	eq(newWhispers(w, before), 1, "one thank-you whisper")
	for _ = 1, 3 do
		if DR.Find(DAN) then
			press(w, a)
			w:advance(9)
		end
	end
	eq(DR.Find(DAN), nil, "Dan's row is removed")
	ok(not DR.IsOpen(), "then the service closes")
	eq(DR.LastRide(), false, "Last ride cleared")
	T.clean(w)
end)

test("#920 last ride: with the default removal it closes right after the thank-you", function()
	local w, a, DR, c = lastRide()
	arrive(w, c)
	ok(DR.SetLastRide(true), "Last ride on")
	pays(w, a, c.price)
	ok(DR.IsOpen(), "still open: the thank-you is owed")
	press(w, a)
	eq(c.thanked, true, "thanked")
	eq(w:player(DAN).group, nil, "the same click took the rider out of the group (3.0.0)")
	ok(not DR.IsOpen(), "closed with that one click")
	T.clean(w)
end)

test("#920 last ride: a gift ride is removed before the service closes", function()
	local w, a, DR, c = lastRide(function(DR) DR.opts().kickNow = true end)
	ok(DR.SetLastRide(true), "Last ride on")
	ok(DR.GiftRide(c, true), "Gift ride")
	arrive(w, c)
	ok(DR.IsOpen(), "still open: the rider is still to be removed")
	press(w, a)
	w:advance(3)
	eq(DR.Find(DAN), nil, "Dan's row is removed")
	ok(not DR.IsOpen(), "then the service closes")
	T.clean(w)
end)

test("#920 last ride: a thanked rider who has left holds nothing, and the row goes at close", function()
	local w, a, DR, c = lastRide()
	arrive(w, c)
	ok(DR.SetLastRide(true), "Last ride on")
	-- thanked and already out of the group, before the riders' clock has taken the row off
	c.state, c.thanked = "done", true
	DR.units[c.key] = nil
	eq(DR.LastRideOwed(), 0, "nothing left to do for this rider")
	ok(DR.CheckLastRide(), "closes at once")
	ok(not DR.IsOpen(), "closed")
	eq(DR.Find(DAN), nil, "no row left behind")
	T.clean(w)
end)
