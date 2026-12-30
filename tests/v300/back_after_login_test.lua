-- (3.0.0) A rider who loses the connection in the middle of a ride and logs in again. A summon box that is gone is not offered any more, and
-- the driver summons again; "accepted" is said only of a summon that can be taken; and a place in the line, an invite or a seat in the group
-- that is gone is asked for once more, never beside one that is still there. A driver who lost the connection as well is waited for. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local X = dofile(T.dir .. "/lib/twin.lua")(T)

local function start(w)
	w = w or T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return w, d, r, d.W.Drive
end
-- the game tells the group that somebody lost the connection or is back
local function seen(w)
	local p = w:player(P.RIDER)
	if not p.group then return end
	w:eachClient(p.group, function(c) c:fire("UNIT_CONNECTION", "party1", p.online ~= false) end)
	w:rosterChanged(p.group)
end
-- o.box: the game still has the summon after the login; o.prepare: as for addClient
local function relog(w, r, secs, o)
	o = o or {}
	local saved, class = w:logout(r), r.player.class
	if not o.box then r.player.pendingSummon = nil end
	seen(w)
	if o.away then o.away() end
	w:advance(secs)
	r = w:addClient(P.RIDER, { saved = saved, class = class, prepare = o.prepare })
	seen(w)
	return r
end
local function toBox(w, d, r)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.reach(w, r, "portal")
	w:advance(2)
	ok(r.player.pendingSummon, "control: the box is up")
end
-- how many messages of a kind the rider's Wuber sent since `from`
local function sent(w, kind, from)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == P.RIDER and e.at >= from and e.text:match("^[^~]*") == kind then n = n + 1 end
	end
	return n
