-- 2.9.9: a repeated request (Net/Requests.lua ASKS). The same request again gets a few answers and then one every 8 s; new rides
-- asked for one after the other get a few and then one every 15 s, and the ride the rider has stays. A rider whose answer was lost
-- still gets the next one, also over a /reload, and the driver's sign and the answers to other riders go out as always.
-- (3.0.0: the lowest fare is 1g, so the fares here are twice those of 2.9.7.)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 requests"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER = T.ANITA, "Dan Miller"

local function open(o)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet", shards = 20 })
	w:addBot(RIDER, { spot = "Orgrimmar", acceptsInvites = o and o.joins or false })
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(20)
	return w, d
end
local function R(id, ver) return "R~1~" .. id .. "~Ratchet~10000~0~0" .. (ver == "" and "" or "~" .. (ver or "2.9.6")) end
-- what the driver whispered to one player, by kind (and the ride id, if given)
local function told(w, who, kind, id)
	local out = {}
	for _, e in ipairs(w:messages(kind, ANITA, "WHISPER")) do
		if e.target == who and (not id or T.fields(e)[3] == id) then out[#out + 1] = e end
	end
	return out
end

-- `secs` seconds in which the rider sends say(sec) (nil: nothing) and somebody new asks who is open every 17 s; returns how many
-- signs went to the channel and how many of the askers got an answer
local function minutes(w, d, secs, say)
	local d0, askers = #w:messages("D", ANITA, "CHANNEL"), {}
	for sec = 1, secs do
		local text = say and say(sec)
		if text then w:inject(RIDER, text, "WHISPER", d) end
		if sec % 17 == 0 then
			local who = "Asker " .. string.char(64 + #askers + 1) .. "xx"
			askers[#askers + 1] = who
			w:addBot(who, { spot = "Orgrimmar" })
			w:inject(who, "Q~1~~~~~~~2.9.6", "WHISPER", d)
		end
		w:advance(1)
	end
	w:advance(3) -- (the last of them asked in the last second: their answer may still be on its way)
	local answered = 0
	for _, who in ipairs(askers) do if #told(w, who, "D") > 0 then answered = answered + 1 end end
	return #w:messages("D", ANITA, "CHANNEL") - d0, answered, #askers
end

local quietSigns
for _, case in ipairs({
	{ "the same request every second", function() return R("rideAa") end },
	{ "two rides in turn, one a second", function(s) return R(s % 2 == 0 and "rideAa" or "rideBb") end },
	{ "a new ride every second", function(s) return R("ride" .. string.char(65 + math.floor(s / 26) % 26, 97 + s % 26)) end },
	{ "a request and its cancel in turn", function(s) return s % 2 == 0 and R("rideAa") or "C~1~rideAa" end },
}) do
	test("2961 requests: " .. case[1] .. ": the driver's sign and the answers to others go out as always", function()
		local w, d
		if not quietSigns then
			w, d = open()
			quietSigns = minutes(w, d, 170)
			T.clean(w)
		end
		w, d = open()
		local signs, answered, askers = minutes(w, d, 170, case[2])
		eq(answered, askers, "everybody else who asked got an answer")
		ok(signs >= quietSigns, "signs on the channel: " .. signs .. ", in a quiet time " .. quietSigns)
		local n = 0
		for _, kind in ipairs({ "A", "N", "S", "P" }) do n = n + #told(w, RIDER, kind) end
		ok(n >= 5 and n <= 90, "the one who repeats is answered too, in measure: " .. n)
		eq(d.W.lastError, nil)
		T.clean(w)
	end)
end

test("2961 requests: the same request again is answered three times at once, then every 8 s, and the invite is looked at each time", function()
	local w, d = open()
	local looked, real = 0, d.W.Drive.InviteAgain
	d.W.Drive.InviteAgain = function(...) looked = looked + 1 return real(...) end
	w:inject(RIDER, R("rideAa"), "WHISPER", d)
	w:advance(2)
	eq(#told(w, RIDER, "A"), 1, "accepted")
	for _ = 1, 6 do w:inject(RIDER, R("rideAa"), "WHISPER", d) w:advance(1.1) end
	eq(#told(w, RIDER, "A"), 4, "three more")
	w:advance(4)
	w:inject(RIDER, R("rideAa"), "WHISPER", d)
	w:advance(2)
	eq(#told(w, RIDER, "A"), 5, "and one a little later")
	eq(looked, 7, "an invite that was turned away would have gone out again")
	T.clean(w)
end)

test("2961 requests: a fifth new ride in a row waits, in words the rider's Wuber knows; the ride they have stays", function()
	for _, ver in ipairs({ "2.9.6", "2.7.0", "2.6.5", "" }) do
		local w, d = open()
		for i, id in ipairs({ "rideAa", "rideBb", "rideCc", "rideDd" }) do
			w:inject(RIDER, R(id, ver), "WHISPER", d)
			w:advance(3)
			eq(#told(w, RIDER, "A", id), 1, "ride " .. i .. " is accepted")
		end
		w:advance(1)
		w:inject(RIDER, R("rideEe", ver), "WHISPER", d)
		w:advance(2)
		local n = told(w, RIDER, "N", "rideEe")
		eq(#n, 1, "told once")
		eq(T.fields(n[1])[4], (ver == "2.9.6" or ver == "2.7.0") and "hold" or "busy", "try again a little later")
		eq(#told(w, RIDER, "A", "rideEe"), 0)
		eq(#d.W.incoming, 1, "one ride is listed")
		eq(d.W.incoming[1].id, "rideDd", "the one accepted before")
		w:advance(15)
		w:inject(RIDER, R("rideFf", ver), "WHISPER", d)
		w:advance(2)
		eq(#told(w, RIDER, "A", "rideFf"), 1, "15 s later the next one is accepted")
		T.clean(w)
	end
end)

test("2961 requests: a rider's own limit is nobody else's", function()
	local w, d = open()
	minutes(w, d, 20, function(s) return R("ride" .. string.char(64 + s) .. "a") end)
	w:addBot("Eve Stone", { spot = "Orgrimmar", acceptsInvites = false })
	w:inject("Eve Stone", R("rideZz"), "WHISPER", d)
	w:advance(3)
	eq(#told(w, "Eve Stone", "A", "rideZz"), 1, "the next rider is accepted at once")
	T.clean(w)
end)

-- whole windows on both sides
local function pair()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet", shards = 20 })
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(10)
	r.W.db.autoAccept = false
	return w, d, r
end

test("2961 requests: a rider whose first answer was lost gets the next one 8 s later", function()
	local w, d, r = pair()
	d.W.Drive.opts().autoInvite = false -- (no invite that would tell the rider the same)
	w.drop = { A = 1, S = 99, P = 99 }
	ok(r.W.RequestRide("anita lift"), "requested")
	w:advance(5)
	eq(r.W.ride.acceptedAt, nil, "the answer did not arrive")
	w:advance(6)
	ok(r.W.ride.acceptedAt, "accepted by the second answer")
	T.clean(w)
end)

test("2961 requests: two answers lost and a /reload: the rider's window asks once more and is answered", function()
	local w, d, r = pair()
	d.W.Drive.opts().autoInvite = false
	w.drop = { A = 2, S = 99, P = 99 }
	ok(r.W.RequestRide("anita lift"), "requested")
	w:advance(9)
	eq(r.W.ride.acceptedAt, nil, "neither answer arrived")
	r = w:reload(r)
	w:advance(12)
	ok(r.W.ride and r.W.ride.acceptedAt, "accepted after the /reload")
	T.clean(w)
end)

test("2961 requests: a rider who books and cancels three times in half a minute is accepted each time", function()
	local w, d, r = pair()
	for i = 1, 3 do
		ok(r.W.RequestRide("anita lift"), "requested " .. i)
		w:advance(4)
		ok(r.W.ride.acceptedAt, "accepted " .. i)
		if i < 3 then
			ok(r.W.CancelRide(), "cancelled " .. i)
			w:advance(5)
		end
	end
	eq(#told(w, T.TESTCHAR, "N"), 0, "never told to wait")
	T.clean(w)
end)
