-- 2.9.9, a new rider's one question on the channel (Net/ChannelSlots.lua, the cold ask): which open drivers answer it. An open
-- driver stays silent only for other drivers a rider could really ride with: those on her own list, open, by their own word.
-- A message the list does not take (no fare, paused, the other faction) keeps nobody from answering, before the question
-- or right after it. With real drivers about, still only a few answer, and a rider is listed as fast as before.
-- (The question itself: tests/net/cold_ask_test.lua, tests/net/never_worse_265_test.lua.)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 new rider"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = dofile(T.dir .. "/lib/strangers.lua")
local RIDER = "Nora Frost"

local function world(seed)
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = seed or 11 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function driver(w, name)
	local d = w:addClient(name, { spot = "Ratchet", class = "WARLOCK", faction = "Horde", lockEngine = true })
	T.netOnly(d)
	d.W.SetDriving(true)
	return d
end

local function slots(c) return c.W.Mod("Net.ChannelSlots") end
local function answers(c) return slots(c).status().stats.coldAnswers or 0 end

-- a D of a player who is not in this world, on the drivers' own channel; o: state, price, faction
local function says(w, d, name, o)
	o = o or {}
	if not w:player(name) then S.online(w, name) end
	local f = {}
	for i = 1, 29 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "Svc", o.state or "open"
	f[8], f[9], f[10], f[11], f[13], f[14] = "1", "4", o.faction or "H", "2.9.6", "0", "1"
	w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL", nil, nil, d.W.CHANNEL)
end

-- a new rider's question, as the driver's client hears it
local n = 0
local function asks(d, rider)
	n = n + 1
	local f = { "1", "", "", "", "", "", "2.9.6", ("%04d"):format(n) }
	slots(d).coldHeard((rider or RIDER):gsub(" ", "-"), d.W.Key(rider or RIDER), f, d.W.CHANNEL)
end

local function lone(seed)
	local w = world(seed)
	local d = driver(w, "Driver Brook")
	w:advance(90)
	ok(d.W.OnNetwork(), "setup: she is on the channel")
	eq(answers(d), 0, "setup: nobody asked yet")
	return w, d
end

local NOBODY = {
	{ "no fare", { price = 0 } },
	{ "no fare and paused", { price = 0, state = "paused" } },
	{ "paused", { state = "paused" } },
	{ "the other faction", { faction = "A" } },
}
for _, c in ipairs(NOBODY) do
	test("2961 new rider: a lone driver answers though a message came right after the question: " .. c[1], function()
		local w, d = lone()
		asks(d)
		w:advance(0.4)
		says(w, d, "Evan Low", c[2])
		w:advance(6)
		eq(answers(d), 1, "she answers, once")
		T.clean(w)
	end)
end

test("2961 new rider: names the list did not take count for nobody, however many: every rider gets an answer", function()
	local w, d = lone()
	for i = 1, 6 do says(w, d, "Evan Low" .. ("abcdef"):sub(i, i), { price = 0 }) end
	for i = 1, 12 do
		asks(d, "Rider " .. string.char(64 + i) .. "shvale")
		w:advance(15)
		eq(answers(d), i, "rider " .. i .. " is answered")
	end
	T.clean(w)
end)

test("2961 new rider: one other driver who opens right after the question does not silence her", function()
	local w, d = lone()
	asks(d)
	w:advance(0.4)
	says(w, d, "Evan Low")
	w:advance(6)
	ok(d.W.drivers[d.W.Key("Evan Low")], "setup: that driver is listed")
	eq(answers(d), 1, "she is one of the three who answer among so few")
	T.clean(w)
end)

test("2961 new rider: a driver who was open and has paused counts no more", function()
	local w, d = lone()
	local names = {}
	for i = 1, 8 do names[i] = "Evan Low" .. ("abcdefgh"):sub(i, i) says(w, d, names[i]) end
	w:advance(1)
	for _, name in ipairs(names) do says(w, d, name, { state = "paused" }) end
	w:advance(1)
	for i = 1, 5 do
		asks(d, "Rider " .. string.char(64 + i) .. "shvale")
		w:advance(8)
		eq(answers(d), i, "rider " .. i .. " is answered")
	end
	T.clean(w)
end)

test("2961 new rider: among many open drivers she still answers only in her turn", function()
	local w, d = lone()
	local first, last = { "Ash", "Birch", "Clay", "Dale", "Elm" }, { "Thornby", "Moor", "Quickwell", "Vane" }
	for i = 1, 19 do says(w, d, first[(i - 1) % 5 + 1] .. " " .. last[(i - 1) % 4 + 1]) end
	w:advance(1)
	for i = 1, 20 do
		asks(d, first[(i * 3) % 5 + 1] .. string.char(96 + i) .. " " .. ("xyzuvw"):rep(i):sub(i, 2 * i))
		w:advance(12)
	end
	ok(#d.W.DriversSorted() >= 15, "setup: she lists them")
	ok(answers(d) <= 6, "about two of twenty riders, not all (" .. answers(d) .. ")")
	T.clean(w)
end)

test("2961 new rider: six real drivers, a real new rider: listed within 10 s, and three answers at most", function()
	for _, seed in ipairs({ 7, 8, 9 }) do
		local w = world(seed)
		local ds = {}
		for i, s in ipairs({ "Ash", "Birch", "Clay", "Dale", "Elm", "Gorse" }) do ds[i] = driver(w, "Driver " .. s .. "vale") end
		w:advance(90)
		says(w, ds[1], "Evan Low", { price = 0 })
		local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
		w:advance(5)
		r.W.UI.Toggle(true)
		local found
		for s = 1, 10 do
			w:advance(1)
			if next(r.W.drivers) then found = s break end
		end
		ok(found, "seed " .. seed .. ": a driver is listed within 10 s")
		w:advance(10)
		local sum = 0
		for _, d in ipairs(ds) do sum = sum + answers(d) end
		ok(sum >= 1 and sum <= 3, "seed " .. seed .. ": a few answer, not all (" .. sum .. ")")
		T.clean(w)
	end
end)
