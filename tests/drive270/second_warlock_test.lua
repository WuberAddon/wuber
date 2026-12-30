-- Two Warlocks in one crew: the one who is not casting takes the next rider when the portal has its clickers without
-- them; and "Take the next rider while one is on the way" goes on the moment the summon is proven.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local BOB, CAM = "Bob Helper", "Cam Helper"
local DAN, EVE, FAY = "Dan Miller", "Eve Moss", "Fay Reed"
local SPOT, FAR = "Undercity", "Orgrimmar"
local HOLD = "a moment - making sure no other summoner takes them"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- opts: helpers (names), riders (names in the group), shardsB, caster (the captain's saved choice), solo (no Bea),
-- third (Cal, a third Warlock), atCast (a game that takes the Soul Shard as the channel begins)
local function setup(opts)
	opts = opts or {}
	local w = H.NewWorld({ shardAtCast = opts.atCast })
	w.helperEvents = false -- (recorded in the game: a click on a portal sends no spell event to anybody)
	local helpers = opts.helpers or { BOB, CAM }
	local locks = opts.solo and { ANA } or opts.third and { ANA, BEA, CAL } or { ANA, BEA }
	local function saved(me)
		local crew = {}
		for _, n in ipairs(locks) do
			if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
		end
		for _, n in ipairs(helpers) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = me == ANA and "" or ANA, wizard = true,
			caster = me == ANA and opts.caster or nil } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(ANA) })
	local bea = not opts.solo and w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = opts.shardsB or 10, saved = saved(BEA) }) or nil
	local cal = opts.third and w:addClient(CAL, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(CAL) }) or nil
	local all = {}
	for _, n in ipairs(locks) do all[#all + 1] = n end
	for _, n in ipairs(helpers) do
		w:addBot(n, { spot = SPOT, class = "MAGE" })
		all[#all + 1] = n
	end
	for _, n in ipairs(opts.riders or { DAN, EVE }) do
		w:addBot(n, { spot = FAR, class = "ROGUE" })
		all[#all + 1] = n
	end
	w:group(all)
	w:advance(1)
	if opts.choose then -- (3.0.0: off, every Warlock of the crew may summon; on, here with the driver as the main caster, as in 2.9)
		ana.W.Drive.SetOpt("chooseCaster", true)
		ana.W.Char().summoners = {}
		ana.W.Drive.SetCaster("")
	end
	ana.W.Drive.SetOpen(true)
	w:advance(3)
	for _, n in ipairs(opts.riders or { DAN, EVE }) do
		ana.W.Drive.Do("ADD", n)
		w:advance(0.5)
	end
	w:advance(1)
	return w, ana, bea, cal
end

local function title(c) return c.W.Drive.Plan().title end
local function state(c, name) local x = c.W.Drive.customers[key(name)] return x and x.state or nil end
local function caster(c, name) local x = c.W.Drive.customers[key(name)] return x and x.caster or nil end

local function press(c)
	c.W.Drive.Button.Refresh()
	return c:clickOn(c.env.WuberDriveButton)
end

-- The clickers complete this caster's portal (the fake's click goes to any portal up: the other one is put aside).
-- bag: the game's bag event of the same moment (recorded: the shard is gone with it).
local function complete(w, who, bag)
	local others = {}
	for k, r in pairs(w.rituals) do if k ~= who then others[k] = r end end
	for k in pairs(others) do w.rituals[k] = nil end
	ok(w:clickPortal(BOB), "a clicker clicks")
	w:clickPortal(CAM)
	for k, r in pairs(others) do w.rituals[k] = r end
	local c = w:player(who).client
	if bag and c then c:fire("BAG_UPDATE_DELAYED") end
end

for _, mode in ipairs({ "me (the default)", "whoever clicks" }) do
	test("second warlock: A's portal is up, two others click: B's button offers the next rider; main caster: " .. mode, function()
		local w, ana, bea = setup({ caster = mode == "whoever clicks" and "-" or nil })
		eq(title(ana), "Summon Dan")
		press(ana)
		w:advance(2)
		eq(title(ana), "Summoning Dan", "A casts")
		eq(title(bea), "Summon Eve", "B goes on with the next rider")
		press(bea)
		w:advance(2)
		eq(state(ana, DAN), "summoning") eq(caster(ana, DAN), key(ANA))
		for _, c in ipairs({ ana, bea }) do
			eq(state(c, EVE), "summoning", "both windows know B summons Eve")
			eq(caster(c, EVE), key(BEA))
		end
		eq(title(bea), "Summoning Eve")
		eq(w.casts, 2, "two casts, two riders")
		-- both complete: each rider is counted on their own caster
		complete(w, ANA) complete(w, BEA)
		w:advance(3)
		for _, n in ipairs({ DAN, EVE }) do
			local c = ana.W.Drive.customers[key(n)]
			ok(c.state == "waiting" or c.state == "arrived", n .. " got the summon: " .. tostring(c.state))
			eq(c.tries, 1, n .. ": one cast")
			ok((ana.W.Drive.Due(c) or 0) > 0, n .. " still owes the fare")
		end
		eq(w:player(ANA).shards, 9) eq(w:player(BEA).shards, 9)
		T.clean(w)
	end)
end

for _, mode in ipairs({ "me (the default)", "whoever clicks" }) do
	test("second warlock: three Warlocks: one portal up, the next rider is offered to one idle Warlock only; main caster: " .. mode, function()
		local w, ana, bea, cal = setup({ third = true, riders = { DAN, EVE, FAY }, caster = mode == "whoever clicks" and "-" or nil })
		press(ana)
		w:advance(2)
		eq(title(bea), "Summon Eve") eq(title(cal), "CLICK THE PORTAL")
		press(bea) press(cal)
		w:advance(2)
		-- Cal sees Bea casting on Eve before her message is here, and goes on with Fay at once
		eq(w.casts, 3, "three Warlocks, three casts")
		eq(w.rituals[ANA].target.name, DAN) eq(w.rituals[BEA].target.name, EVE, "never two casts on Eve")
		eq(w.rituals[CAL].target.name, FAY, "both are busy: the third takes the one after")
		T.clean(w)
	end)
end

test("second warlock: B is needed as a clicker: CLICK THE PORTAL, and the turn stays with A", function()
	for _, choose in ipairs({ true, false }) do
		local w, ana, bea = setup({ helpers = { BOB }, choose = choose })
		press(ana)
		w:advance(2)
		eq(title(bea), "CLICK THE PORTAL")
		local may, turn = bea.W.Drive.MayCast()
		if choose then eq(may, false) eq(turn, key(ANA)) end
		press(bea)
		eq(w.rituals[BEA], nil, "her key casts nothing: two portals would wait for each other")
		T.clean(w)
	end
end)

test("second warlock: a clicker who is offline or somewhere else does not count", function()
	local w, ana, bea = setup({})
	press(ana)
	w:advance(2)
	eq(title(bea), "Summon Eve")
	w:player(CAM).zone = FAR
	eq(title(bea), "CLICK THE PORTAL", "Cam is away: B has to click")
	w:player(CAM).zone = SPOT
	w:player(CAM).online = false
	eq(title(bea), "CLICK THE PORTAL", "Cam is offline: B has to click")
	w:player(CAM).online = true
	T.clean(w)
end)

test("second warlock: nobody is next: B is not told to click a portal that has its clickers", function()
	local w, ana, bea = setup({ riders = { DAN } })
	press(ana)
	w:advance(2)
	local p = bea.W.Drive.Plan()
	eq(p.title, "Summoning Dan") eq(p.sub, "your crew clicks the portal") eq(p.type, nil, "nothing to click")
	T.clean(w)
end)

test("second warlock: B without Soul Shards clicks the portal, as before", function()
	local w, ana, bea = setup({ shardsB = 0 })
	press(ana)
	w:advance(2)
	eq(title(bea), "CLICK THE PORTAL")
	T.clean(w)
end)

test("second warlock: both press in the same moment: never two casts on one rider", function()
	local w, ana, bea = setup({})
	press(ana) press(bea)
	w:advance(0.4)
	press(ana) press(bea)
	w:advance(2)
	press(bea)
	w:advance(0.05)
	press(bea)
	w:advance(2)
	eq(w.casts, 2)
	eq(w.rituals[ANA].target.name, DAN) eq(w.rituals[BEA].target.name, EVE)
	T.clean(w)
end)

test("second warlock: A's portal closes while B presses for the next rider: A sees B cast and takes the one after", function()
	local w, ana, bea = setup({ riders = { DAN, EVE, FAY } })
	press(ana)
	w:advance(3)
	eq(title(bea), "Summon Eve")
	press(bea) -- B's CAST is on its way
	complete(w, ANA, true)
	eq(ana.W.Drive.cast, nil, "A's summon is proven at once")
	eq(title(ana), "Summon Fay", "A goes on with the one after, never Eve too")
	w:advance(1)
	press(ana)
	w:advance(1)
	eq(w.casts, 3)
	eq(w.rituals[BEA].target.name, EVE) eq(w.rituals[ANA].target.name, FAY)
	T.clean(w)
end)

test("second warlock: A's END message is late: B sees the channel end and does not take A's next rider", function()
	local w, ana, bea = setup({ choose = true })
	press(ana)
	w:advance(3)
	eq(title(bea), "Summon Eve")
	complete(w, ANA)
	eq(state(bea, DAN), "summoning", "B has not heard END yet")
	local p = bea.W.Drive.Plan()
	eq(p.title, "Ana Smith's turn: Eve", "the turn is A's again") eq(p.type, nil)
	w:advance(2)
	eq(title(ana), "Summon Eve")
	T.clean(w)
end)

test("second warlock: A's END message is late and nobody chose who summons: Eve is there for both, and never two casts on Eve or one on Dan", function()
	for _, first in ipairs({ ANA, BEA }) do
		local w, ana, bea = setup({})
		press(ana)
		w:advance(3)
		complete(w, ANA)
		eq(state(bea, DAN), "summoning", "B has not heard END yet")
		eq(title(bea), "Summon Eve", "not Dan, whose summon went out")
		local a, b = ana, bea
		if first == BEA then a, b = bea, ana end
		for _ = 1, 30 do -- (each button waits a moment until it knows how the summon before ended)
			if a.W.Drive.Plan().macrotext then break end
			w:advance(0.1)
		end
		press(a)
		w:advance(0.2)
		press(b)
		w:advance(1)
		local on = {}
		for who, r in pairs(w.rituals) do on[#on + 1] = who .. " on " .. r.target.name end
		eq(table.concat(on, ", "), first .. " on " .. EVE, "one portal, for Eve")
		T.clean(w)
	end
end)

test("second warlock: A's ritual fails while B's runs: A gets the same rider again, B's goes on", function()
	local w, ana, bea = setup({})
	press(ana)
	w:advance(2)
	press(bea)
	w:advance(3)
	w:cancelRitual(ANA)
	ana.W.Drive.CastFinish(false)
	w:advance(2)
	eq(state(bea, DAN), "joined") eq(state(bea, EVE), "summoning")
	eq(title(bea), "Summoning Eve")
	eq(title(ana), "Summon Dan", "A summons Dan again: B's portal has its clickers")
	complete(w, BEA)
	w:advance(2)
	ok(state(ana, EVE) ~= "summoning" and state(ana, EVE) ~= "joined", "Eve's summon went out")
	T.clean(w)
end)

test("second warlock: two portals: a clicker's button names the oldest that still needs them", function()
	local w, ana, bea = setup({})
	press(ana)
	w:advance(2)
	press(bea)
	w:advance(2)
	-- a clicker with Wuber: Bea's window once her own cast is out of the way
	local DR = bea.W.Drive
	local mine = DR.cast
	DR.cast = nil
	eq((DR.RitualBusy()), DAN, "the oldest first")
	DR.customers[key(DAN)].helps = { [key(BOB)] = true, [key(CAM)] = true }
	eq((DR.RitualBusy()), EVE, "Dan's has both its clicks")
	DR.customers[key(DAN)].helps = { [key(BEA)] = true }
	eq((DR.RitualBusy()), DAN, "I clicked Dan's and it waits for its second clicker: I stay there (going to Eve's would let go of it)")
	DR.customers[key(DAN)].helps = { [key(BOB)] = true, [key(CAM)] = true }
	DR.customers[key(EVE)].helps = { [key(BOB)] = true, [key(CAM)] = true }
	eq((DR.RitualBusy()), DAN, "nothing left to click: the oldest is named, as with one portal")
	DR.cast = mine
	T.clean(w)
end)

test("second warlock: B casts from the action bar while A's portal is up: it is B's own summon, not a click", function()
	local w, ana, bea = setup({})
	press(ana)
	w:advance(2)
	bea:setTarget(w:player(EVE))
	w:cast(bea, w.ritualName)
	w:advance(2)
	ok(bea.W.Drive.cast and bea.W.Drive.cast.name == EVE, "B's own cast")
	eq(caster(ana, EVE), key(BEA))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- One Warlock: the second after the portal
---------------------------------------------------------------------------

local function nextAfter(saved, bag, takes)
	local w, ana = setup({ solo = true })
	w:player(DAN).acceptsSummon = takes ~= false
	ana.W.Drive.opts().takeNextRider = saved -- (what an older Wuber left there counts for nothing)
	press(ana)
	w:advance(4)
	eq(title(ana), "Summoning Dan")
	w:clickPortal(BOB)
	w:advance(2)
	eq(title(ana), "Summoning Dan", "one click is not enough: no cast is offered over a portal that waits for a click")
	eq(ana.W.Drive.Plan().type, nil)
	w:clickPortal(CAM)
	if bag then ana:fire("BAG_UPDATE_DELAYED") end
	local t = 0
	while title(ana) ~= "Summon Eve" and t < 5 do w:advance(0.05) t = t + 0.05 end
	return t, w, ana
end

test("take the next rider ON: the next summon is offered the moment the channel ends with the shard gone; an old saved off: as soon", function()
	local t, w, ana = nextAfter(true, true)
	ok(t <= 0.1, "offered after " .. t .. " s")
	eq(ana.W.Drive.customers[key(DAN)].state == "summoning", false, "Dan's summon is settled")
	T.clean(w)
	local t2, w2 = nextAfter(false, true)
	ok(t2 <= 0.1, "an old saved off: offered after " .. t2 .. " s")
	T.clean(w2)
end)

test("take the next rider ON: no shard proof (the count is hidden): the wait stays", function()
	local w, ana = setup({ solo = true })
	ana:secret("GetItemCount")
	press(ana)
	w:advance(4)
	w:clickPortal(BOB) w:clickPortal(CAM)
	ana:fire("BAG_UPDATE_DELAYED")
	w:advance(0.5)
	eq(title(ana), "Summoning Dan")
	w:advance(1)
	eq(title(ana), "Summon Eve")
	T.clean(w)
end)

test("take the next rider ON: the channel ends with no shard gone: the same rider is not passed over", function()
	local w, ana = setup({ solo = true })
	press(ana)
	w:advance(4)
	w:cancelRitual(ANA)
	ana:fire("BAG_UPDATE_DELAYED")
	w:advance(0.5)
	eq(title(ana), "Summoning Dan", "nothing is proven: the verdict takes its second")
	T.clean(w)
end)

test("take the next rider ON: the first rider declines while the second is summoned: still listed, still owing, summoned again", function()
	local _, w, ana = nextAfter(true, true, false)
	press(ana)
	w:advance(2)
	local DR = ana.W.Drive
	eq(DR.cast and DR.cast.name, EVE)
	local dan = DR.customers[key(DAN)]
	eq(dan.tries, 1) eq(dan.caster, key(ANA))
	DR.Do("FAIL", DAN)
	w:advance(0.5)
	eq(DR.cast and DR.cast.name, EVE, "Eve's summon goes on")
	eq(DR.customers[key(DAN)] == dan and dan.state, "joined", "Dan is ready to be summoned again")
	ok(DR.Due(dan) > 0, "and still owes the fare")
	T.clean(w)
end)

test("take the next rider ON: the first rider's summon runs out while the second is under way: listed again, not lost", function()
	local _, w, ana = nextAfter(true, true, false)
	local DR = ana.W.Drive
	local dan = DR.customers[key(DAN)]
	eq(dan.state, "waiting", "Dan has the box and does not take it")
	dan.endAt = ana.env.GetTime() - DR.WAIT_TTL - 1
	press(ana)
	w:advance(3)
	eq(DR.cast and DR.cast.name, EVE)
	eq(dan.state, "joined", "Dan is ready to be summoned again")
	ok(DR.Due(dan) > 0, "and still owes the fare")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Bookings: a crew of four, and the rider who makes five
---------------------------------------------------------------------------

for _, on in ipairs({ true, false }) do
	test("second warlock: crew of four, the first rider makes five: the next booking is still invited" .. (on and "" or "; an old saved off counts for nothing"), function()
		local w, ana, bea = setup({ riders = {} })
		local DR = ana.W.Drive
		if not on then DR.opts().takeNextRider = false end
		DR.SetOpt("autoInvite", true)
		local r1 = w:addClient("Gus Rider", { spot = FAR, class = "ROGUE" })
		local r2 = w:addClient("Hal Rider", { spot = FAR, class = "MAGE" })
		w:advance(20)
		ok(r1.W.RequestRide(key(ANA)), "rider 1 books")
		w:advance(1)
		r1.env.AcceptGroup()
		w:advance(3)
		eq(DR.GroupSize(), 5, "five in the group")
		ok(DR.MaxGroup() > 5, "the group may grow past five: " .. DR.MaxGroup())
		eq(DR.NetBeacon().state, "open", "what riders see")
		w:advance(12)
		local booked = r2.W.RequestRide(key(ANA))
		w:advance(3)
		local c = DR.customers[key("Hal Rider")]
		ok(booked, "rider 2 books")
		ok(c and c.state == "invited", "rider 2 has an invite: " .. tostring(c and c.state))
		-- the sixth person needs a raid group: the game asks the leader, and Wuber says to answer yes
		ok(ana.env.StaticPopup_Visible == nil or ana.popups.CONVERT_TO_RAID, "the game's own question is up")
		w:answerConvert(ana, true)
		w:advance(1)
		r2.env.AcceptGroup()
		w:advance(3)
		eq(c.state, "joined")
		press(ana)
		w:advance(2)
		eq(title(bea), "Summon Hal", "B takes rider 2")
		T.clean(w)
	end)
end

test("second warlock: two portals open at once, both riders get a summon: both windows count it; /wuber debug has no name", function()
	local w, ana, bea = setup({})
	press(ana)
	w:advance(2)
	press(bea)
	w:advance(8)
	complete(w, ANA) complete(w, BEA)
	w:advance(3)
	for _, c in ipairs({ ana, bea }) do
		local f = c.W.Drive.PortalFacts()
		eq(f.two, 1, "two portals were open") eq(f.twoGot, 1, "both riders got a summon")
		eq(f.refused, nil) eq(f.ended, nil)
		eq(c.W.Drive.OnePortal(), false)
	end
	T.clean(w)
end)

-- A game that takes the Soul Shard with the cast: the count proves nothing, so it must not fail a good summon either.
test("second warlock: the shard went with the cast: a portal its clickers held open and closed is a summon, not a failure", function()
	local w, ana, bea = setup({ atCast = true })
	press(ana)
	w:advance(4)
	eq(w:player(ANA).shards, 9, "the shard is gone mid-channel already")
	eq(state(ana, DAN), "summoning")
	complete(w, ANA, true)
	eq(#w.summons, 1)
	w:advance(2)
	for _, c in ipairs({ ana, bea }) do
		ok(state(c, DAN) == "waiting" or state(c, DAN) == "arrived", "Dan has the summon: " .. tostring(state(c, DAN)))
	end
	ok(title(ana) ~= "Summon Dan" and title(bea) ~= "Summon Dan", "Dan is not offered a second summon")
	T.clean(w)
end)

test("second warlock: the shard went with the cast: clickers who said so settle a quick portal at once", function()
	local w, ana = setup({ atCast = true })
	press(ana)
	w:advance(1.6)
	eq(w:player(ANA).shards, 9)
	ana.W.Drive.Do("HELP", DAN, BOB) ana.W.Drive.Do("HELP", DAN, CAM)
	complete(w, ANA, true)
	w:advance(2)
	ok(state(ana, DAN) == "waiting" or state(ana, DAN) == "arrived", "two clicks: " .. tostring(state(ana, DAN)))
	T.clean(w)
end)

test("second warlock: the shard went with the cast, and B's portal ends A's with nobody heard: A's rider is next again", function()
	local w, ana, bea = setup({ atCast = true })
	press(ana)
	w:advance(4)
	eq(title(bea), "Summon Eve")
	press(bea)
	w:advance(0.55) -- (B's portal opens, and the game keeps only one)
	w:cancelRitual(ANA)
	w:advance(1.5)
	eq(#w.summons, 0)
	eq(state(ana, DAN), "joined", "nothing was summoned")
	T.clean(w)
end)

test("second warlock: after a /reload in the middle of a summon its rider is next again, not stuck for five minutes", function()
	local w, ana, bea = setup({})
	press(ana)
	w:advance(3)
	w.rituals[ANA] = nil -- (a /reload ends the channel)
	ana = w:reload(ana)
	w:advance(8)
	ok(state(bea, DAN) ~= "summoning", "B knows it is over: " .. tostring(state(bea, DAN)))
	T.clean(w)
end)
