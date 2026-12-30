-- 2.9.25: two things a driver's own set-up got wrong.
--  1. A place name of the driver's own with the real place under "Also called": every ride booked through Wuber was refused.
--  2. The EU's RP-PvP servers were not built in, and one server had a type its players do not agree on.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local BEA, MIA, PIA, DAN = "Bea Jones", "Mia Stone", "Pia Rose", "Dan Miller"

-- Bea drives in Orgrimmar with two clickers; dest, words: her place name and its "Also called" words
local function drive(dest, words)
	local w = T.newWorld()
	local function crew(me)
		local out = {}
		for _, n in ipairs({ BEA, MIA, PIA }) do
			if n ~= me then out[#out + 1] = { name = n, role = n == BEA and "lock" or "helper", app = true } end
		end
		return { Wuber = { chars = { [key(me)] = { crew = out, captain = me == BEA and "" or BEA, wizard = true,
			dest = me == BEA and dest or nil, destWords = me == BEA and words or nil } } } }
	end
	local bea = w:addClient(BEA, { spot = "Orgrimmar", class = "WARLOCK", saved = crew(BEA) })
	for _, n in ipairs({ MIA, PIA }) do w:addClient(n, { spot = "Orgrimmar", class = "PRIEST", saved = crew(n) }) end
	w:group({ BEA, MIA, PIA })
	T.settle(w)
	ok(bea.W.Drive.SetOpen(true), "setup: open")
	w:advance(3)
	return w, bea
end
local function rowState(bea)
	local c = bea.W.Drive.customers[key(DAN)]
	return c and c.state
end

for _, case in ipairs({
	{ "OG FP, Orgrimmar", "Orgrimmar, OG" },
	{ "OG FP", "Orgrimmar, OG" },
	{ "OG FP", "OG, Orgrimmar" },
	{ "OG FP, Orgrimmar" },
	{ "OG FP" },
	{ "Orgrimmar" },
	{},
}) do
	local name = tostring(case[1]) .. " / " .. tostring(case[2])
	test("own names 2925: a ride booked through Wuber is taken: " .. name, function()
		local w, bea = drive(case[1], case[2])
		local dan = T.rider(w, DAN, { spot = "Undercity" })
		T.settle(w)
		dan.W.RequestRide(key(BEA))
		w:advance(5)
		eq(rowState(bea), "joined", "in the group")
		ok(dan.W.ride and dan.W.ride.state ~= "declined", "not refused")
		T.clean(w)
	end)
end

for _, say in ipairs({ "summ to orgrimmar pls", "summ to og pls", "summ to og fp pls", "summ to org pls" }) do
	test("own names 2925: a whisper with any of the names is taken: " .. say, function()
		local w, bea = drive("OG FP", "Orgrimmar, OG")
		w:addBot(DAN, { spot = "Undercity", class = "ROGUE" })
		w:botWhisper(DAN, bea, say)
		w:advance(5)
		eq(rowState(bea), "joined", "invited, and in the group")
		T.clean(w)
	end)
end

test("own names 2925: another place is still another place", function()
	local w, bea = drive("OG FP", "Orgrimmar, OG")
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE" })
	w:botWhisper(DAN, bea, "summ to undercity pls")
	w:advance(5)
	ok(rowState(bea) ~= "invited" and rowState(bea) ~= "joined", "not invited")
	local asked = bea.W.Drive.AskedPlaces("summon to undercity")
	eq(asked[1].name, "Undercity")
	T.clean(w)
end)

test("own names 2925: away from the place in 'Also called', a request for it is not taken for where the driver stands now", function()
	local w, bea = drive("My spot", "Undercity")
	eq(bea.W.Drive.AskedPlaces("summon to undercity")[1].name, "Undercity", "the real place, not the typed name")
	eq(bea.W.Drive.AskedPlaces("summon to my spot")[1].name, "Undercity")
	eq(bea.W.Drive.AskedFor("summon to undercity"), "elsewhere", "she stands in Orgrimmar")
	T.clean(w)
end)

-- a client on server `id` whose game names no realm; saved: its saved settings
local function on(id, saved)
	local w = T.newWorld({ seed = 1, realm = "" })
	local add = w.addClient
	function w.addClient(self, name, o)
		o.prepare = function(env)
			local real = env.UnitGUID
			env.UnitGUID = function(u) if u == "player" then return "Player-" .. id .. "-0A1B2C3D" end return real(u) end
		end
		return add(self, name, o)
	end
	local c = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "", class = "WARRIOR", saved = saved })
	T.settle(w)
	return w, c
