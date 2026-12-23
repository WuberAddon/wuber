-- 2.9.9: no driver of a real release is ever left out by the rule about a D that does not fit its version (Net.Vig fit).
-- Every driver here is the released code of its version in the fake game, every rider this version: one hears the channel, one
-- hears whispers alone. After every single D a rider reads it is checked that it names a version and that nothing at all is held
-- against its sender.
--   network   the network code of a release, in every state a D can tell of (one by one, and all at once with the longest words)
--   updates   ... and an update in the middle of a session, newer and back again, by /reload and by a new login
--   windows   the whole window of a release, driven as a player does: open, a real ride, paused, WUBER HOUR, VIG, a crew, guild
--             rides, a note, raid mode, closed and open again
--   oldest    the network code of the releases before 2.6.4, back to the first tag (they too name themselves)
-- By default a few releases; WUBER_FIT_ALL=1 plays all. WUBER_FIT_INFO=1 prints the numbers of messages checked.
-- Without the release tags in the clone: SKIP. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 releases"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local V = dofile(T.dir .. "/lib/vig.lua")
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

local ANA, HEARS, DEAF = "Ana Smith", "Gold Rider", "Pip Rider"
local ALL, INFO = os.getenv("WUBER_FIT_ALL") == "1", os.getenv("WUBER_FIT_INFO") == "1"
local NOW = "now"
local EVERY = { "2.6.4", "2.6.5", "2.7.0", "2.7.1", "2.7.2", "2.7.3", "2.7.4", "2.7.5", "2.7.6", "2.8.0", "2.8.1", "2.8.2",
	"2.9.0", "2.9.1", "2.9.2", "2.9.3", "2.9.4", "2.9.5", "2.9.6", "2.9.7", NOW }
local OLDEST = { "2.4.3", "2.4.6", "2.4.7", "2.4.8", "2.4.9", "2.5.0", "2.5.1", "2.5.2", "2.5.3", "2.6.0", "2.6.1", "2.6.2", "2.6.3" }
local FEW = { "2.6.4", "2.8.2", "2.9.0", "2.9.5", "2.9.6", NOW }
-- the last field a D of a release has, read from the tags (beaconArgs): the states below must reach it
local LAST = { ["2.6.4"] = 25, ["2.6.5"] = 27, ["2.7.0"] = 27, ["2.7.1"] = 27, ["2.8.2"] = 31, ["2.9.0"] = 32, ["2.9.6"] = 34, ["2.9.7"] = 34, [NOW] = 34 }
for i, v in ipairs(OLDEST) do LAST[v] = i < 3 and 22 or i < 12 and 23 or i + 12 end
for _, v in ipairs({ "2.7.2", "2.7.3", "2.7.4", "2.7.5", "2.7.6", "2.8.0", "2.8.1" }) do LAST[v] = 29 end
for _, v in ipairs({ "2.9.1", "2.9.2", "2.9.3", "2.9.4", "2.9.5" }) do LAST[v] = 33 end

-- the Wuber folder of a version: false for this one's own
local function folder(ver, what)
	if ver == NOW then return false end
	local dir, why = release("v" .. ver)
	if not dir then print("SKIP 299 releases " .. what .. " " .. ver .. ": " .. tostring(why)) end
	return dir
