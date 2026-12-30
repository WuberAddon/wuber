-- 3.0.0: a no to the summon is kept with the ride it was about: also over a /reload of the driver's window, and when the game does not tell
-- the rider's name for a moment. Who lands by that summon all the same has the fare it had; who said no and stays away owes nothing.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local ONE, TWO = "Hayley Clicks", "Farra Clicks"
local FARE = 20000

local function setup(word)
	local w = T.newWorld({ incomingSummon = word })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet", money = 500000 })
	w:addBot(ONE, { spot = "Orgrimmar" }) w:addBot(TWO, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d, { price = FARE })
	d.W.Drive.SetOpt("autoTrade", false)
	w:group({ ANITA, ONE, TWO })
	w:advance(2)
	ok(r.W.RequestRide("anita lift"), "asked")
	w:advance(8)
	eq((d.W.Drive.Find(RIDER) or {}).state, "joined", "control: in the group, on the list")
	d:setTarget(w:player(RIDER))
	w:cast(d, w.ritualName)
	w:advance(3)
	ok(w:clickPortal(ONE) and w:clickPortal(TWO), "control: both click")
	w:advance(6)
	ok(w:player(RIDER).pendingSummon, "control: the summon is up")
	return w, d, r
end
-- only the message: the box is still up
local function word_no(w, r)
	r.W.SendTo(r.W.ride.addr, "C", r.W.ride.id, "n")
	w:advance(1.5)
end
local function accept(w, r)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(6)
	eq(w:player(RIDER).zone, "Orgrimmar", "control: landed")
end
local function back(d, what)
	local c = d.W.Drive.customers[KEY]
	eq(c and c.state, "arrived", what .. ": back on the list")
	eq(c.refused, nil, what .. ": no longer the line of a no")
	eq(d.W.Drive.Due(c), FARE, what .. ": with the fare it had")
end
local function nothing(d, what)
	local DR = d.W.Drive
	local c = DR.customers[KEY]
	ok(not c or c.refused or c.state == "lead", what .. ": no row with a ride: " .. tostring(c and c.state))
	eq(c and DR.Due(c) or 0, 0, what .. ": nothing due")
	eq(#DR.LeftUnpaidList(), 0, what .. ": on no unpaid list")
	eq(DR.BlockEntry(KEY), nil, what .. ": not blocked")
end

for _, word in ipairs({ true, false }) do
	local tag = word and " (the game tells)" or " (the game does not tell)"

	test("said no, then the driver reloads: who lands by that summon has the fare it had" .. tag, function()
		local w, d, r = setup(word)
		word_no(w, r)
		eq((d.W.Drive.customers[KEY] or {}).refused, true, "control: the driver heard a no")
		d = w:reload(d)
		w:advance(3)
		nothing(d, "after the reload")
		accept(w, r)
		back(d, "taken")
		T.clean(w)
	end)

	test("said no, then the driver reloads: an honest no stays free" .. tag, function()
		local w, d, r = setup(word)
		r.env.C_SummonInfo.CancelSummon()
		w:advance(2)
		eq((d.W.Drive.customers[KEY] or {}).refused, true, "control: a no")
		d = w:reload(d)
		w:advance(3)
		nothing(d, "after the reload")
		if not word then w:advance(d.W.Drive.TAKEN_WITHIN) end
		w:move(RIDER, "Orgrimmar")
		w:advance(20)
		nothing(d, "walked here")
		w:leave(RIDER)
		w:advance(20)
		nothing(d, "left")
		T.clean(w)
	end)
end

test("said no while the game does not tell their name: who lands by that summon has the fare it had", function()
	local w, d, r = setup(true)
	local real, hide = d.env.UnitName, true
	d.env.UnitName = function(u)
		local n, realm = real(u)
		if hide and n and n:find("Dana", 1, true) then return "Unknown", nil end
		return n, realm
	end
	d:fire("GROUP_ROSTER_UPDATE")
	w:advance(1)
	eq(d.W.Drive.units[KEY], nil, "control: no name")
	eq(d.W.Drive.customers[KEY].state, "waiting", "control: the row stays")
	word_no(w, r)
	hide = false
	d:fire("GROUP_ROSTER_UPDATE")
	w:advance(1)
	accept(w, r)
	back(d, "taken")
	T.clean(w)
end)
