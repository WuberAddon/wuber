-- (2.7.2) Item 19: drop unreachable cross-realm drivers on "No player named X" bounce
-- + 1-per-30m reachability ping for channel drivers with no realm type.
-- lua5.1 tests/run.lua "unreachable driver"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function countWhispers(w, fromName, kind, toName)
	local n = 0
	for _, e in ipairs(T.msgs(w, kind, fromName, "WHISPER")) do
		if T.H.key(e.target) == T.H.key(toName) then n = n + 1 end
	end
	return n
end

local function makeBeaconText(overrides)
	local f = {
		"Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", "A",
		"2.7.1", "", "0", "0", "", "1",
	}
	if overrides then
		for k, v in pairs(overrides) do f[k] = v end
	end
	local maxIdx = #f
	for k in pairs(f) do
		if type(k) == "number" and k > maxIdx then maxIdx = k end
	end
	for i = 1, maxIdx do
		if f[i] == nil then f[i] = "" end
	end
	return "D~1~" .. table.concat(f, "~", 1, maxIdx)
end

local function channelOf(c)
	return c.W.CHANNEL or (c.player.channels[1] and c.player.channels[1].name) or "WuberNet"
end

test("unreachable driver: channel beacon with no realm type -> 1 ping -> bounce drops from list/map/hidden, and their word alone lists nobody", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "CAMWOW EU5 Realm 5 PvE" })
	T.settle(w)
	local W = r.W
	local fb = W.Mod("Net.Base").fb
	local chan = channelOf(r)

	local ghost = "Ghost Driver"
	local ghostKey = W.Key(ghost)

	local driversFired = 0
	W.Listen("DRIVERS", function() driversFired = driversFired + 1 end)

	-- Channel beacon with no realm type (f[15] = "", f[29] = nil)
	w:inject(ghost, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	ok(W.drivers[ghostKey] ~= nil, "driver initially listed on channel beacon")
	w:advance(0.2)

	eq(countWhispers(w, T.TESTCHAR, "Q", ghost), 1, "1 reachability ping Q whispered to channel driver with no realm type")
	-- The fake game bounced "No player named 'Ghost Driver'" on the whisper, so driver is already dropped and rejected!
	eq(W.drivers[ghostKey], nil, "unreachable driver dropped from W.drivers on bounce")
	eq(W.hiddenDrivers[ghostKey], nil, "unreachable driver dropped from W.hiddenDrivers on bounce")
	ok(driversFired > 0, "DRIVERS fired after bounce removal")
	ok(fb.rejected[ghostKey] ~= nil, "unreachable driver marked rejected")
	for _, d in ipairs(W.DriversSorted()) do
		ok(d.key ~= ghostKey, "unreachable driver absent from DriversSorted (list/map)")
	end

	-- Another channel beacon within 30 minutes (at +60s and +1700s) lists nobody. (2.9.14: it earns a question, 45 s, 5 and 30 minutes
	-- after the bounces in a row, so that who was only logged out is back at once; it was none for 30 minutes, and then the row again.)
	w:advance(60)
	w:inject(ghost, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	eq(W.drivers[ghostKey], nil, "driver stays rejected at +60s")
	eq(countWhispers(w, T.TESTCHAR, "Q", ghost), 2, "asked again at +60s")
	w:advance(60)
	w:inject(ghost, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(20)
	eq(countWhispers(w, T.TESTCHAR, "Q", ghost), 2, "not again a minute after the second bounce")
	eq(W.drivers[ghostKey], nil, "and not listed")

	w:advance(1560) -- total ~1700s (< 1800s)
	w:inject(ghost, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	eq(W.drivers[ghostKey], nil, "driver stays rejected at +1700s (< 30m)")
	eq(countWhispers(w, T.TESTCHAR, "Q", ghost), 3, "a third question, 5 minutes after the second")
	for _ = 1, 20 do
		w:advance(120)
		w:inject(ghost, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
		w:advance(0.2)
		eq(W.drivers[ghostKey], nil, "never listed again on the channel's word")
	end
	eq(countWhispers(w, T.TESTCHAR, "Q", ghost), 4, "and asked once in 30 minutes from then on")

	-- Also verify hiddenDrivers is cleared on bounce
	local hiddenName = "Hidden Ghost"
	local hiddenKey = W.Key(hiddenName)
	W.db.hidden = W.db.hidden or {}
	W.db.hidden[hiddenKey] = true
	w:inject(hiddenName, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	ok(W.hiddenDrivers[hiddenKey] ~= nil, "hidden driver stored in W.hiddenDrivers")
	r:fire("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(hiddenName))
	w:advance(0.2)
	eq(W.hiddenDrivers[hiddenKey], nil, "hidden driver removed from W.hiddenDrivers on bounce")
	ok(fb.rejected[hiddenKey] ~= nil, "hidden driver marked rejected on bounce")

	T.clean(w)
end)

test("unreachable driver: reachable channel driver with no realm type stays listed and is pinged at most once per 30m", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "CAMWOW EU5 Realm 5 PvE" })
	T.settle(w)
	local W = r.W
	local chan = channelOf(r)

	local oldName = "Old Reachable"
	local oldKey = W.Key(oldName)
	w:addBot(oldName) -- online on same realm, no bounce

	-- Channel beacon with no realm type -> 1 ping Q
	w:inject(oldName, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	ok(W.drivers[oldKey] ~= nil, "reachable driver is listed")
	eq(countWhispers(w, T.TESTCHAR, "Q", oldName), 1, "1 reachability ping Q sent on first channel beacon")

	-- Repeated channel beacons within 30 minutes do not send another ping
	w:advance(60)
	w:inject(oldName, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	eq(countWhispers(w, T.TESTCHAR, "Q", oldName), 1, "still 1 ping at +60s")

	w:advance(1640) -- ~1700s
	w:inject(oldName, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	ok(W.drivers[oldKey] ~= nil, "reachable driver stays listed")
	eq(countWhispers(w, T.TESTCHAR, "Q", oldName), 1, "still 1 ping at +1700s (< 30m)")

	-- After 30 minutes (>= 1800s), at most 1 more ping is allowed
	w:advance(120) -- ~1820s (> 1800s)
	w:inject(oldName, makeBeaconText(), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	eq(countWhispers(w, T.TESTCHAR, "Q", oldName), 2, "at most 1 ping per 30 minutes")

	-- Driver WITH realm type (field 29 = "A") does NOT trigger reachability ping
	local knownName = "Known Realm"
	w:addBot(knownName)
	w:inject(knownName, makeBeaconText({ [29] = "A" }), "CHANNEL", r, "WUBER", chan)
	w:advance(0.2)
	ok(W.drivers[W.Key(knownName)] ~= nil, "driver with field 29 listed")
	eq(countWhispers(w, T.TESTCHAR, "Q", knownName), 0, "no reachability ping when field 29 is present")

	T.clean(w)
end)
