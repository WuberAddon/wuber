-- 2.9.21: an order number (D and X, field 26) far ahead of the server's clock is ignored, as if the message had none: it puts none of
-- that driver's later words aside. A driver whose own numbers run ahead (a saved number may, by up to a day) is heard like one of an
-- older version, who sends none.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local SPOT, B, NEW = "Ratchet", "Anor Hill", "2.9.20"
local LIMIT = 120

local function clockOf(c) return c.env.GetServerTime() - c.W.Mod("Net.Transport").ORDER.DAY0 end
local function put(text, n)
	if not n then return text end
	local _, tildes = text:gsub("~", "~")
	return text .. ("~"):rep(26 - (tildes - 1)) .. n
end
local function open(price, n) return put("D~1~" .. SPOT .. "~1413~500~500~" .. price .. "~~open~1~0~~" .. NEW .. "~~~~Stormrage", n) end
local function closed(n) return put("X~1", n) end

local function scene(seed)
	local w = T.newWorld({ seed = seed or 5 })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:splitChannel(r, "lonely")
	w:addBot(B, { spot = SPOT })
	T.settle(w)
	local function say(text) w:inject(B, text, "WHISPER", r) w:advance(1) end
	local function price() local d = r.W.drivers[r.W.Key(B)] return d and d.price end
	return w, r, say, price
end

test("order ahead: after a closing numbered far ahead of the clock the driver's next word is read", function()
	for _, far in ipairs({ LIMIT + 5, 3600, 86400, 99999999 }) do
		local w, r, say, price = scene()
		say(open(6000, clockOf(r)))
		eq(price(), 6000, "listed")
		say(closed(clockOf(r) + far))
		say(open(6100, clockOf(r)))
		eq(price(), 6100, far .. " s ahead: the next word is read")
		say(closed(clockOf(r)))
		eq(price(), nil, "... and so is the closing after it")
		T.clean(w)
	end
end)

test("order ahead: an opening numbered far ahead of the clock holds no later word back", function()
	local w, r, say, price = scene()
	say(open(6000, clockOf(r)))
	say(open(7000, clockOf(r) + 99999999))
	for i = 1, 3 do
		say(open(6000 + i, clockOf(r)))
		eq(price(), 6000 + i, "word " .. i .. " is read")
	end
	T.clean(w)
end)

test("order ahead: a number far ahead leaves the order of the others as it was", function()
	local w, r, say, price = scene()
	local n = clockOf(r)
	say(open(6200, n + 2))
	say(open(6300, n + 86400))
	say(open(6100, n + 1))
	eq(price(), 6300, "an older word is older still")
	say(closed(n + 4))
	eq(price(), nil, "a newer one is read")
	say(open(6100, n + 3))
	eq(price(), nil, "older than the closing: not listed again")
	T.clean(w)
end)

test("order ahead: a number a little ahead of the clock counts as before", function()
	for _, near in ipairs({ 5, LIMIT - 10 }) do
		local w, r, say, price = scene()
		local n = clockOf(r) + near
		say(open(6000, n))
		say(closed(n + 2))
		say(open(6100, n + 1))
		eq(price(), nil, near .. " s ahead: the older opening after the closing is not read")
		say(open(6200, n + 3))
		eq(price(), 6200, "the newer one is")
		T.clean(w)
	end
end)

test("order ahead: messages without a number are read as they come, also among numbers far ahead", function()
	local w, r, say, price = scene()
	say(open(6000))
	eq(price(), 6000, "listed")
	say(closed(clockOf(r) + 99999999))
	say(open(6100))
	eq(price(), 6100, "read")
	say(closed())
	eq(price(), nil, "closed")
	T.clean(w)
end)

-- what this Wuber itself sends
local function pair(seed)
	local w = T.newWorld({ seed = seed })
	local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:splitChannel(r, "lonely")
	T.settle(w)
	local function send(what)
		if what == "X" then d.W.SendTo(r.player.name, "X")
		else d.W.SendTo(r.player.name, "D", SPOT, 1413, 500, 500, what, "", "open", 1, 0, d.W.Faction(), NEW) end
	end
	local function price() local e = r.W.drivers[r.W.Key(T.ANITA)] return e and e.price end
	return w, d, r, send, price
end
local function numbers(w, d)
	local out = {}
	for _, m in ipairs(w.addonLog) do
		if m.from == d.player.name and m.text:match("^[DX]~") then
			local _, _, f = d.W.Decode(m.text)
			if f and f[26] and f[26] ~= "" then out[#out + 1] = { n = tonumber(f[26]), at = m.at } end
		end
	end
	return out
end

test("order ahead: a busy driver's numbers stay within seconds of the clock", function()
	local w, d, r, send = pair(6)
	local t0, c0 = w.time, clockOf(d)
	for i = 1, 120 do send(i % 7 == 0 and "X" or 6000 + i) w:advance(0.25) end
	w:advance(10)
	local most, count = -1e9, 0
	for _, e in ipairs(numbers(w, d)) do count, most = count + 1, math.max(most, e.n - (c0 + e.at - t0)) end
	ok(count >= 20, "she sent many: " .. count)
	ok(most <= 10, "at most 10 s ahead: " .. most)
	T.clean(w)
end)

test("order ahead: a driver whose saved number runs a day ahead is heard at every word, in a burst out of order too", function()
	for seed = 1, 6 do
		local w, d, r, send, price = pair(seed)
		local O = d.W.Mod("Net.Transport").ORDER
		O.last = clockOf(d) + 86000
		for _, p in ipairs({ 6000, 6100, "X", 6200 }) do
			send(p)
			w:advance(2)
			eq(price(), p ~= "X" and p or nil, "read as she says it")
		end
		local sent = numbers(w, d)
		ok(sent[#sent].n > clockOf(d) + 80000, "her numbers do run ahead")
		w:advance(20)
		w:reorderWhispers(seed, 2)
		for _, p in ipairs({ 6300, 6400, "X" }) do send(p) w:advance(0.05) end
		w:advance(8)
		eq(price(), nil, "seed " .. seed .. ": closed last, not listed")
		for _, p in ipairs({ "X", 6500 }) do send(p) w:advance(0.05) end
		w:advance(8)
		eq(price(), 6500, "seed " .. seed .. ": open last, listed")
		-- (her clock's own numbers again, after a day away)
		O.last = 0
		send(6600)
		w:advance(4)
		eq(price(), 6600, "her numbers back at the clock: read")
		T.clean(w)
	end
end)
