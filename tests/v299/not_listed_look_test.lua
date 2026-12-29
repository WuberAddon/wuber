-- 2.9.9, looked at from outside: the short fixed list in Net/Beacons.lua. One entry is one character: a side, a server and a name.
-- Everybody else stays listed, whatever they share with an entry; a ride and a raincheck go on; a list that is empty or that
-- can't be read leaves everybody listed; a message costs next to nothing. The names here are invented.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 list look".
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local V = dofile(T.dir .. "/lib/hear.lua")
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local ANA, RIDER, KEY = "Ana Smith", "Gold Rider", "ana smith"

local function hex(W, text)
	return (W.Mod("Net.Counts").Sha256(text):sub(1, 16):gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end
-- one character as the list has them: by their server's number and by their realm type; where: "B6112", or "B" (server not known)
local function entries(W, where)
	return { [hex(W, "offer~H~6112~" .. KEY)] = where, [hex(W, "offer~H~EU-PvP~" .. KEY)] = where }
end
local function world(list)
	local w = T.newWorld({ seed = 41 })
	Swarm.fastClock(w)
	local r = T.rider(w, RIDER)
	V.world(r.W)
	T.settle(w)
	local Fit = r.W.Mod("Net.Beacons")
	Fit.NOT_OFFERED = entries(r.W, "B6112")
	if list then Fit.NOT_OFFERED = list(r.W, hex(r.W, "offer~H~6112~" .. KEY)) end
	r.W.UI.Show("home")
	w:advance(1)
	return w, r
end
local order = 8000000
local function say(w, r, name, f, how, wait)
	if not w:player(name) then V.online(w, name) end
	local t = {}
	for i = 1, 33 do t[i] = "" end
	t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9] = "Ratchet", "1413", "627", "370", "7000", "Svc", "open", "1", "4"
	t[10], t[11], t[13], t[14], t[16], t[32] = "H", "2.9.8", "0", "1", "1", "B6112"
	order = order + 1
	t[26] = tostring(order)
	for i, v in pairs(f or {}) do t[i] = tostring(v) end
	local last = 16
	for i = 17, 33 do if t[i] ~= "" then last = i end end
	how = how or "CHANNEL"
	w:inject(name, "D~1~" .. table.concat(t, "~", 1, last), how, how == "WHISPER" and r or nil)
	w:advance(wait or 1)
end
local function listed(r, key)
	for _, d in ipairs(r.W.DriversSorted()) do if d.key == (key or KEY) then return not r.W.IsHidden(d.key) end end
	return false
end

