-- A driver's "closed" (or "paused") never ends a ride the driver already took: the maintainer's 2.8.0 test (18 Dec 2026)
-- booked a driver, was invited, heard the "summoning you now" line and was summoned, yet the rider's phone said
-- "<driver> can't take this one. They've just closed for now." A repeated R reached the driver while it was closed or
-- paused; the driver answered N closed for a rider it was already serving, and the rider believed any N until the summon.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup(autoAccept)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.autoAccept = autoAccept
	T.goOnline(d)
	w:advance(5)
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(6)
	return w, r, d
end

local function declinesTo(w, id)
	local out = {}
	for _, e in ipairs(w:messages("N", T.ANITA, "WHISPER")) do
		local g = T.fields(e)
		if g[3] == id then out[#out + 1] = g[4] end
	end
	return out
end

for _, word in ipairs({ "closed", "paused" }) do
	test("rider closed after accept: in the driver's group, a late N " .. word .. " keeps the ride", function()
		local w, r, d = setup(true)
		eq(r.W.ride.state, "ingroup", "setup: the rider joined the driver's group")
		d.W.SendTo("Wuber TestCharacter", "N", r.W.ride.id, word)
		w:advance(3)
		eq(r.W.ride.state, "ingroup", "the driver already has the rider in the group: N " .. word .. " must not show the decline screen")
		T.clean(w)
	end)

	test("rider closed after accept: invited by the driver, a late N " .. word .. " keeps the ride", function()
		local w, r, d = setup(false)
		eq(r.W.ride.state, "invited", "setup: the driver invited the rider")
		d.W.SendTo("Wuber TestCharacter", "N", r.W.ride.id, word)
		w:advance(3)
		eq(r.W.ride.state, "invited", "the driver already invited the rider: N " .. word .. " must not show the decline screen")
		T.clean(w)
	end)
end

test("rider closed after accept: control: dropped from the group (N busy) still ends the ride", function()
	local w, r, d = setup(true)
	eq(r.W.ride.state, "ingroup", "setup")
	d.W.SendTo("Wuber TestCharacter", "N", r.W.ride.id, "busy")
	w:advance(3)
	eq(r.W.ride.state, "declined", "control: a real decline from the driver still ends the ride")
	T.clean(w)
end)

-- The driver took the rider from their chat whisper (invited, in the group) before the rider's Wuber request reached it;
-- that request then lands while the driver is paused or closed. It is for a rider the driver already serves: no N closed.
local function chatTaken(w, d, r)
	local DR = d.W.Drive
	local key = d.W.Key("Wuber TestCharacter")
	DR.Request("Wuber TestCharacter", "whisper", "WTB summon to Ratchet")
	w:advance(8)
	local c = DR.customers[key]
	ok(c and c.state ~= "queued" and c.state ~= "lead", "setup: the driver invited the rider it heard in chat (state " .. tostring(c and c.state) .. ")")
	return DR, key
end

local function lateR(w, d, id)
	local price = d.W.Char().price or 10000
	w:inject(T.TESTCHAR, "R~" .. d.W.PROTO .. "~" .. id .. "~Ratchet~" .. price .. "~0~1~2.8.0", "WHISPER", d)
	w:advance(2)
end

local function chatWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.autoAccept = true
	T.goOnline(d)
	w:advance(5)
	return w, r, d
end

test("rider closed after accept: taken from chat, the driver pauses, the rider's request lands: no N closed, row kept", function()
	local w, r, d = chatWorld()
	local DR, key = chatTaken(w, d, r)
	DR.SetPaused(true)
	w:advance(1)
	lateR(w, d, "QzXcVb")
	local said = declinesTo(w, "QzXcVb")
	eq(#said, 0, "the driver answered the request of a rider it already invited with N " .. table.concat(said, ","))
	ok(DR.customers[key] ~= nil, "the driver's row for the rider is kept")
	T.clean(w)
end)

-- (3.0.3: closed by itself. The driver's own Stop turns an invited rider away: tests/drive/stop_at_once_303_test.lua)
test("rider closed after accept: taken from chat, the driver closes, the rider's request lands: no N closed, row kept", function()
	local w, r, d = chatWorld()
	local DR, key = chatTaken(w, d, r)
	DR.SetOpen(false, nil, true)
	w:advance(1)
	ok(DR.customers[key] ~= nil, "setup: closing keeps a rider already invited (only the queue is told closed)")
	lateR(w, d, "QzXcVb")
	local said = declinesTo(w, "QzXcVb")
	eq(#said, 0, "the driver answered the request of a rider it already invited with N " .. table.concat(said, ","))
	ok(DR.customers[key] ~= nil, "the driver's row for the rider is kept")
	T.clean(w)
end)

test("rider closed after accept: control: a paused driver still says closed to a rider it does not serve", function()
	local w, r, d = chatWorld()
	d.W.Drive.SetPaused(true)
	w:advance(1)
	lateR(w, d, "QzXcVb")
	local said = declinesTo(w, "QzXcVb")
	ok(#said >= 1 and said[1] == "closed", "control: a new rider asking a paused driver hears closed (heard " .. table.concat(said, ",") .. ")")
	T.clean(w)
end)
