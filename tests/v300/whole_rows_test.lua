-- 3.0.0: the first rows of the driver list are whole within seconds, also when the window opens for the first time and many players open
-- it at once.
--   somebody new asks who drives: two or three drivers answer by whisper, or one on the name for all who came (2.9.17,
--   Net.ChannelSlots coldPublic, which took the place of the six drivers who each said a row there), and the list asks for the rest
--   the first channel name is full: nothing at all comes back, and the next name is asked at once (Net.ChannelSlots coldPeek)
--   ride messages: two turns of the outbox are kept for them while somebody has asked for a ride (Net.Transport NETK.RIDE_ROOM)
-- The scenes at the end say their figures: a rush of players on many drivers, with a busy driver among them, and older versions about.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)

local function chan(c) return c.W.Mod("Net.Channels") end
local function key(c) return c.W.Key(c.player.name) end
local function world(seed)
	local w = T.newWorld({ seed = seed or 1, frameStep = 1 })
	Swarm.fastClock(w)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
local function letters(i) return string.char(97 + math.floor(i / 26)) .. string.char(97 + i % 26) end
local function driver(w, name, price, rewrite)
	local c = Swarm.addClient(w, name .. " Test", { light = true, driver = true, rewrite = rewrite })
	c.price = price or 10000
	c.W.SetLocalDriver(function()
		if c.W.Char().drive ~= true then return nil end
		return { dest = "Orgrimmar", mapID = c.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5, price = c.price,
			service = c.W.Me(), state = "open", team = 3, seats = 4 }
	end)
	return c
end
local function drivers(w, n, rewrite)
	local out = {}
	for i = 1, n do out[i] = driver(w, "Drv" .. letters(i), 10000 + 100 * i, rewrite) end
	w:advance(20)
	for _, d in ipairs(out) do d.W.SetDriving(true) w:advance(2) end
	w:advance(120)
	return out
