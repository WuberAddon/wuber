-- "Take the next rider while one is on the way" is on by default: for a new driver and for one who never touched it. Who switched it
-- off keeps it off (InitDB never writes this setting, so a saved false is the player's own), and so does who chose "One at a time"
-- and never touched it. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, BOB, CAM, DAN = "Ana Smith", "Bea Jones", "Bob Helper", "Cam Helper", "Dan Miller"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- One Warlock; opts: the saved settings of an earlier session (nil: a new player), crew: false (nobody with her)
local function driver(opts, crew)
	local w = H.NewWorld({})
	local list = crew ~= false and { { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false } } or {}
	local c = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = {
		drive = opts and { opts = opts } or nil, chars = { [key(ANA)] = { crew = list, captain = "", wizard = true } } } } })
	if crew ~= false then
		for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
		w:group({ ANA, BOB, CAM })
	end
	w:advance(1)
	return w, c, c.W.Drive
end

test("next rider default: a new driver and one who never touched it: on, and nothing is written", function()
	for _, saved in ipairs({ false, { autoInvite = true, maxGroup = 5 } }) do
		local w, c, DR = driver(saved or nil)
		eq(DR.Opt("takeNextRider"), true) eq(DR.TakesNext(), true)
		eq(DR.opts().takeNextRider, nil, "only the player writes it")
		eq(w:logout(c).Wuber.drive.opts.takeNextRider, nil, "nor at logout")
		T.clean(w)
	end
end)

test("next rider default: a saved choice stays, off and on, also after another login", function()
	for _, v in ipairs({ false, true }) do
		local w, c, DR = driver({ takeNextRider = v })
		eq(DR.Opt("takeNextRider"), v) eq(DR.TakesNext(), v)
		c = w:reload(c)
		eq(c.W.Drive.TakesNext(), v, "after a /reload")
		T.clean(w)
	end
end)

test("next rider default: \"One at a time\" chosen and this one never touched: off; both chosen: on, as before", function()
	local w, _, DR = driver({ oneAtATime = true })
	eq(DR.TakesNext(), false, "one at a time is what she asked for")
	DR.SetOpen(true)
	w:advance(1)
	DR.Do("ADD", DAN)
	w:advance(1)
	DR.SetOpt("oneAtATime", false)
	eq(DR.TakesNext(), true, "not any more")
	T.clean(w)
	local w2, _, DR2 = driver({ oneAtATime = true, takeNextRider = true })
	eq(DR2.TakesNext(), true)
	T.clean(w2)
end)

test("next rider default: \"One at a time\" switched on in the middle of a shift: the crew hears that the next rider waits", function()
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true }, { name = BOB, role = "helper", app = false } },
			captain = me == ANA and "" or ANA, wizard = true } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(ANA, BEA) })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(BEA, ANA) })
	w:addBot(BOB, { spot = SPOT, class = "MAGE" })
	w:group({ ANA, BEA, BOB })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(3)
	eq(bea.W.Drive.TakesNext(), true, "the crew hears the default as on")
	ana.W.Drive.SetOpt("oneAtATime", true)
	w:advance(2)
	eq(bea.W.Drive.TakesNext(), false)
	ana.W.Drive.SetOpt("oneAtATime", false)
	w:advance(2)
	eq(bea.W.Drive.TakesNext(), true)
	T.clean(w)
end)

test("next rider default: a driver alone, without clickers: still not listed as open to riders", function()
	local w, c, DR = driver(nil, false)
	c.crewRule = true -- (the fake game leaves the rule of two clickers off unless asked)
	eq(DR.Opt("takeNextRider"), true)
	DR.SetOpen(true)
	w:advance(3)
	local b = DR.NetBeacon()
	ok(b == nil or b.state ~= "open", "no clickers, no open driver")
	T.clean(w)
end)

test("next rider default: raid summons take no notice of it", function()
	local w, _, DR = driver()
	DR.char().mode = "raid"
	eq(DR.Mode(), "raid")
	eq(DR.Crewed(), false) eq(DR.CasterBusy(key(ANA)), false)
	T.clean(w)
end)
