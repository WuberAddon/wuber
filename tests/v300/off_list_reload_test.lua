-- 3.0.0: who is in the group and off the driver's list (called off, said no to the summon, taken off by hand) is off it after the
-- driver's /reload too. They are a rider again as soon as they ask, or leave and come back.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function booked(o)
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	r.W.db.autoLeave = false -- (they stay in the group after the cancel, as with a Wuber before 2.9.31; tests/v2931/cancel_test.lua has the others)
	if o and o.before then o.before(w, d, r) end
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	return w, d, r
end
local function summons(d) return tostring(d.W.Drive.Plan().title):find("^Summon") ~= nil end
-- secs seconds go by: not once does the big button offer a summon
local function noSummon(w, d, secs)
	for _ = 1, secs do
		w:advance(1)
		ok(not summons(d), "a summon is offered for somebody who does not want one: " .. tostring(d.W.Drive.Plan().title))
	end
end
local function askAgain(w, d, r)
	r.W.ClearRide()
	w:advance(35)
	ok(r.W.RequestRide(P.key(P.DRIVER)), "asks again")
	P.wait(w, 30, "a rider again", function() return P.rowState(d, P.RIDER) == "joined" end)
	w:advance(2)
end

test("v300 called off, still in the group, and the driver reloads: no summon is offered, until they ask again", function()
	local w, d, r = booked()
	ok(r.W.CancelRide(), "called off")
	w:advance(5)
	eq(P.row(d, P.RIDER), nil, "control: off the list")
	d = w:reload(d)
	noSummon(w, d, 20)
	d = w:reload(d) -- (and once more: it is saved again)
	noSummon(w, d, 10)
	askAgain(w, d, r)
	ok(summons(d), "asked again: summoned")
	eq(d.W.Drive.Due(P.row(d, P.RIDER)), 10000, "for the fare")
	d = w:reload(d)
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "joined", "and on the list after a /reload")
	T.clean(w)
end)

test("v300 called off, the driver reloads, they leave and are back: a rider as anybody", function()
	local w, d, r = booked()
	ok(r.W.CancelRide(), "called off")
	w:advance(5)
	d = w:reload(d)
	w:advance(5)
	w:leave(P.RIDER)
	w:advance(5)
	eq(d.W.Drive.ignored[P.key(P.RIDER)], nil, "forgotten as they go")
	w:join(d.player, r.player)
	w:advance(5)
	eq(P.rowState(d, P.RIDER), "joined", "on the list")
	T.clean(w)
end)

test("v300 said no to the summon, and the driver reloads: no summon is offered, also when the line about it has gone", function()
	local w, d, r = booked()
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "box", function() return r.player.pendingSummon end)
	w:advance(3)
	r:asClick(function() r.env.C_SummonInfo.CancelSummon() end)
	r.player.pendingSummon, r.popups.CONFIRM_SUMMON = nil, nil
	w:advance(4)
	eq(P.row(d, P.RIDER).refused, true, "control: said no")
	d = w:reload(d)
	noSummon(w, d, 150)
	eq(P.row(d, P.RIDER), nil, "the line about it has gone")
	d = w:reload(d)
	noSummon(w, d, 10)
	askAgain(w, d, r)
	T.clean(w)
end)

test("v300 a free guild ride called off, and the driver reloads: they are not back with a fare", function()
	local w, d, r = booked({ before = function(w, d, r)
		for _, c in ipairs({ d, r }) do c.player.guild = "Night Bus" end
		w:advance(8)
		d.W.Drive.SetOpt("guildHouse", true)
	end })
	eq(d.W.Drive.Due(P.row(d, P.RIDER)), 0, "control: free")
	ok(r.W.CancelRide(), "called off")
	w:advance(4)
	d = w:reload(d)
	noSummon(w, d, 20)
	eq(P.row(d, P.RIDER), nil, "off the list")
	T.clean(w)
end)

test("v300 a friend marked Not a rider is no rider after a /reload either, and nobody is asked to take them out", function()
	local w, d = booked()
	d.W.Drive.NotRider(P.row(d, P.RIDER))
	w:advance(3)
	d = w:reload(d)
	for _ = 1, 15 do
		w:advance(1)
		local title = tostring(d.W.Drive.Plan().title)
		ok(not title:find("^Summon") and not title:find("^Remove"), "the big button: " .. title)
	end
	ok(d.W.Drive.helpers[P.key(P.RIDER)], "still a friend who helps")
	T.clean(w)
end)

test("v300 out of the game for minutes and back: a /reload still brings that rider back on the list", function()
	local w, d, r = booked()
	r.player.online = false
	w:advance(d.W.Drive.OFFLINE_GRACE + 10)
	eq(P.row(d, P.RIDER), nil, "control: off the list")
	r.player.online = nil
	w:advance(3)
	d = w:reload(d)
	w:advance(5)
	eq(P.rowState(d, P.RIDER), "joined", "on the list")
	T.clean(w)
end)

test("v300 an old saved list says nothing about who is off it now", function()
	local w, d, r = booked()
	ok(r.W.CancelRide(), "called off")
	w:advance(5)
	d.W.Drive.Snapshot()
	local q = d.W.Drive.char().queue
	ok(type(q) == "table" and type(q.off) == "table", "control: saved")
	d.W.Drive.ignored[P.key(P.RIDER)] = nil
	q.at = q.at - 700
	d.W.Drive.RestoreQueue()
	eq(d.W.Drive.ignored[P.key(P.RIDER)], nil, "ten minutes old: not read")
	T.clean(w)
end)
