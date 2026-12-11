-- Rings 2.6.5, the second outside review's round (c) list: a lying home who re-sends hearsay rows (mark 0) cannot keep them alive
-- for ever, and a home saying a row again is not the second voice that ends its "only she vouches for it" clock. Timing only:
-- the Q and M keep the 2.6.4 format.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT = "Ratchet"
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5
local LH, SO = "Lig Housea", "Sec Opinion"

local function rQs(w, r)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		local _, _, f = r.W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] or nil }
	end
	return out
end

local function rD(w, r, name, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end

local function rM(w, r, from, what, rows, unknown)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	local fields = r.W.Mod("Net.RingList").buildM(what, SPOT, rows, unknown)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

-- a row as a home gives it: mark 1 heard first-hand, mark 0 hearsay
local function row(name, mark, price) return { name = name, state = "o", price = price or 6000, age = 5, mark = mark } end
local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

local function riderWorld(seed)
	local w = T.newWorld({ seed = seed + SEED - 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	r.W.db.seenDrivers[r.W.Key(LH)] = { name = LH, addr = LH, at = r.env.time() - 11, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

-- seconds forward: the rider's questions to a name in alive get that driver's D (a renewal: no M, a live subscription with nothing
-- new); every `every` seconds the home re-sends `rows` in a c (a liar keeping her rows alive); hook(question) lets a test answer
local function run(w, r, alive, seconds, every, rows, hook)
	local seen = #rQs(w, r)
	for i = 1, seconds do
		w:advance(1)
		local qs = rQs(w, r)
		for j = seen + 1, #qs do
			if alive[qs[j].to] then rD(w, r, qs[j].to, alive[qs[j].to]) end
			if hook then hook(qs[j]) end
		end
		seen = #qs
		if every and i % every == 0 then rM(w, r, LH, "c", rows) end
	end
end

local GHOSTS = { "Gh Aone", "Gh Btwo", "Gh Cthree" }

test("rings c gemini: hearsay rows only the home gives die HEARSAY_LIFE after she first told them, however often she re-sends them, and her hearsay is not taken again", function()
	local w, r = riderWorld(31)
	local Mod = r.W.Mod("Net.RingRider")
	local life = Mod.K.HEARSAY_LIFE
	ok(type(life) == "number" and life > 0, "a hearsay life is set")
	local lhKey = r.W.Key(LH)
	local rows = {}
	for i, n in ipairs(GHOSTS) do rows[i] = row(n, 0, 6000 + i) end
	rD(w, r, LH)
	rM(w, r, LH, "f", rows)
	w:advance(2)
	eq(Mod.home(), lhKey, "she is home")
	for _, n in ipairs(GHOSTS) do ok(listed(r, n) ~= nil, n .. " is listed as hearsay at first") end
	-- she says them again every 20 s (a c push); nobody else knows them
	run(w, r, { [LH] = 6000 }, life + 10, 20, rows)
	eq(Mod.home(), lhKey, "she is still home (hearsay is not a lie by itself)")
	for _, n in ipairs(GHOSTS) do ok(listed(r, n) == nil, n .. " is gone after the hearsay life although she kept re-sending it") end
	run(w, r, { [LH] = 6000 }, 60, 20, rows)
	for _, n in ipairs(GHOSTS) do ok(listed(r, n) == nil, n .. " is not taken again from her") end
	ok(Mod.listStats().dropped.hearsay >= #GHOSTS, "counted as dropped hearsay")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c gemini: a first-hand row the home keeps re-sending is not touched by the hearsay life", function()
	local w, r = riderWorld(32)
	local Mod = r.W.Mod("Net.RingRider")
	Mod.K.SELF_AUDIT = false -- (this test is about the life alone, not about her rows being checked)
	local real = "Re Alone"
	rD(w, r, LH)
	rM(w, r, LH, "f", { row(real, 1) })
	w:advance(2)
	run(w, r, { [LH] = 6000 }, Mod.K.HEARSAY_LIFE + 30, 20, { row(real, 1) })
	ok(listed(r, real) ~= nil, "her first-hand row stays while she is home")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c gemini: rows the second opinion did not know die after SOLE_KEEP even when the home says them again meanwhile", function()
	local w, r = riderWorld(33)
	local Mod = r.W.Mod("Net.RingRider")
	local lhKey = r.W.Key(LH)
	-- two hearsay rows the second driver will not know (fewer than the trust part's UNKNOWN_MIN: the home is not caught)
	local sole = { row("Sl Aone", 0, 6101), row("Sl Btwo", 0, 6102) }
	local shared = row("Sh Shared", 1, 6500)
	rD(w, r, LH)
	rM(w, r, LH, "f", { sole[1], sole[2], shared })
	w:advance(2)
	eq(Mod.home(), lhKey, "she is home")
	rD(w, r, SO, 6200)
	local secondAt
	local codec = r.W.Mod("Net.RingList")
	local function hook(q)
		if q.ask == "s" and not secondAt then
			secondAt = w.now and w:now() or true
			local unknown = {}
			for _, s in ipairs(sole) do
				local d = listed(r, s.name)
				unknown[#unknown + 1] = codec.code(r.W.Key(s.name), d.state, d.price, d.toldPlace ~= nil and d.toldPlace or d.dest)
			end
			rM(w, r, q.to, "s", { shared }, unknown)
		end
	end
	-- wait for the second opinion (asked 20-30 s after the first list), the home re-sending her rows every 5 s
	for _ = 1, 60 do
		run(w, r, { [LH] = 6000, [SO] = 6200 }, 1, nil, nil, hook)
		if secondAt then break end
	end
	ok(secondAt, "the second opinion was asked")
	run(w, r, { [LH] = 6000, [SO] = 6200 }, Mod.K.SOLE_KEEP + 10, 5, { sole[1], sole[2], shared })
	eq(Mod.home(), lhKey, "two unknown rows do not catch her")
	for _, s in ipairs(sole) do ok(listed(r, s.name) == nil, s.name .. " is gone SOLE_KEEP after the second opinion, her re-sending notwithstanding") end
	ok(listed(r, shared.name) ~= nil, "the row the second driver knew stays")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c gemini: a home who was at the place I ask for and moves away is left for another at once, with no failure counted; a home elsewhere from the start is kept", function()
	local w, r = riderWorld(34)
	local Mod = r.W.Mod("Net.RingRider")
	local lhKey = r.W.Key(LH)
	rD(w, r, LH)
	rM(w, r, LH, "f", { row("Re Alone", 1) })
	w:advance(2)
	eq(Mod.home(), lhKey, "she is home")
	run(w, r, { [LH] = 6000 }, 5)
	eq(Mod.home(), lhKey, "still home while she stays at my place")
	-- a cleared destination is no move
	w:inject(LH, "D~1~~1413~500~500~6000~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	w:advance(2)
	eq(Mod.home(), lhKey, "still home when her D carries no place")
	rD(w, r, LH)
	w:advance(1)
	local fails = Mod.listStats().failures
	-- her own D says she is at another place now
	w:inject(LH, "D~1~Booty Bay~1413~500~500~6000~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	w:advance(2)
	ok(Mod.home() ~= lhKey, "she is no longer my home")
	eq(Mod.listStats().failures, fails, "no failure counted")
	eq(Mod.listStats().moved, 1, "counted as moved")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings c gemini: a home who was never at my place (she serves it from her ring) is kept when her place changes", function()
	local w, r = riderWorld(35)
	local Mod = r.W.Mod("Net.RingRider")
	local lhKey = r.W.Key(LH)
	w:inject(LH, "D~1~Orgrimmar~1413~500~500~6000~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	rM(w, r, LH, "f", { row("Re Alone", 1) })
	w:advance(2)
	if Mod.home() ~= lhKey then return ok(true, "(no home from another place in this build: nothing to check)") end
	w:inject(LH, "D~1~Undercity~1413~500~500~6000~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	w:advance(3)
	eq(Mod.home(), lhKey, "she stays home")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)