end
-- the ride from the group to the end, as any other
local function rideOn(w, d, r)
	P.wait(w, 30, "in the driver's group and on the list", function() return r.W.ride and r.W.ride.state == "ingroup" and P.rowState(d, P.RIDER) == "joined" end)
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.reach(w, r, "portal")
	eq(r.W.AcceptSummon(), true, "taken")
	P.reach(w, r, "arrived")
	P.wait(w, 5, "the driver sees them there", function() return P.rowState(d, P.RIDER) == "arrived" end)
	eq(#d.W.Drive.LeftUnpaidList(), 0)
end
local function rows(DR) local n = 0 for _ in pairs(DR.customers) do n = n + 1 end return n end

test("back after a login: the summon box is gone: back to waiting, the driver summons again, and the ride goes on", function()
	local w, d, r = start()
	toBox(w, d, r)
	r = relog(w, r, 30)
	w:advance(6)
	eq(r.W.ride.state, "ingroup", "no summon to accept")
	eq(sent(w, "Y", 0), 0, "and none was said to be accepted")
	eq(P.rowState(d, P.RIDER), "joined", "the driver can summon again")
	rideOn(w, d, r)
	T.clean(w)
end)

test("back after a login: the summon is still there: nothing changes, and it can be taken", function()
	local w, d, r = start()
	toBox(w, d, r)
	local from = w.time
	r = relog(w, r, 10, { box = true })
	w:advance(8)
	eq(r.W.ride.state, "portal")
	eq(sent(w, "V", from), 0, "nobody is told that no summon came")
	eq(sent(w, "R", from), 0, "nor asked for a ride again")
	eq(r.W.AcceptSummon(), true)
	eq(sent(w, "Y", from), 0)
	w:advance(1)
	eq(sent(w, "Y", from), 1, "accepted, and said so")
	P.reach(w, r, "arrived")
	T.clean(w)
end)

test("back after a login: the summon box and the group are both gone: asked for once more, and the ride goes on", function()
	local w, d, r, DR = start()
	toBox(w, d, r)
	r = relog(w, r, 5, { away = function() w:advance(150) d.env.UninviteUnit(P.RIDER) end })
	rideOn(w, d, r)
	eq(rows(DR), 1)
	T.clean(w)
end)

test("after a /reload the summon box is gone: back to waiting, but nothing is asked again", function()
	local w, d, r = start()
	toBox(w, d, r)
	local from = w.time
	r.player.pendingSummon = nil
	r = w:reload(r)
	w:advance(8)
	eq(r.W.ride.state, "ingroup")
	eq(sent(w, "R", from), 0)
	rideOn(w, d, r)
	T.clean(w)
end)

for what, left in pairs({ ["does not say how long a summon has"] = false, ["keeps it secret"] = function() return {} end }) do
	test("back after a login: a game that " .. what .. " changes nothing", function()
		local w, d, r = start()
		toBox(w, d, r)
		local from = w.time
		r = relog(w, r, 10, { box = true, prepare = function(env) env.C_SummonInfo.GetSummonConfirmTimeLeft = left or nil end })
		w:advance(8)
		eq(r.W.ride.state, "portal")
		eq(sent(w, "V", from), 0)
		eq(r.W.AcceptSummon(), true)
		w:advance(1)
		eq(sent(w, "Y", from), 1)
		T.clean(w)
	end)
end

test("accept summon: with no summon left nothing is taken, and the driver is not told that it was", function()
	local w, d, r = start()
	toBox(w, d, r)
	r.player.pendingSummon = nil
	local took, words = r.W.AcceptSummon()
	eq(took, false)
	eq(words, r.W.L["Summon didn't go through, the driver is trying again"])
	w:advance(2)
	eq(r.W.ride.summonAccepted, nil)
	eq(sent(w, "Y", 0), 0)
	eq(P.row(d, P.RIDER).summonAccepted, nil)
	T.clean(w)
end)

test("accept summon: the dead take none, so the driver is not told; alive again they do", function()
	local w, d, r = start()
	toBox(w, d, r)
	r.player.dead = true
	local confirm = r.env.C_SummonInfo.ConfirmSummon
	r.env.C_SummonInfo.ConfirmSummon = function() end -- stub: the server does not listen to the dead
	eq(r.W.AcceptSummon(), false)
	w:advance(2)
	eq(r.W.ride.summonAccepted, nil)
	eq(sent(w, "Y", 0), 0)
	eq(r.W.ride.state, "portal", "the box is still their way in")
	r.player.dead, r.env.C_SummonInfo.ConfirmSummon = nil, confirm
	eq(r.W.AcceptSummon(), true)
	P.reach(w, r, "arrived")
	eq(sent(w, "Y", 0), 1)
	T.clean(w)
end)

test("back after a login: the place in the line is gone: asked for once more, and the ride goes on", function()
	local w, d, r, DR = start()
	DR.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	w:advance(4)
	eq(P.rowState(d, P.RIDER), "queued", "control")
	local id, price = r.W.ride.id, r.W.ride.price
	r = relog(w, r, 200, { away = function() w:advance(5) d.W.SendTo(P.RIDER, "P", id, 1, 0) end })
	eq(P.rowState(d, P.RIDER), nil, "control: the driver's game said that they are gone")
	w:advance(12)
	eq(P.rowState(d, P.RIDER), "queued", "in the line again")
	eq(rows(DR), 1)
	eq(r.W.ride.id, id, "the same ride")
	eq(r.W.ride.price, price, "at the same fare")
	DR.SetOpt("autoInvite", true)
	rideOn(w, d, r)
	T.clean(w)
end)

test("back after a login: the driver took them out of the group meanwhile: asked for once more, and the ride goes on", function()
	local w, d, r, DR = start()
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	r = relog(w, r, 5, { away = function() w:advance(70) eq(P.rowState(d, P.RIDER), nil, "control: off the list") d.env.UninviteUnit(P.RIDER) end })
	eq(w:player(P.RIDER).group, nil, "control: out of the group")
	rideOn(w, d, r)
	eq(rows(DR), 1)
	T.clean(w)
end)

test("back after a login: a short time away, the place in the line is kept: one row, one invite", function()
	local w, d, r, DR = start()
	DR.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	w:advance(4)
	r = relog(w, r, 20)
	w:advance(12)
	eq(P.rowState(d, P.RIDER), "queued")
	eq(rows(DR), 1)
	local before = #w.invites
	DR.SetOpt("autoInvite", true)
	rideOn(w, d, r)
	eq(#w.invites, before + 1, "invited once")
	T.clean(w)
end)

-- the driver's Wuber: this one, and the last main's
local function each(sides, fn)
	X.withOld(function()
		for _, side in ipairs(sides) do
			local w, d, r, DR = start(X.world({ [P.DRIVER] = side, [P.RIDER] = "new" }, { version = "own", advanced = true }))
			fn(w, d, r, DR, side)
			T.clean(w)
		end
	end)
end

for _, away in ipairs({ 20, 100 }) do
	test("back after a login: still in the group, " .. away .. " s away: asked for once, one row, one invite, and the ride goes on", function()
		each({ "new", "old" }, function(w, d, r, DR, side)
			P.request(w, r, P.DRIVER)
			P.reach(w, r, "ingroup")
			local from = w.time
			r = relog(w, r, away)
			for _ = 1, 15 do
				w:advance(1)
				eq(r.W.ride.state, "ingroup", side .. ": the page goes on as it was")
			end
			eq(sent(w, "R", from), 1, side)
			eq(P.rowState(d, P.RIDER), "joined", side .. ": on the driver's list")
			eq(rows(DR), 1, side)
			rideOn(w, d, r)
			eq(#w.invites, 1, side .. ": one invite")
			P.pay(w, d, r, 10000)
			eq(r.W.ride.paid, 10000, side)
		end)
	end)
end

test("back after a login: still in the group of a driver who takes nobody new: a row that is there stays, and so does the ride", function()
	for _, how in ipairs({ "closed", "paused" }) do
		local w, d, r, DR = start()
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		r = relog(w, r, 100, { away = function() if how == "closed" then DR.SetOpen(false) else DR.SetPaused(true) end end })
		w:advance(15)
		eq(r.W.ride.state, "ingroup", how)
		eq(P.rowState(d, P.RIDER), "joined", how)
		T.clean(w)
	end
end)

test("back after a login: the box is still up and the row is gone: asked for once the box has run out, not before", function()
	each({ "old" }, function(w, d, r)
		toBox(w, d, r)
		local from = w.time
		r = relog(w, r, 90, { box = true })
		w:advance(10)
		eq(r.W.ride.state, "portal")
		eq(sent(w, "R", from), 0, "they may still take it")
		r.player.pendingSummon = nil
		r:fire("CANCEL_SUMMON")
		w:advance(5)
		eq(sent(w, "R", from), 1)
		rideOn(w, d, r)
	end)
end)

test("back after a login: word from the driver since: nothing is asked again", function()
	local w, d, r = start()
	d.W.Drive.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	w:advance(4)
	from = w.time
	local id = r.W.ride.id
	r = relog(w, r, 20)
	w:advance(1)
	d.W.SendTo(P.RIDER, "P", id, 1, 0)
	w:advance(15)
	eq(sent(w, "R", from), 0, "the driver has just told them their place")
	T.clean(w)
end)

test("back after a login: nobody answers: over, with the way to another driver", function()
	for _, how in ipairs({ "no Wuber", "gone" }) do
		local w, d, r = start()
		d.W.Drive.SetOpt("autoInvite", false)
		P.request(w, r, P.DRIVER)
		w:advance(4)
		r = relog(w, r, 90, { away = function() if how == "gone" then w:logout(d) else d.W.Drive.SetOpen(false) w:advance(1) d.W.SendTo = function() return false end end end })
		w:advance(how == "gone" and 180 or 60) -- (a driver who is not online may only have lost the connection: the clock of the wait)
		ok(r.W.RIDE_ENDED[r.W.ride and r.W.ride.state or "done"], how .. ": not waiting for ever: " .. tostring(r.W.ride and r.W.ride.state))
		T.clean(w)
	end
end)

for _, gap in ipairs({ 3, 10, 60, 110 }) do
	test("back after a login: the driver lost the connection too, and is back " .. gap .. " s later: the page waits, and the ride goes on", function()
		local w, d, r, DR = start()
		DR.SetOpt("autoInvite", false)
		P.request(w, r, P.DRIVER)
		w:advance(4)
		local saved, class, clickers
		r = relog(w, r, 15, { away = function() saved, class, clickers = w:logout(d), d.player.class, d.clickers end })
		for _ = 1, gap do
			w:advance(1)
			local st = r.W.ride.state
			ok(st == "accepted" or st == "requesting", "still waiting: " .. st .. "/" .. tostring(r.W.ride.reason))
		end
		if gap >= 10 then eq(r.W.ride.state, "accepted", "as it was") end
		d = w:addClient(P.DRIVER, { saved = saved, class = class })
		d.clickers, DR = clickers, d.W.Drive
		w:advance(8)
		if not DR.IsOpen() then DR.SetOpen(true) end
		w:advance(20)
		eq(rows(DR), 1)
		local before = #w.invites
		DR.SetOpt("autoInvite", true)
		rideOn(w, d, r)
		eq(#w.invites, before + 1, "invited once")
		T.clean(w)
	end)
end

test("back after a login: a guild ride whose place is gone is asked for again and stays free", function()
	each({ "new", "old" }, function(w, d, r, DR, side)
		w:setGuild(P.DRIVER, "Night Bus")
		w:setGuild(P.RIDER, "Night Bus")
		DR.SetOpt("guildHouse", true)
		w:advance(20)
		DR.SetOpt("autoInvite", false)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		w:advance(8)
		eq(r.W.ride.guildRide, true, side .. ": control")
		eq(r.W.ride.price, 0, side .. ": control")
		r = relog(w, r, 200, { away = function() w:advance(5) DR.Do("DROP", P.RIDER) end })
		r.W.UI.Toggle(true)
		w:advance(28)
		eq(P.rowState(d, P.RIDER), "queued", side .. ": in the line again")
		eq(r.W.ride.state, "accepted", side)
		eq(r.W.ride.price, 0, side)
		eq(DR.Due(P.row(d, P.RIDER)), 0, side .. ": nothing is due")
	end)
end)

test("back after a login: a gift whose place is gone: over, and nobody says that the price has changed", function()
	local w, d, r, DR = start()
	DR.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	w:advance(4)
	d.W.SendGift(r.W.ride.id, P.RIDER)
	w:advance(2)
	eq(r.W.ride.gifted, true, "control")
	r = relog(w, r, 200, { away = function() w:advance(5) DR.Do("DROP", P.RIDER) end })
	w:advance(12)
	eq(r.W.ride.state, "declined")
	eq(r.W.ride.reason, "other")
	T.clean(w)
end)

test("after a /reload nothing is asked again: the driver never lost sight of them", function()
	local w, d, r, DR = start()
	DR.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	w:advance(4)
	local from = w.time
	r = w:reload(r)
	w:advance(20)
	eq(sent(w, "R", from), 0)
	eq(r.W.ride.state, "accepted")
	eq(rows(DR), 1)
	T.clean(w)
end)
