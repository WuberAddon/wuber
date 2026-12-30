-- Leylines 2.6.5: the ring limit is 64 (Net.Rings K.RING_MAX), and the second opinion of a rider who asks for every place
-- judges her home only on what the second driver can know. The second driver is asked a few seconds after the home's first
-- list, at another place than the home's when there is one; an open driver she gives that the home did not counts against the
-- home only when she holds it first-hand and it is at the home's own place; a row of the home she does not know counts only
-- when it is at the second driver's own place. The guard: the home's rows the second driver could not judge get this client's
-- own plain question (up to RingRider K.SELF_CHECKS), and two of them bounced mark the home (RingTrust K.SELF_DEAD), so a
-- lying home is caught as fast as before. Q and M keep the 2.6.4 format.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT, FAR = "Ratchet", "Orgrimmar"
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5
local LH, SN, SF = "Lig Housea", "Sec Near", "Sec Far"

---------------------------------------------------------------------------
-- The ring limit
---------------------------------------------------------------------------

local function letters(i)
	local s = ""
	repeat
		s = string.char(97 + (i - 1) % 26) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
local function nameOf(i) return "Dr" .. letters(i) .. " Test" end
local function dText(ver, dest) return "D~1~" .. dest .. "~1413~500~500~5000~~open~1~0~~" .. ver end

local function ringDriver(w)
	local c = R.driver(w, T.ANITA, { netOnly = true, rewrite = R.on, spot = SPOT })
	w:splitChannel(c, "copy anita")
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	return c
end

-- n updated drivers spread over three places, each heard once by c
local function crowd(w, c, n)
	local places = { SPOT, FAR, "Booty Bay" }
	for i = 1, n do
		local nm = nameOf(i)
		if not w:player(nm) then w:addBot(nm, { spot = SPOT }) end
		w:inject(nm, dText(c.W.VERSION, places[(i - 1) % 3 + 1]), "WHISPER", c)
	end
end

