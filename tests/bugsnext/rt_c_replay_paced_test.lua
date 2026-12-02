-- Red team c: a booked rider repeating its request, inside the game's limit (10 addon messages at once, then 1 a second).
-- Promise: with one booked rider, or a gang of five (each with an accepted ride) repeating, the driver's acceptance of a
-- real rider still reaches that rider within 6 s of the driver accepting, and the driver's send queue does not pile up.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local NAMES = { "Evil Guy", "Evil Gal", "Evil Kid", "Evil Dog", "Evil Cat" }
local IDS = { "AaBbCc", "DdEeFf", "GgHhIi", "JjKkLl", "MmNnOo" }

local function run(count)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(5)
	for n = 1, count do
		w:inject(NAMES[n], "R~1~" .. IDS[n] .. "~Ratchet~5000", "WHISPER", d)
		w:advance(0.5)
		d.W.AcceptRequest(IDS[n], 5, NAMES[n])
		w:advance(2)
	end
	w:advance(6)
	local function repeats(second)
		for n = 1, count do
			for _ = 1, second == 0 and 10 or 1 do w:inject(NAMES[n], "R~1~" .. IDS[n] .. "~Ratchet~5000", "WHISPER", d) end
		end
	end
	repeats(0)
	w:advance(0.5)
	local peak = d.W.QueueLength()
	local ride = r.W.RequestRide("anita lift")
	local sawAt, acceptCall, accAfter
	for t = 1, 40 do
		repeats(t)
		w:advance(1)
		peak = math.max(peak, d.W.QueueLength())
		if not sawAt then
			for _, q in ipairs(d.W.incoming) do if q.id == ride.id then sawAt = t end end
			if sawAt then d.W.AcceptRequest(ride.id, 5, TESTCHAR) acceptCall = t end
		else
			local s = r.W.ride and r.W.ride.state
			if s and s ~= "requesting" then accAfter = t - acceptCall break end
		end
	end
	T.clean(w)
	print(("CELL replay %d attacker(s): request heard after %s s, acceptance %s s after the driver accepted, queue peak %d"):format(count, tostring(sawAt), tostring(accAfter), peak))
	return sawAt, accAfter, peak
end

test("rt_c paced replay: one booked rider repeating its request inside the limit", function()
	local _, base = run(0)
	ok(base and base <= 3, "control: acceptance after " .. tostring(base) .. " s")
	local saw, acc, peak = run(1)
	ok(saw and saw <= 6 and acc and acc <= 6, "heard after " .. tostring(saw) .. " s, acceptance after " .. tostring(acc) .. " s")
	ok(peak <= 12, "queue peak " .. peak)
end)

test("rt_c paced replay: a gang of five booked riders repeating inside the limit", function()
	local saw, acc, peak = run(5)
	ok(saw and saw <= 6 and acc and acc <= 6, "heard after " .. tostring(saw) .. " s, acceptance after " .. tostring(acc) .. " s")
	ok(peak <= 12, "queue peak " .. peak)
end)
