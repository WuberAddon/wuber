-- Tests of 2.6.3 step 17a: every helper's portal click is credited (Wuber/Drive/Cast.lua).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, members, captain)
	local crew = {}
	for _, m in ipairs(members) do
		if m.name ~= me then
			crew[#crew + 1] = { name = m.name, role = m.role or "lock", app = m.app ~= false }
		end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- Two Warlocks (Ana captain, Bea crew) plus optional crew helpers, Wuber guests, and bots without Wuber.
local function setup(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	local members = {
		{ name = ANA, role = "lock", app = true },
		{ name = BEA, role = "lock", app = true },
	}
	for _, m in ipairs(opts.crewHelpers or {}) do
		members[#members + 1] = { name = m.name, role = "helper", app = m.app ~= false }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = crewSaved(ANA, members, ANA) } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = crewSaved(BEA, members, ANA) } })
	local all = { ANA, BEA }
	local extras = {}
	for _, m in ipairs(opts.crewHelpers or {}) do
		local c = w:addClient(m.name, {
			spot = SPOT,
			class = m.class or "MAGE",
			saved = { Wuber = crewSaved(m.name, members, ANA) },
		})
		if m.driveOff then c.W.Drive.on = false end
		extras[m.name] = c
		all[#all + 1] = m.name
	end
	for _, g in ipairs(opts.guests or {}) do
		local c = w:addClient(g.name, { spot = SPOT, class = g.class or "MAGE" })
		extras[g.name] = c
		all[#all + 1] = g.name
	end
	for _, b in ipairs(opts.bots or {}) do
		w:addBot(b.name, { spot = b.spot or SPOT, class = b.class or "MAGE" })
		all[#all + 1] = b.name
	end
	w:group(all)
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(3)
	return w, ana, bea, extras
end

local function rowsOf(c)
	local rows = c.W.Drive.Cut()
	local out = {}
	for _, r in ipairs(rows) do out[r.name] = r end
	return out
end

local function startRitual(w, ana, riderName)
	local dr = ana.W.Drive
	dr.Do("ADD", riderName)
	w:advance(1)
	w:player(ANA).target = w:player(riderName)
	w:cast(ana, w.ritualName)
	w:advance(1)
	eq(dr.customers[key(riderName)].state, "summoning", "rider is summoning")
	ok(dr.cast and dr.cast.channel, "Ana is channeling")
end

test("drive.clicker_credit: two helpers without Wuber click 0.3 s apart, shard proof completes: 1 cast and 1 click each", function()
	local w, ana, bea = setup({
		bots = {
			{ name = "Dan Miller", spot = "Orgrimmar" },
			{ name = "Bob Helper", spot = SPOT },
			{ name = "Cam Helper", spot = SPOT },
		},
	})
	startRitual(w, ana, "Dan Miller")
	-- advance past 1 s into channel so CastWatch captures shardsMid (still 10)
	w:advance(1.2)
	local bob, cam = w:player("Bob Helper"), w:player("Cam Helper")
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_START", "Help-Bob", 698)
	w:advance(0.3)
	w:unitEvent(cam, "UNIT_SPELLCAST_CHANNEL_START", "Help-Cam", 698)
	-- summon completes immediately when the second helper clicks: shard goes and channel stops
	w:player(ANA).shards = w:player(ANA).shards - 1
	w:cancelRitual(ANA)
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Bob", 698)
	w:unitEvent(cam, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Cam", 698)
	w:advance(2)
	for _, c in ipairs({ ana, bea }) do
		local rows = rowsOf(c)
		eq(rows[ANA] and rows[ANA].casts, 1, c.player.name .. ": Ana 1 cast")
		eq(rows["Bob Helper"] and rows["Bob Helper"].clicks, 1, c.player.name .. ": Bob 1 click")
		eq(rows["Cam Helper"] and rows["Cam Helper"].clicks, 1, c.player.name .. ": Cam 1 click")
	end
	T.clean(w)
end)

test("drive.clicker_credit: a non-crew group member who runs Wuber (said HI) clicks and holds 3 s: 1 click", function()
	local w, ana, bea, extras = setup({
		guests = { { name = "Gus Guest" } },
		bots = { { name = "Dan Miller", spot = "Orgrimmar" } },
	})
	local gus = extras["Gus Guest"]
	gus.W.Drive.on = true
	gus.W.Drive.Hello()
	w:advance(1)
	ok(ana.W.Drive.apps and ana.W.Drive.apps[key("Gus Guest")], "Gus said HI and is in DR.apps")
	ok(not ana.W.Drive.TrustKey(key("Gus Guest")), "Gus is not trusted crew")
	startRitual(w, ana, "Dan Miller")
	w:unitEvent(gus.player, "UNIT_SPELLCAST_CHANNEL_START", "Help-Gus", 698)
	w:advance(3)
	w:unitEvent(gus.player, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Gus", 698)
	w:advance(1)
	for _, c in ipairs({ ana, bea }) do
		local rows = rowsOf(c)
		eq(rows["Gus Guest"] and rows["Gus Guest"].clicks, 1, c.player.name .. ": Gus 1 click")
	end
	T.clean(w)
end)

test("drive.clicker_credit: a trusted crew clicker whose window sends nothing clicks: 1 click", function()
	local w, ana, bea, extras = setup({
		crewHelpers = { { name = CAL, driveOff = true } },
		bots = { { name = "Dan Miller", spot = "Orgrimmar" } },
	})
	local cal = extras[CAL]
	ok(ana.W.Drive.TrustKey(key(CAL)), "Cal is trusted crew")
	startRitual(w, ana, "Dan Miller")
	w:advance(1.2)
	w:unitEvent(cal.player, "UNIT_SPELLCAST_CHANNEL_START", "Help-Cal", 698)
	w:advance(0.4)
	w:player(ANA).shards = w:player(ANA).shards - 1
	w:cancelRitual(ANA)
	w:unitEvent(cal.player, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Cal", 698)
	w:advance(2)
	for _, c in ipairs({ ana, bea }) do
		local rows = rowsOf(c)
		eq(rows[ANA] and rows[ANA].casts, 1, c.player.name .. ": Ana 1 cast")
		eq(rows[CAL] and rows[CAL].clicks, 1, c.player.name .. ": Cal 1 click")
	end
	T.clean(w)
end)

test("drive.clicker_credit: a crew clicker whose window ALSO sends HELP counts once (HELP before hold, and HELP after hold)", function()
	local w, ana, bea, extras = setup({
		crewHelpers = { { name = CAL } },
		bots = {
			{ name = "Dan Miller", spot = "Orgrimmar" },
			{ name = "Eva Rider", spot = "Orgrimmar" },
		},
	})
	local cal = extras[CAL]
	-- Case 1: Cal's window sends HELP before Ana's 2 s hold is told
	startRitual(w, ana, "Dan Miller")
	cal:fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Help-Cal-1", 698)
	w:unitEvent(cal.player, "UNIT_SPELLCAST_CHANNEL_START", "Help-Cal-1", 698)
	w:advance(2.5)
	w:cancelRitual(ANA)
	w:unitEvent(cal.player, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Cal-1", 698)
	w:advance(2)
	for _, c in ipairs({ ana, bea, cal }) do
		local rows = rowsOf(c)
		eq(rows[CAL] and rows[CAL].clicks, 1, c.player.name .. ": Cal 1 click (HELP before hold)")
	end
	-- Case 2: Ana's 2 s hold is told first, then Cal's window sends HELP
	startRitual(w, ana, "Eva Rider")
	w:unitEvent(cal.player, "UNIT_SPELLCAST_CHANNEL_START", "Help-Cal-2", 698)
	w:advance(2.5)
	w:unitEvent(cal.player, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Cal-2", 698)
	w:advance(0.5)
	cal.W.Drive.Do("HELP", "Eva Rider")
	w:cancelRitual(ANA)
	w:advance(2)
	for _, c in ipairs({ ana, bea, cal }) do
		local rows = rowsOf(c)
		eq(rows[CAL] and rows[CAL].clicks, 2, c.player.name .. ": Cal 2 clicks total (1 per summon, HELP after hold)")
	end
	T.clean(w)
end)

test("drive.clicker_credit: a failed summon (dropped at once, no shard gone) credits no click", function()
	local w, ana, bea = setup({
		bots = {
			{ name = "Dan Miller", spot = "Orgrimmar" },
			{ name = "Bob Helper", spot = SPOT },
			{ name = "Cam Helper", spot = SPOT },
		},
	})
	startRitual(w, ana, "Dan Miller")
	local bob, cam = w:player("Bob Helper"), w:player("Cam Helper")
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_START", "Help-Bob", 698)
	w:advance(0.3)
	w:unitEvent(cam, "UNIT_SPELLCAST_CHANNEL_START", "Help-Cam", 698)
	-- dropped immediately: no shard gone, channel under 2 s
	w:cancelRitual(ANA)
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Bob", 698)
	w:unitEvent(cam, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Cam", 698)
	w:advance(2)
	for _, c in ipairs({ ana, bea }) do
		local rows = rowsOf(c)
		eq(rows[ANA] and rows[ANA].casts or 0, 0, c.player.name .. ": no cast")
		eq(rows["Bob Helper"] and rows["Bob Helper"].clicks or 0, 0, c.player.name .. ": no click for Bob")
		eq(rows["Cam Helper"] and rows["Cam Helper"].clicks or 0, 0, c.player.name .. ": no click for Cam")
	end
	T.clean(w)
end)

test("drive.clicker_credit: mid-summon 2 s floor still holds: under 2 s not told early, at 2 s told mid-summon", function()
	local w, ana, bea = setup({
		bots = {
			{ name = "Dan Miller", spot = "Orgrimmar" },
			{ name = "Bob Helper", spot = SPOT },
		},
	})
	startRitual(w, ana, "Dan Miller")
	local bob = w:player("Bob Helper")
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_START", "Help-Bob", 698)
	w:advance(1.0)
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Bob", 698)
	w:advance(0.5)
	eq(rowsOf(ana)["Bob Helper"], nil, "under 2 s is not told mid-summon")
	-- second click held 2.5 s is told mid-summon
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_START", "Help-Bob-2", 698)
	w:advance(2.5)
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Bob-2", 698)
	w:advance(1)
	for _, c in ipairs({ ana, bea }) do
		eq(rowsOf(c)["Bob Helper"] and rowsOf(c)["Bob Helper"].clicks, 1, c.player.name .. ": Bob told at 2 s mid-summon")
	end
	T.clean(w)
end)

test("drive.clicker_credit: a party member channeling another spell with a visible spell id gets no click", function()
	local w, ana, bea = setup({
		bots = {
			{ name = "Dan Miller", spot = "Orgrimmar" },
			{ name = "Bob Helper", spot = SPOT },
			{ name = "Cam Helper", spot = SPOT },
		},
	})
	startRitual(w, ana, "Dan Miller")
	w:advance(1.2)
	local bob, cam = w:player("Bob Helper"), w:player("Cam Helper")
	-- Bob channels Mind Flay (15407), Cam clicks the portal (698)
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_START", "Flay-Bob", 15407)
	w:unitEvent(cam, "UNIT_SPELLCAST_CHANNEL_START", "Help-Cam", 698)
	w:advance(0.3)
	w:player(ANA).shards = w:player(ANA).shards - 1
	w:cancelRitual(ANA)
	w:unitEvent(bob, "UNIT_SPELLCAST_CHANNEL_STOP", "Flay-Bob", 15407)
	w:unitEvent(cam, "UNIT_SPELLCAST_CHANNEL_STOP", "Help-Cam", 698)
	w:advance(2)
	for _, c in ipairs({ ana, bea }) do
		local rows = rowsOf(c)
		eq(rows["Bob Helper"] and rows["Bob Helper"].clicks or 0, 0, c.player.name .. ": Mind Flay is no click")
		eq(rows["Cam Helper"] and rows["Cam Helper"].clicks, 1, c.player.name .. ": Cam portal click counts")
	end
	T.clean(w)
end)
