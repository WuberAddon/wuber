-- Tests of the rider's side of the rings build, section B (Net.RingRider with both switches on): one lighthouse for the
-- wanted place, the list kept by a renewal each minute, a second opinion from another driver, and the rows she is told.
--   Scenes with real clients: five lists-on drivers at one place of whom the rider knows one; booking a told row with full
--   clients (the real rider window); nothing new on screen.
--   Scenes driven by hand (a bot is the lighthouse, world:inject gives her D and M): a told row looks like any other row, is
--   replaced by the driver's own D, goes with the home's g; the home dies; a lying home and the second opinion; an older
--   version as home; no ring-capable driver; a closed window; favourites still asked; the whisper count with 40 seen names.
-- Helpers: tests/lib/rings.lua (R.onLists: both switches on).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR = T.TESTCHAR

local SPOT = "Ratchet"

local function alpha(i)
	local s = ""
	repeat
		s = string.char(96 + (i - 1) % 26 + 1) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
local function dname(i) return "Dr" .. alpha(i) .. " Test" end
local function sname(i) return "Se" .. alpha(i) .. " Seen" end

-- A lists-on driver (a full client, as a player would run) at Ratchet on the common channel; her ring takes her own version.
local function lhDriver(w, name, opts)
	opts = opts or {}
	local c = R.driver(w, name, { rewrite = opts.rewrite or R.onLists, spot = opts.spot or SPOT, netOnly = opts.netOnly })
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	return c
end

-- The rider: lists on, cut off from the channel (she hears nobody unless she asks), knowing the named drivers from earlier.
local function listRider(w, known, opts)
	opts = opts or {}
	local r = R.rider(w, opts.name or TESTCHAR, { rewrite = opts.rewrite or R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = opts.minVer or r.W.VERSION end
	local stamp = r.env.time()
	for i, name in ipairs(known or {}) do
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
	end
	return r
end

local function qsFrom(w, from)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		local _, _, f = w.clients[1].W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] or nil }
	end
	return out
end

local function distinctTargets(list)
	local seen, n = {}, 0
	for _, q in ipairs(list) do
		local k = q.to:lower()
		if not seen[k] then seen[k] = true n = n + 1 end
	end
	return n
end

local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

-- a driver (a bot) tells the rider her D by whisper: a full, current one (version, realm, map and place on it)
local function dFrom(w, r, name, price, state, dest, ver)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. (ver or r.W.VERSION) .. "~~~~Stormrage", "WHISPER", r)
end

-- an M from a bot to the rider: what is "f", "c", "s"; rows { name, state, price, age, mark }
local function mFrom(w, r, from, what, rows, place, unknown, invented)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	for _, x in ipairs(rows or {}) do
		if not invented and not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
	local fields = r.W.Mod("Net.RingList").buildM(what, place == nil and SPOT or place, rows, unknown)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

local function row(name, price, state, age)
	return { name = name, state = state or "o", price = price or 6000, age = age or 5, mark = 1 }
end

-- A hand-driven home: the rider wants Ratchet, knows only the named bot, opens her window; the bot answers her first list
-- question with a D of the current version. Returns the world, the rider and the bot's name.
local function handHome(seed, lhName, opts)
	opts = opts or {}
	local w = T.newWorld({ seed = seed })
	local r = listRider(w, { lhName }, opts)
	w:addBot(lhName, { spot = SPOT })
	T.settle(w)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

-- Keeps a hand-driven lighthouse alive: whenever the rider has sent her a list question, she answers with her D.
local function tend(w, r, lh, seconds)
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, seconds do
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == lh:lower() and qs[i].ask then dFrom(w, r, lh) end
		end
		seen = #qs
	end
end

---------------------------------------------------------------------------
-- The scene: five drivers at one place, the rider knows ONE
---------------------------------------------------------------------------

