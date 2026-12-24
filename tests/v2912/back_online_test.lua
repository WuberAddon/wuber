-- 2.9.12: a driver who dropped offline while listed (a logout, another character, a lost connection) and is back is heard again.
-- The whisper that finds them gone says "No player named", which takes them off the list and leaves their word on the channel out
-- for 30 minutes: that is for drivers of another server, whom nobody here can whisper. A driver whose own word names my server is
-- not one of those. (2.9.14: anybody else is asked by whisper at their next word, 45 s after the bounce or later: listed again when the
-- whisper gets there. They were left out for 30 minutes, also those who had only logged out.) Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local TYPE, MINE, OTHER = "EU-PvE", 7401, 7402
local LOCK = "Lock Test"

---------------------------------------------------------------------------
-- One rider and a driver's words, given by hand
---------------------------------------------------------------------------
local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance" })
	T.settle(w)
	local real = r.env.UnitGUID
	r.env.UnitGUID = function(u) if u == "player" then return "Player-" .. MINE .. "-0A1B2C3D" end return real(u) end
	ok(r.W.SetRuleset(TYPE), "the rider's server type is known")
	return w, r
end
-- A driver's D. o: price, faction, code (server type), claim (server type and server), as they travel; false: said nothing
local function word(o)
	o = o or {}
	local f = { "Ratchet", "1413", "620", "380", tostring(o.price or 10000), "", "open", "1", "3", o.faction or "A", "2.9.11", "", "0", "0", "", "1" }
	for i = 17, 32 do f[i] = "" end
	f[29] = o.code == nil and "A" or o.code or ""
	f[32] = o.claim == nil and "A" .. MINE or o.claim or ""
	return "D~1~" .. table.concat(f, "~")
end
local function say(w, r, text) w:inject(LOCK, text, "CHANNEL", r, "WUBER", r.W.CHANNEL) w:advance(1) end
local function row(r) return r.W.drivers[r.W.Key(LOCK)] end
local function ask(w, r) r.W.SendTo(LOCK, "Q", "1") w:advance(2) end -- (the driver is not online: "No player named")
local function asked(w)
	local n = 0
	for _, e in ipairs(T.msgs(w, "Q", T.TESTCHAR, "WHISPER")) do if H.key(e.target) == H.key(LOCK) then n = n + 1 end end
	return n
end

test("back online 2912: a driver of my server who was gone is listed again at their first word on the channel", function()
	local w, r = rider()
	say(w, r, word())
	ok(row(r), "listed")
	ask(w, r)
	eq(row(r), nil, "gone at \"No player named\"")
	w:advance(300)
	eq(row(r), nil, "and stays gone while they say nothing")
	w:addBot(LOCK) -- (online again)
	say(w, r, word())
	ok(row(r), "back: listed at the first word")
	w:advance(120)
	ok(row(r), "and stays listed")
	T.clean(w)
end)

test("back online 2912: a driver of my server who is really offline does not flap: gone at the bounce, never back by themselves", function()
	local w, r = rider()
	local C = r.W.Key(LOCK)
	r.W.UI.Show("home")
	say(w, r, word())
	ask(w, r)
	say(w, r, word()) -- (their last word, overtaken by the bounce: one more look, no more)
	local flips, was, before, since = 0, row(r) ~= nil, asked(w), nil
	for s = 1, 1800 do
		w:advance(1)
		local is = r.W.drivers[C] ~= nil
		if is ~= was then flips, was = flips + 1, is if not is then since = s end end
	end
	eq(row(r), nil, "not listed")
	ok(flips <= 1, "they went once and never came back (changes: " .. flips .. ")")
	ok(not since or since <= 700, "within a row's life (" .. tostring(since) .. " s)")
	ok(asked(w) - before <= 6, "and are hardly asked in half an hour (" .. (asked(w) - before) .. " questions)")
	T.clean(w)
end)

for _, c in ipairs({
	{ "of the other faction", { faction = "H" } },
	{ "of another server and another server type", { code = "B", claim = "B" .. OTHER } },
	{ "below the lowest fare", { price = 1 } },
}) do
	test("back online 2912: a driver " .. c[1] .. " stays out as before", function()
		local w, r = rider()
		if c[2].claim ~= nil and c[2].code ~= "B" then -- (listed at first, until the bounce)
			say(w, r, word(c[2]))
		else
			say(w, r, word())
			ok(row(r), "listed on a word that fits")
		end
		if row(r) then ask(w, r) end
		eq(row(r), nil, "gone")
		ok(r.W.fallback.rejected[r.W.Key(LOCK)], "and left out")
		w:addBot(LOCK, { faction = "Alliance" })
		for _ = 1, 5 do
			w:advance(300)
			say(w, r, word(c[2]))
			eq(row(r), nil, "their word on the channel lists nobody")
		end
		T.clean(w)
	end)
