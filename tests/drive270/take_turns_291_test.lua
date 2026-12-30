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

-- Ana (captain, 5 shards) drives with Bea (crew Warlock, 12 shards); opts: turns (Ana's switch), anaShards, beaShards, choose (false:
-- "Choose who summons" stays off)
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
	ana.W.Drive.SetOpt("chooseCaster", opts.choose ~= false) -- (3.0.0: turns are a choice, and count only with "Choose who summons" on)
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

-- (3.0.0) the same without what a crew of two Warlocks says after it (fields 18 to 20: tests/crew/one_sign_300_test.lua)
local function olderCfg(w, name)
	local text = lastCfg(w, name)
	local f = {}
	text = text:gsub("~*1?~%d+~%d+$", "")
	for v in (text .. "~"):gmatch("([^~]*)~") do f[#f + 1] = v end
	return text, f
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
	ana.W.Drive.TakesNext = function() return false end -- stub: no field 15 (from 3.0.0 on a driver always sends it)
	ana.W.Drive.SendConfig()
	w:advance(2)
	local before, f = olderCfg(w, ANA)
	ok(#f <= 13, "nothing after raidclick: " .. before)
	ana.W.Drive.SetOpt("takeTurns", true)
	w:advance(2)
	local on, g = olderCfg(w, ANA)
	eq(#g, 18) eq(g[18], "1") eq(g[17], "", "take the next rider stays off")
	eq(on:sub(1, #before), before, "the fields before it are as they were")
	ok(#on <= 250, #on .. " bytes")
	ana.W.Drive.SetOpt("takeTurns", false)
	w:advance(2)
	eq((olderCfg(w, ANA)), before, "off again: as before")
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
	eq((ana.W.Drive.MayCast()), true, "captain MayCast() is true (no deadlock)")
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

-- (c2 lift) non-Wuber Warlock (-1 shards), chosen-list tie-break, and 3-Warlock mixed 2.9.0/2.9.1 fallback
test("2.9.1 take turns: chosen list + non-Wuber Warlock (-1 sorts after >0 and before 0; tie-break by chosen order)", function()
	local CAL = "Cal Brown"
	local w = H.NewWorld({})
	w.helperEvents = false
	local function saved(me, summoners)
		local crew = {}
		if me ~= ANA then crew[#crew + 1] = { name = ANA, role = "lock", app = true } end
		if me ~= BEA then crew[#crew + 1] = { name = BEA, role = "lock", app = true } end
		crew[#crew + 1] = { name = CAL, role = "lock", app = false }
		for _, n in ipairs({ BOB, CAM }) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		local mine = me == ANA
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = mine and "" or ANA, wizard = true, summoners = mine and summoners or nil } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 5, saved = saved(ANA, { CAL, BEA, ANA }) })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 12, saved = saved(BEA) })
	w:addBot(CAL, { spot = SPOT, class = "WARLOCK" })
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	w:addBot(DAN, { spot = FAR, class = "ROGUE" })
	w:group({ ANA, BEA, CAL, BOB, CAM, DAN })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	ana.W.Drive.SetOpt("chooseCaster", true)
	w:advance(3)
	ana.W.Drive.Do("ADD", DAN)
	w:advance(1.5)
	-- Off: non-Wuber chosen[1] (-1) stays first
	eq(ana.W.Drive.CastOrder()[1], key(CAL), "off: non-Wuber chosen[1] (-1) stays first")
	eq(bea.W.Drive.CastOrder()[1], key(CAL), "same on crew client")
	-- On: >0 (Ana 5), then -1 (Cal), then 0 (Bea 0)
	ana.W.Drive.SetOpt("takeTurns", true)
	w:advance(2)
	setShards(w, bea, BEA, 0)
	eq(table.concat(ana.W.Drive.CastOrder(), ","), key(ANA) .. "," .. key(CAL) .. "," .. key(BEA), "on: >0 before -1 before 0")
	eq(table.concat(bea.W.Drive.CastOrder(), ","), key(ANA) .. "," .. key(CAL) .. "," .. key(BEA), "same on crew client")
	-- Equal shards (both 8): chosen index puts BEA before ANA on both clients
	setShards(w, ana, ANA, 8)
	setShards(w, bea, BEA, 8)
	eq(ana.W.Drive.CastOrder()[1], key(BEA), "chosen tie-break: Bea before Ana on captain")
	eq(bea.W.Drive.CastOrder()[1], key(BEA), "chosen tie-break: Bea before Ana on crew")
	-- (c4 lift) When both Wuber locks hit 0, non-Wuber (-1) sorts first, then chosen order (BEA before ANA)
	setShards(w, ana, ANA, 0)
	setShards(w, bea, BEA, 0)
	eq(table.concat(ana.W.Drive.CastOrder(), ","), key(CAL) .. "," .. key(BEA) .. "," .. key(ANA), "on: -1 before 0, chosen tie-break")
	T.clean(w)
end)

test("2.9.1 take turns: 3-Warlock crew with one 2.9.0 peer falls back to captain-first on all 3 clients", function()
	local CAL = "Cal Brown"
	local w = H.NewWorld({})
	w.helperEvents = false
	local function saved(me)
		local crew = {}
		for _, n in ipairs({ ANA, BEA, CAL }) do
			if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
		end
		for _, n in ipairs({ BOB, CAM }) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		local mine = me == ANA
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = mine and "" or ANA, wizard = true } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 5, saved = saved(ANA) })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 12, saved = saved(BEA) })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK", shards = 20, saved = saved(CAL) })
	ana.W.VERSION, bea.W.VERSION, cal.W.VERSION = "2.9.1", "2.9.1", "2.9.0"
	cal.W.Drive.TakeTurnsHeard = nil
	cal.W.Drive.TakesTurns = function() return false end
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	w:addBot(DAN, { spot = FAR, class = "ROGUE" })
	w:group({ ANA, BEA, CAL, BOB, CAM, DAN })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	ana.W.Drive.SetOpt("chooseCaster", true)
	ana.W.Drive.SetOpt("takeTurns", true)
	w:advance(3)
	ana.W.Drive.Do("ADD", DAN)
	w:advance(1.5)
	eq(next_(ana), key(ANA), "3-lock: captain falls back to captain-first")
	eq(next_(bea), key(ANA), "3-lock: 2.9.1 peer also falls back to captain-first")
	eq(next_(cal), key(ANA), "3-lock: 2.9.0 peer agrees captain casts")
	-- (c4 lift) Upgrading Cal to 2.9.1 + Hello() dynamically activates Take turns on all 3 clients
	cal.W.VERSION = "2.9.1"
	cal.W.Drive.Hello()
	w:advance(2)
	eq(next_(ana), key(CAL), "upgraded 3-lock: captain yields to Cal (20 shards)")
	eq(next_(bea), key(CAL), "upgraded 3-lock: Bea yields to Cal (20 shards)")
	T.clean(w)
