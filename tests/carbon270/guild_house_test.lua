-- Guild rides on the house (2.8.2): the driver's "Guild rides on the house" setting (Settings, Driving; off by
-- default). The driver's Wuber checks its live guild roster as it takes a Wuber request; a rider of its own guild
-- rides as a gift (no fare, no pay step), told with S "gift" plus the note "g". The rider can still tip with
-- BALLER MODE, which counts as a tip; the driver's log keeps one 0g line per guild ride.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local DRIVER, RIDER = "Ana Smith", "Wuber TestCharacter"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- driverGuild / riderGuild: the game's guild of each character (nil: none); on: the driver's setting
local function scene(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:player(DRIVER).guild = opts.driverGuild
	w:player(RIDER).guild = opts.riderGuild
	w:advance(15)
	local DR = d.W.Drive
	if opts.on then DR.SetOpt("guildHouse", true) end
	if opts.before then opts.before(w, d, r) end
	DR.SetOpen(true)
	w:advance(8)
	local toasts = {}
	local toast = r.W.UI.Toast
	-- stub: the real toast, its text counted too (the fake game draws it but keeps no list of what it said)
	r.W.UI.Toast = function(text, ...)
		toasts[#toasts + 1] = tostring(text)
		return toast(text, ...)
	end
	return { w = w, d = d, r = r, DR = DR, toasts = toasts }
end

local function request(s)
	ok(s.r.W.RequestRide(key(DRIVER)), "requested")
	s.w:advance(9)
	s.c = s.DR.customers[key(RIDER)]
	ok(s.c and s.c.wuberRide, "the driver took the Wuber ride")
	return s.c
end

local function summonAndLand(s)
	s.DR.SetState(s.c, "summoning")
	s.c.tries = 1
	s.DR.Changed()
	s.w:advance(3)
	s.w:move(RIDER, "Undercity")
	s.w:advance(5)
end

local function payWhispers(s)
	local n = 0
	for _, p in ipairs(s.DR.Pending()) do
		if p.c == s.c and (p.kind == "pay" or p.kind == "short") then n = n + 1 end
	end
	return n
end

local function toasted(s, text)
	for _, t in ipairs(s.toasts) do if t == text then return true end end
	return false
end

-- this window's earnings lines for the rider
local function rideLines(s)
	local out = {}
	for _, line in ipairs(s.d.W.db.drive.log.rides or {}) do
		if tostring(line):find(",Wuber TestCharacter,", 1, true) then out[#out + 1] = line end
	end
	return out
end

test("guild house: the setting is off by default and then nothing changes for a guild rider", function()
	local s = scene({ driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w, DR, r = s.w, s.DR, s.r
	eq(DR.Opt("guildHouse"), false, "off by default")
	eq(s.d.W.DriverBeacon().guildHouse, nil, "the beacon says nothing of it")
	local heard = r.W.drivers[key(DRIVER)]
	ok(heard, "the rider hears the driver")
	eq(heard.guildHouse, nil, "no field 31")
	eq(r.W.GuildRideWith(heard), false, "the rider's screens show the fare")
	local c = request(s)
	ok(not c.guildHouse and not c.gifted, "a normal ride")
	ok((c.price or 0) >= 5000, "at the normal price: " .. tostring(c.price))
	ok((r.W.ride.price or 0) >= 5000, "the rider pays it")
	eq(r.W.ride.guildRide, nil, "no guild ride on the rider's side")
	T.clean(w)
end)

test("guild house: on, a rider of the driver's own guild rides on the house and is told so", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w, DR, r = s.w, s.DR, s.r
	eq(s.d.W.DriverBeacon().guildHouse, true, "the beacon carries the flag")
	local heard = r.W.drivers[key(DRIVER)]
	eq(heard and heard.guildHouse, true, "D field 31 heard")
	eq(r.W.GuildRideWith(heard), true, "the rider's screens say on the house")
	-- (review of PR 1155) the screens ask with their driver view (UI.Driver), which keeps the heard row in raw
	eq(r.W.GuildRideWith(r.W.UI.Driver(key(DRIVER))), true, "the list and request card's driver view too")
	eq(DR.GuildHouseLabel(RIDER), "Guildie: on the house", "the driver's request card words before it is taken")
	local c = request(s)
	eq(c.guildHouse, true, "a guild ride")
	eq(c.gifted, true, "on the gift paths")
	eq(DR.Due(c), 0, "nothing due")
	eq(DR.GuildHouseLabel(RIDER), "Guildie: on the house", "the driver's words for the row")
	w:advance(3)
	local ride = r.W.ride
	eq(ride.gifted, true, "the rider's Wuber got the gift")
	eq(ride.guildRide, true, "with the guild note")
	eq(ride.price, 0, "nothing to pay")
	ok(toasted(s, "Ana's guild ride: on the house"), "the rider is told it is a guild ride")
	eq(r.W.UI.PayTotal(r.W.UI.RideView and r.W.UI.RideView() or ride), 0, "the pay total is 0")
	T.clean(w)
end)

test("guild house: on, a rider of another guild pays the normal price", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Day Shift" })
	local heard = s.r.W.drivers[key(DRIVER)]
	eq(heard and heard.guildHouse, true, "the driver says guild rides are on the house")
	eq(s.r.W.GuildRideWith(heard), false, "but not for this rider: another guild")
	eq(s.DR.GuildHouseLabel(RIDER), nil, "no words on the driver's card")
	local c = request(s)
	ok(not c.guildHouse and not c.gifted, "a normal ride")
	ok((s.r.W.ride.price or 0) >= 5000, "the rider pays the fare")
	T.clean(s.w)
end)

test("guild house: on, a rider with no guild, or a driver with no guild, never matches", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = nil })
	eq(s.r.W.GuildRideWith(s.r.W.drivers[key(DRIVER)]), false, "a rider with no guild sees the fare")
	local c = request(s)
	ok(not c.guildHouse, "a rider with no guild pays")
	T.clean(s.w)
	local s2 = scene({ on = true, driverGuild = nil, riderGuild = "Night Shift" })
	eq(s2.d.W.InMyGuild(RIDER), false, "a driver with no guild has no guildies")
	local c2 = request(s2)
	ok(not c2.guildHouse, "so the rider pays")
	T.clean(s2.w)
end)

test("guild house: the check is at accept time; a guild change mid-ride changes nothing", function()
	-- left the guild after the ride was taken: the promise stands
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local c = request(s)
	eq(c.guildHouse, true, "taken as a guild ride")
	s.w:player(RIDER).guild = nil
	s.w:advance(5)
	eq(c.guildHouse, true, "still a guild ride")
	eq(s.DR.Due(c), 0, "still nothing due")
	eq(s.r.W.ride.price, 0, "the rider still owes nothing")
	T.clean(s.w)
	-- joined the guild after the ride was taken: the fare stands
	local s2 = scene({ on = true, driverGuild = "Night Shift", riderGuild = nil })
	local c2 = request(s2)
	ok(not c2.guildHouse, "taken as a normal ride")
	s2.w:player(RIDER).guild = "Night Shift"
	s2.w:advance(5)
	ok(not c2.guildHouse and not c2.gifted, "still a normal ride")
	ok((s2.r.W.ride.price or 0) >= 5000, "the fare stands")
	T.clean(s2.w)
	-- the setting switched off mid-ride: the ride taken on the house stays so
	local s3 = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local c3 = request(s3)
	s3.DR.SetOpt("guildHouse", false)
	s3.w:advance(3)
	eq(c3.guildHouse, true, "the taken ride stays on the house")
	eq(s3.DR.Due(c3), 0, "nothing due")
	T.clean(s3.w)
end)

test("guild house: an old rider who never hears the gift is still on the house on the driver's side", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	-- a rider's Wuber before 2.7.0 drops S "gift": nothing of it reaches the rider here
	local sent = 0
	-- stub: the gift is counted but never sent, as a rider before 2.7.0 drops S "gift" (the fake game's riders are all 2.8.2)
	s.d.W.SendGift = function() sent = sent + 1 return true end
	local c = request(s)
	ok(sent > 0, "the driver's Wuber tells it as a gift")
	eq(c.guildHouse, true, "a guild ride")
	summonAndLand(s)
	s.w:advance(40)
	eq(s.DR.Due(c), 0, "nothing due")
	eq(payWhispers(s), 0, "no pay reminder, no short whisper")
	local lines = rideLines(s)
	eq(#lines, 1, "one earnings line")
	ok(lines[1] and lines[1]:find(",g,0$"), "a guild ride at 0g: " .. tostring(lines[1]))
	ok(lines[1] and lines[1]:match("^%d+,0,"), "0g on it")
	T.clean(s.w)
end)

test("guild house: landed with nothing to pay, the rider's ride ends by itself and is no unpaid ride", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local c = request(s)
	s.w:advance(3)
	summonAndLand(s)
	local ride = s.r.W.ride
	eq(ride.state, "arrived", "it waits on the pay card (BALLER MODE may still tip)")
	s.w:advance(100)
	eq(ride.state, "done", "then it is done by itself")
	ok(not ride.unpaid, "never unpaid")
	local trip = s.r.W.db.rides[#s.r.W.db.rides]
	ok(trip and trip.guild, "kept as a guild ride")
	eq(trip.price, 0, "with no fare")
	eq(s.w.tradeOpens or 0, 0, "no trade opened")
	-- the driver: one ride, 0g, no tip
	local ever = s.DR.Stats()
	eq(ever.rides, 1, "the ride counts once")
	eq(ever.copper, 0, "no gold")
	eq(ever.tips, 0, "no tip")
	local totals = s.DR.LogTotals(0)
	eq(totals.rides, 1, "one ride in the log")
	eq(totals.tips, 0, "no tip in the log")
	ok(c.guildCounted, "counted")
	T.clean(s.w)
end)

test("guild house: BALLER MODE on a guild ride is a +5g tip and counts only as a tip", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w, r, d, DR = s.w, s.r, s.d, s.DR
	local c = request(s)
	w:advance(3)
	summonAndLand(s)
	local ride = r.W.ride
	eq(ride.state, "arrived", "on the pay card")
	local okB, on = r.W.SetBaller(true)
	ok(okB and on, "BALLER MODE can be pressed on a guild ride")
	eq(r.W.UI.PayTotal(ride), 50000, "+5g is all there is to type")
	w:advance(100)
	eq(ride.state, "arrived", "with BALLER MODE on it waits for the trade")
	w:advance(2)
	ok(c.baller, "the driver heard BALLER MODE")
	ok(w:openTrade(d.player, r.player), "trade open")
	w:advance(1)
	w:tradeMoney(r.player, 50000)
	w:tradeAccept(d.player)
	w:tradeAccept(r.player)
	w:advance(5)
	eq(ride.state, "done", "paid: done")
	ok(ride.paid and ride.paid >= 50000, "the tip went")
	local trip = r.W.db.rides[#r.W.db.rides]
	ok(trip and trip.baller and trip.guild, "a BALLER guild ride in the trips")
	local ever = DR.Stats()
	eq(ever.rides, 1, "one ride")
	eq(ever.copper, 50000, "the 5g")
	eq(ever.tips, 50000, "all of it a tip")
	local lines = rideLines(s)
	eq(#lines, 1, "still one line for the ride")
	ok(lines[1] and lines[1]:match("^%d+,50000,") and lines[1]:find(",g,0$"), "its gold raised: " .. tostring(lines[1]))
	local totals = DR.LogTotals(0)
	eq(totals.rides, 1, "one ride in the log")
	eq(totals.tips, 50000, "the tip in the log")
	T.clean(w)
end)

-- (review of PR 1155) the pay card's button on a guild ride with BALLER MODE on and the trade open asks for the +5g
-- (before: it checked the fare alone, 0 on a guild ride, and kept saying it waited for the driver to trade)
local function actionLabel(W)
	W.UI.Show("found")
	local s = type(W.UI.state) == "table" and type(W.UI.state.screens) == "table" and W.UI.state.screens.found
	if type(s) ~= "table" then return nil end
	if type(s.update) == "function" then s.update() end
	local a = s.action
	if type(a) ~= "table" then return nil end
	local fs = a.label or a.text
	if type(fs) == "table" and type(fs.GetText) == "function" then return fs:GetText() end
	if type(a.GetText) == "function" then return a:GetText() end
	return nil
end

test("guild house: BALLER MODE on and the trade open, the pay card's button says to type the +5g", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w, r, d = s.w, s.r, s.d
	request(s)
	w:advance(3)
	summonAndLand(s)
	ok(r.W.SetBaller(true), "BALLER MODE on")
	w:advance(2)
	ok(w:openTrade(d.player, r.player), "trade open")
	w:advance(1)
	local label = actionLabel(r.W)
	eq(label, r.W.Lf("Type %s, click Trade", r.W.Money(50000)), "the button asks for the tip")
	T.clean(w)
end)

-- (review of PR 1155) a guild ride counted when it landed is not counted again by a PAID heard after the rider left
test("guild house: a tip PAID after the guild rider left the group does not count the ride twice", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w, DR = s.w, s.DR
	local c = request(s)
	w:advance(3)
	summonAndLand(s)
	ok(c.guildCounted, "counted when it landed")
	eq(DR.session.rides, 1, "one ride this session")
	w:leave(RIDER)
	w:advance(2)
	ok(DR.customers[c.key] ~= c, "the rider is off the list")
	DR.Apply("PAID", DRIVER, RIDER, 50000)
	w:advance(1)
	eq(DR.session.rides, 1, "still one ride")
	T.clean(w)
end)

-- (review of PR 1155) the 90 s wait goes on after a trade opened and closed (the ride is "paying") and after a reload
test("guild house: an opened and cancelled trade does not stop the guild ride ending by itself", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w, r, d = s.w, s.r, s.d
	request(s)
	w:advance(3)
	summonAndLand(s)
	local ride = r.W.ride
	eq(ride.state, "arrived", "on the pay card")
	ok(w:openTrade(d.player, r.player), "trade open")
	w:advance(1)
	eq(ride.state, "paying", "the open trade moved it on")
	w:tradeCancel(r.player)
	w:advance(100)
	eq(ride.state, "done", "done by itself all the same")
	ok(not ride.unpaid, "never unpaid")
	T.clean(w)
end)

test("guild house: a reload on the pay card keeps the guild ride's wait", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w = s.w
	request(s)
	w:advance(3)
	summonAndLand(s)
	eq(s.r.W.ride.state, "arrived", "on the pay card")
	local r2 = w:reload(s.r)
	w:advance(1)
	local ride = r2.W.ride
	ok(ride and ride.guildRide, "the guild ride came back")
	eq(ride and ride.state, "arrived", "on the pay card again")
	w:advance(100)
	eq(ride and ride.state, "done", "done by itself after the reload too")
	ok(not ride.unpaid, "never unpaid")
	T.clean(w)
end)

-- (review of PR 1155) a guild ride never redeems a raincheck (the driver's book skips it), so the card offers none
test("guild house: the request card hides Use raincheck on a guild ride", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local r = s.r
	local R = r.W.Raincheck
	ok(type(R) == "table", "the rider's raincheck book")
	-- stub: a held raincheck for this driver (the book's own path to one is a failed paid ride, far from this test)
	R.ForDriver = function() return "rc-1", 5000 end
	local function rcShown()
		r.W.UI.Show("confirm", key(DRIVER))
		local sc = r.W.UI.state.screens.confirm
		if type(sc.update) == "function" then sc.update() end
		if type(r.W.UI.RefreshNow) == "function" then r.W.UI.RefreshNow() end
		return sc.rc and sc.rc:IsShown() and true or false
	end
	eq(rcShown(), false, "no raincheck toggle on a guild ride")
	local sc = r.W.UI.state.screens.confirm
	eq(sc.card and sc.card.price and sc.card.price:GetText(), "", "the card shows no fare (no stub: the real guild check)")
	-- control: the same card for a driver whose rides are not on the house shows it
	r.W.GuildRideWith = function() return false end -- stub: not a guild ride
	eq(rcShown(), true, "the toggle shows on a paid ride")
	T.clean(s.w)
end)

-- the game's guild events clear the rider's kept answer at once (fake: World:setGuild fires them)
test("guild house: leaving the guild is heard at once, not after the 30 s the answer is kept", function()
	local s = scene({ on = true, driverGuild = "Night Shift", riderGuild = "Night Shift" })
	local w, r = s.w, s.r
	local heard = r.W.drivers[key(DRIVER)]
	eq(r.W.GuildRideWith(heard), true, "on the house")
	-- control: a guild change no event tells of keeps the kept answer
	w:player(RIDER).guild = nil
	eq(r.W.GuildRideWith(heard), true, "kept for 30 s")
	w:player(RIDER).guild = "Night Shift"
	-- the rider leaves: PLAYER_GUILD_UPDATE
	ok(w:setGuild(RIDER, nil), "the rider left the guild")
	eq(r.W.GuildRideWith(heard), false, "heard at once")
	ok(w:setGuild(RIDER, "Night Shift"), "and joined again")
	eq(r.W.GuildRideWith(heard), true, "on the house again")
	-- the driver leaves: the rider's roster changes (GUILD_ROSTER_UPDATE)
	ok(w:setGuild(DRIVER, nil), "the driver left the guild")
	eq(r.W.GuildRideWith(heard), false, "the rider hears it at once")
	T.clean(w)
end)
