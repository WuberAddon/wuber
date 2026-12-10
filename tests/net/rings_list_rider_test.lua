-- Tests of the rider's side of the rings build, section B (Net.RingRider with both switches on): one lighthouse for the
-- wanted place, the list kept by a renewal each minute, a second opinion from another driver, and the rows she is told.
--   Scenes with real clients: five lists-on drivers at one place of whom the rider knows one; booking a told row with full
--   clients (the real rider window); nothing new on screen.
--   Scenes driven by hand (a bot is the lighthouse, world:inject gives her D and M): a told row looks like any other row, is
--   replaced by the driver's own D, goes with the home's g; the home dies; a lying home and the second opinion; an older
--   version as home; no ring-capable driver; a closed window; favourites still asked; the whisper count with 40 seen names.
-- Helpers: tests/lib/rings.lua (R.onLists: both switches on).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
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

-- a driver (a bot) tells the rider her D by whisper
local function dFrom(w, r, name, price, state, dest, ver)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. (dest or SPOT) .. "~~~~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. (ver or r.W.VERSION), "WHISPER", r)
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
	dFrom(w, r, "Ann Firsthand", 6500, "open", SPOT, "")
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000, "b"), row("Di Told", 8000, "p") })
	w:advance(3)
	local told, first = listed(r, "Bea Told"), listed(r, "Ann Firsthand")
	ok(told and first, "both rows are listed")
	ok(told.told == true and told.toldBy == r.W.Key(LH) and told.toldAt and told.toldAge == 5, "the internal marks")
	ok(not first.told, "a first-hand row has none")
	local internal = { told = true, toldBy = true, toldAt = true, toldAge = true, whisperAt = true, via = true }
	for k, v in pairs(first) do
		if not internal[k] then ok(told[k] ~= nil, "the told row has the field " .. k) eq(type(told[k]), type(v), "and of the same type: " .. k) end
	end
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
		dFrom(w2, c, e[1], e[2], e[3], SPOT, "")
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
	w:advance(2)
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