end
local function known(what)
	local out = {}
	for _, ver in ipairs(what == "oldest" and (ALL and OLDEST or { OLDEST[1] }) or ALL and EVERY or FEW) do
		local dir = folder(ver, what)
		if dir ~= nil then out[#out + 1] = { ver = ver, dir = dir or nil } end
	end
	return out
end

-- Every D this rider reads is counted, and nothing may be held against anybody after it.
local function watch(r, seen, where)
	local Vig = r.W.Mod("Net.Vig")
	local fit = Vig.fit
	Vig.fit = function(key, addr, f, viaComm)
		fit(key, addr, f, viaComm)
		seen.n, seen.last = (seen.n or 0) + 1, math.max(seen.last or 0, #f)
		seen.vers = seen.vers or {}
		seen.vers[f[11] or "?"] = (seen.vers[f[11] or "?"] or 0) + 1
		seen.proof = (seen.proof or 0) + (f[34] == "1" and 1 or 0)
		seen.hour = (seen.hour or 0) + (f[33] == "1" and 1 or 0)
		if (f[11] or "") == "" or next(Vig.unfit()) ~= nil or r.W.IsHidden(key) then seen.bad = (seen.bad or "") .. " " .. where() .. ": " .. table.concat(f, "~") end
	end
end
local total = 0
local function report(what, seen)
	total = total + (seen.n or 0)
	if not INFO then return end
	local v = {}
	for ver, n in pairs(seen.vers or {}) do v[#v + 1] = (ver == "" and "none" or ver) .. "=" .. n end
	table.sort(v)
	print(("INFO 299 releases: %s: %d messages checked (%s; %d with field 34, %d with field 33, last field %d), %d hidden; %d in all"):format(what, seen.n or 0,
		table.concat(v, " "), seen.proof or 0, seen.hour or 0, seen.last or 0, seen.bad and 1 or 0, total))
end

local function riders(w, seen, where)
	local out = {}
	for _, name in ipairs({ HEARS, DEAF }) do
		local r = Swarm.addClient(w, name, { light = true })
		V.use(r.W)
		out[#out + 1] = r
	end
	T.settle(w)
	for _, r in ipairs(out) do
		watch(r, seen, where)
		Swarm.setWindow(r, true)
	end
	return out
end
-- The second rider has heard of the driver; from now on nothing of the channel reaches them.
local function goDeaf(w, rs) w:splitChannel(rs[2], "alone") end
local function lists(r) return r.W.drivers[r.W.Key(ANA)] ~= nil end

---------------------------------------------------------------------------
-- The network code of a release
---------------------------------------------------------------------------

local PLAIN = { dest = "Ratchet", mapID = 1413, x = 0.62, y = 0.38, price = 12000, service = "Ana Rides", state = "open", team = 1, seats = 4, queue = 0 }
local STATES = {
	{ "open", {} },
	{ "busy", { state = "busy", queue = 2 } },
	{ "group full", { seats = 0, queue = 1 } },
	{ "paused", { state = "paused" } },
	{ "riders ahead", { ahead = 2 } },
	{ "WUBER HOUR", { wuberHour = true, price = 6700 } },
	{ "a crew", { team = 3, onCall = true, summoner = "Bea Jones" } },
	{ "guild rides", { guildHouse = true } },
	{ "a note", {}, "Quick and friendly" },
	{ "danger", { danger = 2, dangerSecs = 600 } },
	{ "glow", { glow = "X", avgSummon = 45, rank = 1234, badge = "flame", showPass = true } },
	{ "off the starter list", { unlisted = true } },
	{ "a full channel", { crowd = true } }, -- (field 27, from 2.6.5: their place in the walk of the channels)
	{ "a test build", { dev = "1" } },
	{ "a toc that can't be read", { dev = false } },
	{ "the longest texts", { dest = ("A long way to go "):rep(4), service = ("Summons while you wait "):rep(3), summoner = ("Beatrix "):rep(8), team = 40, queue = 99,
		price = 9999999, x = 0.999, y = 0.999, mapID = 99999, danger = 2, dangerSecs = 999999, avgSummon = 900, rank = 99999, crowd = true }, ("Quick and friendly "):rep(4) },
	{ "everything at once", { state = "open", team = 3, queue = 2, summoner = "Beatrix Kiddowell", danger = 2, dangerSecs = 3600, showPass = true, avgSummon = 900,
		rank = 99999, onCall = true, ahead = 2, guildHouse = true, glow = "X", wuberHour = true, price = 6700, badge = "crystal",
		service = "Summons while you wait and more" }, "The longest note there can be, ok" },
}

-- a driver of that release; saved: from an earlier session. The mark is the old switch and a real proof: each release takes its own.
local function driver(w, v, saved, reload, class) -- (class: a Warlock by itself)
	local c
	if reload then
		reload.addonDirs = v.dir and { Wuber = v.dir } or nil
		c = w:reload(reload)
	else
		c = Swarm.addClient(w, ANA, { light = true, driver = true, class = class, addonDirs = v.dir and { Wuber = v.dir } or nil, saved = saved or { Wuber = { vig = true, vigSeen = true } } })
	end
	local W = c.W
	if W.modules["Core.Proof"] then V.use(W) end
	-- (they know their realm type and their server, a made-up one: fields 29 and 32)
	local guid, server = c.env.UnitGUID, 7411
	c.env.UnitGUID = function(unit) if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end return guid(unit) end
	if W.SetRuleset then W.SetRuleset("EU-PvE") end
	-- a test build says so in its .toc; a .toc that can't be read throws
	local C = c.env.C_AddOns
	local meta = C and C.GetAddOnMetadata
	if meta then
		C.GetAddOnMetadata = function(addon, field, ...)
			local dev = (w.fitState or {}).dev
			if field ~= "X-Wuber-Test-Build" or dev == nil then return meta(addon, field, ...) end
			return dev or error("no such file")
		end
	end
	W.SetLocalDriver(function()
		if W.Char().drive ~= true then return nil end
		local b = {}
		for k, x in pairs(PLAIN) do b[k] = x end
		for k, x in pairs(w.fitState or {}) do b[k] = x end
		return b
	end)
	local net = W.Mod("Net.Beacons")
	local wire = net.scaleWire
	if wire then net.scaleWire = function() if (w.fitState or {}).crowd then return "1" end return wire() end end
	return c
end
local function mark(c)
	local W = c.W
	if not W.VigFlag then return end -- (before 2.6.3)
	if W.modules["Core.Proof"] then
		ok(V.unlock(W), "the proof is taken")
		-- (at a login the check ran before the test key was in place: with another text the last answer is not used again)
		if not W.VigFlag() then W.db.vigProofs[W.myKey] = W.db.vigProofs[W.myKey] .. " " end
	end
	eq(c.W.VigFlag(), "1", "the mark is on, " .. c.W.VERSION)
end
local function play(w, c, s)
	w.fitState = s[2]
	c.W.Char().driverNote = s[3] or ""
	c.W.SendBeacon()
	w:advance(50)
end

local function network(v)
	local w, seen, at = T.newWorld(), {}, "start"
	local rs = riders(w, seen, function() return v.ver .. ", " .. at end)
	local c = driver(w, v)
	if v.ver ~= NOW then eq(c.W.VERSION, v.ver == "2.4.3" and "2.4.3-dev" or v.ver == "2.4.6" and "2.4.4-dev" or v.ver, "the released code runs") end
	-- (online in the first second after the login)
	c.W.SetDriving(true)
	c.W.SendBeacon()
	T.settle(w)
	c.W.SetDriving(false)
	for _, marked in ipairs({ false, true }) do
		if marked then mark(c) elseif c.W.db.vig and not c.W.UnlockVig then c.W.db.vig = false end
		if marked and not c.W.modules["Core.Proof"] then c.W.db.vig = true end
		ok(c.W.SetDriving(true) ~= false, "online")
		for _, s in ipairs(STATES) do
			at = s[1] .. (marked and ", VIG" or "")
			play(w, c, s)
			goDeaf(w, rs)
			ok(lists(rs[1]), v.ver .. ", " .. at .. ": listed")
			eq(seen.bad, nil)
		end
		w:advance(330) -- (a whole round of questions by whisper)
		ok(lists(rs[2]), v.ver .. ": listed by the rider who hears whispers alone")
		c.W.SetDriving(false)
		w:advance(20)
	end
	eq(seen.bad, nil)
	eq(seen.last, LAST[v.ver], v.ver .. ": the states reach the last field of its D")
	ok(seen.n >= 26, "messages: " .. seen.n)
	eq((seen.proof or 0) > 0, v.ver == NOW or v.ver >= "2.9.6", "field 34 is from 2.9.6 on")
	report("network " .. v.ver, seen)
	T.clean(w)
end

test("299 releases: the network code of each release, in every state: nobody is left out", function()
	for _, v in ipairs(known("network")) do network(v) end
end)

test("299 releases: the network code of the oldest releases, in every state: nobody is left out", function()
	for _, v in ipairs(known("oldest")) do network(v) end
end)

test("299 releases: a Mage sends no D in any release", function()
	for _, v in ipairs(known("mage")) do
		local w, seen = T.newWorld(), {}
		riders(w, seen, function() return v.ver end)
		local c = driver(w, v, nil, nil, "MAGE")
		T.settle(w)
		c.W.SetDriving(true)
		pcall(c.W.SendBeacon)
		w:advance(400)
		eq(seen.n, nil, v.ver)
	end
end)

---------------------------------------------------------------------------
-- An update in the middle of a session
---------------------------------------------------------------------------

test("299 releases: an update in the middle of a session, newer and back to an older one, by /reload and by a new login: nobody is left out", function()
	local list = known("updates")
	local pairs_ = {}
	for i = #list, 1, -1 do -- (to this version, and with WUBER_FIT_ALL to the first two with a field 34 too)
		local new = list[i]
		if new.ver == NOW or ALL and (new.ver == "2.9.6" or new.ver == "2.9.7") then
			for j = 1, i - 1 do pairs_[#pairs_ + 1] = { list[j], new } end
		end
	end
	for _, p in ipairs(pairs_) do
		local v, new = p[1], p[2]
		for _, how in ipairs({ "reload", "login" }) do
			local w, seen, at = T.newWorld(), {}, "start"
			local rs = riders(w, seen, function() return at end)
			local c = driver(w, v)
			T.settle(w)
			mark(c)
			ok(c.W.SetDriving(true) ~= false)
			w:advance(60)
			goDeaf(w, rs)
			local from = v
			-- there, back, there: each version after the other, driving on at once
			for _, to in ipairs({ new, v, new, v }) do
				at = from.ver .. " to " .. to.ver .. " by " .. how
				if how == "reload" then
					c = driver(w, to, nil, c)
				else
					w:logout(c)
					w:advance(3)
					c = driver(w, to, w.savedOf[ANA])
				end
				w:advance(8)
				mark(c)
				ok(c.W.SetDriving(true) ~= false)
				for _, i in ipairs({ 1, 2, 6, 14 }) do
					play(w, c, i == 14 and STATES[#STATES] or STATES[i])
					ok(lists(rs[1]), at .. ": listed")
				end
				from = to
			end
			w:advance(330)
			ok(lists(rs[2]), at .. ": listed by whisper")
			eq(seen.bad, nil)
			report("updates " .. v.ver .. " and " .. new.ver .. " by " .. how, seen)
			T.clean(w)
		end
	end
end)

-- The files of two versions side by side, as a half-copied update leaves them: what fills field 34 comes with the version's own
-- file, so neither half sends it beside an older version.
test("299 releases: a half-copied update, the files of two releases mixed: nobody is left out", function()
	local old, new = folder("2.9.5", "mixed"), folder("2.9.6", "mixed")
	if not (old and new) then return end
	local function read(dir, file)
		local h = io.open(dir .. "/" .. file:gsub("\\", "/"), "rb")
		local text = h and h:read("*a")
		if h then h:close() end
		return text
	end
	for name, takeNew in pairs({
		["Core old, the rest new"] = function(file) return not file:find("^Core") end,
		["Core\\Base.lua old, the rest new"] = function(file) return file ~= "Core\\Base.lua" end,
		["Core new, the rest old"] = function(file) return file:find("^Core") ~= nil end,
		["Core\\Base.lua new, the rest old"] = function(file) return file == "Core\\Base.lua" end,
		["Net\\Beacons.lua new, the rest old"] = function(file) return file == "Net\\Beacons.lua" end,
	}) do
		local w, seen = T.newWorld(), {}
		riders(w, seen, function() return name end)
		local c = Swarm.addClient(w, ANA, { light = true, driver = true, addonDirs = { Wuber = new }, saved = { Wuber = { vig = true } },
			rewrite = function(addon, file, text)
				if addon ~= "Wuber" or text == "" then return text end
				file = file:gsub("/", "\\")
				return takeNew(file) and text or read(old, file) or ""
			end })
		w.errors = {} -- (such a mix may well be broken: only what it sends counts here)
		pcall(function()
			V.use(c.W)
			V.unlock(c.W)
			c.W.SetDriving(true)
		end)
		pcall(c.W.SetDriving, true)
		for _ = 1, 4 do pcall(c.W.SendBeacon) w:advance(40) end
		eq(seen.bad, nil, name)
		report("mixed: " .. name, seen)
	end
end)

---------------------------------------------------------------------------
-- The whole window of a release
---------------------------------------------------------------------------

test("299 releases: the whole window of each release, driven as a player does: nobody is left out", function()
	local H = T.H
	for _, v in ipairs(known("windows")) do
		if ALL or v.ver ~= "2.8.2" and v.ver ~= "2.6.4" then
			local w, seen, at = H.NewWorld({}), {}, "start"
			for _, n in ipairs({ "Cal Brown", "Bob Helper" }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
			local function crewSaved()
				return { Wuber = { vig = true, vigSeen = true, chars = { ["ana smith"] = { wizard = true, price = 12000, captain = "",
					crew = { { name = "Cal Brown", role = "helper", app = false }, { name = "Bob Helper", role = "helper", app = false } } } } } }
			end
			local d = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 20, addonDirs = v.dir and { Wuber = v.dir } or nil, saved = crewSaved(), allowMissing = true })
			local rs = riders(w, seen, function() return v.ver .. ", " .. at end)
			w:player(ANA).guild, w:player(HEARS).guild = "Friends", "Friends"
			local W, DR = d.W, d.W.Drive
			if v.ver ~= NOW then eq(W.VERSION, v.ver, "the released code runs") end
			if W.modules["Core.Proof"] then ok(V.unlock(W)) end
			local opened = 0
			local function step(name, fn, secs)
				at = name
				if fn then fn() end
				w:advance(secs or 70)
				if rs[1].W.drivers["ana smith"] then opened = opened + 1 end
				eq(seen.bad, nil)
			end
			step("open", function() ok(DR.SetOpen(true) ~= false, v.ver .. ": opens") end)
			ok(lists(rs[1]), v.ver .. ": listed")
			goDeaf(w, rs)
			step("a note", function() W.Char().driverNote = "Quick and friendly" W.SendBeacon() end)
			step("guild rides", function() DR.SetOpt("guildHouse", true) end)
			step("a crew", function() w:group({ ANA, "Cal Brown", "Bob Helper" }) end)
			step("paused", function() DR.SetPaused(true) end)
			step("goes on", function() DR.SetPaused(false) end)
			step("WUBER HOUR", function()
				d.env.GetGameTime = function() return 16, 30 end
				if DR.WuberHourSetAuto then DR.WuberHourSetAuto(true) end
			end, 130)
			step("a ride", function() ok(rs[1].W.RequestRide("ana smith"), v.ver .. ": asked") end, 40)
			ok(rs[1].W.ride and rs[1].W.ride.driverKey == "ana smith", v.ver .. ": the ride is there")
			step("the ride is called off", function() rs[1].W.CancelRide() end, 40)
			if rs[1].W.ride then rs[1].W.ClearRide() end
			step("closed", function() DR.SetOpen(false) end, 20)
			step("raid mode", function() DR.SetMode("raid") end, 30)
			step("back", function() DR.SetMode("sell") DR.SetOpen(true) end)
			step("a reload", function() d = w:reload(d) W, DR = d.W, d.W.Drive if W.modules["Core.Proof"] then V.use(W) end end, 90)
			step("still open", function() DR.SetOpen(true) end)
			ok(lists(rs[1]), v.ver .. ": listed at the end")
			eq(seen.bad, nil)
			ok(opened >= 9, v.ver .. ": seen open at " .. opened .. " steps")
			ok(seen.n >= 12, v.ver .. ": messages: " .. seen.n)
			if v.ver == NOW or v.ver >= "2.9.1" then ok((seen.hour or 0) > 0, v.ver .. ": WUBER HOUR was told") end
			if v.ver == NOW or v.ver >= "2.9.6" then ok((seen.proof or 0) > 0, v.ver .. ": the proof was told") end
			report("window " .. v.ver, seen)
		end
	end
end)
