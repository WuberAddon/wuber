-- Red team c: junk replies under the game's own limit (one sender: 10 addon messages at once, then 1 a second).
-- Promise: whether one attacker or a gang of five different names (each inside that limit) sends junk requests,
-- the driver's acceptance of a real rider still reaches the rider within 6 s of the driver accepting, and the
-- driver's send queue does not pile up.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local NAMES = { "Evil Guy", "Evil Gal", "Evil Kid", "Evil Dog", "Evil Cat" }

local function junk(n, i)
	return string.char(65 + n % 26) .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26) % 26) .. "XYZ"
end

-- one name's allowance: 10 at once, then 1 a second
local function spam(w, target, names, second, seq, make)
	for n, name in ipairs(names) do
		local count = second == 0 and 10 or 1
		for _ = 1, count do
			seq[n] = (seq[n] or 0) + 1
			w:inject(name, make(n, seq[n]), "WHISPER", target)
		end
	end
end

local function run(count, make, where)
	local names = {}
	for i = 1, count do names[i] = NAMES[i] end
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(5)
	local seq = {}
	local target = where == "rider" and r or d
	if count > 0 then spam(w, target, names, 0, seq, make) end
	w:advance(0.5)
	local peak = d.W.QueueLength()
	local ride = r.W.RequestRide("anita lift")
	local second, sawAt, acceptedAt = 0, nil, nil
	local acceptCall
	for t = 1, 40 do
		second = t
		if count > 0 then spam(w, target, names, second, seq, make) end
		w:advance(1)
		peak = math.max(peak, d.W.QueueLength())
		if not sawAt then
			for _, q in ipairs(d.W.incoming) do if q.id == ride.id then sawAt = t end end
			if sawAt then d.W.AcceptRequest(ride.id, 5, TESTCHAR) acceptCall = t end
		elseif not acceptedAt then
			local s = r.W.ride and r.W.ride.state
			if s and s ~= "requesting" then acceptedAt = t end
		end
		if acceptedAt then break end
	end
	T.clean(w)
	return sawAt, acceptedAt and (acceptedAt - acceptCall) or nil, peak
end

local function cell(label, count, make, where)
	local saw, acc, peak = run(count, make, where)
	print(("CELL %s: request heard after %s s, acceptance %s s after the driver accepted, driver queue peak %d"):format(label, tostring(saw), tostring(acc), peak))
	return saw, acc, peak
end

local cheap = function(n, i) return "R~1~" .. junk(n, i) .. "~Ratchet~1" end

test("rt_c paced flood: junk requests from one attacker inside the game's limit", function()
	local _, base = cell("control", 0, cheap)
	ok(base and base <= 3, "control: acceptance after " .. tostring(base) .. " s")
	local saw, acc, peak = cell("1 attacker, junk requests", 1, cheap)
	ok(saw and saw <= 6 and acc and acc <= 6, "request heard after " .. tostring(saw) .. " s, acceptance after " .. tostring(acc) .. " s")
	ok(peak <= 12, "driver queue peak " .. peak)
end)

test("rt_c paced flood: junk requests from a gang of five names inside the game's limit", function()
	local saw, acc, peak = cell("5 attackers, junk requests", 5, cheap)
	ok(saw and saw <= 6 and acc and acc <= 6, "request heard after " .. tostring(saw) .. " s, acceptance after " .. tostring(acc) .. " s")
	ok(peak <= 12, "driver queue peak " .. peak)
end)