end)

test("2.9.1 take turns: knownShards(myKey) uses last HI shard count so windows never briefly disagree after a cast", function()
	local w, ana, bea = setup({ turns = true, anaShards = 7, beaShards = 7 })
	-- Both sent HI with 7 shards; captain tie-break puts Ana first on both windows
	eq(next_(ana), key(ANA), "equal 7 shards: captain window picks Ana")
	eq(next_(bea), key(ANA), "equal 7 shards: Bea window picks Ana")

	-- Ana casts: her bag count drops to 6 BEFORE her next HI is sent/received
	w:player(ANA).shards = 6
	eq(ana.W.Drive.Shards(), 6, "Ana live bag shards is now 6")
	eq(next_(ana), key(ANA), "before HI, Ana still agrees with Bea (uses last HI count 7)")
	eq(next_(bea), key(ANA), "Bea still sees Ana at 7 until HI arrives")

	-- Once BAG_UPDATE_DELAYED sends Ana's new HI (6 shards), both windows flip to Bea together
	ana:fire("BAG_UPDATE_DELAYED")
	w:advance(2)
	eq(next_(ana), key(BEA), "after HI, Ana flips to Bea (7 > 6)")
	eq(next_(bea), key(BEA), "after HI, Bea flips to Bea (7 > 6)")
	T.clean(w)
end)

test("3.0.0 take turns: a switch left on from 2.9 rules nothing while \"Choose who summons\" is off: either window may cast", function()
	local w, ana, bea = setup({ turns = true, choose = false })
	eq(ana.W.Drive.Opt("takeTurns"), true, "control: the saved switch is still on")
	eq(ana.W.Drive.TakesTurns(), false) eq(bea.W.Drive.TakesTurns(), false)
	eq(next_(ana), key(ANA), "each window: the one who presses") eq(next_(bea), key(BEA))
	eq((ana.W.Drive.MayCast()), true) eq((bea.W.Drive.MayCast()), true)
	local _, f = lastCfg(w, ANA)
	eq(f[18] or "", "", "and an older window hears of no turns")
	T.clean(w)
end)
