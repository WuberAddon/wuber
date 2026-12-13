-- Tests for 2.6.5: the Wuber Helper's list as the cold-start seed. A new player with no channel used to ask the founders and
-- the same first 8 names of the starter list, 2 a round; a Helper driver who was also a starter name stayed a guess. With
-- no channel the Helper's drivers are now asked in the order they are likely on (usual hours, then how lately the Helper
-- heard them, then an order of this client's own), and a name that bounces is dropped for the session.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, clean, msgs = T.newWorld, T.clean, T.msgs

local REALM, BASE = "CAMWOW EU4 Realm 1 PvE", 1765090200 -- (a multiple of 600: names a few seconds apart are one age)

local function nameOf(prefix, i)
	local letters = string.format("%03d", i):gsub("%d", function(d) return string.char(97 + tonumber(d)) end)
	return prefix .. letters .. " Lock"
end

local function names(prefix, n)
	local out = {}
	for i = 1, n do out[i] = nameOf(prefix, i) end
	return out
end

-- entries: { name, heard } pairs as the Helper writes them
local function helperData(entries)
	local rows = {}
	for i, e in ipairs(entries) do rows[i] = string.format("%s|d|%d|1", e[1], e[2]) end
	return { v = 1, made = BASE + 1000, ["EU-PvE"] = { H = rows } }
end

local function newRider(w, name, seeds, data, noChannel)
	local c = w:addClient(name, { spot = "Orgrimmar", class = "MAGE", faction = "Horde", realm = REALM,
		allowMissing = true, seeds = seeds and { ["EU-PvE"] = seeds } or nil })
	if noChannel then c.refuseJoins = 99 end
	if data then
		c.env.WuberHelperData = data
		c.W.Mod("Net.Discovery").loadHelperList()
	end
	return c
end