end

for _, c in ipairs({
	{ "of another server with my server type", { claim = "A" .. OTHER } },
	{ "who names no server", { claim = false } },
	{ "who names neither server nor server type", { code = false, claim = false } },
}) do
	test("back online 2912: a driver " .. c[1] .. " is listed again when a whisper gets there, not on their word alone", function()
		local w, r = rider()
		say(w, r, word(c[2]))
		if row(r) then ask(w, r) end
		eq(row(r), nil, "gone")
		w:advance(50)
		local before = asked(w)
		say(w, r, word(c[2]))
		eq(asked(w) - before, 1, "their next word: asked")
		w:advance(20)
		eq(row(r), nil, "nobody there: not listed")
		w:advance(300)
		w:addBot(LOCK, { faction = "Alliance" })
		say(w, r, word(c[2]))
		eq(row(r), nil, "on again: their word alone lists nobody yet")
		w:advance(12)
		ok(row(r), "the whisper did not bounce: listed again")
		eq(asked(w) - before, 2, "with one more question")
		T.clean(w)
	end)
end

---------------------------------------------------------------------------
-- Whole clients: a driver drops offline without closing, comes back and opens; the other drivers must hear them again
---------------------------------------------------------------------------
local function client(w, name, ver, driver, saved)
	local o = { light = true, driver = driver, realm = "", saved = saved }
	if ver ~= "now" then o.addonDirs, o.version = { Wuber = (assert(release("v" .. ver))) }, ver end
	local c = Swarm.addClient(w, name, o)
	local real = c.env.UnitGUID
	c.env.UnitGUID = function(u) if u == "player" then return "Player-" .. MINE .. "-0A1B2C3D" end return real(u) end
	w:advance(2)
	ok(c.W.SetRuleset(TYPE), name .. " knows the server type")
	if driver then
		c.W.SetLocalDriver(function()
			if c.W.Char().drive ~= true then return nil end
			return { dest = "Orgrimmar", mapID = c.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5, price = 10000,
				service = c.W.Me(), state = "open", team = 3, seats = 4 }
		end)
	end
	return c
end
-- Seconds from the driver opening again until other hears them first-hand (nil: not in 60 s); left: other had left them out.
local function relog(verOther, verLock)
	local w = T.newWorld({ seed = 1, frameStep = 1, realm = "" })
	Swarm.fastClock(w)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local other = client(w, "Other Test", verOther, true)
	other.W.SetDriving(true)
	w:advance(20)
	local d = client(w, LOCK, verLock, true)
	d.W.SetDriving(true)
	w:advance(200)
	local key = other.W.Key(LOCK)
	ok(other.W.drivers[key], "listed at first")
	w:closeClient(d, true)
	w:advance(300)
	eq(other.W.drivers[key], nil, "gone")
	local left = other.W.fallback.rejected[key] ~= nil
	d = client(w, LOCK, verLock, true)
	d.W.SetDriving(true)
	local took
	for s = 1, 60 do
		w:advance(1)
		local r = other.W.drivers[key]
		if r and not r.told then took = s break end
	end
	eq(#w.errors, 0, "no Lua error: " .. tostring(w.errors[1]))
	return took, left
end
-- A shallow checkout (the hosted one) has no release tags: what needs an older version says so and is played on a full clone.
local function have(...)
	for _, ver in ipairs({ ... }) do
		if not release("v" .. ver) then print("SKIP back online 2912: v" .. ver .. " is not in this clone (shallow checkout?)") return false end
	end
	return true
end
for _, ver in ipairs({ "now", "2.9.11", "2.9.6" }) do
	test("back online 2912: an open driver hears one of version " .. ver .. " again who dropped offline and is back", function()
		if ver ~= "now" and not have(ver) then return end
		local took, left = relog("now", ver)
		ok(left, "the bounce was noted")
		ok(took and took <= 20, "listed first-hand within 20 s (" .. tostring(took) .. ")")
	end)
end
test("back online 2912: beside 2.8.2 nothing changes: it names no server, and an older client reads this version as before", function()
	if not have("2.8.2", "2.9.6", "2.9.11") then return end
	local took, left = relog("now", "2.8.2")
	ok(left, "the bounce was noted")
	eq(took, nil, "a driver who names no server is left out on the channel as before")
	for _, old in ipairs({ "2.8.2", "2.9.6", "2.9.11" }) do
		local _, was = relog(old, "now")
		ok(was, old .. ": leaves a driver out after a bounce, as it did")
	end
end)
