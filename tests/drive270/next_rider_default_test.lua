-- A driver goes on with the next rider while one is on the way, books ahead and says so to riders: always, there is no choice about it
-- (3.0.0). What an older Wuber saved no longer counts: "Take the next rider while one is on the way" off, and "One at a time" as the
-- group size, which is Auto now. Nothing is said about it. A crew follows a driver with an older Wuber as ever
-- (next_rider_switch_test.lua). Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, BOB, CAM, DAN, EVE = "Ana Smith", "Bea Jones", "Bob Helper", "Cam Helper", "Dan Miller", "Eve Moss"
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

local SAVED = {
	{ "a new driver" },
	{ "never touched", { autoInvite = true, maxGroup = 5 } },
	{ "switched off", { takeNextRider = false } },
	{ "switched on", { takeNextRider = true } },
	{ "one at a time", { oneAtATime = true } },
	{ "one at a time and switched off", { oneAtATime = true, takeNextRider = false } },
}

test("next rider default: whatever an older Wuber saved, the next rider is invited, and riders see an open driver with one ahead", function()
	for _, s in ipairs(SAVED) do
		local w, c, DR = driver(s[2])
		for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = "Orgrimmar", class = "ROGUE", acceptsInvites = true }) end
		DR.SetOpen(true)
		w:advance(3)
		eq(DR.TakesNext(), true, s[1]) eq(DR.TakeNextWire(), "1", s[1])
		w:botWhisper(DAN, c, "summon to " .. SPOT .. " pls")
		w:advance(5)
		eq(DR.customers[key(DAN)].state, "joined", s[1])
		local b = DR.NetBeacon()
		eq(b.state, "open", s[1]) eq(b.ahead, 1, s[1])
		w:botWhisper(EVE, c, "summon to " .. SPOT .. " pls")
		w:advance(5)
		eq(DR.customers[key(EVE)].state, "joined", s[1] .. ": the second one too")
		T.clean(w)
	end
end)

test("next rider default: nothing about it is written; what an older Wuber saved stays unread, for the way back to it", function()
	for _, s in ipairs(SAVED) do
		local w, c = driver(s[2])
		c = w:reload(c)
		eq(c.W.Drive.TakesNext(), true, s[1] .. ": after a /reload")
		local o, was = w:logout(c).Wuber.drive.opts, s[2] or {}
		eq(o.takeNextRider, was.takeNextRider, s[1])
		eq(o.oneAtATime, was.oneAtATime and false, s[1] .. ": One at a time has become Auto, once")
		T.clean(w)
	end
end)

test("next rider default: \"One at a time\" is Auto from now on, and nothing is said about it; every other size stays", function()
	local function said(opts)
		local w, c, DR = driver(opts)
		w:advance(20)
		local out, size, auto = {}, DR.opts().maxGroup, DR.MaxGroup()
		for i, l in ipairs(c.chatLines) do out[i] = tostring(l) end
		DR.SetOpt("maxGroup", 7) -- (chosen afterwards: it stays, the old choice does not come back)
		c = w:reload(c)
		eq(c.W.Drive.opts().maxGroup, 7)
		T.clean(w)
		return size, auto, #out
	end
	local size, auto, lines = said({ maxGroup = 0 })
	eq(size, 0) eq(auto, 10, "three of the crew: ten people")
	for _, m in ipairs({ 0, 5, 8, 40 }) do
		local s, a, l = said({ oneAtATime = true, maxGroup = m })
		eq(s, 0, "one at a time beside " .. m) eq(a, auto) eq(l, lines, "nothing is said")
		eq((said({ oneAtATime = false, maxGroup = m })), m, "a size stays")
	end
end)

test("next rider default: neither can be set, by a window or a command: nothing is saved and nothing goes to the crew", function()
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
	local DR = ana.W.Drive
	DR.SetOpen(true)
	w:advance(3)
	eq(bea.W.Drive.TakesNext(), true, "the crew hears it")
	local sent = #w.addonLog
	eq(DR.SetOpt("oneAtATime", true), nil) eq(DR.SetOpt("takeNextRider", false), nil)
	for i = sent + 1, #w.addonLog do ok(not w.addonLog[i].text:find("^CFG~"), w.addonLog[i].text) end
	eq(DR.COMMAND_TOGGLES.oneatatime, nil)
	local n = #ana.chatLines
	ana:slash("/wuber drive help")
	for i = n + 1, #ana.chatLines do ok(not tostring(ana.chatLines[i]):find("oneatatime", 1, true), tostring(ana.chatLines[i])) end
	ana:slash("/wuber drive oneatatime on")
	w:advance(2)
	eq(DR.opts().oneAtATime, nil) eq(DR.opts().takeNextRider, nil)
	eq(DR.TakesNext(), true) eq(bea.W.Drive.TakesNext(), true)
	T.clean(w)
end)

test("next rider default: a driver alone, without clickers: still not listed as open to riders", function()
	local w, c, DR = driver(nil, false)
	c.crewRule = true -- (the fake game leaves the rule of two clickers off unless asked)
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

test("next rider default: the settings taken over from Ritual Rides: \"One at a time\" is Auto there too", function()
	for _, one in ipairs({ true, false }) do
		local w, c, DR = driver(nil, false)
		DR.db.imported, DR.char().rrChar = nil, false
		c.env.RitualRidesDB = { oneAtATime = one, maxGroup = 8, inviteCap = 5 }
		ok(DR.ImportRR())
		local o = DR.opts()
		eq(o.inviteCap, 5, "taken over")
		eq(o.maxGroup, one and 0 or 8) eq(o.oneAtATime, nil, "not taken over")
		T.clean(w)
	end
end)