end

test("own names 2925: the EU's RP-PvP servers are built in; servers whose players do not agree are not", function()
	for _, id in ipairs({ 6943, 6951 }) do
		local w, c = on(id)
		eq(c.W.RulesetSure(), "EU-RPPvP", "server " .. id)
		T.clean(w)
	end
	local w, c = on(6936)
	for _, id in ipairs({ 6936, 6944, 6952 }) do eq(c.W.SERVER_TYPES[id], nil, "server " .. id) end
	eq(c.W.RulesetKnown(), nil)
	T.clean(w)
end)

test("own names 2925: the type 2.9.24 saved for a server in doubt is forgotten; the player's own pick stays", function()
	local function saved(chosen)
		return { Wuber = { serverRuleset = { [6936] = "US-RPPvP" }, serverRulesetChosen = chosen and { [6936] = true } or {},
			chars = { [key(T.TESTCHAR)] = { ruleset = "US-RPPvP", rulesetServer = 6936, rulesetChosen = chosen } } } }
	end
	local w, c = on(6936, saved(nil))
	eq(c.W.RulesetKnown(), nil, "not remembered")
	eq(c.W.RulesetSure(), nil, "so nobody is left out by it")
	ok(c.W.SetRuleset("US-RP"), "picked")
	eq(c.W.RulesetSure(), "US-RP")
	T.clean(w)
	w, c = on(6936, saved(true))
	eq(c.W.RulesetSure(), "US-RPPvP", "their own pick")
	T.clean(w)
end)

test("own names 2925: a zone no list knows by its name here is served as it is, with other words under 'Also called'", function()
	local spot = { mapID = 1413, x = 0.300, y = 0.600, zone = "Brachland", sub = "" }
	for _, o in ipairs({ { "Brachland", "barrens, the barrens" }, { "Orgrimmar", "org, og, orgrimmar", "Orgrimmar" } }) do
		local w = T.newWorld()
		w:setLocale("deDE")
		local bea = w:addClient(BEA, { spot = o[3] or spot, class = "WARLOCK", locale = "deDE", saved = { Wuber = { chars = { [key(BEA)] = {
			crew = { { name = "Mia Stone", role = "helper", app = true }, { name = "Pia Rose", role = "helper", app = true } }, captain = "", wizard = true, dest = o[1], destWords = o[2] } } } } })
		for _, n in ipairs({ "Mia Stone", "Pia Rose" }) do
			w:addClient(n, { spot = o[3] or spot, class = "PRIEST", locale = "deDE", saved = { Wuber = { chars = { [key(n)] = { crew = { { name = BEA, role = "lock", app = true } },
				captain = BEA, wizard = true } } } } })
		end
		w:group({ BEA, "Mia Stone", "Pia Rose" })
		T.settle(w)
		ok(bea.W.Drive.SetOpen(true), "open")
		w:advance(3)
		if o[3] then
			for _, n in ipairs({ BEA, "Mia Stone", "Pia Rose" }) do w:move(n, spot) end
			w:advance(30)
		end
		local dan = T.rider(w, DAN, { spot = "Undercity" })
		T.settle(w)
		dan.W.RequestRide(key(BEA))
		w:advance(5)
		eq(rowState(bea), "joined", "booked at " .. o[1])
		T.clean(w)
	end
end)
