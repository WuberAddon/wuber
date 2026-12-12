-- Leylines 2.6.5: the ring limit is 64 (Net.Rings K.RING_MAX; it was 40). A driver's ring is everybody she holds first-hand
-- up to 63 ring-capable drivers and narrows to her own place from 64 on. The narrowing itself is tested at the old limit in
-- rings_upkeep_test, rings_list_test and rings_fix_protocol_test. Q and M keep the 2.6.4 format.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT, FAR = "Ratchet", "Orgrimmar"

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