test("299 list look: one entry is one character: of forty of the same name on other servers, sides and realm types nobody else is left out", function()
	local w, r = world()
	local W = r.W
	W.Faction = function() return "" end -- (a rider who takes both sides: what the row says is not asked first)
	W.RulesetSure = function() return nil end
	local out, n = {}, 0
	for _, side in ipairs({ "H", "A" }) do
		for _, letter in ipairs({ "A", "B", "C", "D" }) do
			for _, server in ipairs({ 6112, 6111, 6113, 611, 61120 }) do
				say(w, r, ANA, { [10] = side, [32] = letter .. server })
				n = n + 1
				if not listed(r) then out[#out + 1] = side .. " " .. letter .. server end
			end
		end
	end
	eq(n, 40)
	eq(table.concat(out, ", "), "H B6112")
	T.clean(w)
end)

test("299 list look: names that are nearly the same: only that name, however the letters are cased", function()
	local w, r = world()
	for name, out in pairs({ ["Ana Smith"] = true, ["ANA SMITH"] = true, ["ana smith"] = true, ["Ana Smithe"] = false, ["Anna Smith"] = false, ["Ana Smit"] = false,
		["Ána Smith"] = false, ["Ana Smíth"] = false, ["Ana Smith-Realm9"] = false, ["Ana-Smith"] = false, ["Ana-Marie Smith"] = false, ["Smith Ana"] = false,
		["Anasmith"] = false, ["Ana Smith-Jones"] = false }) do
		r.W.Mod("Net.Beacons").fitReset()
		for k in pairs(r.W.drivers) do r.W.drivers[k] = nil end
		for k in pairs(r.W.hiddenDrivers) do r.W.hiddenDrivers[k] = nil end
		say(w, r, name)
		eq(listed(r, r.W.Key(name)), not out, name)
		w:advance(5)
	end
	T.clean(w)
end)

test("299 list look: no server said, or not as a server is said: listed", function()
	local w, r = world()
	for _, server in ipairs({ "", "6112", "B", "b6112", "B06112", "A", "EU-PvP", "B6112 ", " B6112", "B6112x", "BB6112", "B61.12", "-", "B6112B6112", "H~B6112" }) do
		if not server:find("~") then
			say(w, r, ANA, { [32] = server })
			eq(listed(r), true, "'" .. server .. "'")
		end
	end
	T.clean(w)
end)

test("299 list look: a list that is empty, missing or broken, and a hash that fails: everybody is listed and nothing goes wrong", function()
	local lists = {
		empty = function() return {} end,
		missing = function() return nil end,
		text = function(_, h) return h end,
		number = function() return 7 end,
		["false"] = function() return false end,
		["entry false"] = function(_, h) return { [h] = false } end,
		["entry true"] = function(_, h) return { [h] = true } end,
		["entry a text"] = function(_, h) return { [h] = "true" } end,
		["entry an empty text"] = function(_, h) return { [h] = "" } end,
		["entry as a list"] = function(_, h) return { h } end,
		["entry in capitals"] = function(_, h) return { [h:upper()] = "B6112" } end,
		["entry a letter short"] = function(_, h) return { [h:sub(1, 31)] = "B6112" } end,
		["the name itself"] = function() return { [KEY] = "B6112", [ANA] = "B6112" } end,
	}
	for what, list in pairs(lists) do
		local w, r = world(list)
		for _ = 1, 3 do say(w, r, ANA, nil, nil, 30) end
		eq(listed(r), true, what)
		T.clean(w)
	end
	for what, sha in pairs({ ["no hash"] = false, ["a hash that throws"] = function() error("no") end, ["a hash of nothing"] = function() return nil end,
		["a hash of another kind"] = function() return 5 end }) do
		local w, r = world()
		r.W.Mod("Net.Counts").Sha256 = sha or nil
		for _ = 1, 3 do say(w, r, ANA, nil, nil, 30) end
		eq(listed(r), true, what)
		w.errors = {}
	end
end)

test("299 list look: a ride asked for before goes on to its end, then the driver is left out", function()
	local w, r = world(function() return {} end)
	local W = r.W
	say(w, r, ANA, nil, "WHISPER", 5)
	ok(W.RequestRide(KEY), "asked")
	local id = W.ride.id
	W.Mod("Net.Beacons").NOT_OFFERED = entries(W, "B6112")
	for _ = 1, 5 do
		say(w, r, ANA, nil, "WHISPER", 15)
		ok(W.ride and W.ride.id == id and W.ride.driverKey == KEY, "the same ride")
		ok(W.drivers[KEY] ~= nil, "their row is there")
	end
	W.CancelRide()
	w:advance(5)
	if W.ride then W.ClearRide() end
	say(w, r, ANA, nil, "WHISPER", 3)
	eq(listed(r), false, "after the ride")
	T.clean(w)
end)

test("299 list look: a raincheck they gave can be used", function()
	local w, r = world()
	local W = r.W
	say(w, r, ANA)
	eq(listed(r), false, "setup")
	local real = W.Raincheck.ForDriver
	W.Raincheck.ForDriver = function(key) if key == KEY then return { driver = KEY } end return real(key) end
	w:advance(2)
	eq(listed(r), true, "with a raincheck")
	W.Raincheck.ForDriver = real
	w:advance(2)
	eq(listed(r), false, "without")
	T.clean(w)
end)

test("299 list look: nobody can put another driver on it: a title, a summoner named, a table and the community say nothing", function()
	local w, r = world()
	local W = r.W
	say(w, r, "Bea Jones", { [6] = ANA, [17] = ANA, [23] = "offer~H~6112~" .. KEY })
	eq(listed(r, "bea jones"), true, "who names them")
	eq(W.IsHidden(KEY), false, "who is named")
	local real = W.IsCommunityChannel
	W.IsCommunityChannel = function() return true end
	say(w, r, ANA)
	W.IsCommunityChannel = real
	eq(W.IsHidden(KEY), false, "over the community")
	T.clean(w)
end)

-- The released copies themselves. A copy from before 2.9.0 never names its server, a later one only when the player's realm type is
-- known. The entry's character is known to name theirs: who does not is another player of that name.
for _, typed in ipairs({ true, false }) do
	test("299 list look: real drivers of the same name, their realm type " .. (typed and "known" or "not known") .. ": only who names the entry's server is left out", function()
		local wrong = {}
		for _, ver in ipairs({ "2.6.4", "2.8.2", "2.9.0", "2.9.8", "now" }) do
			local dir, why
			if ver ~= "now" then dir, why = release("v" .. ver) end
			if ver ~= "now" and not dir then
				print("SKIP 299 list look, " .. ver .. ": " .. tostring(why))
			else
				for _, server in ipairs({ 6112, 6114 }) do
					local w, r = world()
					r.W.SetRuleset("EU-PvP") -- (a rider of another type is offered neither of them)
					local c = Swarm.addClient(w, ANA, { light = true, driver = true, addonDirs = dir and { Wuber = dir } or nil })
					local guid = c.env.UnitGUID
					c.env.UnitGUID = function(unit) if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end return guid(unit) end
					if typed then c.W.SetRuleset("EU-PvP") end
					c.W.SetLocalDriver(function() return { dest = "Ratchet", mapID = 1413, x = 0.62, y = 0.37, price = 7000, service = "Ana Rides", state = "open", team = 1, seats = 4, queue = 0 } end)
					c.W.SendBeacon()
					w:advance(130)
					local f = T.fields(w:messages("D", ANA)[1])
					local says = f[34] or ""
					ok(r.W.drivers[KEY] or r.W.hiddenDrivers[KEY], ver .. " on " .. server .. ": heard")
					if listed(r) == (says == "B6112") then
						wrong[#wrong + 1] = ("%s on %d (says server '%s', type '%s')"):format(ver, server, says, f[31] or "")
					end
					T.clean(w)
				end
			end
		end
		eq(table.concat(wrong, "; "), "")
	end)
end

test("299 list look: what one message costs", function()
	local w, r = world()
	local W, Fit = r.W, r.W.Mod("Net.Beacons")
	local f = {}
	for i = 1, 33 do f[i] = "" end
	f[7], f[10], f[11], f[26], f[32] = "open", "H", "2.9.8", "71", "B6115"
	local sha, n = W.Mod("Net.Counts").Sha256, 0
	W.Mod("Net.Counts").Sha256 = function(s) n = n + 1 return sha(s) end
	for _ = 1, 1000 do Fit.fit(KEY, ANA, f, false) end
	ok(n <= 2, "one driver is worked out once, not at every message: " .. n)
	local t = os.clock()
	for _ = 1, 20000 do Fit.fit(KEY, ANA, f, false) end
	local each = (os.clock() - t) / 20000 * 1000000
	t = os.clock()
	for i = 1, 200 do f[32] = "B" .. 7000 + i Fit.fit(KEY, ANA, f, false) end
	local first = (os.clock() - t) / 200 * 1000000
	if os.getenv("WUBER_FIT_INFO") == "1" then print(("INFO list look: %.1f us for a message, %.0f us for the first of a driver"):format(each, first)) end
	ok(each < 200, "a message, in microseconds: " .. each)
	T.clean(w)
end)