test("rings list rider: five lists-on drivers at one place, she knows one: within 60 s she lists all five, having asked at most two", function()
	local w = T.newWorld({ seed = 5 })
	local ds = {}
	for i = 1, 5 do ds[i] = lhDriver(w, dname(i), { netOnly = true }) end
	T.settle(w)
	for i = 1, 5 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	w:advance(20) -- the drivers hear each other: a ring
	local r = listRider(w, { dname(1) })
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(60)
	for i = 1, 5 do ok(listed(r, dname(i)), dname(i) .. " is listed") end
	local qs = qsFrom(w, TESTCHAR)
	ok(distinctTargets(qs) <= 2, "questions went to at most two drivers (home and second opinion), not five: " .. distinctTargets(qs))
	eq(Mod.home(), r.W.Key(dname(1)), "her home is the one she knew")
	local told = Mod.told()
	ok(#told >= 3, "the rows of the others were told (" .. #told .. ")")
	local st = Mod.stats().lists
	ok(st.questions.l >= 1 and st.lists.f >= 1, "one list question, one first list")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Told rows, by hand
---------------------------------------------------------------------------

local LH = "Lig Housea"

test("rings list rider: a told row has the fields of a first-hand row, and every sort of the driver list puts it where a first-hand row goes", function()
	local w, r = handHome(11, LH)
	dFrom(w, r, LH)
	w:advance(1)
	dFrom(w, r, "Ann Firsthand", 6500, "open", SPOT)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000, "b"), row("Di Told", 8000, "p") })
	w:advance(3)
	local told, first = listed(r, "Bea Told"), listed(r, "Ann Firsthand")
	ok(told and first, "both rows are listed")
	ok(told.told == true and told.toldBy == r.W.Key(LH) and told.toldAt and told.toldAge == 5, "the internal marks")
	ok(not first.told, "a first-hand row has none")
	local internal = { told = true, toldBy = true, toldAt = true, toldAge = true, whisperAt = true, via = true }
	local lacks = {}
	for k, v in pairs(first) do
		if not internal[k] then
			if told[k] == nil then lacks[#lacks + 1] = k else eq(type(told[k]), type(v), "and of the same type: " .. k) end
		end
	end
	table.sort(lacks)
	-- what a told row truly lacks (a map pin, a flight, a version, a realm): nothing else
	eq(table.concat(lacks, ","), "mapID,realm,ver,x,y", "the fields a told row lacks next to a full, current driver")
	for k in pairs(told) do
		if not internal[k] then ok(first[k] ~= nil, "no field only a told row has: " .. k) end
	end
	eq(told.dest, SPOT, "its place is the M's place") eq(told.state, "open", "state") eq(told.price, 6000, "price")
	eq(listed(r, "Cy Told").state, "busy", "busy") eq(listed(r, "Di Told").state, "paused", "paused")
	-- the same drivers all first-hand, in a control rider: every order of the list is the same
	local w2 = T.newWorld({ seed = 11 })
	local c = listRider(w2, {})
	T.settle(w2)
	for _, e in ipairs({ { LH, 6000 }, { "Ann Firsthand", 6500 }, { "Bea Told", 6000 }, { "Cy Told", 7000, "busy" }, { "Di Told", 8000, "paused" } }) do
		dFrom(w2, c, e[1], e[2], e[3], SPOT)
	end
	w2:advance(2)
	local function names(rider, order)
		local out = {}
		for _, d in ipairs(rider.W.DriverList.Sorted(order)) do out[#out + 1] = d.name end
		return table.concat(out, ",")
	end
	for _, order in ipairs({ "price", "ready", "best" }) do
		eq(names(r, order), names(c, order), "the order '" .. order .. "' is the same as with every driver first-hand")
	end
	T.clean(w) T.clean(w2)
end)

test("rings list rider: a driver's own D replaces a told row at once and for good; a told row never changes a first-hand row that is alive", function()
	local w, r = handHome(12, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	local Mod = r.W.Mod("Net.RingRider")
	ok(listed(r, "Bea Told").told, "told first")
	dFrom(w, r, "Bea Told", 6600)
	w:advance(1)
	local d = listed(r, "Bea Told")
	ok(d and not d.told and not d.toldBy and not d.toldAt and not d.toldAge, "her own D: the marks are gone")
	eq(d.price, 6600, "her own price") eq(d.ver, r.W.VERSION, "and her version") eq(#Mod.told(), 1, "one told row is left")
	-- the home now tells a different price for her: first-hand stays
	tend(w, r, LH, 1)
	mFrom(w, r, LH, "c", { row("Bea Told", 5100), row("Cy Told", 7100) })
	w:advance(1)
	eq(listed(r, "Bea Told").price, 6600, "a told row does not change a first-hand row")
	eq(listed(r, "Cy Told").price, 7100, "a told row is updated by the one who told it")
	T.clean(w)
end)

test("rings list rider: the home's g row removes a row she told, once nobody else vouches for it; a g from another driver does not", function()
	local w, r = handHome(13, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	mFrom(w, r, LH, "c", { row("Bea Told", 0, "g") })
	w:advance(1)
	eq(listed(r, "Bea Told"), nil, "the home said she is gone: the row is gone")
	ok(listed(r, "Cy Told"), "the other row stays")
	-- somebody who did not tell the row cannot take it away (and an M nobody asked for is ignored anyway)
	dFrom(w, r, "Dee Second")
	mFrom(w, r, "Dee Second", "c", { row("Cy Told", 0, "g") })
	w:advance(1)
	ok(listed(r, "Cy Told"), "an M from a driver she did not ask changes nothing")
	T.clean(w)
end)

-- Answers every list question the rider sends to a hand-driven lighthouse: her D, and (when rows is given) a first list.
local function serve(w, r, lh, seconds, rows)
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, seconds do
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == lh:lower() and qs[i].ask then
				dFrom(w, r, lh)
				if rows then mFrom(w, r, lh, "f", rows) end
			end
		end
		seen = #qs
	end
end

test("rings list rider: the home dies: a failure, a new home, and the rows she told live at most 150 s unless the new home lists them", function()
	local w, r = handHome(14, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "home")
	local LH2 = "Lig Houseb"
	w:addBot(LH2, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(LH2)] = { name = LH2, addr = LH2, at = r.env.time() - 5, place = SPOT }
	-- she is gone: no more answers; the renewal (about 60 s later, judged 8 s after it went) fails
	local lostAt
	for _ = 1, 120 do
		w:advance(1)
		if Mod.stats().lists.failures >= 1 then lostAt = w.time break end
	end
	ok(lostAt, "a renewal nobody answered is a failure")
	eq(Mod.home(), nil, "she is no longer home")
	ok(listed(r, "Bea Told") and listed(r, "Cy Told"), "the rows she told stay for now")
	-- the new home lists Cy only
	serve(w, r, LH2, 3, { row("Cy Told", 7000) })
	eq(Mod.home(), r.W.Key(LH2), "a new home was chosen at once (one failure is not three)")
	serve(w, r, LH2, 100, nil)
	ok(listed(r, "Bea Told"), "100 s after the loss the row only the old home told is still there")
	ok(listed(r, "Cy Told"), "the row the new home lists is hers")
	serve(w, r, LH2, 60, nil)
	eq(listed(r, "Bea Told"), nil, "more than 150 s after the loss the old home's row is gone")
	ok(listed(r, "Cy Told"), "the new home's row stays")
	ok(Mod.stats().lists.dropped.keep >= 1, "dropped by the keep rule, counted")
	T.clean(w)
end)

test("rings list rider: a lying home: the second opinion flags the invented names, they are gone 150 s later, and she never whispered them", function()
	local w, r = handHome(15, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local SO = "Sec Opinion"
	local trustCalls = {}
	r.W.Mod("Net.RingTrust").audit = function(...) trustCalls[#trustCalls + 1] = { ... } return nil end
	dFrom(w, r, SO, 6200) -- a driver she holds first-hand
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Fake Onea", 5500), row("Fake Twob", 5600), row("Fake Threec", 5700) }, nil, nil, true)
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "home") eq(#Mod.told(), 3, "three told rows")
	-- keep the home alive and wait for the second opinion (20 to 30 s after the first list)
	local codec = r.W.Mod("Net.RingList")
	local gotQ
	for _ = 1, 40 do
		tend(w, r, LH, 1)
		for _, q in ipairs(qsFrom(w, TESTCHAR)) do
			if q.to:lower() == SO:lower() and q.ask == "s" then gotQ = q end
		end
		if gotQ then break end
	end
	ok(gotQ, "she asked a second driver for an opinion")
	eq(gotQ.fields[4], SPOT, "for the place") ok(#gotQ.fields[6] > 0, "with the codes she holds")
	-- the second driver knows none of the three: she reports their codes as not known to her
	local unknown = {}
	for _, n in ipairs({ "Fake Onea", "Fake Twob", "Fake Threec" }) do
		local k = r.W.Key(n)
		local d = listed(r, n)
		unknown[#unknown + 1] = codec.code(k, d.state, d.price)
	end
	mFrom(w, r, SO, "s", {}, SPOT, unknown)
	w:advance(5)
	eq(#trustCalls, 1, "the trust part was told: home, second, rows added, rows not known")
	eq(trustCalls[1][3], 0, "no rows added") eq(trustCalls[1][4], 3, "three rows not known to her")
	ok(listed(r, "Fake Onea"), "the three live on for now")
	local t0 = w.time
	for _ = 1, 140 do tend(w, r, LH, 1) end
	ok(listed(r, "Fake Onea"), "still there before 150 s")
	for _ = 1, 20 do tend(w, r, LH, 1) end
	for _, n in ipairs({ "Fake Onea", "Fake Twob", "Fake Threec" }) do eq(listed(r, n), nil, n .. " is gone 150 s later") end
	ok(Mod.stats().lists.dropped.sole >= 3, "dropped by the sole-voucher rule")
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do ok(not q.to:find("Fake"), "no question ever went to an invented name: " .. q.to) end
	ok(listed(r, SO) and listed(r, LH), "the real drivers are still listed")
	T.clean(w)
end)

test("rings list rider: the wanted place is the place filter of the rider list (none: everything); typing a place keeps the home", function()
	local w = T.newWorld({ seed = 16 })
	local r = listRider(w, { LH })
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = r.W.Mod("Net.RingRider")
	r.W.UI.Toggle(true)
	w:advance(5)
	eq(Mod.stats().lists.questions.l, 1, "no place wanted: one list question for everything")
	eq(qsFrom(w, TESTCHAR)[#qsFrom(w, TESTCHAR)].fields[4], "", "with field 4 empty")
	dFrom(w, r, LH)
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "she is home, for everything")
	r.W.UI.SetSearch(SPOT)
	w:advance(4)
	eq(Mod.home(), r.W.Key(LH), "a place typed: the same home")
	eq(Mod.stats().lists.questions.l, 1, "and no new question")
	T.clean(w)
end)

test("rings list rider: an older-version driver who answers stays listed but is not home, and the search moves on at once", function()
	local w, r = handHome(17, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local LH2 = "Lig Houseb"
	w:addBot(LH2, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(LH2)] = { name = LH2, addr = LH2, at = r.env.time() - 5, place = SPOT }
	dFrom(w, r, LH, 6000, "open", SPOT, "2.0.0")
	w:advance(3)
	ok(listed(r, LH), "the older driver is listed like any first-hand driver")
	ok(Mod.home() == nil, "she is not home")
	eq(Mod.stats().lists.failures, 0, "no failure: she answered")
	local asked2 = false
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do if q.to == LH2 and q.ask == "l" then asked2 = true end end
	ok(asked2, "the next candidate was asked")
	dFrom(w, r, LH2)
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH2), "the next candidate is home")
	T.clean(w)
end)

test("rings list rider: with no ring-capable driver she behaves as without lists: no home, no told row, each driver asked once for a list in five minutes, the rounds ask everybody", function()
	local w = T.newWorld({ seed = 18 })
	local ds = {}
	for i = 1, 3 do ds[i] = R.driver(w, dname(i), { netOnly = true, rewrite = R.keep, spot = SPOT }) end
	local known = { dname(1), dname(2), dname(3) }
	local r = listRider(w, known, { minVer = "99.0.0" })
	T.settle(w)
	for i = 1, 3 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(300)
	for i = 1, 3 do ok(listed(r, dname(i)), dname(i) .. " is found by today's rounds") end
	eq(Mod.home(), nil, "no home") eq(#Mod.told(), 0, "no told row")
	ok(Mod.stats().lists.questions.l <= 3, "at most one list question per driver (" .. Mod.stats().lists.questions.l .. ")")
	local plain = 0
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do if not q.ask then plain = plain + 1 end end
	ok(plain >= 3, "the ordinary rounds ask as before (" .. plain .. " plain questions)")
	T.clean(w)
end)

test("rings list rider: with the window closed no list question is ever sent; closing the window forgets the home and its rows go after 150 s", function()
	local w = T.newWorld({ seed = 19 })
	local r = listRider(w, { LH })
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	w:advance(700)
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do ok(not q.ask, "no list question with the window closed") end
	-- opened: a home; closed again: forgotten
	r.W.UI.Toggle(true)
	w:advance(4)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(3)
	eq(Mod.home(), r.W.Key(LH), "home with the window open")
	r.W.UI.Toggle(false)
	local closedAt = w.time
	w:advance(5)
	eq(Mod.home(), nil, "the window is closed: no home")
	ok(listed(r, "Bea Told"), "the told row waits")
	local before = Mod.stats().lists.questions.l
	w:advance(160)
	eq(listed(r, "Bea Told"), nil, "gone 150 s after the home was forgotten")
	eq(Mod.stats().lists.questions.l, before, "and no list question was sent meanwhile")
	T.clean(w)
end)

test("rings list rider: with a home she asks favourites directly and nobody else; 40 seen names and a home: a handful of whispers a minute; a told row outlives today's time-to-live while the home answers", function()
	local w = T.newWorld({ seed = 20 })
	local names = {}
	for i = 1, 40 do names[i] = sname(i) end
	local r = listRider(w, { LH })
	local stamp = r.env.time()
	for i, n in ipairs(names) do
		w:addBot(n, { spot = SPOT })
		r.W.db.seenDrivers[r.W.Key(n)] = { name = n, addr = n, at = stamp - 20 - i, place = "Orgrimmar" }
	end
	local FAV = "Fav Driver"
	w:addBot(FAV, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(FAV)] = { name = FAV, addr = FAV, at = stamp - 15, place = "Orgrimmar" }
	r.W.ToggleFav(r.W.Key(FAV))
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(3)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "home")
	tend(w, r, LH, 12) -- (the questions of a round that began before the home was found are still going out)
	local mark = #qsFrom(w, TESTCHAR)
	local t0 = w.time
	local alive = 0
	for _ = 1, 420 do
		tend(w, r, LH, 1)
		if listed(r, "Bea Told") then alive = alive + 1 end
	end
	local plainFav, plainOthers = 0, 0
	local qs = qsFrom(w, TESTCHAR)
	for i = mark + 1, #qs do
		local q = qs[i]
		if not q.ask then
			if q.to == FAV then plainFav = plainFav + 1 else plainOthers = plainOthers + 1 end
		end
	end
	ok(plainFav >= 2, "the favourite is asked directly (" .. plainFav .. " times in 7 minutes)")
	eq(plainOthers, 0, "nobody else is asked by the open-window rounds")
	eq(alive, 420, "the told row lived the whole time (today's 150 s would have dropped it)")
	-- whispers of every kind from the rider in any 60 s after the first list
	local times = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == TESTCHAR and e.chatType == "WHISPER" and e.at >= t0 then times[#times + 1] = e.at end
	end
	local worst = 0
	for i = 1, #times do
		local n = 0
		for j = i, #times do if times[j] - times[i] < 60 then n = n + 1 end end
		worst = math.max(worst, n)
	end
	ok(worst <= 5, "at most five whispers in any minute with a home and 40 seen names (" .. worst .. "), not today's up to 16")
	T.clean(w)
end)

test("rings list rider: the trust part can end the second opinion's home (rehome), refuse a row, and switch lists off for the session", function()
	local w, r = handHome(21, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local Trust = r.W.Mod("Net.RingTrust")
	local refused = {}
	Trust.toldRow = function(from, rw) if rw.name == "Bad Rowa" then refused[#refused + 1] = rw.name return false end end
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Bad Rowa", 6100) })
	w:advance(2)
	ok(listed(r, "Bea Told"), "an ordinary row is taken")
	eq(listed(r, "Bad Rowa"), nil, "a row the trust part refuses is not listed")
	eq(#refused, 1, "it was asked once") eq(Mod.stats().lists.refused, 1, "and counted")
	Trust.listsOk = function() return false end
	w:advance(3)
	eq(Mod.home(), nil, "listsOk() false: no home, as in section A")
	local questions = Mod.stats().lists.questions.l
	w:advance(120)
	eq(Mod.stats().lists.questions.l, questions, "no list question for the rest of the session")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Full clients: booking a told row, and the screen
---------------------------------------------------------------------------

local RIDE_KINDS = { R = true, A = true, N = true, C = true, S = true, T = true, P = true, B = true, G = true, V = true, L = true, Y = true, J = true }

-- The ride messages of a world as "kind from to", in order (everything that is not a ride message is left out).
local function rideLog(w)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		local kind = e.prefix == "WUBER" and tostring(e.text):match("^([^~]*)") or nil
		if kind and RIDE_KINDS[kind] and e.chatType == "WHISPER" and e.result == 0 then
			out[#out + 1] = kind .. " " .. tostring(e.from) .. " > " .. tostring(e.target)
		end
	end
	return out
end

-- One ride with full clients. told: the rider is cut off from the channel and only knows a lighthouse, so the driver is a told
-- row; otherwise she hears the driver on the channel as today. The same ride either way.
local function bookScene(told)
	local w = T.newWorld({ seed = 31 })
	local x = lhDriver(w, T.ANITA)
	local lh = lhDriver(w, "Lig Housea")
	-- (the control rider whispers the lighthouse too, so the ride's notice to her is in both runs)
	local r = told and listRider(w, { "Lig Housea" }) or listRider(w, { "Lig Housea", T.ANITA }, { rewrite = R.on })
	T.settle(w)
	T.goOnline(x)
	T.goOnline(lh)
	w:advance(20)
	if told then
		r.W.Mod("Net.RingRider").want(SPOT)
		r.W.UI.Toggle(true)
		w:advance(14) -- (before the second opinion: it would ask the told driver herself)
		local d = r.W.drivers[r.W.Key(T.ANITA)]
		ok(d and d.told, "the driver is known to the rider only as a told row")
	else
		r.W.UI.Toggle(true)
		w:advance(14)
		-- (she is cut off from the channel: the driver's own D reaches her by whisper, as it would if she had asked)
		local dText
		for _, e in ipairs(w.addonLog) do
			if e.from == T.ANITA and e.prefix == "WUBER" and tostring(e.text):match("^D~") then dText = e.text end
		end
		ok(dText, "the driver has sent a D")
		w:inject(T.ANITA, dText, "WHISPER", r)
		w:advance(2)
		ok(r.W.drivers[r.W.Key(T.ANITA)] and not r.W.drivers[r.W.Key(T.ANITA)].told, "the control rider hears the driver herself")
	end
	local before = #rideLog(w)
	T.requestVia(r, "anita lift")
	w:advance(1)
	T.take(x)
	w:advance(3)
	local states = { r.W.ride and r.W.ride.state }
	w:group({ T.ANITA, TESTCHAR })
	w:move(TESTCHAR, SPOT)
	w:advance(3)
	states[#states + 1] = r.W.ride and r.W.ride.state
	if w:openTrade(r, x) then
		w:tradeMoney(r, 5000)
		w:tradeAccept(r)
		w:tradeAccept(x)
	end
	w:advance(3)
	states[#states + 1] = r.W.ride and r.W.ride.state
	r.W.Rate(5)
	w:advance(3)
	local log = rideLog(w)
	local mine = {}
	for i = before + 1, #log do mine[#mine + 1] = log[i] end
	T.clean(w)
	return mine, states, #(r.env.WuberDB.rides or {})
end

test("rings list rider: she books a driver she only knows as a told row, with full clients, and the ride sends exactly today's ride messages", function()
	local told, tStates, tTrips = bookScene(true)
	local plain, pStates, pTrips = bookScene(false)
	ok(#plain >= 5, "the ride sends ride messages (" .. #plain .. ")")
	eq(table.concat(told, "\n"), table.concat(plain, "\n"), "the same ride messages in the same order")
	eq(table.concat(tStates, ","), table.concat(pStates, ","), "the same stages")
	eq(tTrips, pTrips, "the same number of trips saved")
	ok(tTrips >= 1, "the ride completed and was saved")
end)

test("rings list rider: nothing new on screen: the window with told rows shows no text that the same drivers first-hand would not show", function()
	local function texts(client)
		local set = {}
		for _, t in ipairs(H.drawnTexts(client)) do
			if not t.text:match("^%d+:%d+$") then set[t.text] = true end -- (the clock differs between two worlds)
		end
		return set
	end
	local w, r = handHome(41, LH)
	dFrom(w, r, LH, 6000, "open", SPOT)
	mFrom(w, r, LH, "f", { row("Bea Told", 6100), row("Cy Told", 7000, "b"), row("Di Told", 8000, "p") })
	w:advance(3)
	ok(listed(r, "Bea Told") and listed(r, "Bea Told").told, "the rows are told")
	local w2 = T.newWorld({ seed = 41 })
	local c = listRider(w2, {})
	T.settle(w2)
	c.W.UI.Toggle(true)
	for _, e in ipairs({ { LH, 6000 }, { "Bea Told", 6100 }, { "Cy Told", 7000, "busy" }, { "Di Told", 8000, "paused" } }) do
		dFrom(w2, c, e[1], e[2], e[3], SPOT)
	end
	w2:advance(3)
	local told, first = texts(r), texts(c)
	local n = 0
	for s in pairs(first) do n = n + 1 end
	ok(n > 5, "the window shows text (" .. n .. " strings)")
	for s in pairs(told) do ok(first[s], "the told screen shows a string the first-hand screen lacks: " .. s) end
	for s in pairs(first) do ok(told[s], "the first-hand screen shows a string the told screen lacks: " .. s) end
	T.clean(w) T.clean(w2)
end)

---------------------------------------------------------------------------
-- Review round: a told row is for the rider's own list and nothing else
---------------------------------------------------------------------------

local function sentTexts(w, from)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.prefix == "WUBER" then out[#out + 1] = { kind = tostring(e.text):match("^([^~]*)"), text = tostring(e.text), to = e.target, chat = e.chatType } end
	end
	return out
end

test("rings list rider: a told row is tracked or dead: hide the driver, the home dies, unhide: the row is gone, not a day later", function()
	local w, r = handHome(51, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	ok(listed(r, "Bea Told"), "told")
	r.W.HideDriver(r.W.Key("Bea Told"), true)
	w:advance(2)
	for _ = 1, 230 do w:advance(1) end -- the home never answers again: failure, loss, the 150 s keep time
	r.W.HideDriver(r.W.Key("Bea Told"), false)
	w:advance(2)
	eq(listed(r, "Bea Told"), nil, "unhidden: no told row comes back")
	eq(r.W.hiddenDrivers[r.W.Key("Bea Told")], nil, "and none is kept aside")
	eq(Mod.ttl({ told = true, key = "nobody tracked" }), 0, "a told row nobody tracks has no time to live")
	eq(Mod.ttl({ key = "a first-hand row" }), nil, "a first-hand row is not this module's business")
	T.clean(w)
end)

test("rings list rider: a rider who opens as a driver drops every told row at once, sends none of them in an M or a K and whispers none of them", function()
	local w = T.newWorld({ seed = 52 })
	local c = lhDriver(w, "Opn Driver")
	c.W.db.seenDrivers[c.W.Key(LH)] = { name = LH, addr = LH, at = c.env.time() - 10, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = c.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	c.W.UI.Toggle(true)
	w:advance(4)
	dFrom(w, c, LH)
	mFrom(w, c, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	eq(#Mod.told(), 2, "two told rows while she is only a rider")
	local mark = #w.addonLog
	T.goOnline(c)
	w:advance(3)
	eq(#Mod.told(), 0, "open: no told row")
	eq(listed(c, "Bea Told"), nil, "not in her driver list") eq(Mod.home(), nil, "no home")
	local q0 = Mod.stats().lists.questions.l
	-- a rider asks her for a list and for a second opinion; she is a driver now
	local asker = "Ask Rider"
	w:addBot(asker, { spot = SPOT })
	w:inject(asker, c.W.Encode("Q", "1", "", "", SPOT, "l", ""), "WHISPER", c)
	w:advance(12)
	w:inject(asker, c.W.Encode("Q", "1", "", "", SPOT, "s", ""), "WHISPER", c)
	w:advance(12)
	w:inject(asker, c.W.Encode("Q", "1", "", "", "Orgrimmar", "l", ""), "WHISPER", c)
	w:advance(60)
	for _, m in ipairs(sentTexts(w, c.player.name)) do
		ok(not m.text:find("Told", 1, true), "a message of hers names a told driver: " .. m.text)
		ok(not tostring(m.to):find("Told", 1, true), "a whisper to a told driver: " .. tostring(m.to))
	end
	eq(Mod.stats().lists.questions.l, q0, "no list question once she is a driver")
	T.clean(w)
end)

test("rings list rider: the ring files skip a row marked told, whatever put it there", function()
	local w = T.newWorld({ seed = 53 })
	local c = lhDriver(w, "Opn Driver")
	w:splitChannel(c, "copy")
	T.settle(w)
	T.goOnline(c)
	for i = 1, 3 do T.goOnline(lhDriver(w, dname(i), { netOnly = true })) end
	w:advance(30)
	c.W.Mod("Net.RingRider").tick = function() end -- (nothing may clear the row for her: the ring files must not use it)
	local key = c.W.Key("Bea Told")
	w:addBot("Bea Told", { spot = SPOT })
	c.W.drivers[key] = { key = key, name = "Bea Told", addr = "Bea Told", state = "open", price = 6000, dest = SPOT, destWire = SPOT, destOk = true,
		heard = c.env.time(), ver = c.W.VERSION, proto = c.W.PROTO, via = "WHISPER", told = true, toldBy = "x", toldAt = c.env.time(), toldAge = 5 }
	c.W.Mod("Net.Beacons").ExpireDrivers = nil
	w:advance(1)
	for _, m in ipairs(c.W.Mod("Net.Rings").members()) do ok(m.name ~= "Bea Told", "a told row is a member of her ring") end
	local asker = "Ask Rider"
	w:addBot(asker, { spot = SPOT })
	for _, q in ipairs({ { SPOT, "l" }, { "Orgrimmar", "l" }, { SPOT, "s" } }) do
		w:inject(asker, c.W.Encode("Q", "1", "", "", q[1], q[2], ""), "WHISPER", c)
		w:advance(12)
	end
	w:advance(60)
	for _, m in ipairs(sentTexts(w, c.player.name)) do
		ok(not m.text:find("Bea Told", 1, true), "a message of hers names the told row: " .. m.text)
		ok(m.to ~= "Bea Told", "a whisper of hers goes to the told row")
	end
	T.clean(w)
end)

test("rings list rider: hearsay gives no toast: a favourite told is silent and her own D gives exactly one; so a watched place", function()
	local w, r = handHome(54, LH)
	dFrom(w, r, LH)
	r.favToasts, r.hits = 0, 0
	r.W.Listen("FAV_ONLINE", function() r.favToasts = r.favToasts + 1 end)
	r.W.Listen("WATCH_HIT", function() r.hits = r.hits + 1 end)
	r.W.ToggleFav(r.W.Key("Bea Told"))
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(10)
	ok(listed(r, "Bea Told") and listed(r, "Bea Told").told, "told")
	eq(r.favToasts, 0, "no favourite toast from hearsay")
	dFrom(w, r, "Bea Told", 6000)
	w:advance(10)
	eq(r.favToasts, 1, "her own D: exactly one")
	T.clean(w)
	-- a watched place (the home itself is elsewhere)
	local w2, r2 = handHome(55, LH)
	dFrom(w2, r2, LH, 6000, "open", "Orgrimmar")
	r2.hits = 0
	r2.W.Listen("WATCH_HIT", function() r2.hits = r2.hits + 1 end)
	r2.W.ToggleWatch(SPOT)
	mFrom(w2, r2, LH, "f", { row("Cy Told", 6000) })
	w2:advance(10)
	ok(listed(r2, "Cy Told") and listed(r2, "Cy Told").told, "told")
	eq(r2.hits, 0, "no watch toast from hearsay")
	dFrom(w2, r2, "Cy Told", 6000)
	w2:advance(10)
	eq(r2.hits, 1, "her own D: exactly one")
	T.clean(w2)
end)

test("rings list rider: hearsay does not look fresh: heard is the time told minus the age; a bare renewal does not refresh it; a newer row does; via is as for a whisper", function()
	local w, r = handHome(56, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000, "o", 600) })
	w:advance(1)
	local d = listed(r, "Bea Told")
	local told = d.toldAt
	ok(math.abs(d.heard - (told - 600)) <= 1, "heard is told minus 600 s: " .. tostring(d.heard) .. " vs " .. tostring(told - 600))
	eq(d.via, "WHISPER", "via is what a driver heard by whisper has")
	local heard0 = d.heard
	tend(w, r, LH, 75) -- the home answers a renewal with her D and no news of Bea
	d = listed(r, "Bea Told")
	ok(d, "still told: the home keeps answering")
	eq(d.heard, heard0, "a bare renewal does not make her fresher")
	mFrom(w, r, LH, "c", { row("Bea Told", 6000, "o", 4) })
	w:advance(1)
	ok(listed(r, "Bea Told").heard >= w.time - 6, "a newer row for her does")
	T.clean(w)
end)

test("rings list rider: the second opinion is asked only of a driver held first-hand at the place; with none she waits for the next renewal and never whispers a told name", function()
	local w, r = handHome(57, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(1)
	tend(w, r, LH, 50)
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do ok(q.ask ~= "s", "no second opinion: nobody first-hand to ask") end
	dFrom(w, r, "Sec Opinion", 6200)
	local asked
	for _ = 1, 90 do
		tend(w, r, LH, 1)
		for _, q in ipairs(qsFrom(w, TESTCHAR)) do
			if q.ask == "s" then asked = q.to end
		end
		if asked then break end
	end
	eq(asked, "Sec Opinion", "at the next renewal, the first-hand driver is asked")
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do ok(not q.to:find("Told"), "a told name was whispered: " .. q.to) end
	T.clean(w)
end)

test("rings list rider: the audit can say rehome: the home is left, another is chosen, the old one is not chosen again meanwhile", function()
	local w, r = handHome(58, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local B, C = "Home Beta", "Home Gamma"
	for _, n in ipairs({ B, C }) do
		w:addBot(n, { spot = SPOT })
		r.W.db.seenDrivers[r.W.Key(n)] = { name = n, addr = n, at = r.env.time() - 5, place = SPOT }
	end
	local audits = {}
	r.W.Mod("Net.RingTrust").audit = function(homeKey, secondKey, added, unknown) audits[#audits + 1] = { homeKey, secondKey } return "rehome" end
	dFrom(w, r, "Sec Opinion", 6200)
	-- every driver asked a list question answers with her D and a list
	local lastAsked, homes, firstHome = {}, {}, nil
	local seen = 0
	for _ = 1, 200 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			local q = qs[i]
			if q.ask == "l" then
				lastAsked[#lastAsked + 1] = q.to
				dFrom(w, r, q.to)
				mFrom(w, r, q.to, "f", { row("Bea Told", 6000) })
			elseif q.ask == "s" then
				mFrom(w, r, q.to, "s", {}, SPOT, {})
			end
		end
		seen = #qs
		local h = Mod.home()
		if h and h ~= homes[#homes] then homes[#homes + 1] = h end
	end
	ok(#audits >= 1, "the audit was asked")
	ok(#homes >= 2, "after rehome another home was chosen (" .. #homes .. " homes)")
	eq(Mod.stats().lists.rehomed >= 1, true, "rehomed counted")
	-- a name listed twice in the order of questions is only allowed if 300 s passed: the run is 200 s
	local count = {}
	for _, n in ipairs(lastAsked) do count[n:lower()] = (count[n:lower()] or 0) + 1 end
	for n, c in pairs(count) do ok(c <= 1 or n == lastAsked[#lastAsked]:lower(), "a driver the audit sent away is asked again inside 300 s: " .. n .. " x" .. c) end
	T.clean(w)
end)

test("rings list rider: a told row is not 'a driver is listed': with only told rows in the list a silent round still counts as a failure", function()
	local w, r = handHome(59, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	-- her own row goes (the driver was removed from the list); the told row stays
	r.W.drivers[r.W.Key(LH)] = nil
	w:advance(2)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "only a told row is left")
	eq(listed(r, LH), nil, "no first-hand row")
	r.W.UI.Toggle(false) -- (a closed window: no home, the rounds ask as in section A)
	w:advance(3)
	Mod.reset()
	local fb = r.W.Mod("Net.Base").fb
	for k in pairs(fb.qSent) do fb.qSent[k] = nil end
	for k in pairs(fb.qAt) do fb.qAt[k] = nil end
	local went = r.W.WhisperRound("full", false)
	w:advance(20)
	ok(went > 0, "a round went (" .. tostring(went) .. ")")
	ok(listed(r, "Bea Told"), "the told row is still listed")
	eq(Mod.stats().fails, 1, "the silent round is a failure although a told row is listed")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The watch: hearsay is not "an open driver is already there"
---------------------------------------------------------------------------

test("rings list rider: a watched place with a told open row there: another driver's own D still rings the watch, once", function()
	local w, r = handHome(61, LH)
	dFrom(w, r, LH, 6000, "open", "Orgrimmar")
	r.hits = 0
	r.W.Listen("WATCH_HIT", function() r.hits = r.hits + 1 end)
	r.W.ToggleWatch(SPOT)
	mFrom(w, r, LH, "f", { row("Cy Told", 6000) })
	w:advance(10)
	ok(listed(r, "Cy Told") and listed(r, "Cy Told").told, "the open row at the watched place is told")
	eq(r.hits, 0, "hearsay rings nothing")
	dFrom(w, r, "Bea Real", 6000)
	w:advance(10)
	eq(r.hits, 1, "another driver's own D at the place: the watch rings once")
	T.clean(w)
end)

-- Drift guard: the watch toast for a driver's own D, with one other driver held first-hand beforehand, is the same with the
-- switch off (today's loop in Net.Favourites) and on (Net.RingRider.hasOpenAt), for each condition of that loop.
local WATCH_CASES = {
	{ name = "an open driver at the place within the cap", dest = SPOT, state = "open", price = 6000, hits = 0 },
	{ name = "a busy driver at the place", dest = SPOT, state = "busy", price = 6000, hits = 1 },
	{ name = "a paused driver at the place", dest = SPOT, state = "paused", price = 6000, hits = 1 },
	{ name = "an open driver somewhere else", dest = "Orgrimmar", state = "open", price = 6000, hits = 1 },
	{ name = "an open driver at the place above the cap", dest = SPOT, state = "open", price = 150000, hits = 1 },
	{ name = "an open driver at the place, hidden", dest = SPOT, state = "open", price = 6000, hidden = true, hits = 1 },
}

local function watchScene(case, rewrite)
	local w = T.newWorld({ seed = 62 })
	local r = R.rider(w, TESTCHAR, { rewrite = rewrite })
	T.settle(w)
	r.hits = 0
	r.W.Listen("WATCH_HIT", function() r.hits = r.hits + 1 end)
	r.W.ToggleWatch(SPOT)
	dFrom(w, r, "Other Driver", case.price, case.state, case.dest)
	if case.hidden then r.W.HideDriver(r.W.Key("Other Driver"), true) end
	w:advance(10)
	r.hits = 0
	dFrom(w, r, "Bea Real", 6000)
	w:advance(10)
	local hits = r.hits
	T.clean(w)
	return hits
end

test("rings list rider: the watch's 'open driver already there' is the same with the switch on as with it off, for each condition of today's loop", function()
	for _, case in ipairs(WATCH_CASES) do
		local off, on = watchScene(case, R.keep), watchScene(case, R.on)
		eq(off, case.hits, "switch off, " .. case.name)
		eq(on, off, "switch on gives today's answer, " .. case.name)
	end
end)

---------------------------------------------------------------------------
-- No place picked: she still has a home, and asks for everything (field 4 empty)
---------------------------------------------------------------------------

-- The rider, window open, no place picked, knowing only LH (a bot).
local function everythingScene(seed)
	local w = T.newWorld({ seed = seed })
	local r = listRider(w, { LH })
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

-- A hand-driven home for everything: answers a list question of hers (any place) with her D and one first list per place.
local function serveEverything(w, r, lh, seconds, byPlace)
	local seen = w.servedQs or 0 -- (questions already answered, so one sent before the first call is answered too)
	for _ = 1, seconds do
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			local q = qs[i]
			if q.to:lower() == lh:lower() and q.ask == "l" then
				dFrom(w, r, lh)
				for _, place in ipairs({ SPOT, "Orgrimmar", "Stormwind" }) do
					if byPlace[place] then mFrom(w, r, lh, "f", byPlace[place], place) end
				end
			end
		end
		seen = #qs
		w.servedQs = seen
	end
end

local SIX = { [SPOT] = { row("Bea Told", 6100), row("Cy Told", 6200) }, ["Orgrimmar"] = { row("Di Told", 6300), row("Ed Told", 6400) },
	["Stormwind"] = { row("Fay Told", 6500) } }

test("rings list rider: no place picked: she still has a home, asks for everything, and lists six drivers at three places with the right destination each", function()
	local w, r = everythingScene(71)
	local Mod = r.W.Mod("Net.RingRider")
	serveEverything(w, r, LH, 90, SIX)
	eq(Mod.home(), r.W.Key(LH), "she has a home without a place")
	local qs = qsFrom(w, TESTCHAR)
	local lq
	for _, q in ipairs(qs) do if q.ask == "l" then lq = q end end
	ok(lq, "a list question went out")
	eq(lq.fields[4], "", "field 4 is empty: everything") eq(lq.fields[5], "l", "field 5 is l")
	local want = { ["Bea Told"] = SPOT, ["Cy Told"] = SPOT, ["Di Told"] = "Orgrimmar", ["Ed Told"] = "Orgrimmar", ["Fay Told"] = "Stormwind" }
	for name, place in pairs(want) do
		local d = listed(r, name)
		ok(d and d.told, name .. " is a told row")
		if d then eq(d.dest, place, name .. " is at the place of the M it came in") end
	end
	ok(listed(r, LH), "and the home herself, first-hand")
	ok(distinctTargets(qs) <= 2, "at most two drivers were whispered (" .. distinctTargets(qs) .. ")")
	T.clean(w)
end)

test("rings list rider: picking a place while she has an everything home keeps the home and sends no new home search; going back to no place asks the same home again at once with field 4 empty", function()
	local w, r = everythingScene(72)
	local Mod = r.W.Mod("Net.RingRider")
	serveEverything(w, r, LH, 10, SIX)
	eq(Mod.home(), r.W.Key(LH), "home")
	local homes0, q0 = Mod.stats().lists.homes, Mod.stats().lists.questions.l
	r.W.UI.SetSearch("Orgrimmar")
	serveEverything(w, r, LH, 40, SIX)
	eq(Mod.home(), r.W.Key(LH), "a picked place does not change the home")
	eq(Mod.stats().lists.homes, homes0, "no new home was found")
	eq(Mod.stats().lists.questions.l, q0, "and no new list question went out for it")
	ok(listed(r, "Di Told"), "the rows of every place stay")
	-- from a place to none, with a home made for a place
	local w2, r2 = handHome(73, LH)
	local Mod2 = r2.W.Mod("Net.RingRider")
	dFrom(w2, r2, LH)
	mFrom(w2, r2, LH, "f", { row("Bea Told", 6000) })
	w2:advance(2)
	eq(Mod2.home(), r2.W.Key(LH), "a home for Ratchet")
	local before = #qsFrom(w2, TESTCHAR)
	Mod2.want(nil)
	w2:advance(3)
	local qs = qsFrom(w2, TESTCHAR)
	local again
	for i = before + 1, #qs do if qs[i].ask == "l" then again = qs[i] end end
	ok(again, "the same home was asked again at once")
	eq(again.to, LH, "the same driver") eq(again.fields[4], "", "with field 4 empty")
	eq(Mod2.home(), r2.W.Key(LH), "still her home")
	T.clean(w) T.clean(w2)
end)

test("rings list rider: a row from an M with an empty f3 is shown as an ordinary driver with no set destination", function()
	local w, r = handHome(74, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) }, "")
	w:advance(2)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "told")
	-- the control: a driver whose own D has no destination and no map
	local w2 = T.newWorld({ seed = 74 })
	local c = listRider(w2, {})
	T.settle(w2)
	w2:addBot("Bea Told", { spot = SPOT })
	w2:inject("Bea Told", "D~1~~~~~6000~~open~1~0~~" .. c.W.VERSION, "WHISPER", c)
	w2:advance(2)
	local f = listed(c, "Bea Told")
	ok(f, "the control driver is listed")
	eq(d.dest, f.dest, "same dest") eq(d.destWire, f.destWire, "same destWire") eq(d.destOk, f.destOk, "same destOk")
	ok(d.dest ~= SPOT, "not the place she asked for")
	T.clean(w) T.clean(w2)
end)