local function asked(w, c)
	local out, seen = {}, {}
	for _, m in ipairs(msgs(w, "Q", c.player.name, "WHISPER")) do
		if not seen[m.target] then
			seen[m.target] = true
			out[#out + 1] = m.target
		end
	end
	return out
end

-- A new rider, no channel, founders off: starter names 25 to 27 are open, the Helper heard them last.
local function coldScene(withHelper)
	local w = newWorld({ realm = REALM, joinFails = true })
	local seeds = names("Hstar", 30)
	local open = {}
	for i = 25, 27 do
		local d = w:addClient(seeds[i], { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde", realm = REALM, allowMissing = true })
		d:slash("/wuber drive on")
		open[#open + 1] = d
	end
	local entries = {}
	for i = 25, 27 do entries[#entries + 1] = { seeds[i], BASE + 900 + i } end
	for i = 9, 14 do entries[#entries + 1] = { seeds[i], BASE - 6000 - i } end
	w:advance(20)
	local r = newRider(w, "Rider Cold", seeds, withHelper and helperData(entries) or nil, true)
	w:advance(30)
	local mark = w.time
	r.W.UI.Toggle()
	local secs
	for s = 1, 600 do
		w:advance(1)
		for _, d in ipairs(open) do
			if r.W.drivers[r.W.Key(d.player.name)] then secs = s break end
		end
		if secs then break end
	end
	return w, r, secs, seeds, mark
end

test("helper cold start: a new rider with no channel lists an open driver the Helper heard, within seconds of opening", function()
	local w, r, secs, seeds = coldScene(true)
	print("cold start with the Helper list: driver listed after " .. tostring(secs) .. " s")
	eq(r.W.OnNetwork(), false, "no channel")
	ok(secs and secs <= 10, "listed within 10 s of opening the window, got " .. tostring(secs))
	-- the Helper's names take the places of the starter-name guesses: 9 to 14 and 25 to 27, never 1 to 8 of the list
	for _, n in ipairs(asked(w, r)) do
		local guess = false
		for i = 1, 8 do guess = guess or n == seeds[i] end
		ok(not guess, "no starter-name guess: " .. n .. " (" .. table.concat(asked(w, r), ", ") .. ")")
	end
	clean(w)
end)

test("helper cold start: with no Helper list the starter names are asked as before", function()
	local w, r, _, seeds = coldScene(false)
	local first = asked(w, r)
	for _, n in ipairs(first) do
		local starter = false
		for i = 1, 8 do starter = starter or n == seeds[i] end
		ok(starter or r.W.IsCreator(r.W.Key(n)), "only founders and the first 8 starter names, asked " .. n)
	end
	clean(w)
end)

test("helper cold start: two new riders do not ask the same first names of one age", function()
	local w = newWorld({ realm = REALM, joinFails = true })
	local entries = {}
	for i, n in ipairs(names("Hdrv", 60)) do entries[i] = { n, BASE + i } end
	local data = helperData(entries)
	local a = newRider(w, "Rider Alpha", nil, data, true)
	local b = newRider(w, "Rider Bravo", nil, data, true)
	w:advance(12) -- (the login round's time is over and there is still no channel)
	local function first(c)
		local out = {}
		for _, e in ipairs(c.W.KnownDrivers()) do
			if e.helper and not e.founder then out[#out + 1] = e.name end
			if #out == 8 then break end
		end
		return out
	end
	local qa, qb = first(a), first(b)
	eq(#qa, 8, "eight Helper drivers")
	ok(table.concat(qa, ", ") ~= table.concat(qb, ", "), "their first eight differ: " .. table.concat(qa, ", "))
	eq(table.concat(first(a), ", "), table.concat(qa, ", "), "one client keeps its order")
	clean(w)
end)

test("helper cold start: a driver usually on at this hour is asked before the other drivers this client has seen", function()
	local w = newWorld({ realm = REALM, joinFails = true })
	local list = names("Hdrv", 12)
	local entries = {}
	for i, n in ipairs(list) do entries[i] = { n, BASE + 900 - i * 10 } end
	local r = newRider(w, "Rider Habit", nil, helperData(entries), true)
	local at = r.env.time() - 100
	for i, n in ipairs(list) do
		r.W.db.seenDrivers[r.W.Key(n)] = { name = n, addr = n, at = at, ruleset = r.W.Ruleset(),
			hours = (i == 12) and string.rep("9", 24) or nil }
	end
	r.W.RINGS_LISTS_ON = false -- (no lighthouse question of the rings ahead of the round's first)
	ok(r.W.DriverUsuallyOn(r.W.Key(list[12]), r.env.time()), "set up: usually on")
	r.W.UI.Toggle()
	w:advance(3)
	eq(asked(w, r)[1], list[12], "the one usually on now is first")
	clean(w)
end)

test("helper cold start: a Helper name that bounced is not asked again this session", function()
	local w = newWorld({ realm = REALM, joinFails = true })
	local seeds = names("Hstar", 20)
	local entries = { { seeds[15], BASE + 900 }, { nameOf("Hdrv", 1), BASE + 800 } }
	local r = newRider(w, "Rider Bounce", seeds, helperData(entries), true)
	w:advance(30)
	r.W.UI.Toggle()
	w:advance(20)
	local function times(name)
		local n = 0
		for _, m in ipairs(msgs(w, "Q", r.player.name, "WHISPER")) do
			if m.target == name then n = n + 1 end
		end
		return n
	end
	for _, name in ipairs({ seeds[15], nameOf("Hdrv", 1) }) do
		eq(times(name), 1, name .. " was asked once and bounced")
	end
	w:advance(60)
	-- every back-off and the bounce row itself lapse (5 minutes, and 4 hours): the drop holds for the session
	for _, map in ipairs({ r.W.fallback.offlineUntil, r.W.fallback.bounced, r.W.fallback.qAt }) do
		for k in pairs(map) do map[k] = nil end
	end
	w:advance(900)
	for _, name in ipairs({ seeds[15], nameOf("Hdrv", 1) }) do
		eq(times(name), 1, name .. " is dropped for the session")
	end
	clean(w)
end)