test("rings 2.6.5 ring64: the ring limit is 64: 50 updated drivers over three places are one ring of everybody, 70 narrow it to my place", function()
	local w = T.newWorld({ seed = 41 })
	local a = ringDriver(w)
	T.settle(w)
	T.goOnline(a)
	local RS = a.W.Mod("Net.Rings")
	eq(RS.K.RING_MAX, 64, "RING_MAX is 64")
	crowd(w, a, 50)
	w:advance(60)
	eq(RS.place(), nil, "50 drivers: no place, the ring is everybody")
	eq(RS.size(), 50, "all 50 are members")
	T.clean(w)

	w = T.newWorld({ seed = 42 })
	a = ringDriver(w)
	T.settle(w)
	T.goOnline(a)
	RS = a.W.Mod("Net.Rings")
	crowd(w, a, 70)
	w:advance(60)
	eq(RS.place(), SPOT, "70 drivers: the ring is my place")
	ok(RS.size() <= 64, "never more than 64 members (" .. RS.size() .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The second opinion of a rider of every place
---------------------------------------------------------------------------

local function rQs(w, r)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		local _, _, f = r.W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil }
	end
	return out
end

local function rD(w, r, name, place, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. (place or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end

local function rM(w, r, from, what, place, rows, unknown)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	local fields = r.W.Mod("Net.RingList").buildM(what, place, rows, unknown)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

local function row(name, mark, price) return { name = name, state = "o", price = price or 6000, age = 5, mark = mark } end
local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

-- the code of a row as this rider holds it (what a second driver reports as "not known to me")
local function codeOf(r, name)
	local d = listed(r, name)
	return r.W.Mod("Net.RingList").code(r.W.Key(name), d.state, d.price, d.toldPlace ~= nil and d.toldPlace or d.dest)
end

-- A rider who asks for every place, with Lig Housea at Ratchet as the driver she asks first.
local function riderWorld(seed, reach)
	local w = T.newWorld({ seed = seed + SEED - 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists, reach = reach })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	r.W.db.seenDrivers[r.W.Key(LH)] = { name = LH, addr = LH, at = r.env.time() - 11, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	r.W.Mod("Net.RingRider").want("")
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

-- seconds forward: a question to a name in alive gets her D (alive[name] = her place); hook(question) lets a test answer
local function run(w, r, alive, seconds, hook)
	local seen = #rQs(w, r)
	for _ = 1, seconds do
		w:advance(1)
		local qs = rQs(w, r)
		for j = seen + 1, #qs do
			if alive[qs[j].to] then rD(w, r, qs[j].to, alive[qs[j].to]) end
			if hook then hook(qs[j]) end
		end
		seen = #qs
	end
end

-- The home answers with rows at her place; the second drivers open (at seconds), each heard first-hand. Returns the time
-- of the home's first list.
local function homeWith(w, r, rows, seconds)
	rD(w, r, LH, SPOT)
	for name, place in pairs(seconds or {}) do rD(w, r, name, place, 6200) end
	rM(w, r, LH, "f", SPOT, rows)
	local at = w.time
	w:advance(1)
	return at
end

local HONEST = { "Ho Aone", "Ho Btwo", "Ho Cthree", "Ho Dfour", "Ho Efive" }

test("rings 2.6.5 ring64: a rider of every place asks her second opinion within 5 s of the home's first list, from a driver at another place than the home's", function()
	for k = 1, 4 do
		local w, r = riderWorld(50 + k)
		local Mod = r.W.Mod("Net.RingRider")
		local rows = {}
		for i, n in ipairs(HONEST) do w:addBot(n, { spot = SPOT }) rows[i] = row(n, 1, 6000 + i) end
		local alive = { [LH] = SPOT, [SN] = SPOT, [SF] = FAR }
		local at = homeWith(w, r, rows, { [SN] = SPOT, [SF] = FAR })
		eq(Mod.home(), r.W.Key(LH), "she is home")
		local second
		run(w, r, alive, 40, function(q) if q.ask == "s" and not second then second = { to = q.to, at = q.at } end end)
		ok(second ~= nil, "a second opinion was asked")
		if second then
			eq(second.to, SF, "the second driver is the one at another place (run " .. k .. ")")
			ok(second.at - at <= 6, "asked within 5 s of the first list (" .. (second.at - at) .. " s)")
		end
		eq(#w.errors, 0, "no error")
		T.clean(w)
	end
end)

test("rings 2.6.5 ring64: an honest home is not marked when the second driver (at another place) does not hold her rows", function()
	local w, r = riderWorld(61)
	local Mod, TR = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust")
	local lhKey = r.W.Key(LH)
	local rows = {}
	for i, n in ipairs(HONEST) do w:addBot(n, { spot = SPOT }) rows[i] = row(n, 1, 6000 + i) end
	local alive = { [LH] = SPOT, [SF] = FAR }
	for _, n in ipairs(HONEST) do alive[n] = SPOT end -- (they are real and open: a plain question to them gets their D)
	homeWith(w, r, rows, { [SF] = FAR })
	eq(Mod.home(), lhKey, "she is home")
	local asked = false
	run(w, r, alive, 90, function(q)
		if q.ask == "s" and q.to == SF and not asked then
			asked = true
			local unknown = {}
			for _, n in ipairs(HONEST) do if listed(r, n) then unknown[#unknown + 1] = codeOf(r, n) end end
			rM(w, r, SF, "s", FAR, {}, unknown) -- her ring is her own place: none of the home's rows is known to her
		end
	end)
	ok(asked, "the second opinion was asked")
	eq(Mod.home(), lhKey, "she is still home")
	ok(not TR.marked(lhKey), "and not marked")
	eq(Mod.listStats().rehomed, 0, "no rehome counted")
	for _, n in ipairs(HONEST) do ok(listed(r, n) ~= nil, n .. " is still listed") end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings 2.6.5 ring64: drivers the second holds at her own place, or as hearsay, are no proof that the home hid them", function()
	local w, r = riderWorld(62)
	local Mod, TR = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust")
	local lhKey = r.W.Key(LH)
	w:addBot("Ho Aone", { spot = SPOT })
	local alive = { [LH] = SPOT, [SF] = FAR, ["Ho Aone"] = SPOT }
	homeWith(w, r, { row("Ho Aone", 1) }, { [SF] = FAR }) -- a short list: one row
	local theirs = { "Fa Rone", "Fa Rtwo", "Fa Rthree", "Fa Rfour" }
	for _, n in ipairs(theirs) do w:addBot(n, { spot = FAR }) alive[n] = FAR end
	local asked = false
	run(w, r, alive, 90, function(q)
		if q.ask == "s" and q.to == SF and not asked then
			asked = true
			local mine = {}
			for i, n in ipairs(theirs) do mine[i] = row(n, 1, 6100 + i) end
			rM(w, r, SF, "s", FAR, mine) -- four first-hand drivers at HER place, which the home's answer does not cover
			rM(w, r, SF, "s", SPOT, { row("Hs Aone", 0), row("Hs Btwo", 0), row("Hs Cthree", 0) }) -- and three she only heard of
		end
	end)
	ok(asked, "the second opinion was asked")
	eq(Mod.home(), lhKey, "she is still home")
	ok(not TR.marked(lhKey), "and not marked")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

for _, reach in ipairs({ false, true }) do
test("rings 2.6.5 ring64: a home who hid three open drivers at her own place that the second holds first-hand is still marked" .. (reach and ", also while Wuber still asks whether a whisper gets to them (2.9.15)" or ""), function()
	local w, r = riderWorld(63, reach)
	local Mod, TR = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust")
	local lhKey = r.W.Key(LH)
	w:addBot("Ho Aone", { spot = SPOT })
	local alive = { [LH] = SPOT, [SF] = FAR, ["Ho Aone"] = SPOT }
	homeWith(w, r, { row("Ho Aone", 1) }, { [SF] = FAR })
	local hidden = { "Hi Done", "Hi Dtwo", "Hi Dthree" }
	for _, n in ipairs(hidden) do w:addBot(n, { spot = SPOT }) alive[n] = SPOT end
	local asked = false
	run(w, r, alive, 60, function(q)
		if q.ask == "s" and q.to == SF and not asked then
			asked = true
			local rows = {}
			for i, n in ipairs(hidden) do rows[i] = row(n, 1, 6100 + i) end
			rM(w, r, SF, "s", SPOT, rows)
		end
	end)
	ok(asked, "the second opinion was asked")
	ok(Mod.home() ~= lhKey, "she is no longer home")
	ok(TR.marked(lhKey), "she is marked")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)
end

-- (guard: passes on 2.6.4 too, where the second driver's "not known" catches her; it proves the place-bound judging still does)
test("rings 2.6.5 ring64: a lying home whose invented rows the second driver (at another place) cannot judge is still marked and left within two minutes", function()
	for k = 1, 3 do
		local w, r = riderWorld(70 + k)
		local Mod, TR = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust")
		local lhKey = r.W.Key(LH)
		local lies = {}
		for i = 1, 6 do lies[i] = row("Ph" .. letters(i + 10 * k) .. " Phantom", 1, 5000 + i) end -- nobody of that name is online
		local alive = { [LH] = SPOT, [SF] = FAR }
		local at = homeWith(w, r, lies, { [SF] = FAR })
		eq(Mod.home(), lhKey, "she is home")
		local leftAt
		local seen = #rQs(w, r)
		for _ = 1, 120 do
			w:advance(1)
			local qs = rQs(w, r)
			for j = seen + 1, #qs do
				local q = qs[j]
				if alive[q.to] then rD(w, r, q.to, alive[q.to]) end
				if q.ask == "s" and q.to == SF then
					local unknown = {}
					for _, l in ipairs(lies) do if listed(r, l.name) then unknown[#unknown + 1] = codeOf(r, l.name) end end
					rM(w, r, SF, "s", FAR, {}, unknown)
				end
			end
			seen = #qs
			if Mod.home() ~= lhKey and not leftAt then leftAt = w.time end
		end
		ok(leftAt ~= nil, "the lying home was left (run " .. k .. ")")
		ok(leftAt and leftAt - at <= 120, "within two minutes of her first list (" .. tostring(leftAt and leftAt - at) .. " s)")
		ok(TR.marked(lhKey), "and marked")
		eq(#w.errors, 0, "no error")
		T.clean(w)
	end
end)

test("rings 2.6.5 ring64: a rider of one place keeps the second opinion as before: a driver of her place, 20 to 30 s after the first list", function()
	local w = T.newWorld({ seed = 81 + SEED - 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	r.W.db.seenDrivers[r.W.Key(LH)] = { name = LH, addr = LH, at = r.env.time() - 11, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	local rows = {}
	for i, n in ipairs(HONEST) do w:addBot(n, { spot = SPOT }) rows[i] = row(n, 1, 6000 + i) end
	local at = homeWith(w, r, rows, { [SN] = SPOT, [SF] = FAR })
	local second
	run(w, r, { [LH] = SPOT, [SN] = SPOT, [SF] = FAR }, 40, function(q) if q.ask == "s" and not second then second = { to = q.to, at = q.at } end end)
	ok(second ~= nil, "a second opinion was asked")
	if second then
		eq(second.to, SN, "the second driver is at her place")
		ok(second.at - at >= 19 and second.at - at <= 32, "20 to 30 s after the first list (" .. (second.at - at) .. " s)")
	end
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)
