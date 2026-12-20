-- (2.9.1) "Take turns" for two Warlocks in one crew: off by default (the main caster summons until out of Soul Shards);
-- on, the Warlock with the most Soul Shards summons next. The captain's switch alone decides for the whole crew (CFG
-- field 16), so every window computes the same cast order and the same next caster. A crew with an older Wuber keeps
-- the main caster first everywhere, so two windows never each think it is the other's turn.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"
local BOB, CAM = "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana (captain, 5 shards) drives with Bea (crew Warlock, 12 shards); opts: turns (Ana's switch), anaShards, beaShards
local function setup(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	w.helperEvents = false
	local function saved(me)
		local crew = {}
		if me ~= ANA then crew[1] = { name = ANA, role = "lock", app = true } end
		if me ~= BEA then crew[#crew + 1] = { name = BEA, role = "lock", app = true } end
		for _, n in ipairs({ BOB, CAM }) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		local mine = me == ANA
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = mine and "" or ANA, wizard = true } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = opts.anaShards or 5, saved = saved(ANA) })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = opts.beaShards or 12, saved = saved(BEA) })
	local all = { ANA, BEA }
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) all[#all + 1] = n end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE" }) all[#all + 1] = n end
	w:group(all)
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	if opts.turns ~= nil then ana.W.Drive.SetOpt("takeTurns", opts.turns) end
	w:advance(3)
	ana.W.Drive.Do("ADD", DAN)
	w:advance(1.5)
	return w, ana, bea
end

-- a Warlock's bags change: the window tells the crew (its HI carries the new count)
local function setShards(w, c, name, n)
	w:player(name).shards = n
	c:fire("BAG_UPDATE_DELAYED")
	w:advance(2)
end

local function next_(c) return c.W.Drive.NextCaster(DAN) end

-- the last CFG this character sent on the crew's prefix, and its fields
local function lastCfg(w, name)
	for i = #w.addonLog, 1, -1 do
		local e = w.addonLog[i]
		if e.from == name and e.prefix == "WUBERT" and e.text:find("^CFG~") then
			local f = {}
			for v in (e.text .. "~"):gmatch("([^~]*)~") do f[#f + 1] = v end
			return e.text, f
		end
	end
end

test("2.9.1 take turns: off by default; a crew member's own switch decides nothing in someone's crew", function()
	local w, ana, bea = setup({})
	eq(ana.W.Drive.Opt("takeTurns"), false, "off by default")
	eq(ana.W.Drive.TakesTurns(), false) eq(bea.W.Drive.TakesTurns(), false)
	bea.W.Drive.SetOpt("takeTurns", true)
	w:advance(1)
	eq(bea.W.Drive.TakesTurns(), false, "the captain's word, not her own setting")
	T.clean(w)
end)

test("2.9.1 take turns: on: the Warlock with the most shards is next on BOTH windows, and it flips when she drops below", function()
	local w, ana, bea = setup({ turns = true })
	eq(ana.W.Drive.TakesTurns(), true) eq(bea.W.Drive.TakesTurns(), true, "she heard the captain's switch (CFG field 16)")
	eq(bea.W.Drive.Opt("takeTurns"), false, "her own setting is not overwritten")
	eq(next_(ana), key(BEA), "captain's window: Bea (12 shards) before Ana (5)")
	eq(next_(bea), key(BEA), "Bea's window: the same")
	local oa, ob = ana.W.Drive.CastOrder(), bea.W.Drive.CastOrder()
	eq(table.concat(oa, ","), table.concat(ob, ","), "the same cast order on both windows")
	setShards(w, bea, BEA, 4)
	eq(next_(ana), key(ANA), "captain's window: Ana (5) before Bea (4) now")
	eq(next_(bea), key(ANA), "Bea's window: the same")
	eq(table.concat(ana.W.Drive.CastOrder(), ","), table.concat(bea.W.Drive.CastOrder(), ","))
	T.clean(w)
end)

test("2.9.1 take turns: off: the captain stays next on BOTH windows until she has no shard", function()
	local w, ana, bea = setup({ turns = false })
	eq(next_(ana), key(ANA), "captain's window: Ana, though Bea has more")
	eq(next_(bea), key(ANA), "Bea's window: Ana")
	setShards(w, ana, ANA, 1)
	eq(next_(ana), key(ANA), "one shard left: still Ana") eq(next_(bea), key(ANA))
	setShards(w, ana, ANA, 0)
	eq(next_(ana), key(BEA), "no shard: Bea takes over") eq(next_(bea), key(BEA))
	T.clean(w)
end)

test("2.9.1 take turns: turned off again: back to the captain first on both windows", function()
	local w, ana, bea = setup({ turns = true })
	eq(next_(ana), key(BEA)) eq(next_(bea), key(BEA))
	ana.W.Drive.SetOpt("takeTurns", false)
	w:advance(2)
	eq(bea.W.Drive.TakesTurns(), false, "she heard it go off")
	eq(next_(ana), key(ANA)) eq(next_(bea), key(ANA))
	T.clean(w)
end)

test("2.9.1 take turns: equal shards: the same tie-break on both windows (the captain first, never 'me first')", function()
	local w, ana, bea = setup({ turns = true, anaShards = 7, beaShards = 7 })
	eq(next_(ana), key(ANA), "captain's window") eq(next_(bea), key(ANA), "Bea's window: the captain, not herself")
	T.clean(w)
end)

test("2.9.1 take turns: the crew settings on the wire: off as before byte for byte; on: field 16", function()
	local w, ana = setup({})
	ana.W.Drive.SendConfig()
	w:advance(2)
	local before, f = lastCfg(w, ANA)
	ok(#f <= 13, "nothing after raidclick: " .. before)
	ana.W.Drive.SetOpt("takeTurns", true)
	w:advance(2)
	local on, g = lastCfg(w, ANA)
	eq(#g, 18) eq(g[18], "1") eq(g[17], "", "take the next rider stays off")
	eq(on:sub(1, #before), before, "the fields before it are as they were")
	ok(#on <= 250, #on .. " bytes")
	ana.W.Drive.SetOpt("takeTurns", false)
	w:advance(2)
	eq((lastCfg(w, ANA)), before, "off again: as before")
	T.clean(w)
end)

test("2.9.1 take turns: a crew Warlock on 2.9.0 keeps the captain first on every window: no deadlock", function()
	local w, ana, bea = setup({ turns = true })
	-- stub: the fake game runs one Wuber for everybody; Bea's window plays 2.9.0, which reads no field 16 and sorts
	-- the captain first (her HI says 2.9.0)
	bea.W.Drive.TakeTurnsHeard = nil
	bea.W.Drive.TakesTurns = function() return false end
	ana.W.Drive.peers[key(BEA)].version = "2.9.0"
	ana.W.VERSION = "2.9.1"
	eq(ana.W.Drive.TakesTurns(), true, "the captain's switch is on")
	eq(ana.W.Drive.TurnsByShards(), false, "but an older crew window: no sort by shards")
	eq(next_(ana), key(ANA), "captain's window: Ana first")
	eq(next_(bea), key(ANA), "Bea's 2.9.0 window: Ana first too")
	-- the same crew on 2.9.1 sorts by shards
	ana.W.Drive.peers[key(BEA)].version = "2.9.1"
	eq(ana.W.Drive.TurnsByShards(), true)
	eq(next_(ana), key(BEA))
	-- a peer whose version was never heard counts as older
	ana.W.Drive.peers[key(BEA)].version = "?"
	eq(ana.W.Drive.TurnsByShards(), false)
	T.clean(w)
end)

test("2.9.1 take turns: a 2.9.1 crew Warlock under a 2.9.0 captain hears no field 16: off, the captain first", function()
	local w, ana, bea = setup({ turns = true })
	eq(bea.W.Drive.TakesTurns(), true)
	ana.W.Drive.TakeTurnsWire = nil -- stub: 2.9.0 has no such function and sends 15 fields
	ana.W.Drive.SendConfig()
	w:advance(2)
	eq(bea.W.Drive.TakesTurns(), false, "not heard: off")
	eq(next_(bea), key(ANA))
	T.clean(w)
end)

test("2.9.1 take turns: what was heard goes when she leaves the crew", function()
	local w, _, bea = setup({ turns = true })
	local DR = bea.W.Drive
	eq(DR.TakesTurns(), true)
	DR.LeaveCrew()
	eq(DR.TakesTurns(), false, "her own setting is off")
	DR.char().captain = ANA
	eq(DR.TakesTurns(), false, "nothing is remembered from before")
	T.clean(w)
end)
