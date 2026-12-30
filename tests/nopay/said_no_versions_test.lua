-- (3.0.0) A no to the summon box, and a box nobody answers, with the version before on one side. A clear no of a version 3 rider ends the
-- ride at a version 3 driver at once; a 2.9.12 driver reads it as an ordinary cancel. A rider with 2.9.12 only says so when their own
-- time is up, and a box nobody answered says nothing at all: those riders stay on the list. Nobody owes anything in any of them.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H, release = T.H, dofile(T.dir .. "/lib/release_dir.lua")(T)
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local ONE, TWO = "Hayley Clicks", "Farra Clicks"
local FARE, BEFORE = 20000, "v2.9.12"

-- fn(world); old: the names that run the version before (as tests/v300/summon_went_out_test.lua does it)
local function play(old, fn)
	if not next(old) then return fn(T.newWorld()) end
	local dir, why = release(BEFORE)
	if not dir then print("SKIP said no to the summon, " .. BEFORE .. ": " .. tostring(why)) return end
	local w = T.newWorld()
	local add, before, check = w.addClient, H.ADDONS.WuberBefore, H.checkFile
	w.addClient = function(self, name, o)
		local own = {}
		for k, v in pairs(o or {}) do own[k] = v end
		if old[name] then own.addonDirs = { Wuber = dir } end
		return add(self, name, own)
	end
	H.ADDONS.WuberBefore = dir
	H.checkFile = function(client, ...)
		if client.addonDirs and client.addonDirs.Wuber == dir then return true end
		return check(client, ...)
	end
	local good, err = xpcall(function() fn(w) end, function(e) return type(e) == "string" and debug.traceback(e, 2) or e end)
	H.ADDONS.WuberBefore, H.checkFile = before, check
	if not good then error(err, 0) end
end

local function setup(w)
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet", money = 500000 })
	w:addBot(ONE, { spot = "Orgrimmar" }) w:addBot(TWO, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d, { price = FARE })
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	-- (the fake writes a cast into the driver's list when a summon lands on somebody who is not on it; the game does not)
	local real = w.summon
	w.summon = function(self, caster, ...)
		d.W.Drive = nil
		local good, err = pcall(real, self, caster, ...)
		d.W.Drive = DR
		if not good then error(err, 0) end
	end
	w:group({ ANITA, ONE, TWO })
	w:advance(2)
	ok(r.W.RequestRide("anita lift"), "asked")
	w:advance(8)
	eq((DR.Find(RIDER) or {}).state, "joined", "control: in the group, on the list")
	return d, r, DR
end
local function summon(w, d)
	d:setTarget(w:player(RIDER))
	w:cast(d, w.ritualName)
	w:advance(3)
	ok(w:clickPortal(ONE) and w:clickPortal(TWO), "control: both click")
	w:advance(1.5)
	ok(w:player(RIDER).pendingSummon, "control: the summon is up")
end
local function owesNothing(DR, what)
	eq(#DR.LeftUnpaidList(), 0, what .. ": on no unpaid list")
	eq(DR.BlockEntry(KEY), nil, what .. ": not blocked")
	local c = DR.customers[KEY]
	ok(not c or c.state ~= "arrived" and not c.arrivedAt, what .. ": nothing asked, they never landed")
end

for _, case in ipairs({
	{ "both with version 3", {} },
	{ "the driver with " .. BEFORE, { [ANITA] = true } },
	{ "the rider with " .. BEFORE, { [RIDER] = true } },
}) do
	local newDriver, newRider = not case[2][ANITA], not case[2][RIDER]
	test("said no to the summon: a clear no, " .. case[1], function()
		play(case[2], function(w)
			local d, r, DR = setup(w)
			eq(DR.SaidNo ~= nil, newDriver, "control: which version drives")
			summon(w, d)
			w:advance(5)
			r.env.C_SummonInfo.CancelSummon()
			r:fire("CANCEL_SUMMON")
			w:advance(2)
			eq(r.W.ride.state, newRider and "cancelled" or "ingroup", "the rider's side")
			local c = DR.customers[KEY]
			if newRider and newDriver then
				eq(c and c.refused, true, "the driver's row says so")
				eq(DR.NextSummon(), nil, "nobody to summon")
			else
				ok(c and not c.refused and c.state ~= "done", "still on the list: " .. tostring(c and c.state))
			end
			owesNothing(DR, "at once")
			w:advance(150)
			c = DR.customers[KEY]
			if newRider and newDriver then eq(c, nil, "the row goes by itself")
			else eq(c and c.state, "joined", "on the list, for another cast") end
			owesNothing(DR, "later")
			w:leave(RIDER)
			w:advance(20)
			owesNothing(DR, "left")
			T.clean(w)
		end)
	end)
	test("said no to the summon: no answer at all, " .. case[1] .. ": the rider stays on the list", function()
		play(case[2], function(w)
			local d, r, DR = setup(w)
			summon(w, d)
			local s = w:player(RIDER).pendingSummon
			w:advance(120 - (w.time - s.at))
			if w:player(RIDER).pendingSummon then r.env.C_SummonInfo.CancelSummon() end -- (the game's box, when its time is over)
			r:fire("CANCEL_SUMMON")
			w:advance(2)
			ok(r.W.ride.state ~= "cancelled", "nobody called off: " .. tostring(r.W.ride.state))
			w:advance(150) -- (the rider's own Wuber may give the ride up meanwhile, and says it as a cancel)
			local c = DR.customers[KEY]
			eq(c and c.state, "joined", "on the list")
			eq(c.refused, nil)
			eq((DR.NextSummon() or {}).key, KEY, "to be summoned again")
			owesNothing(DR, "no answer")
			T.clean(w)
		end)
	end)
end

test("said no to the summon: the rider with " .. BEFORE .. " says no, is summoned again and lands, or lands after a no by hand: one fare", function()
	play({ [RIDER] = true }, function(w)
		local d, r, DR = setup(w)
		summon(w, d)
		w:advance(5)
		r.env.C_SummonInfo.CancelSummon()
		w:advance(5)
		eq((DR.customers[KEY] or {}).refused, nil, "control: that version sends no clear no")
		summon(w, d)
		r.env.C_SummonInfo.ConfirmSummon()
		w:advance(20)
		local c = DR.customers[KEY]
		eq(c and c.state, "arrived", "landed") eq(DR.Due(c), FARE, "one fare")
		T.clean(w)
	end)
	play({ [RIDER] = true }, function(w)
		local d, r, DR = setup(w)
		summon(w, d)
		w:advance(5)
		-- (their Wuber can't say the clear no; whoever writes that message by hand still lands with the fare)
		r.W.SendTo(r.W.ride.addr, "C", r.W.ride.id, "n")
		w:advance(2)
		eq((DR.customers[KEY] or {}).refused, true, "control: heard")
		r.env.C_SummonInfo.ConfirmSummon()
		w:advance(6)
		local c = DR.customers[KEY]
		eq(c and c.state, "arrived", "on the list") eq(DR.Due(c), FARE, "with the fare")
		T.clean(w)
	end)
end)
