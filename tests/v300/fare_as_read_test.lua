-- 3.0.0: a rider never owes more than the button said, where a guild ride on the house is asked first. The driver may have switched that
-- off a moment before the click, and messages are late or lost, or the rider's game reloads: the ride stands only once the driver's yes
-- names a fare the rider has read, or the driver's word says that it is a gift (Net.Rides r.fareToCome).
--   Ana Smith  drives, in Dan's guild, usual fare 3g 37s
--   Bea Jones  drives to the same place for 1g 20s, in another guild
--   Dan        rides
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN, LOCK, BEA, HOME = G.DAN, G.LOCK, G.BEA, G.HOME
local ANA, JONES = G.key(LOCK), G.key(BEA)
local MOST = 12000 -- (Bea's fare: "Free, or up to 1g 20s")

-- one group invite is open at a time, for a minute; who comes second hears "already in a group"
local function oneInvite(w)
	local real = w.invite
	w.invite = function(self, client, name)
		local p = self:player((name:gsub("%-", " ")))
		if p and p.pendingInvite then
			self:after(0.2, function() client:fire("CHAT_MSG_SYSTEM", ("%s is already in a group."):format(p.name)) end, client, "invite answer")
			return
		end
		local inviter = client.player
		real(self, client, name)
		if p and p.pendingInvite == inviter then
			local mark = {}
			p.boxMark = mark
			self:after(60, function() if p.boxMark == mark and p.pendingInvite == inviter then self:withdrawInvite(inviter, p) end end, client, "invite ran out")
		end
	end
end
local function scene(o)
	local s = G.scene(o or { wuber = true })
	oneInvite(s.w)
	return s
end
local function bea(s, price, guild)
	local b = s.w:addClient(BEA, { spot = HOME, class = "WARLOCK", shards = 10, version = G.VER })
	b.W.Char().frontDoor = true
	b.W.Char().price = price
	if guild then s.w:player(BEA).guild = G.OURS end
	s.w:advance(12)
	if guild then b.W.Drive.SetOpt("guildHouse", true) end
	b.W.Drive.SetOpen(true)
	s.w:advance(10)
	return b
end
local function off(s) s.d.W.Drive.SetOpt("guildHouse", false) end
-- Dan clicks the button of the place's page; `before` runs just before it
local function click(s, before)
	local W = s.r.W
	W.UI.Show("place", HOME)
	s.w:advance(2.5)
	W.UI.RefreshNow()
	s.w:advance(3)
	if before then before(s) end
	s.r:clickOn(W.UI.SlotButtons().request)
end
-- Ana's messages of these kinds are lost, or come `secs` later. -> the way past it
local function lose(s, kinds)
	local real = s.d.W.SendTo
	s.d.W.SendTo = function(to, kind, ...) if kinds == "all" and kind ~= "D" or kinds ~= "all" and kinds[kind] then return true end return real(to, kind, ...) end
	return function(...) return real(DAN, ...) end
end
local function late(s, secs)
	local W = s.d.W
	local real = W.SendTo
	W.SendTo = function(to, kind, ...)
		if kind ~= "A" and kind ~= "S" then return real(to, kind, ...) end
		local a, n = { ... }, select("#", ...)
		W.After(secs, function() real(to, kind, unpack(a, 1, n)) end)
		return true
	end
end
-- time goes by; at no second is Dan bound to more than the button said
local function go(s, secs, most, what)
	for i = 1, secs do
		s.w:advance(1)
		local r = s.r.W.ride
		ok(not (s.r.W.RideActive() and r.state ~= "requesting" and (r.price or 0) > most), (what or "") .. " bound to more than was read: " .. tostring(r and r.state) .. " at " .. tostring(r and r.price) .. ", after " .. i .. " s")
	end
end
local function with(s, key, price, what)
	local r = s.r.W.ride
	ok(s.r.W.RideActive() and r.driverKey == key and s.r.W.InGroup(), (what or "") .. ": rides with " .. key .. ": " .. tostring(r and r.state) .. ", " .. tostring(r and r.driverKey))
	eq(r.price, price, (what or "") .. ": the fare")
end
local function over(s, state, reason)
	eq(s.r.W.ride and s.r.W.ride.state, state, "the ride is over")
	eq(s.r.W.ride.reason, reason, "and why")
end

test("fare as read 300: guild rides switched off just before the click: Ana's yes is not taken, Bea drives for her fare", function()
	local s = scene() bea(s, MOST)
	click(s, off)
	go(s, 12, MOST)
	with(s, JONES, MOST)
end)

test("fare as read 300: a /reload between the request and the yes: the limit is kept, and a free ride stays free", function()
	for _, secs in ipairs({ 0.05, 0.3, 1 }) do
		local s = scene() bea(s, MOST)
		late(s, 4)
		click(s, off)
		s.w:advance(secs)
		s.r = s.w:reload(s.r)
		go(s, 20, MOST, "reload after " .. secs)
		over(s, "declined", "price")
		T.clean(s.w)
	end
	local s = scene() bea(s, MOST)
	late(s, 4)
	click(s)
	s.w:advance(0.3)
	s.r = s.w:reload(s.r)
	go(s, 16, 0, "still on the house")
	eq(s.r.W.ride and s.r.W.ride.price, 0, "free")
	eq(s.r.W.ride.fareToCome, nil, "nothing is waited for any more")
end)

test("fare as read 300: the yes is lost and only \"invited\" comes: that is no yes to a fare", function()
	local s = scene() bea(s, MOST)
	lose(s, { A = true })
	click(s, off)
	go(s, 28, MOST)
	with(s, JONES, MOST)
end)

test("fare as read 300: \"On the house\" alone: the next guild driver drives for nothing, and with nobody else the ride is declined", function()
	local s = scene() bea(s, 50000, true)
	click(s, off)
	go(s, 28, 0, "two of the guild")
	with(s, JONES, 0)
	T.clean(s.w)
	s = scene()
	click(s, off)
	go(s, 28, 0, "Ana alone")
	over(s, "declined", "price")
end)

test("fare as read 300: out of the guild between the click and the yes", function()
	local s = scene() bea(s, MOST)
	click(s, function() s.w:player(DAN).guild = nil end)
	go(s, 28, MOST)
	with(s, JONES, MOST)
end)

test("fare as read 300: a free yes that comes late, by 5, 12 or 18 s, still gives the free ride", function()
	for _, secs in ipairs({ 5, 12, 18 }) do
		local s = scene() bea(s, MOST)
		late(s, secs)
		click(s)
		go(s, secs + 3, 0, "late by " .. secs)
		with(s, ANA, 0, "late by " .. secs)
		T.clean(s.w)
	end
end)

test("fare as read 300: Ana's open invite does not keep Bea's out: a yes that is too dear, in a fight too, a no, and no answer at all", function()
	for _, how in ipairs({ "dear", "fight", "no", "silent" }) do
		local s = scene() bea(s, MOST)
		local lost = how == "no" and { A = true, S = true } or how == "silent" and { A = true, S = true, P = true, N = true } or nil
		if lost then lose(s, lost) else late(s, 3) end
		click(s, not lost and off or nil)
		s.w:advance(1)
		if how == "fight" then s.w:enterCombat(s.r) end
		s.w:advance(1)
		ok(s.w:player(DAN).pendingInvite, "control: Ana's invite is open")
		if how == "no" then s.d.W.DeclineRequest(s.r.W.ride.id, "full", DAN) end
		go(s, how == "silent" and 28 or 12, MOST, how)
		with(s, JONES, MOST, how)
		T.clean(s.w)
	end
end)

test("fare as read 300: the invite accepted by hand before the yes: free, or no ride, and the page says why and offers to leave the group", function()
	for _, dear in ipairs({ false, true }) do for _, reload in ipairs({ false, true }) do
		local s = scene() bea(s, MOST)
		local what = (dear and "dear" or "free") .. (reload and ", reload" or "")
		late(s, 5)
		click(s, dear and off or nil)
		s.w:advance(2)
		s.r.env.AcceptGroup()
		s.w:advance(1)
		ok(s.r.W.InGroup(), "control: in Ana's group")
		if reload then s.r = s.w:reload(s.r) end
		go(s, 18, dear and MOST or 0, what)
		if not dear then
			eq(s.r.W.ride.price, 0, what .. ": free")
		else
			over(s, "declined", "price")
			local W = s.r.W
			if not W.UI.IsShown() then W.UI.Toggle() end
			s.w:advance(2)
			local all = table.concat(s.r:visibleTexts(), " | ")
			ok(all:find("Their price has just changed.", 1, true), what .. ": why: " .. all)
			ok(s.r:clickText("Leave group"), what .. ": the button: " .. all)
			s.w:advance(3)
			eq(W.InGroup(), false, what .. ": out of the group")
		end
		T.clean(s.w)
	end end
end)

test("fare as read 300: a ride that got no answer: neither a place in the queue, a step, an invite taken by hand nor a yes at a fare brings it back", function()
	for _, how in ipairs({ "place", "steps", "invite", "yes" }) do
		local s = scene()
		s.d.W.Drive.SetOpt("autoInvite", false)
		local send = lose(s, "all")
		click(s, off)
		s.w:advance(1)
		local id = s.r.W.ride.id
		go(s, 26, 0, how)
		over(s, "timeout")
		if how == "place" then send("P", id, 2, 60)
		elseif how == "steps" then
			send("S", id, "invited")
			go(s, 40, 0, how)
			send("S", id, "summoning")
		elseif how == "invite" then
			s.w:invite(s.d, DAN)
			go(s, 45, 0, how)
			s.r.env.AcceptGroup()
			s.w:advance(1)
			ok(s.r.W.InGroup(), "control: in the group")
		else send("A", id, G.FARE, 5) end
		go(s, 5, 0, how)
		ok(not s.r.W.RideActive(), how .. ": no ride")
		T.clean(s.w)
	end
end)

test("fare as read 300: after \"no answer\" a late yes at the full fare does not open the request again, a free one still gives the ride", function()
	for _, how in ipairs({ "house", "off", "free" }) do -- (house: guild rides are on as far as Dan's game knows; off: it has heard that they are not)
		local s = scene()
		local send = lose(s, "all")
		click(s, how == "off" and off or nil)
		s.w:advance(1)
		local W, id = s.r.W, s.r.W.ride.id
		eq(W.ride.fareToCome, 0, how .. ", control: on the house or not at all")
		go(s, 26, 0, how)
		over(s, "timeout")
		eq(W.GuildRideWith(W.drivers[ANA]) and true or false, how ~= "off", how .. ", control: what Dan's game knows")
		local seen, told = {}, 0
		W.On("RIDE", function() seen[#seen + 1] = tostring(W.ride and W.ride.state) end)
		local real = W.SendTo
		W.SendTo = function(to, kind, ...) if kind == "C" and (...) == id then told = told + 1 end return real(to, kind, ...) end
		send("A", id, how == "free" and 0 or G.FARE, 5)
		for i = 1, 25 do
			go(s, 1, 0, how)
			if how ~= "free" then
				eq(W.ride and W.ride.state, "timeout", how .. ": still over, after " .. i .. " s")
				ok(not W.RideActive(), how .. ": nothing is asked")
			end
		end
		if how == "free" then
			ok(W.RideActive() and W.ride.id == id, "the free ride goes on: " .. W.ride.state)
			eq(W.ride.price, 0, "free")
		else
			eq(table.concat(seen, " "), "", how .. ": no page changes")
			eq(told, 1, how .. ": Ana hears once that nobody waits for it")
		end
		T.clean(s.w)
	end
end)

test("fare as read 300: a yes that names no fare is none, one under the number is taken, and the next ride has no limit left over", function()
	local s = scene()
	local send = lose(s, "all")
	click(s, off)
	s.w:advance(1)
	send("A", s.r.W.ride.id)
	go(s, 3, 0, "no fare named")
	over(s, "declined", "price")
	T.clean(s.w)
	s = scene() bea(s, MOST)
	send = lose(s, "all")
	click(s, off)
	s.w:advance(1)
	eq(s.r.W.ride.fareToCome, MOST, "control: waits for the yes")
	send("A", s.r.W.ride.id, 11000, 5)
	go(s, 3, 11000, "a lower fare")
	local r = s.r.W.ride
	eq(r.driverKey, ANA, "Ana's yes counts")
	eq(r.price, 11000, "at the fare she named")
	eq(r.fareToCome, nil, "nothing is waited for")
	s.r.W.CancelRide()
	s.w:advance(6)
	ok(s.r.W.RequestRide(ANA), "asked on her own page, where her fare stands")
	eq(s.r.W.ride.fareToCome, nil, "no limit")
end)

test("fare as read 300: Ana's game gets its guild list only after her yes, after 3 s and after the request went out again: free all the same", function()
	for _, secs in ipairs({ 3, 12 }) do
		local s = scene()
		click(s, function() G.roster(s, s.d) end)
		go(s, secs, 0, "no list yet")
		s.load()
		go(s, 12, 0, "list after " .. secs)
		with(s, ANA, 0, "list after " .. secs)
		T.clean(s.w)
	end
end)

test("fare as read 300: a ride for the driver's own crew goes on with its steps", function()
	local s = scene()
	local send = lose(s, "all")
	click(s)
	s.w:advance(1)
	local id = s.r.W.ride.id
	send("S", id, "crew")
	s.w:advance(2)
	send("S", id, "invited")
	go(s, 3, 0)
	ok(s.r.W.ride.crewRide and s.r.W.ride.state ~= "requesting", "goes on: " .. s.r.W.ride.state)
end)

test("fare as read 300: \"the same driver once more\" after a free ride, switched off by now", function()
	local s = scene()
	G.ride(s)
	s.w:advance(100)
	G.leave(s)
	s.w:move(DAN, G.FAR)
	s.w:advance(5)
	off(s)
	eq(s.r.W.GuildRideWith(s.r.W.drivers[ANA]), true, "control: the news is not there yet")
	s.r.W.Mod("UI.Rider.Done").Acts.same(ANA)
	eq(s.r.W.ride.state, "requesting", "control: asked")
	go(s, 28, 0)
	over(s, "declined", "price")
end)

test("fare as read 300: a rider of another guild has no such limit, and the ride goes as before", function()
	local s = scene({ wuber = true, guild = G.OTHER }) bea(s, MOST)
	click(s)
	eq(s.r.W.ride.fareToCome, nil, "none")
	go(s, 6, MOST)
	with(s, JONES, MOST)
end)

test("fare as read 300: the yes said once more is free as the first was, and nothing is due while her gift message is lost", function()
	for _, how in ipairs({ "first yes lost", "gift lost", "reload" }) do for _, two in ipairs({ false, true }) do
		local s = scene() if two then bea(s, MOST) end
		local what = how .. (two and ", with Bea" or "")
		local real, yes = s.d.W.SendTo, 0
		s.d.W.SendTo = function(to, kind, id, stage, ...)
			if kind == "A" then yes = yes + 1 end
			if how == "gift lost" and kind == "S" and stage == "gift" or how == "first yes lost" and kind == "A" and yes == 1 then return true end
			return real(to, kind, id, stage, ...)
		end
		click(s)
		if how == "reload" then s.w:advance(0.05) s.r = s.w:reload(s.r) end
		go(s, 16, 0, what)
		with(s, ANA, 0, what)
		T.clean(s.w)
	end end
end)
