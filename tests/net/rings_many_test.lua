-- Rings build: the many-clients proof that the switch OFF changes nothing.
-- One seeded scene of many light clients (tests/lib/swarm.lua) is played twice with the same seed: once with the addon as it
-- is (every switch off) and once with the addon stripped of the build (tests/lib/rings.lua R.strip: every hook line blank,
-- every ring file empty). Every addon message (time, sender, chat type, target, kind, text, result) and the end state must
-- be identical, crashed clients included, and so must the pending timers. The proof is proved: the stripped pass is shown to
-- be stripped and the off pass not; a planted extra message and a planted change of saved data must each be found and
-- named; and the same scene with the switches ON must play differently and really form rings, or the scene does not touch
-- the hooks at all.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local function lib() return dofile(T.dir .. "/lib/swarm.lua")(H) end

-- The scene: PLAYERS light clients on the founders' realm, 70% of them refused the channel (they find drivers by whisper
-- only), drivers open, change place, close and open again, half of them crash without a word, riders look, the founder is
-- online. Sized for about 15 s for both passes together (the figure is printed, never asserted: a busy PC must not fail a
-- correct proof).
local SCENE = { players = 50, minutes = 10, warm = 2, seed = 4, driverShare = 0.06, riderShare = 0.12, stay = 6, look = 2,
	noChannel = 0.7, mode = "refused", crashShare = 0.5, founder = true, keepLog = true }

