-- 2.9.9: the fixed list of the driver list (Net/Vig.lua, Mod.NOT_OFFERED): a character on it is left out of what a rider is
-- offered, from their first own D on, exactly as a driver whose D does not fit its version. Everybody else is listed as ever:
-- first of all another player of the same name whose D says another server. The shipped list is empty (2.9.10): every entry
-- here is made up by the test itself, and the names are invented.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 fixed list"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local V = dofile(T.dir .. "/lib/vig.lua")
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local ANA, BEA, ME = "Ana Smith", "Bea Jones", "Gold Rider"
local KEY = "ana smith"

local function entry(W, form)
	return (W.Mod("Core.Proof").Sha256("offer~" .. form):sub(1, 16):gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end

local order = 5200000
-- One D. o: side ("H"), server ("B6112"; "": names none), letter (field 29), realm (field 15), ver, chat, price, fields (how many)
local function hear(w, r, name, o)
	o = o or {}
	if not w:player(name) then V.online(w, name) end
	order = order + 1
	local f = {}
	for i = 1, 33 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "Svc", o.state or "open"
	f[8], f[9], f[10], f[11], f[13], f[14], f[16] = "1", "4", o.side or "H", o.ver or "2.9.8", "0", "1", "1"
	f[26], f[32] = tostring(order), o.server or "B6112"
	f[29], f[15] = o.letter or f[32]:match("^%u") or "", o.realm or ""
	w:inject(name, "D~1~" .. table.concat(f, "~", 1, o.fields or 33), o.chat or "CHANNEL", o.chat == "WHISPER" and r or nil)
	w:advance(0.5)
end

-- the entries of one character: in the realm type, on their own server, on one more server of that type
local function entries(W, where)
	local list = {}
	for _, world in ipairs({ "EU-PvP", "6112", "6113" }) do list[entry(W, "H~" .. world .. "~" .. KEY)] = where end
	return list
end
-- a rider on that server (nil: the game says none) of that realm type (nil: not known); where: what is known of the character
local function rider(server, ruleset, full, where)
	local w = T.newWorld()
	local r = full and T.rider(w, ME) or Swarm.addClient(w, ME, { light = true })
	T.settle(w)
	if ruleset then r.W.SetRuleset(ruleset) end
	r.W.ServerId = function() return server end
	r.W.Mod("Net.Vig").NOT_OFFERED = entries(r.W, where or "B6112")
	return w, r
end
local function listed(r, name)
	local key = r.W.Key(name)
	for _, d in ipairs(r.W.DriversSorted()) do if d.key == key then return r.W.drivers[key] ~= nil and not r.W.IsHidden(key) end end
	return false
end
local function many(w, r, name, o)
	local always = true
	for _ = 1, 4 do
		hear(w, r, name, o)
		always = always and listed(r, name)
		w:advance(35)
		always = always and listed(r, name)
	end
	return always
end

test("299 fixed list: the shipped list is empty: who was on one is listed again, and a D that does not fit its version is still left out", function()
	local w, r = rider(6113, "EU-PvP")
	local Vig = r.W.Mod("Net.Vig")
	hear(w, r, ANA)
	eq(listed(r, ANA), false, "setup: on a list, as this copy was before its update")
	local w2 = T.newWorld()
	local r2 = Swarm.addClient(w2, ME, { light = true }) -- (the list as it is shipped, nothing put into it)
	T.settle(w2)
	r2.W.SetRuleset("EU-PvP")
	r2.W.ServerId = function() return 6113 end
	eq(type(r2.W.Mod("Net.Vig").NOT_OFFERED), "table", "there is a list")
	eq(next(r2.W.Mod("Net.Vig").NOT_OFFERED), nil, "and nobody is on it")
	eq(many(w2, r2, ANA), true, "messages that fit: listed from the first one on")
	eq(many(w2, r2, BEA), true, "as everybody else")
	hear(w2, r2, ANA, { ver = "" })
	w2:advance(30)
	hear(w2, r2, ANA, { ver = "" })
	eq(listed(r2, ANA), false, "messages without a version: left out by the version rule, list or no list")
	eq(listed(r2, BEA), true, "nobody else is")
	-- (and in the first copy, once its list is empty too)
	Vig.NOT_OFFERED = {}
	hear(w, r, ANA)
	eq(listed(r, ANA), true, "listed again with the next message")
	T.clean(w)
	T.clean(w2)
end)

test("299 fixed list: left out from the first D on, for a rider on any server; others beside them are listed", function()
	for _, where in ipairs({ { 6112, "EU-PvP" }, { 6113, "EU-PvP" }, { 6113 }, {} }) do
		for _, chat in ipairs({ "CHANNEL", "WHISPER" }) do
			local w, r = rider(where[1], where[2])
			local W = r.W
			hear(w, r, BEA, { chat = chat })
			hear(w, r, "Ana Smiths", { chat = chat })
			hear(w, r, ANA, { chat = chat })
			eq(#r.W.DriversSorted(), 2, "from the first one on")
			for _ = 1, 4 do
				eq(listed(r, ANA), false, chat)
				ok(W.hiddenDrivers[KEY], "kept aside")
				ok(not W.RequestRide(KEY) and not W.ride, "and can't be asked for a ride")
				w:advance(30)
				hear(w, r, ANA, { chat = chat, state = "busy" })
			end
			eq(W.HiddenByMe(KEY), false, "not the player's own doing")
			eq(next(W.db.hidden or {}), nil, "nothing is saved")
			hear(w, r, BEA, { chat = chat })
			hear(w, r, "Ana Smiths", { chat = chat })
			eq(listed(r, BEA) and listed(r, "Ana Smiths"), true, "the others")
			T.clean(w)
		end
	end
end)

test("299 fixed list: left out of every place that offers a driver", function()
	local w, r = rider(6113, "EU-PvP", true)
	local W = r.W
	W.UI.Toggle(true)
	hear(w, r, BEA, { price = 9000 })
	W.UI.Show("home")
	local function offers()
		local found = {}
		local function has(name, list) for _, d in ipairs(list or {}) do if d.key == KEY then found[#found + 1] = name end end end
		has("sorted", W.DriversSorted())
		for _, o in ipairs({ "price", "ready", "best" }) do has(o, W.DriverList.Sorted(o)) end
		has("OpenFor", W.DriverList.OpenFor("Ratchet"))
		has("UI.Drivers", W.UI.Drivers())
		has("booking", W.Booking.Plan("Ratchet").drivers)
		if W.UI.Driver(KEY) then found[#found + 1] = "card" end
		for _, d in ipairs(r.env.WuberAPI.Drivers() or {}) do if W.Key(d.name) == KEY then found[#found + 1] = "api" end end
		return table.concat(found, ",")
	end
	hear(w, r, ANA, { server = "B6946" })
	w:advance(3)
	ok(offers():find("sorted,price,ready,best,OpenFor,UI.Drivers,booking,card", 1, true), "setup: another player of the name is offered: " .. offers())
	hear(w, r, ANA)
	w:advance(3)
	eq(offers(), "")
	T.clean(w)
end)

test("299 fixed list: every form: what the D says of its server, else the rider's realm type, else the rider's server", function()
	for _, c in ipairs({
		-- rider's server, realm type, what is known of the character, the D's server, its realm type, left out
		{ 6946, nil, "B6112", "B6112", "B", true }, -- the D names the very server: for a rider anywhere
		{ nil, nil, "B6112", "B6112", "B", true },
		{ 6112, nil, "B6112", "", "", false }, -- the server is known and the D names none: perhaps another player of the name
		{ 6113, nil, "B6112", "", "B", false },
		{ 6946, "EU-PvP", "B6112", "", "", false },
		{ 6112, nil, "B", "", "", true }, -- only the type is known and the D names nothing: the rider's own world counts
		{ 6946, "EU-PvP", "B", "", "", true },
		{ nil, "EU-PvP", "B", "", "", true },
		{ 6113, nil, "B", "", "", true },
		{ nil, "EU-PvP", "B", "", "B", true },
		{ 6946, nil, "B", "", "", false }, -- a server that is not on the list, its type not known
		{ nil, nil, "B", "", "", false },
		{ 6112, "EU-PvE", "B", "", "", false }, -- (another world)
		{ nil, "US-PvP", "B", "", "", false },
	}) do
		local w, r = rider(c[1], c[2], nil, c[3])
		local what = ("rider %s %s, known %s, says '%s' '%s'"):format(tostring(c[1]), tostring(c[2]), c[3], c[4], c[5])
		for _ = 1, 3 do
			hear(w, r, ANA, { server = c[4], letter = c[5] })
			ok(r.W.HeardDriver(KEY), what .. ": heard")
			eq(listed(r, ANA), not c[6], what)
			w:advance(35)
			eq(listed(r, ANA), not c[6], what)
		end
		T.clean(w)
	end
end)

test("299 fixed list guard: whatever the D says of where it is from has to fit, or it is another player of that name", function()
	for _, c in ipairs({
		{ "another server", "B6112", { server = "B6946" } }, { "another one on the list", "B6112", { server = "B6113" } },
		{ "one digit more", "B6112", { server = "B61120" } }, { "one digit less", "B6112", { server = "B611" } },
		{ "another realm type there", "B6112", { server = "A6112" } }, { "another region", "B6112", { server = "G6112" } },
		{ "another realm type, no server", "B6112", { server = "", letter = "A" } }, { "the same, the type alone known", "B", { server = "", letter = "A" } },
		{ "a server, where none is known", "B", { server = "B6112" } }, { "a server, where none is known, 2", "B", { server = "B6946" } },
		{ "server and type at odds", "B6112", { server = "B6112", letter = "A" } },
		{ "a realm's name", "B6112", { server = "", realm = "Somewhere" } }, { "a realm's name beside the server", "B6112", { realm = "Somewhere" } },
		{ "a server that can't be read", "B6112", { server = "Bx" } }, { "a number alone", "B6112", { server = "6112" } }, { "a letter alone", "B", { server = "B" } },
		{ "a blank", "B6112", { server = "B6112 " } }, { "two", "B6112", { server = "B6112B6112" } }, { "small", "B6112", { server = "b6112", letter = "" } },
		{ "the other side", "B6112", { side = "A" } }, { "no side", "B6112", { side = "" } },
	}) do
		for _, server in ipairs({ 6112, 6946 }) do
			local w, r = rider(server, nil, nil, c[2])
			r.W.Faction = function() return "" end -- (else the other side is no driver for this rider at all)
			eq(many(w, r, ANA, c[3]), true, c[1] .. ", rider on " .. server)
			T.clean(w)
		end
	end
end)

test("299 fixed list guard: a realm type the player picked and others contradict is not the rider's world", function()
	local w, r = rider(6946, "EU-PvP", nil, "B")
	hear(w, r, ANA, { server = "" })
	eq(listed(r, ANA), false, "setup: picked")
	r.W.RulesetDoubt = function() return "EU-PvE" end
	w:advance(20)
	hear(w, r, ANA, { server = "" })
	eq(listed(r, ANA), true, "in doubt")
	T.clean(w)
end)

test("299 fixed list guard: another player of the name is back with their first own D", function()
	local w, r = rider(6113, "EU-PvP")
	for _ = 1, 5 do
		hear(w, r, ANA)
		eq(listed(r, ANA), false)
		w:advance(20)
		hear(w, r, ANA, { server = "B6946" })
		eq(listed(r, ANA), true)
		w:advance(20)
		eq(listed(r, ANA), true)
	end
	T.clean(w)
end)

test("299 fixed list guard: only the sender the game names, by their own D: not the community's channel, not another driver's table", function()
	local w, r = rider(6112, "EU-PvP")
	local W = r.W
	local real = W.IsCommunityChannel
	W.IsCommunityChannel = function() return true end
	eq(many(w, r, ANA), true, "over the community")
	W.IsCommunityChannel = real
	W.drivers[KEY] = nil
	-- a row from another driver's table, and that driver's own D with the name as the title
	W.drivers[KEY] = { key = KEY, name = ANA, addr = ANA, dest = "Ratchet", price = 5000, state = "open", team = 1, heard = W.Now(), told = true, realm = "B6112" }
	eq(W.IsHidden(KEY), false, "named by a table")
	hear(w, r, BEA)
	eq(W.IsHidden(KEY), false)
	-- a sender whom the game names with a world is another one
	eq(many(w, r, "Ana Smith-Realm9"), true)
	eq(W.IsHidden(KEY), false)
	T.clean(w)
end)

test("299 fixed list guard: a ride asked for or under way goes on, and so does a raincheck", function()
	local w, r = rider(6113, "EU-PvP")
	local W = r.W
	hear(w, r, ANA, { server = "B6946" })
	ok(W.RequestRide(KEY), "asked while it was somebody else's D")
	for _, state in ipairs({ W.ride.state, "accepted", "ingroup", "summoning", "portal", "done" }) do
		W.ride.state = state
		hear(w, r, ANA)
		w:advance(20)
		eq(W.IsHidden(KEY), false, state)
		ok(W.drivers[KEY], state .. ": the row stays")
		eq(W.ride and W.ride.driverKey, KEY, state .. ": and the ride")
	end
	W.db.rainchecks = { Abcd1234 = { driverKey = KEY, driver = ANA, service = "Svc", cover = 5000, expires = r.env.time() + 86400, state = "active", at = r.env.time() } }
	W.ClearRide()
	w:advance(3)
	hear(w, r, ANA)
	eq(listed(r, ANA), true, "their raincheck can be used")
	W.db.rainchecks.Abcd1234.state = "used"
	w:advance(3)
	eq(listed(r, ANA), false, "used")
	T.clean(w)
end)

test("299 fixed list guard: an empty list costs nothing; else one hash a character and session", function()
	local w, r = rider(6112, "EU-PvP")
	local Vig, Proof = r.W.Mod("Net.Vig"), r.W.Mod("Core.Proof")
	r.W.Mod("Net.Counts").NOT_SHOWN = {} -- (its own hashes are another matter)
	local sha, n = Proof.Sha256, 0
	Proof.Sha256 = function(...) n = n + 1 return sha(...) end
	local full = Vig.NOT_OFFERED
	Vig.NOT_OFFERED = {}
	eq(many(w, r, ANA), true, "nobody is on it")
	eq(n, 0, "no hash")
	Vig.NOT_OFFERED = full
	for _ = 1, 5 do hear(w, r, ANA) hear(w, r, BEA) w:advance(20) end
	eq(n, 2, "two characters, ten messages")
	eq(listed(r, ANA), false)
	T.clean(w)
end)

test("299 fixed list guard: a list that is broken, or a hash that fails, lists everybody, and the version is still looked at", function()
	local w, r = rider(6112, "EU-PvP")
	local W = r.W
	local Vig, Proof = W.Mod("Net.Vig"), W.Mod("Core.Proof")
	local mine, both = entry(W, "H~6112~" .. KEY), entry(W, "H~EU-PvP~" .. KEY)
	for what, list in pairs({ ["a word"] = "x", ["yes"] = true, ["a number"] = 5, ["a list of names"] = { ANA, KEY }, ["the value is a word"] = { [mine] = "yes" }, ["yes for a place"] = { [mine] = true },
		["the value is false"] = { [mine] = false }, ["the value is 1"] = { [mine] = 1 }, ["no place"] = { [mine] = "" }, ["a table"] = { [mine] = {} },
		["in capitals"] = { [mine:upper()] = "B6112" }, ["cut short"] = { [mine:sub(1, 30)] = "B6112" } }) do
		if type(list) == "table" and list[mine] ~= nil then list[both] = list[mine] end
		Vig.NOT_OFFERED = list
		eq(many(w, r, ANA), true, what)
		eq(many(w, r, ANA, { server = "" }), true, what)
	end
	Vig.NOT_OFFERED = nil
	eq(many(w, r, ANA), true, "no list")
	Vig.NOT_OFFERED = { [mine] = "B6112" }
	Vig.reset()
	local sha = Proof.Sha256
	W.Mod("Net.Counts").NOT_SHOWN = {}
	Proof.Sha256 = function() error("boom") end
	eq(many(w, r, ANA), true, "the hash fails")
	hear(w, r, BEA, { ver = "" })
	w:advance(30)
	hear(w, r, BEA, { ver = "" })
	eq(listed(r, BEA), false, "a D without a version is still seen")
	Proof.Sha256 = sha
	hear(w, r, ANA)
	eq(listed(r, ANA), false, "and it works again")
	eq(W.lastError, nil, "no error was reported")
	T.clean(w)
end)

test("299 fixed list guard: without a word for 12 minutes nothing is held against the name; a reset forgets it", function()
	local w, r = rider(6112, "EU-PvP")
	hear(w, r, ANA)
	eq(r.W.IsHidden(KEY), true)
	w:advance(600)
	eq(r.W.IsHidden(KEY), true, "after 10 minutes")
	w:advance(110)
	eq(r.W.IsHidden(KEY), false, "after 12")
	hear(w, r, ANA)
	eq(r.W.IsHidden(KEY), true)
	r.W.Mod("Net.Vig").reset()
	eq(r.W.IsHidden(KEY), false)
	T.clean(w)
end)

-- What the released code itself sends is what the entry is made of.
test("299 fixed list: the driver is a real client of a release: left out on their server, listed on every other", function()
	for _, ver in ipairs({ "2.9.4", "2.9.7", "now" }) do
		local dir, why
		if ver ~= "now" then
			dir, why = release("v" .. ver)
			if not dir then print("SKIP 299 fixed list " .. ver .. ": " .. tostring(why)) end
		end
		if dir or ver == "now" then
			for _, server in ipairs({ 6112, 6946 }) do
				local w, r = rider(6113, "EU-PvP")
				local c = Swarm.addClient(w, ANA, { light = true, driver = true, addonDirs = dir and { Wuber = dir } or nil })
				local guid = c.env.UnitGUID
				c.env.UnitGUID = function(unit) if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end return guid(unit) end
				c.W.SetRuleset("EU-PvP")
				T.settle(w)
				ok(c.W.SetDriving(true) ~= false, "online")
				local heard = 0
				for _ = 1, 200 do
					w:advance(1)
					if r.W.HeardDriver(KEY) then
						heard = heard + 1
						eq(listed(r, ANA), server ~= 6112, ver .. " on " .. server)
					end
				end
				ok(heard > 100, "setup: heard")
				T.clean(w)
			end
		end
	end
end)
