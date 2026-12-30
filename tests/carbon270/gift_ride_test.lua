-- Gift ride (2.7.0): the big button's after-ride Skip becomes "Gift ride" (main window and the small console), a
-- driver can gift at any point of a ride, and a 2.7.0 rider is told: no fare, no trade, no reminder.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local DRIVER, RIDER = "Ana Smith", "Wuber TestCharacter"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function scene()
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	d.W.Drive.SetOpen(true)
	w:advance(8)
	ok(r.W.RequestRide(key(DRIVER)), "requested")
	w:advance(9)
	local DR = d.W.Drive
	local c = DR.customers[key(RIDER)]
	ok(c and c.wuberRide, "the driver took the Wuber ride")
	local toasts = {}
	local toast = r.W.UI.Toast
	r.W.UI.Toast = function(text, ...)
		toasts[#toasts + 1] = tostring(text)
		return toast(text, ...)
	end
	local s = { w = w, d = d, r = r, DR = DR, c = c, toasts = toasts }
	local G = r.W.Mod("UI.Gift")
	local play = G.Play
	G.Play = function(ride, ...)
		s.moment = G.Data(ride).who
		return play(ride, ...)
	end
	return s
end

local function summoning(s)
	s.DR.SetState(s.c, "summoning")
	s.c.tries = 1
	s.DR.Changed()
	s.w:advance(3)
end

local function land(s)
	s.w:move(RIDER, "Undercity")
	s.w:advance(5)
end

local function told(s)
	for _, t in ipairs(s.toasts) do
		if t == "Ana gifted you this ride!" then return true end
	end
	return s.moment == "Ana gave you this ride" -- (3.0.0) the gift's own moment (UI.Gift) says it
end

local function payWhispers(s)
	local n = 0
	for _, p in ipairs(s.DR.Pending()) do
		if p.c == s.c and (p.kind == "pay" or p.kind == "short") then n = n + 1 end
	end
	return n
end

test("gift ride: gifting a landed rider stops the reminder, the block and any earnings, and can be done again", function()
	local s = scene()
	local w, DR = s.w, s.DR
	summoning(s)
	land(s)
	eq(s.c.state, "arrived", "landed")
	w:advance(30)
	ok(payWhispers(s) > 0, "before the gift the driver is reminded to ask for the fare")
	ok(DR.GiftRide(s.c), "gifted")
	eq(s.c.gifted, true, "the ride carries the gift mark")
	eq(DR.Due(s.c), 0, "nothing due")
	eq(payWhispers(s), 0, "no pay or short whisper")
	eq(DR.GiftRide(s.c), false, "a gifted ride is not gifted twice")
	eq(DR.session.copper, 0, "nothing earned")
	-- the same customer again: the book's stamp is no limit
	DR.SetGifted(s.c.name)
	DR.ResetRide(s.c)
	DR.SetState(s.c, "queued")
	ok(DR.GiftRide(s.c), "their next ride can be a gift too")
	T.clean(w)
end)

test("gift ride: the big button's Skip reads Gift ride once the ride is under way, on the window and the small console", function()
	local s = scene()
	local w, d, DR = s.w, s.d, s.DR
	local Dr = d.W.Driver
	d.W.db.advanced = true
	d.W.Fire("SETTINGS", "advanced")
	w:advance(2)
	local function mini() return d.env.WuberDriveMini end
	ok(mini() and mini():IsShown(), "the small console is up")
	eq(Dr.PillKind(), "skip", "not under way yet: Skip")
	ok(mini().skip:IsShown(), "the driving bar has Skip")
	ok(mini().gift and mini().gift:IsShown(), "the driving bar has Gift for a giftable rider")
	summoning(s)
	land(s)
	w:advance(30)
	eq(Dr.PillKind(), "gift", "under way: Gift ride")
	ok(mini().skip:IsShown(), "Skip stays shown on the driving bar")
	ok(mini().gift:IsShown(), "Gift is shown on the driving bar")
	d.W.UI.Show("drive")
	w:advance(2)
	local con = Dr.ui.console
	ok(con.skip:IsVisible(), "the window's pill")
	eq(con.skip.label:GetText(), "Gift ride", "the window's word")
	d.env.WuberFrame:Hide()
	w:advance(2)
	d:clickOn(mini().gift)
	w:advance(2)
	eq(s.c.gifted, true, "the driving bar's Gift click gifts")
	ok(DR.customers[key(RIDER)] == s.c, "and drops nobody")
	eq(Dr.PillKind(), nil, "nothing left to gift or skip")
	-- (3.0.0) both stay on the bar at all times (the owner: "always in sight"): what can't be used is off, and says why
	ok(mini().gift:IsShown() and mini().gift.inactive, "so the driving bar's Gift ride is off")
	ok(mini().skip:IsShown() and not mini().skip.inactive, "and Skip can take them off the list: nothing is owed")
	T.clean(w)
end)

test("gift ride: the row menu gifts a rider who is still waiting", function()
	local s = scene()
	local w, d = s.w, s.d
	d.W.db.advanced = true
	d.W.UI.Show("drive")
	w:advance(2)
	d.W.Driver.OpenMenu(s.c)
	w:advance(1)
	local sheet = d.W.Driver.ui.sheets.menu
	local btn = sheet.items.custnote.gift
	eq(btn.label:GetText(), "Gift ride", "the menu's word for a ride under way or waiting")
	d:clickOn(btn)
	w:advance(1)
	eq(s.c.gifted, true, "gifted")
	T.clean(w)
end)

test("gift ride: gifted before the summon, the rider is told and no trade is ever opened", function()
	local s = scene()
	local w, r, DR = s.w, s.r, s.DR
	ok(DR.GiftRide(s.c), "gifted")
	w:advance(3)
	local ride = r.W.ride
	eq(ride.gifted, true, "the rider's Wuber got the mark")
	eq(ride.price, 0, "nothing to pay")
	ok(told(s), "the rider is told")
	summoning(s)
	land(s)
	w:advance(40)
	eq(w.tradeOpens or 0, 0, "no trade opened")
	eq(ride.state, "done", "the ride is over")
	ok(not ride.unpaid, "not unpaid")
	local trip = r.W.db.rides[#r.W.db.rides]
	ok(trip and trip.gift, "kept as a gift")
	eq(trip.price, 0, "with no fare")
	eq(payWhispers(s), 0, "no reminder")
	eq(DR.RankCount(), 1, "it counts as a summon like any landed ride")
	T.clean(w)
end)

test("gift ride: a trade already open for the ride is closed on the rider's side", function()
	local s = scene()
	local w, r, d, DR = s.w, s.r, s.d, s.DR
	summoning(s)
	w:move(RIDER, "Undercity")
	ok(w:openTrade(d.player, r.player), "a trade is open")
	w:advance(0.5)
	ok(r.player.trade, "open on the rider")
	ok(DR.GiftRide(s.c), "gifted")
	w:advance(3)
	ok(not r.player.trade, "closed")
	ok(not r.W.ride.unpaid, "not unpaid")
	T.clean(w)
end)

test("gift ride: gifted after arriving, the rider's ride ends with no reminder", function()
	local s = scene()
	local w, r, DR = s.w, s.r, s.DR
	summoning(s)
	land(s)
	ok(r.W.ride.state == "arrived" or r.W.ride.state == "paying", "the rider has landed and owes: " .. r.W.ride.state)
	ok(DR.GiftRide(s.c), "gifted")
	w:advance(5)
	eq(r.W.ride.state, "done", "over")
	ok(not r.W.ride.unpaid, "not unpaid")
	ok(told(s), "told")
	eq(payWhispers(s), 0, "no reminder")
	T.clean(w)
end)

test("gift ride: the driver's Wuber whispers nothing of its own for a gift", function()
	local s = scene()
	local w, DR = s.w, s.DR
	local function chats() return #w:whispersTo(RIDER) end
	w:advance(10)
	local before = chats()
	ok(DR.GiftRide(s.c), "gifted")
	w:advance(10)
	eq(chats(), before, "no chat whisper")
	T.clean(w)
end)
