-- "Take the next rider while one is on the way" for two Warlocks in one crew: always, and the driver's word alone decides for the
-- whole crew (CFG field 15): a driver with a Wuber older than 3.0.0 has a switch for it, and off is still obeyed: one summon after the
-- other. The two-Warlock behaviour itself is in second_warlock_test.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"
local BOB, CAM = "Bob Helper", "Cam Helper"
local DAN, EVE, FAY = "Dan Miller", "Eve Moss", "Fay Reed"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local Old = dofile(T.dir .. "/lib/old_ways.lua")

-- Ana drives; opts: class (Ana's, default WARLOCK), locks (the crew Warlocks besides her, default Bea), caster,
-- summoners (the captain's saved choices), helpers, riders, on (the switch of her older Wuber; nil: she has version 3)
local function setup(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	w.helperEvents = false -- (recorded in the game: a click on a portal sends no spell event to anybody)
	local class, locks = opts.class or "WARLOCK", opts.locks or { BEA }
	local helpers, riders = opts.helpers or { BOB, CAM }, opts.riders or { DAN, EVE, FAY }
	local function saved(me)
		local crew = {}
		if me ~= ANA then crew[1] = { name = ANA, role = class == "WARLOCK" and "lock" or "helper", app = true } end
		for _, n in ipairs(locks) do if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end end
		for _, n in ipairs(helpers) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		local mine = me == ANA
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = mine and "" or ANA, wizard = true,
			runner = mine and class ~= "WARLOCK" or nil, caster = mine and opts.caster or nil, summoners = mine and opts.summoners or nil } } } }
	end
	local all = { ANA }
	local ana = w:addClient(ANA, { spot = SPOT, class = class, shards = 10, saved = saved(ANA) })
	local others = {}
	for i, n in ipairs(locks) do
		others[i] = w:addClient(n, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(n) })
		all[#all + 1] = n
	end
	for _, n in ipairs(helpers) do w:addBot(n, { spot = SPOT, class = "MAGE" }) all[#all + 1] = n end
	for _, n in ipairs(riders) do w:addBot(n, { spot = FAR, class = "ROGUE" }) all[#all + 1] = n end
	w:group(all)
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	if opts.on ~= nil then Old.switch(ana, opts.on) end
	w:advance(3)
	for _, n in ipairs(riders) do ana.W.Drive.Do("ADD", n) w:advance(0.5) end
	w:advance(1)
	return w, ana, others[1], others[2]
end

local function title(c) return c.W.Drive.Plan().title end
local function state(c, name) local x = c.W.Drive.customers[key(name)] return x and x.state or nil end
local function caster(c, name) local x = c.W.Drive.customers[key(name)] return x and x.caster or nil end
local function press(c)
	c.W.Drive.Button.Refresh()
	return c:clickOn(c.env.WuberDriveButton)
end

-- The clickers complete this caster's portal (the fake's click goes to any portal up: the others are put aside).
local function complete(w, who)
	local others = {}
	for k, r in pairs(w.rituals) do if k ~= who then others[k] = r end end
	for k in pairs(others) do w.rituals[k] = nil end
	ok(w:clickPortal(BOB), "a clicker clicks")
	w:clickPortal(CAM)
	for k, r in pairs(others) do w.rituals[k] = r end
	w:player(who).client:fire("BAG_UPDATE_DELAYED")
end

-- The last CFG this character sent on the crew's prefix, and its fields.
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

-- Seconds until this window's button offers `want` with a click (5 at most), and whether the hold line was seen on the way.
local function untilTitle(w, c, want)
	local t, held = 0, false
	while (title(c) ~= want or c.W.Drive.Plan().type == nil) and t < 5 do
		held = held or tostring(c.W.Drive.Plan().sub):find("a moment", 1, true) ~= nil
		w:advance(0.05)
		t = t + 0.05
	end
	return t, held or tostring(c.W.Drive.Plan().sub):find("a moment", 1, true) ~= nil
end

for _, mode in ipairs({ "me (the default)", "whoever clicks" }) do
	test("next rider switch: off: the second Warlock clicks the portal, as in 2.7.4; main caster: " .. mode, function()
		local w, ana, bea = setup({ caster = mode == "whoever clicks" and "-" or nil, on = false })
		eq(ana.W.Drive.TakesNext(), false) eq(bea.W.Drive.TakesNext(), false)
		w:advance(1)
		eq(bea.W.Drive.TakesNext(), false, "the captain's word, though her own Wuber is version 3")
		press(ana)
		w:advance(2)
		eq(title(ana), "Summoning Dan") eq(title(bea), "CLICK THE PORTAL")
		w:advance(3)
		complete(w, ANA)
		eq(title(bea), "CLICK THE PORTAL")
		local t, held = untilTitle(w, ana, "Summon Eve")
		ok(t <= 0.1, "(3.0.0) the shard proves her summon at once: " .. t)
		eq(held, false, "no wait for another Warlock")
		eq(w.casts, 1)
		T.clean(w)
	end)
end

test("next rider switch: off: a crew Warlock's own cast: nobody is offered the next rider while it runs; she goes on at once", function()
	local w, ana, bea = setup({ caster = BEA, on = false })
	eq(title(bea), "Summon Dan")
	press(bea)
	w:advance(5)
	eq(title(ana), "CLICK THE PORTAL")
	complete(w, BEA)
	local t, held = untilTitle(w, bea, "Summon Eve")
	ok(t <= 0.1, "(3.0.0) the shard proves her summon at once: " .. t)
	eq(held, false)
	T.clean(w)
end)

test("next rider switch: off: the crew settings on the wire are the 2.7.4 ones, byte for byte; on: one more field", function()
	local w, ana = setup({ on = false })
	ana.W.Drive.SendConfig()
	w:advance(2)
	local before, f = olderCfg(w, ANA)
	ok(#f <= 13, "nothing after raidclick: " .. before)
	Old.switch(ana, true)
	w:advance(2)
	local on, g = olderCfg(w, ANA)
	eq(#g, 17) eq(g[17], "1") eq(on:sub(1, #before), before, "the fields before it are as they were")
	Old.switch(ana, false)
	w:advance(2)
	eq((olderCfg(w, ANA)), before, "off again: as before")
	T.clean(w)
end)

test("next rider switch: only the driver has it on: the crew Warlock takes the next rider and finishes her own cast at once", function()
	local w, ana, bea = setup({ on = true })
	eq(bea.W.Drive.TakesNext(), true, "she heard the driver's switch")
	press(ana)
	w:advance(2)
	eq(title(bea), "Summon Eve")
	press(bea)
	w:advance(4)
	eq(caster(ana, EVE), key(BEA))
	complete(w, BEA)
	eq(bea.W.Drive.cast, nil, "her summon is proven at once")
	local t = untilTitle(w, bea, "Summon Fay")
	ok(t <= 0.8, "and she goes on: " .. t)
	eq(title(ana), "Summoning Dan")
	T.clean(w)
end)

test("next rider switch: turned on in the middle of a summon: the second Warlock is offered the next rider", function()
	local w, ana, bea = setup({ on = false })
	press(ana)
	w:advance(3)
	eq(title(bea), "CLICK THE PORTAL")
	Old.switch(ana, true)
	w:advance(1)
	eq(title(bea), "Summon Eve") eq(title(ana), "Summoning Dan", "Ana's own summon goes on")
	press(bea)
	w:advance(2)
	eq(w.casts, 2) eq(caster(ana, EVE), key(BEA))
	T.clean(w)
end)

test("next rider switch: turned off in the middle: before her press she clicks the portal again; after it both summons finish", function()
	local w, ana, bea = setup({ on = true })
	press(ana)
	w:advance(2)
	eq(title(bea), "Summon Eve")
	Old.switch(ana, false)
	w:advance(1)
	eq(title(bea), "CLICK THE PORTAL")
	Old.switch(ana, true)
	w:advance(1)
	press(bea)
	w:advance(3)
	eq(state(ana, EVE), "summoning")
	Old.switch(ana, false)
	w:advance(1)
	eq(title(ana), "Summoning Dan") eq(title(bea), "Summoning Eve")
	complete(w, ANA) complete(w, BEA)
	w:advance(3)
	for _, n in ipairs({ DAN, EVE }) do
		for _, c in ipairs({ ana, bea }) do
			local s = state(c, n)
			ok(s == "waiting" or s == "arrived", n .. " got the summon: " .. tostring(s))
		end
		eq(ana.W.Drive.customers[key(n)].tries, 1, n .. ": one cast")
	end
	eq(title(ana), "Summon Fay", "the driver goes on")
	T.clean(w)
end)

test("next rider switch: turned off between the end of the channel and the bag event: the shard proves the summon all the same", function()
	local w, ana = setup({ on = true })
	press(ana)
	w:advance(4)
	local env = ana.env
	local count = env.C_Item.GetItemCount
	env.C_Item.GetItemCount = function() return 10 end -- (the bag still shows the shard)
	w:clickPortal(BOB) w:clickPortal(CAM)
	eq(title(ana), "Summoning Dan")
	Old.switch(ana, false)
	env.C_Item.GetItemCount = count
	ana:fire("BAG_UPDATE_DELAYED")
	eq(title(ana), "Summon Eve")
	T.clean(w)
end)

test("next rider switch: a crew member with an older Wuber clicks the portal as ever; never two casts on one rider", function()
	local w, ana, bea = setup({})
	-- stub: 2.7.4 has neither function: the new field is not read and nothing lets her take the next rider (the fake
	-- game runs one version of Wuber for everybody)
	bea.W.Drive.TakeNextHeard = nil
	bea.W.Drive.TakesNext = function() return false end
	w:advance(1)
	press(ana)
	w:advance(3)
	eq(title(bea), "CLICK THE PORTAL")
	complete(w, ANA)
	press(bea)
	local t = untilTitle(w, ana, "Summon Eve")
	ok(t <= 0.8, "the driver goes on: " .. t)
	press(ana) press(bea)
	w:advance(2)
	eq(w.casts, 2) eq(caster(bea, EVE), key(ANA))
	T.clean(w)
end)

test("next rider switch: a driver with an older Wuber sends no such field: off in the crew, also after it was on", function()
	local w, ana, bea = setup({ on = true })
	eq(bea.W.Drive.TakesNext(), true)
	ana.W.Drive.TakeNextWire = nil
	ana.W.Drive.SendConfig()
	w:advance(2)
	eq(bea.W.Drive.TakesNext(), false)
	press(ana)
	w:advance(2)
	eq(title(bea), "CLICK THE PORTAL")
	T.clean(w)
end)

for _, on in ipairs({ true, false }) do
	test("next rider switch: the driver is a Mage with two crew Warlocks; switch " .. (on and "ON" or "OFF"), function()
		local CAL = "Cal Brown"
		local w, ana, bea, cal = setup({ class = "MAGE", locks = { BEA, CAL }, summoners = { BEA, CAL }, on = on })
		eq(ana.W.Drive.TakesNext(), on) eq(bea.W.Drive.TakesNext(), on) eq(cal.W.Drive.TakesNext(), on)
		eq(title(bea), "Summon Dan")
		press(bea)
		w:advance(2)
		eq(title(ana), "CLICK THE PORTAL", "the driver clicks")
		eq(title(cal), on and "Summon Eve" or "CLICK THE PORTAL")
		if on then
			press(cal)
			w:advance(2)
			eq(w.casts, 2) eq(caster(ana, EVE), key(CAL)) eq(caster(ana, DAN), key(BEA))
		end
		T.clean(w)
	end)
end

test("next rider switch: what was heard goes when she leaves the crew; a driver of her own always goes on", function()
	local w, ana, bea = setup({ on = true })
	local DR = bea.W.Drive
	eq(DR.TakesNext(), true)
	DR.LeaveCrew()
	eq(DR.TakesNext(), true)
	DR.char().captain = ANA -- (the same driver again: nothing is remembered from before)
	eq(DR.TakesNext(), false)
	DR.char().captain = ""
	eq(DR.TakesNext(), true)
	T.clean(w)
end)

test("next rider switch: the driver ends the crew, or she joins another driver: what was heard goes", function()
	local w, ana, bea = setup({ on = true })
	ana.W.Drive.RemoveCrew(BEA)
	w:advance(2)
	eq(bea.W.Drive.IsCaptain(), true) eq(bea.W.Drive.TakesNext(), true, "a driver of her own now")
	T.clean(w)
	local w2, _, bea2 = setup({ on = true })
	local DR = bea2.W.Drive
	DR.pendingOffers[key(CAM)] = { name = CAM }
	DR.AnswerOffer(CAM, true)
	eq(DR.CaptainKey(), key(CAM)) eq(DR.TakesNext(), false)
	DR.TakeNextHeard(key(ANA), "1")
	eq(DR.TakesNext(), false, "the old driver's word no longer counts")
	T.clean(w2)
end)

test("next rider switch: the crew settings fit one message with the longest values, and the switch arrives", function()
	local w, ana, bea = setup({})
	local DR = ana.W.Drive
	local long = ("Wwwwwww "):rep(4):sub(1, 32):gsub(" $", "w")
	ana.W.Char().price = 99999999
	ana.W.Char().dest = long
	DR.SetOpt("maxGroup", 40) DR.SetOpt("kickNow", true) DR.SetOpt("showPass", true)
	-- stub: these three give what a crew on call, a last ride and ten stations would: the longest values of each field,
	-- which the fake game could only reach with ten Warlocks in ten places
	DR.ClickersOfflineWire = function() return "3" end
	DR.LastRideWire = function() return "1" end
	local open = {}
	for i = 1, 8 do open[i] = long:sub(1, 30) .. i .. ":1" end
	DR.StationsWire = function() return table.concat(open, ",") .. ",Ratchet:0,Booty Bay:0" end
	DR.SendConfig()
	w:advance(2)
	local text, f = lastCfg(w, ANA)
	ok(#text <= 250, #text .. " bytes")
	eq(#f, 22, "(3.0.0) the clicks' times at the end are whole") eq(f[8], long) eq(f[9], "Ratchet:0,Booty Bay:0", "the closed stations stay") eq(f[10], "sell") eq(f[17], "1")
	eq(bea.W.Drive.TakesNext(), true)
	-- more closed stations than fit: the end is cut, as it always was: not heard is off
	for i = 1, 8 do open[i] = long:sub(1, 30) .. i .. ":0" end
	DR.SendConfig()
	w:advance(2)
	ok(#(lastCfg(w, ANA)) <= 250)
	eq(bea.W.Drive.TakesNext(), false)
	T.clean(w)
end)
