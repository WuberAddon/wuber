-- Tests for 2.6.5: the Wuber Helper's list as the cold-start seed. A new player with no channel used to ask the founders and
-- the same first 8 names of the starter list, 2 a round; a Helper driver who was also a starter name stayed a guess. With
-- no channel the Helper's drivers are now asked by how lately the Helper heard them (10-minute steps; inside a step each
-- client shuffles for itself), and a name that bounces is dropped until that driver is heard again.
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

-- 2.6.5 (spec A1): a channel that is joined but has told her about no driver must not take the head start away
test("helper cold start: a cold start in a joined, silent channel asks the same names in the same order as with no channel", function()
	local function run(silent)
		local w = newWorld({ realm = REALM })
		local seeds = names("Hstar", 30)
		for i = 25, 27 do -- (open drivers who are on no channel: it stays silent)
			local d = w:addClient(seeds[i], { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde", realm = REALM, allowMissing = true })
			d.refuseJoins = 99
			d:slash("/wuber drive on")
		end
		local entries = {} -- (one age step each, so the order is the Helper's and not a draw)
		for i = 25, 27 do entries[#entries + 1] = { seeds[i], BASE - 600 * (i - 25) } end
		for i = 9, 14 do entries[#entries + 1] = { seeds[i], BASE - 6000 - 600 * i } end
		w:advance(20)
		local r = newRider(w, "Rider Cold", seeds, helperData(entries), not silent)
		w:advance(30)
		r.W.UI.Toggle()
		w:advance(60)
		eq(r.W.OnNetwork(), silent, "the channel is joined only in the silent run")
		local out = table.concat(asked(w, r), ", ")
		clean(w)
		return out
	end
	local none = run(false)
	ok(none ~= "", "she asks somebody")
	eq(run(true), none, "the same names in the same order")
end)

test("helper cold start: with no Helper list the starter names are asked as before", function()
	local w, r, _, seeds = coldScene(false)
	-- 2.6.5 cold start: the list is walked 8 at a time from its head (it is built newest-seen first), each 8 in this client's
	-- own order, and a bounced name gives its place to the next one; in the first 8 (T2) the head's 3 oldest-seen give way
	-- to 3 names from this client's own place further down: her first 8 starter questions hold the list's first 5 and at
	-- most 3 names past its 8th, and the list's first 8 are all asked
	local at, guesses, firstEight, firstFive, past8 = {}, 0, 0, 0, 0
	for i, n in ipairs(seeds) do at[n] = i end
	for _, n in ipairs(asked(w, r)) do
		if not r.W.IsCreator(r.W.Key(n)) then
			local i = at[n]
			ok(i ~= nil, "only founders and starter names, asked " .. n)
			if i and i <= 8 then firstEight = firstEight + 1 end
			guesses = guesses + 1
			if guesses <= 8 and i then
				if i <= 5 then firstFive = firstFive + 1 end
				if i > 8 then past8 = past8 + 1 end
			end
		end
	end
	eq(firstFive, 5, "the list's first 5 are among her first 8 starter questions")
	ok(past8 <= 3, "at most 3 names past the list's 8th among them, got " .. past8)
	ok(guesses >= 8, "starter names asked: " .. guesses)
	eq(firstEight, 8, "the list's first 8 are all asked")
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

test("helper cold start: a Helper name that bounced is not asked again until she is heard again", function()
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
		eq(times(name), 1, name .. " is dropped")
	end
	-- heard again (a whisper from her): each is a Helper driver of this client once more
	local function listed(name)
		for _, e in ipairs(r.W.KnownDrivers()) do
			if e.key == r.W.Key(name) then return e.helper == true end
		end
		return false
	end
	for _, name in ipairs({ seeds[15], nameOf("Hdrv", 1) }) do
		ok(not listed(name), name .. " is off the Helper's list before she is heard")
		w:inject(name, r.W.Encode("B"), "WHISPER", r)
		ok(listed(name), name .. " is back once heard")
	end
	clean(w)
end)