end
-- what players sent since `from`: kind, chat type, who and to whom (each nil: any)
local function sent(w, from, kind, chat, who, to)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.at >= from and (e.text or ""):match("^(%u+)~") == kind and (not chat or e.chatType == chat) and (not who or e.from == who)
			and (not to or e.target and T.H.key(e.target) == T.H.key(to)) then out[#out + 1] = e end
	end
	return out
end
local function first(c, n)
	local out = {}
	for i, d in ipairs(c.W.DriverList.Sorted("list")) do if i <= n then out[i] = d end end
	return out
end
---------------------------------------------------------------------------
-- A driver many ask
---------------------------------------------------------------------------
-- n riders ask d in one second
local function crowd(w, d, n, tag)
	local names = {}
	for i = 1, n do
		names[i] = tag .. letters(i) .. " Test"
		w:addBot(names[i], { spot = "Orgrimmar" })
	end
	w:advance(1)
	local at = w.time
	for _, name in ipairs(names) do
		w:inject(name, "Q~1~1~~~~~~" .. d.W.VERSION, "WHISPER", d)
	end
	return at, names
end

test("whole rows 300: a rider's ride never waits behind the answers", function()
	local w = world(3)
	local d = drivers(w, 1)[1]
	local at = crowd(w, d, 20, "Qqq")
	w:addBot("Ride Test", { spot = "Orgrimmar" })
	w:inject("Ride Test", "R~1~Abcdef~Orgrimmar~20000~1~5~" .. d.W.VERSION, "WHISPER", d)
	eq(#d.W.incoming, 1)
	local r = d.W.incoming[1]
	ok(d.W.AcceptRequest(r.id, 5, r.buyer, r.price))
	w:advance(3)
	local a = sent(w, at, "A", "WHISPER", d.player.name)
	eq(#a, 1, "the yes is out with twenty waiting")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Somebody new asks on the channel
---------------------------------------------------------------------------
test("whole rows 300: somebody new asks who drives: six whole rows within eight seconds, one player or three at once, and the name stays quiet", function()
	for _, n in ipairs({ 1, 3 }) do for seed = 1, 2 do
		local w = world(seed)
		drivers(w, 12)
		local rs, whole = {}, {}
		for i = 1, n do rs[i] = Swarm.addClient(w, "New" .. letters(i) .. " Test", { light = true }) end
		w:advance(400)
		local at = w.time
		for _, r in ipairs(rs) do Swarm.setWindow(r, true) end
		for s = 1, 12 do
			w:advance(1)
			for i, r in ipairs(rs) do
				local k = 0
				for _, d in ipairs(first(r, 6)) do if not d.told then k = k + 1 end end
				if k == 6 then whole[i] = whole[i] or s end
			end
		end
		for i = 1, n do ok((whole[i] or 99) <= 8, n .. " players, seed " .. seed .. ": seconds to six whole rows: " .. tostring(whole[i])) end
		ok(#sent(w, at, "D", "CHANNEL") <= 4, "rows said on the name for them: " .. #sent(w, at, "D", "CHANNEL"))
		T.clean(w)
	end end
end)

-- 90 riders, one every two seconds, on nine drivers. -> the most rows said on the name in one minute, and how many riders heard of no
-- driver within ten seconds of their first question
local function stream(seed, rewrite)
	local w = world(seed)
	local ds = drivers(w, 9, rewrite)
	local name, at, came = chan(ds[1]).current(), w.time, {}
	for i = 1, 90 do
		local who = "Flow" .. letters(i) .. " Test"
		w:addBot(who, { spot = "Orgrimmar" })
		w:inject(who, "Q~1~~~~~~~" .. ds[1].W.VERSION .. "~" .. ("b%03d"):format(i), "CHANNEL", nil, "WUBER", name)
		came[i] = { who = who, at = w.time }
		w:advance(2)
	end
	w:advance(10)
	local all = sent(w, at, "D", "CHANNEL")
	local top, none = 0, 0
	for i = 1, #all do
		local n = 0
		for j = i, #all do if all[j].at < all[i].at + 60 then n = n + 1 end end
		top = math.max(top, n)
	end
	for _, c in ipairs(came) do
		local got = #sent(w, c.at, "D", "WHISPER", nil, c.who) > 0
		for _, e in ipairs(all) do if e.at >= c.at and e.at <= c.at + 10 then got = true end end
		if not got then none = none + 1 end
	end
	T.clean(w)
	return top, none
end

-- One scene alone says little: with the released 2.9.18 it is 1 to 13 riders of 90, by the seed. So the twelve are judged together, and
-- each has a ceiling of its own.
local SEEDS = 12
local function twelve(rewrite)
	local sum, tops, nones = 0, {}, {}
	for seed = 1, SEEDS do
		tops[seed], nones[seed] = stream(seed, rewrite)
		sum = sum + nones[seed]
	end
	local said = " (by seed: " .. table.concat(nones, ", ") .. "; rows in one minute: " .. table.concat(tops, ", ") .. ")"
	-- (2.9.18 released: 78 of the 1,080)
	ok(sum <= 9 * SEEDS, "riders of " .. 90 * SEEDS .. " who heard of no driver within ten seconds of their first question: " .. sum .. said)
	for seed = 1, SEEDS do
		ok(nones[seed] <= 18, "seed " .. seed .. ": riders of 90 who heard of no driver within ten seconds: " .. nones[seed] .. said)
		-- (2.9.17 released: 36 to 39; 2.9.18: 24 to 27 with Windows' random numbers; this one with Linux' own: 24 to 28)
		ok(tops[seed] <= 30, "seed " .. seed .. ": in one minute: " .. tops[seed] .. said)
	end
end

test("whole rows 300: however many come one after the other, nine in ten are answered at their first question and the name carries no more messages than with 2.9.17", function()
	twelve()
end)

-- The proof, with WUBER_PROVE=1: without the public answer (Net/ChannelSlots.lua coldPublic) the test above is red.
if os.getenv("WUBER_PROVE") == "1" then
	test("whole rows 300 proof: without the public answer more than one in ten hear of nobody", function()
		local n = 0
		local good, why = pcall(twelve, function(_, file, text)
			if file:gsub("\\", "/") ~= "Net/ChannelSlots.lua" then return text end
			local out, hits = text:gsub("\nlocal function coldPublic%(l%)", "%0\n\tif l then return end", 1)
			n = n + hits
			return out
		end)
		eq(n, 9 * SEEDS, "control: taken out of every driver")
		ok(not good and tostring(why):find("who heard of no driver within ten seconds", 1, true), "red for that reason: " .. tostring(why))
		print("      caught: " .. tostring(why))
	end)
end

test("whole rows 300: ten players open the window for the first time: the first six rows are whole within ten seconds", function()
	local w = world(5)
	drivers(w, 12)
	local rs, whole = {}, {}
	for i = 1, 10 do rs[i] = Swarm.addClient(w, "New" .. letters(i) .. " Test", { light = true }) end
	w:advance(400) -- (a shut window hears nothing by then)
	local opened = {}
	for s = 1, 22 do
		if rs[s] then Swarm.setWindow(rs[s], true) opened[s] = s end
		w:advance(1)
		for i, r in ipairs(rs) do if opened[i] then
			local rows, n = first(r, 6), 0
			for _, d in ipairs(rows) do if not d.told then n = n + 1 end end
			if n == 6 then whole[i] = whole[i] or s + 1 - opened[i] end
		end end
	end
	local late = 0
	for i = 1, 10 do if (whole[i] or 99) > 10 then late = late + 1 end end
	eq(late, 0, "players still without six whole rows after ten seconds")
	T.clean(w)
end)

-- Forty drivers with long names do not go into one table. It always left out the same ones, those who had been quiet longest, so no
-- number of tables ever named them.
test("whole rows 300: a table with no room for everybody leaves out others each time", function()
	local w = world(7)
	local d = drivers(w, 1)[1]
	local W, RL, now = d.W, d.W.Mod("Net.RingList"), d.W.Mod("Net.Base").now()
	for i = 1, 39 do
		local name = "Longname" .. letters(i) .. " Duskhollow"
		W.drivers[W.Key(name)] = { key = W.Key(name), name = name, addr = name, state = "open", price = 10000 + i, dest = "Orgrimmar", heard = now - i }
	end
	local b, told = W.DriverBeacon(), {}
	for i = 1, 12 do
		local q = { "1", "", "", "", "l", "", W.VERSION }
		local out = RL.turnTable("rider" .. i .. " test", q, b, now)
		ok(out, "a table goes")
		for _, m in ipairs(out) do
			local z = RL.parseZ({ unpack(m, 2, table.maxn(m)) })
			for _, r in ipairs(z.rows) do told[r.key] = (told[r.key] or 0) + 1 end
		end
	end
	local least = 99
	for key in pairs(W.drivers) do least = math.min(least, told[key] or 0) end
	ok(least >= 1, "twelve tables name every driver, the one named least " .. least .. " times")
	-- (an asker who reads four lists gets them, an older one never more than three)
	local old = #RL.turnTable("rider old", { "1", "", "", "", "l", "", "2.9.13" }, b, now)
	RL.K.TABLE_LONG = "2.9.13"
	local new = RL.turnTable("rider new", { "1", "", "", "", "l", "", "2.9.13" }, b, now)
	RL.K.TABLE_LONG = "3.0.0"
	local rows = 0
	for _, m in ipairs(new) do rows = rows + #RL.parseZ({ unpack(m, 2, table.maxn(m)) }).rows end
	eq(old, 3, "lists for an older asker")
	eq(#new, 4, "lists for one who reads four")
	ok(rows >= 32, "with names this long still eight rows a list: " .. rows)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A full channel name
---------------------------------------------------------------------------
-- From now on the first name is full for every client in the table it gives back: it takes the join, and gives and takes nothing; the
-- client is told nothing.
local function fullFirst(w)
	local out = {}
	local function seat(client)
		for _, e in ipairs(client.player.channels) do
			if out[client] and not e.pending and e.name:lower() == chan(client).Name(1):lower() then
				e.deaf = true
				if w.channels[e.name:lower()] then w.channels[e.name:lower()].members[client] = nil end
			end
		end
	end
	local join, send = w.joinChannel, w.sendAddon
	function w.joinChannel(self, client, name)
		local a, b = join(self, client, name)
		self:after(self.joinDelay + 0.001, function() seat(client) end, client, "seat")
		return a, b
	end
	function w.sendAddon(self, client, ...) seat(client) return send(self, client, ...) end
	return out
end
test("whole rows 300: the first name is full: a new rider lists the driver on the second one within ten seconds, whole", function()
	for seed = 1, 2 do
		local w = world(seed)
		local out = fullFirst(w)
		drivers(w, 3)
		local late, r = driver(w, "Late", 9000), Swarm.addClient(w, "Rider Test", { light = true })
		out[late], out[r] = true, true
		w:advance(10)
		late.W.SetDriving(true)
		w:advance(200)
		eq(chan(late).indexOf(late.W.CHANNEL), 2, "seed " .. seed .. ": the late driver speaks on the second name")
		Swarm.setWindow(r, true)
		local took
		for s = 1, 30 do
			w:advance(1)
			local d = r.W.drivers[key(late)]
			if d and not d.told then took = took or s end
		end
		ok(took and took <= 10, "seed " .. seed .. ": seconds to the whole row: " .. tostring(took))
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- The scenes
---------------------------------------------------------------------------
local Base = dofile(T.dir .. "/lib/baseline.lua")(T)
local PLACES = { "Orgrimmar", "Kargath", "Ratchet", "Undercity", "Crossroads" }
local function med(l)
	table.sort(l)
	if #l == 0 then return 0, 0, 0 end
	return l[math.ceil(#l / 2)], l[math.ceil(#l * 0.9)], l[#l]
end
-- o: drivers, riders (they open within ten seconds, for the first time), oldDrivers, oldRiders (the version in main), busy (five riders
-- have asked the cheapest driver, who says yes to each and then has one or five ride messages at once to send, again and again)
local function rush(o)
	local w, ds, vs, all = world(o.seed or 1), {}, {}, {}
	local function add(name, old, isDriver)
		local c = Swarm.addClient(w, name .. " Test", { light = true, driver = isDriver, addonDirs = old and { Wuber = Base.dir() } or nil })
		all[#all + 1] = c
		return c
	end
	for i = 1, o.drivers do
		local c = add("Drv" .. letters(i), o.oldDrivers, true)
		c.price = 10000 + 100 * ((i * 37) % 97)
		c.W.SetLocalDriver(function()
			if c.W.Char().drive ~= true then return nil end
			return { dest = PLACES[1 + i % #PLACES], mapID = c.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5, price = c.price,
				service = c.W.Me(), state = "open", team = 3, seats = 4 }
		end)
		ds[i] = c
	end
	w:advance(10)
	for _, d in ipairs(ds) do d.W.SetDriving(true) w:advance(120 / o.drivers) end
	for i = 1, o.riders do vs[i] = add("Rid" .. letters(i), o.oldRiders) end
	w:advance(400)
	local t0, busy, W = w.time, nil, nil
	local asked, words, opened, full = {}, 0, {}, {}
	if o.busy then
		busy = ds[1]
		for _, d in ipairs(ds) do if d.price < busy.price then busy = d end end
		W = busy.W
		for i = 1, 5 do
			local n = "Queue" .. string.char(96 + i) .. " Test"
			w:addBot(n, { spot = "Orgrimmar" })
			w:inject(n, "R~1~Abcde" .. string.char(96 + i) .. "~" .. W.DriverBeacon().dest .. "~20000~1~5~" .. W.VERSION, "WHISPER", busy)
		end
		eq(#W.incoming, 5, "five riders in the queue")
	end
	local function say(r, i)
		words = words + 1
		if r.state ~= "accepted" then asked[#asked + 1] = { at = w.time, kind = "A", to = r.buyerKey } W.AcceptRequest(r.id, 5, r.buyer, r.price) return end
		local kind = ({ "S", "C", "P" })[1 + i % 3]
		asked[#asked + 1] = { at = w.time, kind = kind, to = r.buyerKey }
		W.SendTo(r.addr or r.buyer, kind, r.id, "x" .. words)
	end
	for s = 1, 45 do
		for i, v in ipairs(vs) do if not opened[i] and (i - 1) * 10 / o.riders < s then Swarm.setWindow(v, true) opened[i] = w.time end end
		if busy and s >= 3 then
			for i = 1, s % 10 == 0 and 5 or s % 3 == 0 and 1 or 0 do say(W.incoming[1 + (s + i) % #W.incoming], s + i) end
		end
		w:advance(1)
		for i, v in ipairs(vs) do if opened[i] and not full[i] then
			local rows, n = first(v, 6), 0
			for _, d in ipairs(rows) do if not d.told then n = n + 1 end end
			if n == 6 then full[i] = w.time - opened[i] end
		end end
	end
	-- what the figures are
	local times, waits, used = {}, {}, {}
	for i = 1, #vs do times[i] = full[i] or 99 end
	for _, a in ipairs(asked) do
		local hit
		for i, e in ipairs(w.addonLog) do
			if not hit and not used[i] and e.at >= a.at and e.from == busy.player.name and e.chatType == "WHISPER" and type(e.target) == "string"
				and T.H.key(e.target) == a.to and e.text:sub(1, 2) == a.kind .. "~" then hit = i end
		end
		if hit then used[hit] = true end
		waits[#waits + 1] = hit and w.addonLog[hit].at - a.at or 99
	end
	-- (the game takes ten messages at once from a player and then one a second: how few were left of the ten, at worst)
	local left, low, n = {}, 10, {}
	for _, e in ipairs(w.addonLog) do
		local x = left[e.from] or { 10, e.at }
		x[1], x[2] = math.min(10, x[1] + e.at - x[2]) - 1, e.at
		left[e.from], low = x, math.min(low, x[1])
		if e.at >= t0 and e.at < t0 + 30 then n[e.from] = (n[e.from] or 0) + 1 end
	end
	local refused, dn, vn = 0, {}, {}
	for _, c in ipairs(all) do refused = refused + (c.throttled or 0) end
	for i, d in ipairs(ds) do dn[i] = n[d.player.name] or 0 end
	for i, v in ipairs(vs) do vn[i] = n[v.player.name] or 0 end
	local f1, f2, f3 = med(times)
	local w1, w2, w3 = med(waits)
	local d1, d2, d3 = med(dn)
	local r1, r2, r3 = med(vn)
	print(("whole rows: %s: six whole rows after %d/%d/%d s; ride messages %d waited %.1f/%.1f/%.1f s; messages in 30 s: a driver %d/%d/%d, a rider %d/%d/%d; left of the game's ten %.1f, refused %d")
		:format(o.name, f1, f2, f3, #waits, w1, w2, w3, d1, d2, d3, r1, r2, r3, low, refused))
	eq(refused, 0, "nothing refused by the game")
	ok(low >= 2, "nobody comes near the game's limit: " .. low)
	T.clean(w)
	return f1, f2, f3, w1, w3
end

test("whole rows 300: 60 drivers, 20 players open at once, and a driver with five riders: the rows in seconds, a ride message never late", function()
	local _, most, _, wait, worst = rush({ name = "60 drivers, 20 riders, a busy driver", drivers = 60, riders = 20, busy = true })
	ok(most <= 15, "nine in ten within 15 s: " .. most)
	ok(wait <= 0.1 and worst <= 4, "ride messages: " .. wait .. ", " .. worst)
end)

test("whole rows 300: the same with 150 drivers", function()
	local _, most, _, wait, worst = rush({ name = "150 drivers, 20 riders, a busy driver", drivers = 150, riders = 20, busy = true })
	ok(most <= 15, "nine in ten within 15 s: " .. most)
	ok(wait <= 0.1 and worst <= 4, "ride messages: " .. wait .. ", " .. worst)
end)

test("whole rows 300: twelve drivers, 30 players at once", function()
	local _, most = rush({ name = "12 drivers, 30 riders", drivers = 12, riders = 30 })
	ok(most <= 15, "nine in ten within 15 s: " .. most)
end)

test("whole rows 300: players on the version in main among drivers of this one: no later than among their own", function()
	local a = select(2, rush({ name = "12 drivers, 10 riders on main's version", drivers = 12, riders = 10, oldRiders = true }))
	local b = select(2, rush({ name = "12 drivers and 10 riders on main's version", drivers = 12, riders = 10, oldDrivers = true, oldRiders = true }))
	ok(a <= b + 3, a .. " s against " .. b)
end)

test("whole rows 300: players on this version among drivers of the one in main: no later than those drivers' own riders", function()
	local a = select(2, rush({ name = "12 drivers on main's version, 10 riders", drivers = 12, riders = 10, oldDrivers = true, seed = 2 }))
	local b = select(2, rush({ name = "12 drivers and 10 riders on main's version, seed 2", drivers = 12, riders = 10, oldDrivers = true, oldRiders = true, seed = 2 }))
	ok(a <= b + 3, a .. " s against " .. b)
end)

-- Twelve drivers on the first name, which is full from then on: three more drivers come, ten seconds apart, and six riders among them.
-- Seconds until each of the six has each of the three in the list, and whole.
local function second(seed)
	local w = world(seed)
	local out, ds, new, vs, opened, shown, whole = fullFirst(w), {}, {}, {}, {}, {}, {}
	for i = 1, 12 do ds[i] = driver(w, "Drv" .. letters(i), 10000 + 100 * ((i * 37) % 97)) end
	w:advance(10)
	for _, d in ipairs(ds) do d.W.SetDriving(true) w:advance(10) end
	w:advance(420)
	for i = 1, 3 do new[i] = driver(w, "New" .. letters(i), 5000 + 100 * i) out[new[i]] = true end
	for i = 1, 6 do vs[i] = Swarm.addClient(w, "Rid" .. letters(i) .. " Test", { light = true }) out[vs[i]] = true end
	w:advance(5)
	for s = 0, 180 do
		for i, d in ipairs(new) do if not opened[d] and s >= (i - 1) * 10 then d.W.SetDriving(true) opened[d] = w.time end end
		for i, v in ipairs(vs) do if not opened[v] and s >= 5 + (i - 1) * 20 / 6 then Swarm.setWindow(v, true) opened[v] = w.time end end
		w:advance(1)
		for i, v in ipairs(vs) do for j, d in ipairs(new) do if opened[v] and opened[d] then
			local id, row = (i - 1) * 3 + j, v.W.drivers[key(d)]
			local t = w.time - math.max(opened[v], opened[d])
			if row then shown[id] = shown[id] or t end
			if row and not row.told then whole[id] = whole[id] or t end
		end end end
	end
	local a, b = {}, {}
	for i = 1, 18 do a[i], b[i] = math.floor((shown[i] or 999) + 0.5), math.floor((whole[i] or 999) + 0.5) end
	print("second name: seed " .. seed .. ": listed after " .. table.concat(a, " ") .. " | whole after " .. table.concat(b, " "))
	T.clean(w)
	return a, b
end

test("whole rows 300: the first name is full: drivers on the second one and riders who come at the same time find each other", function()
	-- (the seed decides what falls together: over forty seeds one in five took 38 to 50 s, as many with the stops of Net.ChannelSpread as
	-- with none at all. So five seeds: the middle one of them, and a cap no seed goes over.)
	local all = {}
	for seed = 1, 5 do
		local _, b = second(seed)
		local _, most = med(b)
		ok(most <= 55, "seed " .. seed .. ": nine in ten within 55 seconds: " .. most)
		all[seed] = most
	end
	local said = table.concat(all, " ")
	ok(med(all) <= 35, "the middle one of five seeds: nine in ten within 35 seconds: " .. said)
end)
