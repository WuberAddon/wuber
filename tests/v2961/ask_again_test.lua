-- 2.9.8, a rider who cancels and asks again: a summon cast for them, and the fare still due for it, stay on their row. Before
-- they land, asking again is a resummon (the row takes the new ride); once they landed the ride goes on as it was. A cancel
-- before any summon, and a new ride after paying, start afresh as before.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 ask again"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- Anita drives in Ratchet; Wuber has booked and is in the group. window: Wuber plays in a window of the harness (r), else
-- the messages of their app are written here, one by one.
local FIRST = "abcdeA"
local function setup(window)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r
	if window then r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" }) else w:addBot(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE" }) end
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	if window then
		r.W.db.autoAccept = true
		r.W.RequestRide("anita lift")
	else
		w:inject(T.TESTCHAR, "R~" .. d.W.PROTO .. "~" .. FIRST .. "~Ratchet~" .. d.W.Char().price .. "~0~0~2.9.6", "WHISPER", d)
	end
	w:advance(1)
	T.take(d)
	w:advance(8)
	local DR = d.W.Drive
	local key = d.W.Key(T.TESTCHAR)
	local c = DR.customers[key]
	ok(c and c.state == "joined", "setup: Wuber is in the group, " .. tostring(c and c.state))
	return w, d, DR, key, c, r
end

local function summon(w, DR) -- (all in one moment: a second later the driver's Wuber looks for the real cast of the game)
	DR.Do("CAST", T.TESTCHAR)
	w:advance(0.1)
	DR.Do("END", T.TESTCHAR, 1)
	w:advance(0.5)
end
local function land(w, DR, key)
	w:move(T.TESTCHAR, "Ratchet")
	w:advance(6)
	return DR.customers[key]
end
local function cancel(w, d, id) w:inject(T.TESTCHAR, "C~" .. d.W.PROTO .. "~" .. id, "WHISPER", d) w:advance(0.5) end
local function askAgain(w, d, id)
	w:inject(T.TESTCHAR, "R~" .. d.W.PROTO .. "~" .. id .. "~Ratchet~" .. d.W.Char().price .. "~0~0~2.9.6", "WHISPER", d)
	w:advance(3)
end
local function answer(w, kind, id)
	for _, e in ipairs(w:messages(kind, T.ANITA, "WHISPER")) do local f = T.fields(e) if f[3] == id then return f[4] or "" end end
	return nil
end

test("297 ask again: a rider who landed still owes the ride after a cancel and a new request", function()
	local w, d, DR, key, c = setup()
	summon(w, DR)
	eq(land(w, DR, key), c, "setup: landed, the same row")
	eq(c.state, "arrived", "setup: landed")
	local due = DR.Due(c)
	ok(due > 0, "setup: owes the fare")
	cancel(w, d, FIRST)
	askAgain(w, d, "abcdeF")
	ok(DR.customers[key] == c, "the same row")
	eq(answer(w, "N", "abcdeF"), "busy", "the new request is answered busy, as without the cancel")
	eq(c.tries, 1, "summoned")
	eq(c.walked, nil, "not taken for somebody who walked up")
	eq(DR.Due(c), due, "the fare")
	w:leave(T.TESTCHAR)
	w:advance(20)
	ok(DR.BlockEntry(key) or DR.leftUnpaid[key], "leaving now is leaving without paying")
	T.clean(w)
end)

test("297 ask again: before landing it is a resummon: the row takes the new ride and keeps the summon", function()
	for _, how in ipairs({ "cancelled", "failed", "both" }) do
		local w, d, DR, key, c = setup()
		summon(w, DR)
		eq(c.state, "waiting", how .. ": setup: the summon is out")
		if how ~= "cancelled" then DR.Do("FAIL", T.TESTCHAR) w:advance(0.5) eq(c.state, "joined", "setup: it did not reach them") end
		if how == "cancelled" then cancel(w, d, FIRST) end
		if how == "both" then summon(w, DR) cancel(w, d, FIRST) end
		askAgain(w, d, "abcdeF")
		ok(DR.customers[key] == c, how .. ": the same row")
		ok(answer(w, "A", "abcdeF"), how .. ": taken")
		eq(answer(w, "N", "abcdeF"), nil, how .. ": not refused")
		eq(c.wuberRide, "abcdeF", how .. ": the new ride")
		eq(c.state, "joined", how .. ": ready to summon again")
		ok(c.tries >= 1, how .. ": and summoned before")
		-- the summon that was out brings them after all
		land(w, DR, key)
		eq(c.state, "arrived", how .. ": landed")
		ok(DR.Due(c) > 0 and not c.walked, how .. ": owes the fare")
		DR.Do("PAID", T.TESTCHAR, DR.Due(c), "t")
		w:advance(1)
		ok(c.state == "paid" or c.state == "done", how .. ": pays, " .. c.state)
		eq(DR.BlockEntry(key), nil, how .. ": nothing against them")
		T.clean(w)
	end
end)

test("297 ask again: the rider's own window: cancel while the summon is out, book again, get summoned, pay", function()
	local w, _, DR, key, c, r = setup(true)
	summon(w, DR)
	ok(r.W.CancelRide(), "the rider cancels")
	w:advance(1)
	ok(r.W.RequestRide("anita lift"), "and books again")
	w:advance(4)
	ok(r.W.ride and r.W.ride.state ~= "declined", "taken: " .. tostring(r.W.ride and r.W.ride.state) .. " " .. tostring(r.W.ride and r.W.ride.reason))
	ok(DR.customers[key] == c, "the same row")
	eq(c.wuberRide, r.W.ride.id, "with the new ride")
	summon(w, DR)
	eq(c.state, "waiting", "summoned again")
	land(w, DR, key)
	eq(c.state, "arrived", "landed")
	DR.Do("PAID", T.TESTCHAR, DR.Due(c), "t")
	w:advance(2)
	ok(c.state == "paid" or c.state == "done", "paid")
	T.clean(w)
end)

test("297 ask again: a cancel before any summon, and a new ride after paying, start afresh", function()
	local w, d, DR, key, c = setup()
	cancel(w, d, FIRST)
	eq(DR.customers[key], nil, "cancelled: off the list")
	askAgain(w, d, "abcdeF")
	local c2 = DR.customers[key]
	ok(c2 and c2 ~= c, "a fresh row")
	eq(c2.tries, 0, "not summoned")
	summon(w, DR)
	land(w, DR, key)
	DR.Do("PAID", T.TESTCHAR, DR.Due(c2), "t")
	w:advance(1)
	askAgain(w, d, "abcdeG")
	local c3 = DR.customers[key]
	ok(c3 and c3 ~= c2, "a fresh row after paying")
	eq(c3.paid, 0, "with its own fare")
	eq(c3.wuberRide, "abcdeG", "and its own ride")
	T.clean(w)
end)