-- scripted actors on top of the scenario: an open driver moves to another place every 150 s, another one closes and opens
-- again 40 s later every 200 s (the first ones at 330 s and 400 s: rings need a few minutes to form)
local function actors()
	local moves, closes = 0, 0
	return {
		{ every = 150, start = 330, fn = function(scn)
			local list = {}
			for _, c in ipairs(scn.open) do if c.alive and c.swarmRole == "driver" then list[#list + 1] = c end end
			if #list == 0 then return end
			local c = list[scn.rng.int(1, #list)]
			moves = moves + 1
			scn.w:placePlayer(c.player, scn.places[scn.rng.int(1, #scn.places)].spot)
		end },
		{ every = 200, start = 400, fn = function(scn)
			local list = {}
			for _, c in ipairs(scn.open) do if c.alive and c.swarmRole == "driver" then list[#list + 1] = c end end
			if #list == 0 then return end
			local c = list[scn.rng.int(1, #list)]
			closes = closes + 1
			c.W.SetDriving(false)
			scn.w:after(40, function() if c.alive then c.W.SetDriving(true) end end, c, "scene reopen")
		end },
	}
end

-- The end state of every client the scene made, the crashed ones too (the world forgets a client that closed): its name, the
-- sorted keys of its W.drivers and a digest of its saved data.
local function snapshotAll(list)
	local out = {}
	for _, c in ipairs(list) do
		local keys = {}
		for k in pairs(c.W and c.W.drivers or {}) do keys[#keys + 1] = k end
		table.sort(keys)
		out[#out + 1] = { name = c.player.name, drivers = table.concat(keys, ","), db = R.digest(c.env.WuberDB) }
	end
	return out
end

-- A strip that also counts the hook lines it blanks (once per file, whatever the number of clients).
local function countingStrip(counter)
	local seen = {}
	return function(addon, file, text)
		local out = R.strip(addon, file, text)
		if addon == "Wuber" and not seen[file] and not R.isRingFile(file) then
			seen[file] = true
			local a, b = {}, {}
			for line in (text .. "\n"):gmatch("([^\n]*)\n") do a[#a + 1] = line end
			for line in (out .. "\n"):gmatch("([^\n]*)\n") do b[#b + 1] = line end
			for i = 1, #a do
				if a[i] ~= b[i] and b[i] == "" and a[i]:find("W%.RINGS_[A-Z_]*ON") then counter.hooks = counter.hooks + 1 end
			end
		end
		return out
	end
end

-- One pass of the scene. rewrite: a source change for every client; rings: false / true / "lists" (the lib's switches);
-- scene: a table of changes to SCENE. Returns what is compared and what is only counted: also how many clients had the
-- ring module loaded (its constants table K exists) and how many had it empty.
local function pass(rewrite, rings, scene)
	local Swarm = lib()
	local o = {}
	for k, v in pairs(SCENE) do o[k] = v end
	for k, v in pairs(scene or {}) do o[k] = v end
	o.actors = actors()
	o.rewrite = rewrite
	o.rings = rings
	local all, loaded, empty = {}, 0, 0
	o.setup = function(_, c)
		all[#all + 1] = c
		local mod = c.W.Mod("Net.Rings")
		if mod and mod.K ~= nil then loaded = loaded + 1 else empty = empty + 1 end
	end
	local t0 = os.clock()
	local M, scn = Swarm.simulate(o)
	local out = { traffic = R.traffic(scn.w), snapshot = snapshotAll(all), json = Swarm.toJson(M), cpu = os.clock() - t0,
		clients = #scn.A.recs, crashed = scn.crashed, metrics = M, timers = #scn.w.timers, ringLoaded = loaded, ringEmpty = empty }
	scn.w = nil
	collectgarbage("collect")
	return out
end

-- What differs between two passes, as lines ("" first when nothing does): the first differing message, the first
-- differing client end state, the measurements.
local function differences(a, b)
	local out = {}
	local d = R.firstDiff(a.traffic, b.traffic)
	if d ~= "" then out[#out + 1] = "first differing message: " .. d end
	for i = 1, math.max(#a.snapshot, #b.snapshot) do
		local x, y = a.snapshot[i], b.snapshot[i]
		if not x or not y then out[#out + 1] = "client " .. i .. " exists in one pass only" break end
		if x.name ~= y.name then out[#out + 1] = "client " .. i .. " is " .. x.name .. " / " .. y.name break end
		if x.drivers ~= y.drivers then out[#out + 1] = x.name .. ": W.drivers keys differ" break end
		if x.db ~= y.db then out[#out + 1] = x.name .. ": saved data differs" break end
	end
	if a.json ~= b.json then out[#out + 1] = "the measurements differ" end
	if a.timers ~= b.timers then out[#out + 1] = "pending timers differ: " .. a.timers .. " / " .. b.timers end
	return out
end

-- the two passes of the proof, played once and used by two tests
local both
local function offAndStripped()
	if both then return both end
	local counter = { hooks = 0 }
	local off = pass(R.keep, false)
	local stripped = pass(countingStrip(counter), false)
	both = { off = off, stripped = stripped, hooks = counter.hooks }
	return both
end

test("rings off = unchanged: many clients, as the code is and stripped, the same messages in the same order", function()
	local p = offAndStripped()
	local diffs = differences(p.off, p.stripped)
	eq(table.concat(diffs, "\n"), "", "the two passes")
	ok(#p.off.traffic == #p.stripped.traffic and #p.off.traffic > 1000, "enough messages to mean something: " .. #p.off.traffic)
	ok(p.off.clients >= 50, "enough clients: " .. p.off.clients)
	-- the two passes really differ in what was loaded: the off pass has the ring module in every client, the stripped pass in none
	ok(p.off.ringLoaded == p.off.clients and p.off.ringEmpty == 0, "off pass: every client has the ring module loaded (" .. p.off.ringLoaded .. " of " .. p.off.clients .. ")")
	ok(p.stripped.ringEmpty == p.stripped.clients and p.stripped.ringLoaded == 0, "stripped pass: no client has the ring module (" .. p.stripped.ringEmpty .. " of " .. p.stripped.clients .. " empty)")
	ok(p.hooks > 0, "the stripped pass blanked hook lines: " .. tostring(p.hooks))
	ok(#p.off.snapshot >= p.off.clients, "the end state of every client is compared, the crashed ones too: " .. #p.off.snapshot)
	local sent = {}
	for _, line in ipairs(p.off.traffic) do
		local kind = line:match("^[^|]*|[^|]*|[^|]*|[^|]*|([^|]*)|")
		sent[kind or "?"] = (sent[kind or "?"] or 0) + 1
	end
	ok((sent.D or 0) + (sent.Q or 0) + (sent.X or 0) > 100, "the scene sends discovery whispers")
	print(string.format("      many clients: %d clients (%d crashed), %d messages compared, %d end states, %d hook lines blanked, %d pending timers, %.1f s + %.1f s (clock)",
		p.off.clients, p.off.crashed, #p.off.traffic, #p.off.snapshot, p.hooks, p.off.timers, p.off.cpu, p.stripped.cpu))
end)

-- A temporary copy of the addon in which one line breaks the rule: it sends one extra whisper with the switch off. The
-- line carries the switch, so the stripped copy loses it, and the proof has to see the difference.
local function planted(addon, file, text)
	if addon == "Wuber" and file:gsub("\\", "/") == "Net/Inbox.lua" then
		return text .. "\nif not W.RINGS_ON then C_Timer.After(75, function() C_ChatInfo.SendAddonMessage(\"WUBER\", \"Z~planted\", \"WHISPER\", \"Nobody Home\") end) end -- rings\n"
	end
	return text
end

-- The same, but nothing is sent: the line writes a mark into the saved data of the client, with the switch off.
local function plantedData(addon, file, text)
	if addon == "Wuber" and file:gsub("\\", "/") == "Net/Inbox.lua" then
		return text .. "\nif not W.RINGS_ON then C_Timer.After(30, function() if W.db then W.db.plantedMark = 1 end end) end -- rings\n"
	end
	return text
end

-- the small scene of the two plant tests; its stripped pass and its plain pass are played once for both
local SMALL = { players = 24, minutes = 3, warm = 1, driverShare = 0.15, riderShare = 0.3 }
local smallBase
local function smallPasses()
	if not smallBase then smallBase = { stripped = pass(R.strip, false, SMALL), off = pass(R.keep, false, SMALL) } end
	return smallBase
end

test("rings off = unchanged: many clients, a planted extra whisper is found and the first differing message is named", function()
	local a = pass(planted, false, SMALL)
	local b = smallPasses().stripped
	local diffs = differences(a, b)
	ok(#diffs > 0, "the comparison fails")
	ok(diffs[1] and diffs[1]:find("first differing message", 1, true), "it names the first differing message")
	ok(diffs[1] and diffs[1]:find("Z~planted", 1, true), "and the message is the planted whisper: " .. tostring(diffs[1]))
	-- the same pass without the plant is clean (the pair of runs itself is sound)
	eq(table.concat(differences(smallPasses().off, b), "\n"), "", "without the plant the same two passes agree")
end)

test("rings off = unchanged: many clients, a planted change of saved data alone (no message) is found and named", function()
	local a = pass(plantedData, false, SMALL)
	local b = smallPasses().stripped
	local diffs = differences(a, b)
	ok(#diffs > 0, "the comparison fails")
	eq(R.firstDiff(a.traffic, b.traffic), "", "no message differs: the plant sends nothing")
	local text = table.concat(diffs, "\n")
	ok(text:find("saved data differs", 1, true) ~= nil, "it names the saved data: " .. text)
end)

test("rings on: the same scene with the switches ON plays differently, so the scene does exercise the hooks", function()
	local p = offAndStripped()
	local on = pass(R.keep, "lists")
	local n, first = 0, nil
	local limit = math.max(#on.traffic, #p.off.traffic)
	for i = 1, limit do
		if on.traffic[i] ~= p.off.traffic[i] then
			n = n + 1
			first = first or ("message " .. i .. "\n  off: " .. tostring(p.off.traffic[i]) .. "\n  on:  " .. tostring(on.traffic[i]))
		end
	end
	ok(n > 0, "at least one whisper differs with the switches on")
	-- the scene must really form rings and homes with the switches on (the clients are at or above the version floor), or
	-- "plays differently" would only mean the sending limit changed
	ok((on.metrics.ringMax or 0) > 0, "rings formed: the largest ring an open driver had is " .. tostring(on.metrics.ringMax))
	ok((on.metrics.homes or 0) > 0, "riders got a home with the lists on: " .. tostring(on.metrics.homes))
	print(string.format("      rings in the scene: largest ring %s, riders with a home %s", tostring(on.metrics.ringMax), tostring(on.metrics.homes)))
	print(string.format("      switches on: %d messages against %d; %d lines differ in place; first: %s", #on.traffic, #p.off.traffic, n, first or "-"))
end)
