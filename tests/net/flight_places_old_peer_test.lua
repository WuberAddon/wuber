-- (2.7.0) An older copy beside the new flight-master towns:
--   a 2.6.4/2.6.5 rider's list question for the zone is answered by a 2.7.0 driver standing in a new town of that zone;
--   a shared flight price naming a new town goes unasked only to a peer known to be 2.7.0 or later.
-- lua tests/run.lua "flight places old peer"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local ASTRANAAR_NODE = 28

local function nodeSpot(W, id, dx)
	local n = W.TAXI.nodes[id]
	local mapID = n[2] == 1 and 1414 or 1415
	local x, y = H.fromWorld(n[2], n[3] + (dx or 0), n[4], mapID)
	return { mapID = mapID, x = x, y = y, zone = "Ashenvale", sub = "Astranaar" }
end

-- an open Alliance driver at Astranaar's flight master, with two other drivers there (one an older copy, which names the
-- zone) and one elsewhere
local function atAstranaar(ringMax)
	local w = T.newWorld({ seed = 5 })
	local c = R.driver(w, T.BOB, { netOnly = true, rewrite = R.onLists, faction = "Alliance" })
	w:placePlayer(w:player(c.player.name), nodeSpot(c.W, ASTRANAAR_NODE, 40))
	w:splitChannel(c, "copy " .. c.player.name)
	c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION
	c.W.Mod("Net.RingBudget").K.PER_MIN = 30
	if ringMax then c.W.Mod("Net.Rings").K.RING_MAX = ringMax end
	T.settle(w)
	T.goOnline(c)
	for name, dest in pairs({ ["Dra Test"] = "Astranaar", ["Drb Test"] = "Ashenvale", ["Drc Test"] = "Ratchet" }) do
		w:addBot(name, { spot = "Ratchet" })
		w:inject(name, "D~1~" .. dest .. "~1413~500~500~6000~~open~1~0~A~" .. c.W.VERSION, "WHISPER", c)
		w:advance(1)
	end
	w:advance(5)
	return w, c, c.W.Mod("Net.RingList")
end

-- the list question as a 2.6.4 copy writes it, and the names in the M lists and K messages that come back
local function asked(w, c, RL, place)
	local from = "Old Rider"
	w:addBot(from, { spot = "Orgrimmar" })
	w:inject(from, c.W.Encode("Q", "1", "", "", place, "l", ""), "WHISPER", c)
	w:advance(20)
	local listed, lists = {}, 0
	for _, e in ipairs(w:messages("M", c.player.name, "WHISPER")) do
		local _, _, f = c.W.Decode(e.text)
		local m = e.target == from and RL.parseM(f) or nil
		if m and m.what == "f" then
			lists = lists + 1
			for _, row in ipairs(m.rows) do listed[row.name] = row.place end
		end
	end
	return listed, lists
end

test("flight places old peer: a 2.6.4 rider filtering Ashenvale gets the list of a 2.7.0 driver in Astranaar", function()
	local w, c, RL = atAstranaar()
	eq(c.W.DestHere(), "Astranaar", "the driver stands in the new town")
	local listed, lists = asked(w, c, RL, "Ashenvale")
	ok(lists >= 1, "an M list, not names only")
	eq(listed["Dra Test"], "Ashenvale", "the driver in Astranaar, as the zone she knows")
	eq(listed["Drb Test"], "Ashenvale", "the older driver in the zone")
	eq(listed["Drc Test"], nil, "not the one in Ratchet")
	T.clean(w)
end)

test("flight places old peer: the same when her ring has narrowed to the new town", function()
	local w, c, RL = atAstranaar(2)
	local listed, lists = asked(w, c, RL, "Ashenvale")
	ok(lists >= 1, "an M list (ring place " .. tostring(c.W.Mod("Net.Rings").place()) .. ")")
	eq(listed["Dra Test"], "Ashenvale", "the driver in Astranaar")
	T.clean(w)
end)

test("flight places old peer: a list question of mine never names a new town", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance" })
	local RL = r.W.Mod("Net.RingList")
	eq(RL.qFields("Astranaar", "l", {})[1], "Ashenvale", "a new town as its zone")
	eq(RL.qFields("Ratchet", "l", {})[1], "Ratchet", "an older town by its name")
	eq(RL.qFields("", "l", {})[1], "", "every place")
	eq(RL.qFields("Tidegear Coast", "l", {})[1], "Tidegear Coast", "zone not known here: the name, never Unknown")
	T.clean(w)
end)

-- what an Alliance client shares with "New Lock", a busy driver of the given version: the whispered F texts
local function sharer(ver)
	local w = H.NewWorld({})
	local a = T.rider(w, T.TESTCHAR, { spot = "Ratchet", faction = "Alliance" })
	T.settle(w)
	local towns = { "Astranaar", "Darkshire", "Ironforge" }
	for i, to in ipairs(towns) do
		ok(a.W.FlightMerge("A", "Stormwind", to, 500 + i, nil, a.env.time() - i * 60, "p"), "merged " .. to)
	end
	w:addBot("New Lock", { spot = "Gadgetzan" })
	local function shared()
		local out = {}
		for _, e in ipairs(w.addonLog) do
			if e.from == T.TESTCHAR and e.prefix == "WUBER" and e.text:find("^F~") then out[#out + 1] = e.text end
		end
		return table.concat(out, " ")
	end
	local function hear()
		w:inject("New Lock", "D~1~Gadgetzan~1446~515~285~5000~Rides~busy~1~1~A~" .. ver, "WHISPER", a)
		w:advance(2)
	end
	return w, a, shared, hear
end

test("flight places old peer: no unasked price naming a new town goes to a 2.6.5 peer", function()
	local w, a, shared, hear = sharer("2.6.5")
	hear()
	ok(shared():find("ironforge", 1, true), "the older town goes: " .. shared())
	ok(not shared():find("astranaar", 1, true) and not shared():find("darkshire", 1, true), "no new town: " .. shared())
	T.clean(w)
end)

test("flight places old peer: a 2.7.0 peer gets the new towns", function()
	local w, a, shared, hear = sharer("2.7.0")
	hear()
	ok(shared():find("astranaar", 1, true) and shared():find("darkshire", 1, true), "new towns go: " .. shared())
	T.clean(w)
end)

test("flight places old peer: a peer that asks about a new town is answered, whatever version her beacon showed", function()
	local w, a, shared, hear = sharer("2.6.5")
	w:inject("New Lock", "F~1~A~?~stormwind:astranaar", "WHISPER", a)
	hear()
	ok(shared():find("astranaar", 1, true), "asked: " .. shared())
	T.clean(w)
end)
