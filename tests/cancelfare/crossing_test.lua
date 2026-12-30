-- A rider who calls the ride off, and a caster whose window goes through a /reload in the same summon: two watchers look at that
-- rider once a second (DR.CastWatch: the summon went out; its offWatch: they called off and took one all the same). Only one of them
-- ever settles the ride: the fare is due once, for who refuses never, and a row that came back stays as it came.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local G = dofile(T.dir .. "/lib/went_out.lua")(T)
local P, FARE = G.P, G.FARE

local function callOff(w, who)
	who.r.W.db.autoLeave = false -- (they stay in the group after the cancel, as with a Wuber before 2.9.31; tests/v2931/cancel_test.lua has the others)
	ok(who.r.W.CancelRide(), "called off")
	who.r.W.ClearRide()
	w:advance(1)
end
local function due(who)
	local x = P.row(who.cap, P.RIDER)
	return x and who.cap.W.Drive.Due(x) or 0
end
-- once a second over the next seconds: the row is there, landed, at its fare
local function stays(w, who, when)
	for i = 1, 12 do
		eq(P.rowState(who.cap, P.RIDER), "arrived", when .. ", second " .. i)
		eq(due(who), FARE, when .. ": the fare, second " .. i)
		w:advance(1)
	end
end
local function pays(w, who)
	local had, rides = who.r.player.money, who.cap.W.Drive.session.rides
	P.pay(w, who.cap, who.r, FARE)
	P.idle(w, 10)
	eq(had - who.r.player.money, FARE, "paid once")
	eq(due(who), 0, "nothing is due any more")
	eq(who.cap.W.Drive.session.rides, rides + 1, "one ride")
	w:leave(P.RIDER)
	P.idle(w, 40)
	eq(#who.cap.W.Drive.LeftUnpaidList(), 0, "on no unpaid list")
	eq(who.cap.W.Drive.BlockEntry(P.key(P.RIDER)), nil, "not blocked")
end
local function byHand(w, who)
	who.cap:setTarget(w:player(P.RIDER))
	w:castBy(w:player(P.DRIVER), w.ritualName, who.cap)
	w:advance(4)
end

for _, first in ipairs({ "the call-off", "the /reload" }) do
	test("called off in the summon, and a /reload in it (" .. first .. " first): the summon went out; taken, the fare is due once", function()
		local w = T.newWorld()
		local who = G.booked(w)
		G.castBy(w, who.cap, who)
		if first == "the call-off" then callOff(w, who) end
		who.cap = w:reload(who.cap)
		if first ~= "the call-off" then callOff(w, who) end
		w:advance(1)
		P.portal(w, who.second, who.clicker)
		w:advance(4)
		G.rows(who, "waiting", "the box is up")
		P.takeSummon(w, who.r)
		w:advance(4)
		stays(w, who, "landed")
		pays(w, who)
		T.clean(w)
	end)

	test("called off in the summon, and a /reload in it (" .. first .. " first): refused: nothing is owed, and they are not offered again", function()
		local w = T.newWorld()
		local who = G.booked(w)
		G.castBy(w, who.cap, who)
		if first == "the call-off" then callOff(w, who) end
		who.cap = w:reload(who.cap)
		if first ~= "the call-off" then callOff(w, who) end
		w:advance(1)
		P.portal(w, who.second, who.clicker)
		w:advance(4)
		who.r.env.C_SummonInfo.CancelSummon()
		local had = who.r.player.money
		w:advance(who.cap.W.Drive.WAIT_TTL + 15)
		eq(P.rowState(who.cap, P.RIDER), nil, "off the list")
		w:advance(150)
		w:move(P.RIDER, "Orgrimmar")
		w:advance(10)
		eq(due(who), 0, "came by themselves, later")
		w:leave(P.RIDER)
		P.idle(w, 40)
		eq(#who.cap.W.Drive.LeftUnpaidList(), 0, "on no unpaid list")
		eq(who.cap.W.Drive.BlockEntry(P.key(P.RIDER)), nil, "not blocked")
		eq(who.r.player.money, had, "nothing paid")
		T.clean(w)
	end)
end

test("called off, then summoned by hand and taken: the row that came back is left as it is, also over a /reload, and paid once", function()
	local w = T.newWorld()
	local who = G.booked(w)
	callOff(w, who)
	eq(P.rowState(who.cap, P.RIDER), nil, "control: off the list")
	byHand(w, who)
	P.portal(w, who.second, who.clicker)
	w:advance(2)
	P.takeSummon(w, who.r)
	w:advance(4)
	stays(w, who, "back on the list")
	who.cap = w:reload(who.cap)
	w:advance(4)
	stays(w, who, "after a /reload")
	pays(w, who)
	T.clean(w)
end)

-- (the window forgets over a /reload that it cast by hand at somebody who had called off: then nothing is put on the list)
test("called off, summoned by hand, and a /reload in that summon: no window calls it a ride of its own, nothing is owed", function()
	local w = T.newWorld()
	local who = G.booked(w)
	callOff(w, who)
	byHand(w, who)
	who.cap = w:reload(who.cap)
	w:advance(1)
	-- (the fake game says CAST in the caster's name when that window has no row for whom the portal brings; the real one says nothing then)
	local DR = who.cap.W.Drive
	local say = DR.Do
	DR.Do = function(kind, ...) if kind ~= "CAST" then return say(kind, ...) end end
	P.portal(w, who.second, who.clicker)
	w:advance(3)
	DR.Do = say
	P.takeSummon(w, who.r)
	w:advance(6)
	for _, c in ipairs({ who.cap, who.second, who.clicker }) do
		local state = P.rowState(c, P.RIDER)
		ok(state == nil or state == "lead", c.player.name .. ": " .. tostring(state))
	end
	w:leave(P.RIDER)
	P.idle(w, 40)
	eq(#who.cap.W.Drive.LeftUnpaidList(), 0, "on no unpaid list")
	eq(who.cap.W.Drive.BlockEntry(P.key(P.RIDER)), nil, "not blocked")
	T.clean(w)
end)

for _, reloaded in ipairs({ false, true }) do
	test("called off in the summon" .. (reloaded and " with a /reload in it" or "") .. ", refused, off the list in the end, and here on their own feet at once: nothing is owed", function()
		local w = T.newWorld()
		local who = G.booked(w)
		G.castBy(w, who.cap, who)
		callOff(w, who)
		if reloaded then who.cap = w:reload(who.cap) end
		w:advance(1)
		P.portal(w, who.second, who.clicker)
		w:advance(4)
		who.r.env.C_SummonInfo.CancelSummon()
		P.wait(w, 200, "off the list", function() return P.rowState(who.cap, P.RIDER) == nil end)
		w:move(P.RIDER, "Orgrimmar")
		for _ = 1, 20 do
			w:advance(1)
			eq(P.rowState(who.cap, P.RIDER), nil, "no row comes back")
		end
		T.clean(w)
	end)
end
