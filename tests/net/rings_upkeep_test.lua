-- Tests of the ring upkeep (Net.Rings) with today's messages only: D, X, Q and K. Nothing here uses a new kind or field.
-- Clients that run the build load with W.RINGS_ON = true (R.on), as a release that turns it on would, and with
-- Net.Rings.K.MIN_VER lowered to the version of the test client.
-- The outbox budget (Net.RingBudget) is built by another part: while it has no offer() a recording stand-in is put in its
-- place (budget(c) below; c.standIn is true then) that sends at once; with the real one every offer is only recorded.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local ANITA, BOB, ANA, BEA, CAL, TESTCHAR = T.ANITA, T.BOB, T.ANA, T.BEA, T.CAL, T.TESTCHAR
local SPOT = "Ratchet"

local function letters(i)
	local s = ""
	repeat
		local r = (i - 1) % 26
		s = string.char(97 + r) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
-- a made-up driver name that passes the name rule (letters only): "Dra Test", "Drb Test" ...
local function nameOf(i) return "Dr" .. letters(i) .. " Test" end

local function rings(c) return c.W.Mod("Net.Rings") end

-- Every offer this client makes to the outbox budget, recorded; a stand-in sends it at once while the real budget is not there.
local function budget(c)
	local RB = c.W.Mod("Net.RingBudget")
	c.offers = {}
	local real = RB.offer
	c.standIn = type(real) ~= "function"
	RB.offer = function(class, key, addr, kind, argsFn)
		local rec = { class = class, key = key, addr = addr, kind = kind, at = c.world.time }
		c.offers[#c.offers + 1] = rec
		if real then return real(class, key, addr, kind, argsFn) end
		local args = argsFn()
		rec.sent = args ~= nil
		if args == nil then return true end
		return c.W.SendTo(addr, kind, unpack(args))
	end
	return c
end

-- A client of the ring build: a Net-only driver (a plain beacon, no engine), switch on, version gate lowered.
local function ringDriver(w, name, opts)
	opts = opts or {}
	local c = R.driver(w, name, { netOnly = true, rewrite = opts.rewrite or R.on, spot = opts.spot or SPOT })
	if opts.copy ~= false then w:splitChannel(c, opts.copy or ("copy " .. name)) end
	if c.W.RINGS_ON then
		rings(c).K.MIN_VER = opts.minVer or c.W.VERSION
		budget(c)
	end
	return c
end

-- Who knows whom by name (the saved list of drivers heard lately: what a whisper round asks).
local function know(c, names)
	local stamp = c.env.time()
	for _, n in ipairs(names) do
		if n ~= c.player.name then c.W.db.seenDrivers[c.W.Key(n)] = { name = n, addr = n, at = stamp - 10 } end
	end
end

local function dText(ver, dest, price, state)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 5000) .. "~~" .. (state or "open") .. "~1~0~~" .. (ver or "2.6.3")
end

-- whispers of one kind from one player (to one, optionally)
local function sent(w, kind, from, to)
	local out = {}
	for _, m in ipairs(w:messages(kind, from, "WHISPER")) do
		if not to or (m.target and m.target:lower() == to:lower()) then out[#out + 1] = m end
	end
	return out
end

local function row(c, name) return c.W.drivers[c.W.Key(name)] end

local function allIn(w, cs)
	for _, c in ipairs(cs) do T.goOnline(c) end
	return cs
end

---------------------------------------------------------------------------
-- Switch OFF: nothing changes (the strip proof of this part)
---------------------------------------------------------------------------

test("rings upkeep: switch off, three drivers opening, a price change, one closing, one logging out, and a rider asking: the traffic is the stripped addon's", function()
	local names = { ANITA, BOB, ANA }
	local res = R.same(function(w, o)
		local cs = {}
		for i, n in ipairs(names) do
			cs[i] = R.driver(w, n, { netOnly = true, rewrite = o.rewrite, spot = SPOT })
			if i == 3 then w:splitChannel(cs[i], "other copy") end
			know(cs[i], names)
		end
		local r = R.rider(w, TESTCHAR, { rewrite = o.rewrite })
		w:splitChannel(r, "rider copy")
		know(r, names)
		w:advance(15)
		for _, c in ipairs(cs) do T.goOnline(c) end
		w:advance(30)
		cs[1].W.Char().price = 7000
		w:advance(12)
		r.W.Ping()
		w:advance(20)
		T.goOffline(cs[2])
		w:advance(10)
		w:logout(cs[3])
		w:advance(60)
		r.W.Ping()
		w:advance(30)
		local keys = {}
		for k in pairs(r.W.drivers) do keys[#keys + 1] = k end
		table.sort(keys)
		return { drivers = keys, errors = #w.errors, violations = #w.violations }
	end)
	eq(table.concat(res.problems, "\n"), "", "off: same traffic, same saved data, same timers as the addon without the build")
	ok(#res.off.traffic > 10, "the scenario really sent messages (" .. #res.off.traffic .. ")")
end)
