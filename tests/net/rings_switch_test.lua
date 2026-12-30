-- Tests of the rings switch (the first part of the rings build; later parts add their own test files):
--   a. the switch is a boolean, off, with no setting, slash command or saved value
--   b. the hook guard: outside the six ring files, a line that mentions the switch or a ring module is ONE complete
--      "if W.RINGS_ON ... end -- rings" line; inside them nothing is shown to a player and nothing runs at load
--   c. off = unchanged: the addon as it is (switch off) and the addon with the build stripped away send the same
--      messages at the same times and end with the same saved data, in five classic scenarios
--   d. with the switch ON the client still loads and, while the ring files are empty, sends the same messages
-- Helpers: tests/lib/rings.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local ANITA, BOB, TESTCHAR = T.ANITA, T.BOB, T.TESTCHAR

-- (i) a driver opens on a working channel and a rider sees her
local function sceneOpen(w, co)
	local d = R.driver(w, ANITA, co)
	local r = R.rider(w, TESTCHAR, co)
	T.settle(w)
	T.goOnline(d)
	w:advance(30)
	return { sees = r.W.drivers["anita lift"] ~= nil, via = r.W.drivers["anita lift"] and r.W.drivers["anita lift"].via }
end

-- (ii) the whisper fallback: rider and driver in different channel copies, the rider knows her name
local function sceneFallback(w, co)
	local d = R.driver(w, ANITA, co)
	local r = R.rider(w, TESTCHAR, co)
	w:splitChannel(r, "lonely")
	local at = r.env.time()
	r.W.db.seenDrivers = { [r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = at - 10 } }
	T.settle(w)
	T.goOnline(d)
	w:advance(20)
	r.W.Ping()
	w:advance(120)
	local x = r.W.drivers["anita lift"]
	return { sees = x ~= nil, via = x and x.via }
end

-- (iii) names passed on with K between three clients
local function sceneGossip(w, co)
	local dan = R.driver(w, "Dan Driver", co)
	local olive = R.rider(w, "Olive Rider", { rewrite = co.rewrite, saved = { Wuber = { favs = { ["newt rider"] = true } } } })
	local newt = R.rider(w, "Newt Rider", { rewrite = co.rewrite, channelCopy = "realm5" })
	T.settle(w)
	T.goOnline(dan)
	w:advance(5)
	newt.W.Ping()
	w:advance(10)
	local x = newt.W.drivers["dan driver"]
	return { oliveSees = olive.W.drivers["dan driver"] ~= nil, newtSees = x ~= nil, via = x and x.via }
end

-- (iv) a full ride: request, accept, stages, paid, rating
local function sceneRide(w, co)
	local d = R.driver(w, ANITA, co)
	local r = R.rider(w, TESTCHAR, co)
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(3)
	local states = { r.W.ride and r.W.ride.state }
	w:group({ ANITA, TESTCHAR })
	w:move(TESTCHAR, "Ratchet")
	w:advance(3)
	states[#states + 1] = r.W.ride and r.W.ride.state
	if w:openTrade(r, d) then
		w:tradeMoney(r, 10000)
		w:tradeAccept(r)
		w:tradeAccept(d)
	end
	w:advance(3)
	states[#states + 1] = r.W.ride and r.W.ride.state
	r.W.Rate(5)
	w:advance(3)
	return { requested = ride ~= nil, states = states, trips = r.env.WuberDB.rides and #r.env.WuberDB.rides or 0 }
end

-- (v) a driver who closes, a driver who logs out without closing, and a rider's whisper that bounces
local function sceneLeave(w, co)
	local d1 = R.driver(w, ANITA, co)
	local d2 = R.driver(w, BOB, co)
	local r = R.rider(w, TESTCHAR, co)
	T.settle(w)
	T.goOnline(d1)
	T.goOnline(d2)
	w:advance(10)
	local before = { r.W.drivers["anita lift"] ~= nil, r.W.drivers["bob stone"] ~= nil }
	T.goOffline(d1)
	w:advance(5)
	w:logout(d2)
	r.W.Ping()
	w:advance(30)
	r.W.RequestRide("bob stone")
	w:advance(30)
	return { before = before, anita = r.W.drivers["anita lift"] ~= nil, bob = r.W.drivers["bob stone"] ~= nil,
		bounced = w.failedAddonWhispers or 0 }
end

-- (vi) the readers of the driver table that sit outside Core/Net: the booking list, the rival count, the other-addon list,
-- the bounty pin and the watch, all asked while a driver is open (Net/DriverList, Drive/Log, Net/Provider, Net/Bounty, Net/Favourites)
local function sceneReaders(w, co)
	local d = R.driver(w, ANITA, co)
	local r = R.rider(w, TESTCHAR, co)
	T.settle(w)
	T.goOnline(d)
	w:advance(20)
	local open = r.W.DriverList.OpenFor(d.W.Me and d.W.Dest and d.W.Dest() or "Ratchet", 1000000)
	local api = r.env.WuberAPI and r.env.WuberAPI.Drivers and r.env.WuberAPI.Drivers() or {}
	local pin, why = r.W.Bounty.Pin("Ratchet", 10000)
	local pin2, why2 = r.W.Bounty.Pin("Orgrimmar", 10000)
	local watch = r.W.ToggleWatch("Ratchet")
	local plan = r.W.Booking.Plan("Ratchet", 1000000)
	w:advance(30)
	return { open = #open, api = #api, rivals = r.W.Drive and r.W.Drive.Rivals and r.W.Drive.Rivals(), pin = tostring(pin) .. tostring(why),
		pin2 = tostring(pin2) .. tostring(why2), watch = watch, planned = #plan.drivers }
end

local function problems(list) return table.concat(list, "\n") end

---------------------------------------------------------------------------
-- a. the switch
---------------------------------------------------------------------------

test("rings switch: both switches are on as shipped, and the version floor is 2.6.4", function()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR)
	eq(c.W.RINGS_ON, true, "the first switch is on by default")
	eq(c.W.RINGS_LISTS_ON, true, "the second switch is on by default")
	eq(c.W.Mod("Net.Rings").on(), true, "Net.Rings.on() says so")
	eq(c.W.Mod("Net.RingList").on(), true, "Net.RingList.on() says so")
	eq(c.W.Mod("Net.Rings").K.MIN_VER, "2.6.4", "the first release that speaks rings")
	T.clean(w)
end)

test("rings switch: R.off loads a client with both switches off", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.off })
	eq(c.W.RINGS_ON, false, "the first switch")
	eq(c.W.RINGS_LISTS_ON, false, "the second switch")
	eq(c.W.Mod("Net.Rings").on(), false, "Net.Rings.on() says so")
	T.clean(w)
end)

test("rings switch: no setting, slash command or saved value changes it", function()
	-- the source text: the switch is named only by its definition, by hook lines and inside the ring files
	local files, root = R.wuberFiles()
	local named, mentionsInUI = 0, {}
	for _, rel in ipairs(files) do
		local text = R.readFile(root .. "/" .. rel)
		if not R.isRingFile(rel) then
			for line in (text .. "\n"):gmatch("([^\n]*)\n") do
				if line:find("RINGS_ON", 1, true) then named = named + 1 end
			end
			-- no setting row, slash command or saved default talks about rings
			-- (a one-line hook is not a setting: the /reload guard in UI/Commands.lua is made of hooks only)
			if rel:find("^UI/Settings/") or rel == "UI/Commands.lua" or rel == "Drive/Commands.lua" then
				local rest = {}
				for line in (text .. "\n"):gmatch("([^\n]*)\n") do if not R.isHookLine(line) then rest[#rest + 1] = line end end
				local plain = table.concat(rest, "\n"):lower()
				if plain:find("rings_on", 1, true) or plain:find("ringson", 1, true) then mentionsInUI[#mentionsInUI + 1] = rel end
			end
		end
	end
	eq(#mentionsInUI, 0, "no settings or command file mentions the switch: " .. table.concat(mentionsInUI, ", "))
	local base = R.readFile(root .. "/Core/Base.lua")
	local defs = select(2, base:gsub("\nW%.RINGS_ON = true", ""))
	eq(defs, 1, "one definition line in Core/Base.lua")
	local defaults = base:match("W%.DEFAULTS%s*=%s*(%b{})") or ""
	ok(not defaults:lower():find("rings_on", 1, true), "no default in W.DEFAULTS")
	-- the running addon: a slash command does not change it, and no saved value appears
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR)
	T.settle(w)
	for _, cmd in ipairs({ "rings", "rings off", "ringsoff", "rings 0", "RINGS_ON false" }) do
		pcall(c.W.SlashCommand, cmd)
		eq(c.W.RINGS_ON, true, "still on after /wuber " .. cmd)
	end
	w:advance(5)
	for k in pairs(c.env.WuberDB) do
		ok(not tostring(k):lower():find("ringso", 1, true) and tostring(k):lower() ~= "rings", "no saved key " .. tostring(k))
	end
end)

test("rings helpers: R.on switches the client on, and fails loudly unless the definition line is there exactly once", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	eq(c.W.RINGS_ON, true, "the client loaded with the switch on")
	eq(c.W.Mod("Net.Rings").on(), true, "Net.Rings.on() says so")
	T.clean(w)
	local text = "line\nW.RINGS_ON = false -- x\nmore\n"
	eq(R.on("Wuber", "Core\\Base.lua", text), "line\nW.RINGS_ON = true -- x\nmore\n", "the one line, nothing else")
	eq(R.on("Wuber", "Net/Inbox.lua", text), text, "another file is left alone")
	eq(R.on("Moo", "Core/Base.lua", text), text, "another addon is left alone")
	ok(not pcall(R.on, "Wuber", "Core/Base.lua", "nothing here\n"), "no definition line: an error")
	ok(not pcall(R.on, "Wuber", "Core/Base.lua", text .. text), "two definition lines: an error")
	ok(not pcall(R.on, "Wuber", "Core/Base.lua", "  W.RINGS_ON = false\n"), "an indented line is not the definition")
end)

test("rings helpers: R.onAll turns on every switch definition, R.onLists is the same", function()
	local text = "a\nW.RINGS_ON = false -- one\nW.RINGS_LISTS_ON = false\nb\n"
	eq(R.onAll("Wuber", "Core/Base.lua", text), "a\nW.RINGS_ON = true -- one\nW.RINGS_LISTS_ON = true\nb\n", "both lines")
	eq(R.onLists, R.onAll, "the alias")
	eq(R.onAll("Wuber", "Net/Inbox.lua", text), text, "another file is left alone")
	ok(not pcall(R.onAll, "Wuber", "Core/Base.lua", "nothing here\n"), "no definition line: an error")
	eq(R.onAll("Wuber", "Core/Base.lua", "if W.RINGS_ON then X() end -- rings\n  W.RINGS_ON = false\nW.RINGS_ON = false\n"),
		"if W.RINGS_ON then X() end -- rings\n  W.RINGS_ON = false\nW.RINGS_ON = true\n", "only whole definition lines")
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.onAll })
	eq(c.W.RINGS_ON, true, "a client loaded with it has the switch on")
	T.clean(w)
end)

test("rings helpers: R.strip empties the ring files and blanks hook lines, and keeps line numbers and the definition", function()
	for _, f in ipairs(R.RING_FILES) do eq(R.strip("Wuber", f:gsub("/", "\\"), "local x = 1"), "", f .. " is an empty chunk") end
	local text = "a\nif W.RINGS_ON then X() end -- rings\nb\n\tif W.RINGS_ON and Y() then return end -- rings\nc"
	eq(R.strip("Wuber", "Net/Inbox.lua", text), "a\n\nb\n\nc", "hook lines blank, the others stay")
	local base = "W.RINGS_ON = false -- the definition\nW.RINGS_LISTS_ON = false\nif W.RINGS_ON then X() end -- rings\nlocal y = W.RINGS_ON\nz = 1"
	eq(R.strip("Wuber", "Core/Base.lua", base), "W.RINGS_ON = false -- the definition\nW.RINGS_LISTS_ON = false\n\n\nz = 1",
		"Core/Base.lua keeps its definition lines and loses every other line naming a switch")
	eq(R.strip("Moo", "Net/Rings.lua", "x"), "x", "another addon is left alone")
	eq(R.compose(R.strip, R.on)("Wuber", "Net/Inbox.lua", "if W.RINGS_ON then X() end -- rings"), "", "R.compose applies in order")
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.strip })
	eq(c.W.Mod("Net.Rings").on, nil, "a stripped client has no ring module")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- b. the hook guard
---------------------------------------------------------------------------

test("rings hook guard: every line outside the ring files that mentions the switch or a ring module is a one-line hook", function()
	local files, root = R.wuberFiles()
	ok(#files > 150, "scanned the addon: " .. #files .. " files")
	local bad, hooks, rings = {}, 0, 0
	for _, rel in ipairs(files) do
		local text = R.readFile(root .. "/" .. rel)
		if R.isRingFile(rel) then rings = rings + 1
		else
			for _, p in ipairs(R.hookProblems(rel, text)) do bad[#bad + 1] = p end
			for line in (text .. "\n"):gmatch("([^\n]*)\n") do if R.isHookLine(line) then hooks = hooks + 1 end end
		end
	end
	eq(rings, #R.RING_FILES, "the ring files exist (" .. #R.RING_FILES .. ")")
	eq(problems(bad), "", "lines that are not hooks (" .. hooks .. " hooks seen)")
end)

test("rings hook guard: it fails on a bad hook, and passes a good one (fixtures, not code)", function()
	local good = {
		"if W.RINGS_ON then W.Mod(\"Net.Rings\").tick() end -- rings",
		"\tif W.RINGS_ON and W.Mod(\"Net.RingGuard\").heard(kind, sender, f) then return end -- rings",
		"\t\tif W.RINGS_ON then local m = W.Mod(\"Net.RingList\") if m.x then m.x() end end -- rings",
		"if W.RINGS_LISTS_ON and (a or b) then X() end -- rings",
		"if W.RINGS_ON and not W.Mod(\"Net.Rings\").quiet() then return end -- rings",
	}
	for _, line in ipairs(good) do
		local ok1, why = R.isHookLine(line)
		ok(ok1, "good hook passes: " .. line .. " (" .. tostring(why) .. ")")
		eq(#R.hookProblems("Net/Inbox.lua", line .. "\n"), 0, "no problem in a file with it")
	end
	local bad = {
		{ "a two-line hook", "if W.RINGS_ON then\n\tW.Mod(\"Net.Rings\").tick()\nend -- rings\n" },
		{ "an edit outside a hook", "local r = W.RINGS_ON\n" },
		{ "a ring module used with no if", "W.Mod(\"Net.RingList\").build(x)\n" },
		{ "no -- rings mark", "if W.RINGS_ON then X() end\n" },
		{ "a second statement after the hook", "if W.RINGS_ON then X() end Y() -- rings\n" },
		{ "two ifs on one line", "if W.RINGS_ON then X() end if Z then Y() end -- rings\n" },
		{ "a hook that is not an if", "W.RINGS_ON = true -- rings\n" },
		{ "the switch set outside Core/Base.lua", "W.RINGS_ON = false\n" },
		{ "an if that is not closed", "if W.RINGS_ON then X() -- rings\n" },
		{ "a comment that names the switch", "-- see W.RINGS_ON\n" },
		{ "an else branch runs with the switch off", "if W.RINGS_ON then X() else Y() end -- rings\n" },
		{ "an elseif branch", "if W.RINGS_ON then X() elseif Z then Y() end -- rings\n" },
		{ "an or in the condition", "if W.RINGS_ON or Z() then X() end -- rings\n" },
		{ "an or after an and", "if W.RINGS_ON and A or B then X() end -- rings\n" },
		{ "a comparison in place of 'then'", "if W.RINGS_ON==false then X() end -- rings\n" },
		{ "a condition that does not start with the switch", "if Z() and W.RINGS_ON then X() end -- rings\n" },
	}
	for _, b in ipairs(bad) do
		ok(#R.hookProblems("Net/Inbox.lua", b[2]) > 0, "fails: " .. b[1])
	end
	eq(#R.hookProblems("Core/Base.lua", "W.RINGS_ON = false -- the switch\n"), 0, "the definition line in Core/Base.lua is allowed")
	ok(#R.hookProblems("Core/Base.lua", "if W.RINGS_ON then\nend -- rings\n") > 0, "but Core/Base.lua has no other exception")
	-- Core/Base.lua takes definition lines only: a hook there would never be stripped
	eq(#R.hookProblems("Core/Base.lua", "W.RINGS_LISTS_ON = false -- a second switch\n"), 0, "a second definition line is allowed")
	ok(#R.hookProblems("Core/Base.lua", "if W.RINGS_ON then X() end -- rings\n") > 0, "a hook in Core/Base.lua fails")
	eq(#R.hookProblems("Core/Base.lua", "W.RINGS_ON = true -- as shipped\n"), 0, "the definition line may say true")
	ok(#R.hookProblems("Core/Base.lua", "W.RINGS_ON = nil\n") > 0, "a switch set to anything but true or false fails")
	ok(#R.hookProblems("Core/Base.lua", "local x = W.RINGS_ON\n") > 0, "any other line naming the switch in Core/Base.lua fails")
	ok(#R.hookProblems("Core/Base.lua", "  W.RINGS_ON = false\n") > 0, "an indented definition is not the definition")
	ok(#R.hookProblems("Net/Inbox.lua", "W.RINGS_LISTS_ON = false\n") > 0, "a definition line elsewhere fails")
	ok(R.isHookLine("if W.RINGS_LISTS_ON then X() end -- rings"), "a hook on the second switch is a hook")
end)

test("rings hook guard: the ring files show nothing to a player and run nothing at load", function()
	local _, root = R.wuberFiles()
	local all = {}
	for _, rel in ipairs(R.RING_FILES) do
		local text = R.readFile(root .. "/" .. rel)
		ok(text, rel .. " exists")
		for _, p in ipairs(R.ringFileProblems(rel, text)) do all[#all + 1] = p end
		for _, p in ipairs(R.loadProbe(rel, text)) do all[#all + 1] = p end
	end
	eq(problems(all), "", "ring file problems")
end)

test("rings hook guard: it fails on a ring file that shows text or does something at load (fixtures)", function()
	local shows = {
		"W.Print(\"hello\")", "local f = CreateFrame(\"Frame\")", "local s = W.L[\"Hello\"]", "local s = W.Lf(\"x\", 1)",
		"W.UI.Toast(\"x\", \"info\")", "frame:SetText(\"x\")", "print(\"x\")", "local s = W.Plural(1, \"a\", \"b\")",
	}
	for _, line in ipairs(shows) do
		ok(#R.ringFileProblems("Net/RingList.lua", line .. "\n") > 0, "shown text is found: " .. line)
	end
	eq(#R.ringFileProblems("Net/RingList.lua", "-- W.Print is not allowed here\nlocal x = W.Debug(\"k\", \"t\")\n"), 0, "a comment and W.Debug are fine")
	local atLoad = {
		"local Mod = W.Module(\"Net.RingList\", {})\nW.On(\"CHAT_MSG_ADDON\", function() end)",
		"local Mod = W.Module(\"Net.RingList\", {})\nW.After(1, function() end)",
		"local Mod = W.Module(\"Net.RingList\", {})\nW.Every(5, function() end)",
		"local Mod = W.Module(\"Net.RingList\", {})\nW.Mod(\"Net.Base\").netHandler = function() end",
		"local Mod = W.Module(\"Net.RingList\", {})\nlocal f = CreateFrame(\"Frame\")",
		"local Mod = W.Module(\"Net.RingList\", {})\nSomeGlobal = 1",
		"local Mod = W.Module(\"Net.RingList\", {})\nerror(\"boom\")",
	}
	for _, text in ipairs(atLoad) do
		ok(#R.loadProbe("Net/RingList.lua", "local _, W = ...\n" .. text .. "\n") > 0, "load-time work is found: " .. text:gsub("\n", " ; "))
	end
	eq(#R.loadProbe("Net/RingList.lua", "local _, W = ...\nlocal Mod = W.Module(\"Net.RingList\", { \"Core.Base\" })\nlocal K = {}\nMod.K = K\nfunction Mod.on() return W.RINGS_ON == true end\n"), 0,
		"a module that only defines its table and functions passes")
end)

test("rings hook guard: loading the ring files with the switch off adds no timer to the world", function()
	local function timersAfterLoad(rewrite)
		local w = T.newWorld()
		R.driver(w, ANITA, { rewrite = rewrite })
		R.rider(w, TESTCHAR, { rewrite = rewrite })
		local n = #w.timers
		T.settle(w)
		return n, #w.timers
	end
	local a1, a2 = timersAfterLoad(R.off)
	local b1, b2 = timersAfterLoad(R.compose(R.off, R.strip))
	eq(a1, b1, "same pending timers right after loading")
	eq(a2, b2, "same pending timers after the login")
end)

---------------------------------------------------------------------------
-- c. off = unchanged (the strip proof)
---------------------------------------------------------------------------

local function proven(name, scene, check, opts)
	test("rings off = unchanged: " .. name, function()
		local s = R.same(scene, opts)
		eq(problems(s.problems), "", "the addon as it is and the addon without the build differ")
		ok(#s.off.traffic > 0, "the scenario sent messages (" .. #s.off.traffic .. ")")
		eq(#s.off.traffic, #s.stripped.traffic, "the same number of messages")
		check(s.off.result, s)
		T.clean(s.off.world)
		T.clean(s.stripped.world)
	end)
end

proven("a driver opens on a working channel and a rider sees her", sceneOpen, function(res)
	ok(res.sees, "the rider sees her")
	eq(res.via, "CHANNEL", "heard on the channel")
end)

proven("the whisper fallback: other channel copy, the rider knows her name", sceneFallback, function(res, s)
	ok(res.sees, "the rider sees her")
	eq(res.via, "WHISPER", "confirmed by her own whisper")
end, { world = { realm = T.H.FOUNDER_REALM } })

proven("names passed on with K between three clients", sceneGossip, function(res, s)
	ok(res.oliveSees and res.newtSees, "both riders see the driver")
	local k = 0
	for _, l in ipairs(s.off.traffic) do if l:find("|WHISPER|[^|]*|K|") then k = k + 1 end end
	ok(k >= 1, "a K was whispered")
end)

proven("a full ride: request, accept, stages, paid, rating", sceneRide, function(res, s)
	ok(res.requested, "the ride was requested")
	eq(res.states[#res.states], "done", "the ride ended done (states " .. table.concat(res.states, ",") .. ")")
	eq(res.trips, 1, "one trip saved")
	for _, kind in ipairs({ "R", "A", "S", "T" }) do
		local seen = false
		for _, l in ipairs(s.off.traffic) do if l:find("|" .. kind .. "|", 1, true) then seen = true end end
		ok(seen, "a " .. kind .. " message was sent")
	end
end)

proven("a driver who closes, and a driver who logs out without closing, with a whisper that bounces", sceneLeave, function(res, s)
	eq(res.before[1] and res.before[2], true, "both drivers were seen")
	eq(res.anita, false, "the one who closed is gone")
	ok(res.bounced >= 1, "a whisper bounced")
	local x = false
	for _, l in ipairs(s.off.traffic) do if l:find("|X|", 1, true) then x = true end end
	ok(x, "an X was sent when she closed")
end)

proven("the booking list, the rival count, the other-addon list, the bounty pin and the watch (the UI and Drive hooks)", sceneReaders, function(res, s)
	ok(res.api >= 1, "the other-addon list names the driver")
	eq(res.watch, true, "the watch is on")
	eq(res.open, 1, "the booking list has her")
	eq(res.planned, 1, "the plan has her")
	eq(res.rivals, 1, "one rival is counted")
	eq(res.pin, "falseserved", "no bounty for a place she serves (Net/Bounty)")
	eq(res.pin2, "truenil", "a bounty for a place nobody serves")
end)

test("rings off = unchanged: the proof sees a message that only one run sent (fixture)", function()
	local function extra(w, co)
		local res = sceneOpen(w, co)
		if not co.stripped then
			-- a fake extra message, only in the unstripped run
			local c = w.clients[1]
			c.env.C_ChatInfo.SendAddonMessage("WUBER", "Z~fake", "WHISPER", TESTCHAR)
			w:advance(1)
		end
		return res
	end
	local s = R.same(extra)
	ok(#s.problems > 0, "a difference is reported")
	ok(problems(s.problems):find("traffic differs", 1, true), "it is the traffic: " .. problems(s.problems))
	ok(problems(s.problems):find("Z~fake", 1, true), "it names the message")
	-- and a difference in saved data alone
	local function saved(w, co)
		local res = sceneOpen(w, co)
		if not co.stripped then w.clients[2].env.WuberDB.somethingNew = true end
		return res
	end
	local s2 = R.same(saved)
	ok(problems(s2.problems):find("saved data differs", 1, true), "a saved-data difference is reported: " .. problems(s2.problems))
	-- and a difference in who is listed
	local function listed(w, co)
		local res = sceneOpen(w, co)
		if not co.stripped then w.clients[2].W.drivers["ghost"] = { name = "Ghost" } end
		return res
	end
	ok(problems(R.same(listed).problems):find("W.drivers keys differ", 1, true), "a different W.drivers is reported")
end)

---------------------------------------------------------------------------
-- d. the switch ON still loads (the ring files are empty skeletons)
---------------------------------------------------------------------------

test("rings switch ON: a driver and a rider load and settle for a minute with no error", function()
	local function minute(w, co)
		local d = R.driver(w, ANITA, co)
		local r = R.rider(w, TESTCHAR, co)
		T.settle(w)
		T.goOnline(d)
		w:advance(60)
		return { on = d.W.RINGS_ON, sees = r.W.drivers["anita lift"] ~= nil }
	end
	local on = R.run(minute, R.on)
	eq(on.result.on, true, "the clients loaded with the switch on")
	ok(on.result.sees, "the rider still sees the driver")
	T.clean(on.world)
	-- REPLACE THIS ASSERTION: while the ring files are skeletons the traffic with the switch on is the same as with it off.
	-- Each later part adds its own behaviour test (tests/net/rings_*_test.lua) and the lead then drops or narrows this one.
	local off = R.run(minute, R.off)
	eq(R.firstDiff(on.traffic, off.traffic), "", "switch ON = switch off, while the ring files are empty")
	eq(R.digest(on.clients), R.digest(off.clients), "the same drivers and saved data")
end)

---------------------------------------------------------------------------
-- e. /reload with the ring files not loaded, Simple mode, the hook guard reads strings first (fix round C)
---------------------------------------------------------------------------

-- both switches on, and the named ring files (default: all six) loaded as empty chunks, as after a /reload with the old file list
local function reloadWithout(which)
	local gone = {}
	for _, f in ipairs(which or R.RING_FILES) do gone[f] = true end
	return function(addon, file, text)
		text = R.onAll(addon, file, text)
		if addon == "Wuber" and gone[(file:gsub("\\", "/"))] then return "" end
		return text
	end
end

local function toastOnLogin(c, w)
	local said
	local keep = c.W.UI.Toast
	c.W.UI.Toast = function(text) said = text end
	c:fire("PLAYER_LOGIN")
	w:advance(5)
	c.W.UI.Toast = keep
	return said
end

local function names(W)
	local s = ","
	for _, n in ipairs(W.MissingParts()) do s = s .. n .. "," end
	return s
end

test("rings reload: with the ring files not loaded and the switches on, MissingParts names all six and the switches are forced off", function()
	local w = T.newWorld()
	local d = R.driver(w, ANITA, { rewrite = reloadWithout() })
	local r = R.rider(w, TESTCHAR, { rewrite = reloadWithout() })
	T.settle(w)
	for _, c in ipairs({ d, r }) do
		local list = names(c.W)
		for _, n in ipairs({ "Net_Rings", "Net_RingBudget", "Net_RingGuard", "Net_RingRider", "Net_RingList", "Net_RingTrust" }) do
			ok(list:find("," .. n .. ",", 1, true), n .. " is named: " .. list)
		end
		eq(c.W.RINGS_ON, false, "the first switch is forced off")
		eq(c.W.RINGS_LISTS_ON, false, "the second switch is forced off")
	end
	T.clean(w)
end)

test("rings reload: no Lua error on login, a message in, a tick and a flush; the restart toast shows", function()
	local w = T.newWorld()
	local d = R.driver(w, ANITA, { rewrite = reloadWithout() })
	local r = R.rider(w, TESTCHAR, { rewrite = reloadWithout() })
	T.settle(w)
	T.goOnline(d)
	w:advance(30)
	r.W.Ping()
	w:advance(60)
	ok(r.W.drivers["anita lift"] ~= nil, "the rider still sees the driver")
	local said = toastOnLogin(r, w)
	eq(said, "Restart the game to finish updating Wuber.", "the existing restart text")
	r.W.RequestRide("anita lift")
	w:advance(30)
	T.clean(w)
end)

test("rings reload: one missing ring file is enough to force the switches off", function()
	local w = T.newWorld()
	local r = R.rider(w, TESTCHAR, { rewrite = reloadWithout({ "Net/RingTrust.lua" }) })
	T.settle(w)
	eq(names(r.W), ",Net_RingTrust,", "only the missing one is named")
	eq(r.W.RINGS_ON, false, "switch one off")
	eq(r.W.RINGS_LISTS_ON, false, "switch two off")
	w:advance(30)
	T.clean(w)
end)

test("rings reload: with every ring file loaded the switches stay on and nothing is named", function()
	local w = T.newWorld()
	local r = R.rider(w, TESTCHAR, { rewrite = R.onAll })
	T.settle(w)
	eq(#r.W.MissingParts(), 0, "nothing missing: " .. names(r.W))
	eq(r.W.RINGS_ON, true, "switch one stays on")
	eq(r.W.RINGS_LISTS_ON, true, "switch two stays on")
	T.clean(w)
end)

test("rings reload: with the switches off a missing ring file changes nothing (no name, no toast)", function()
	local w = T.newWorld()
	local r = R.rider(w, TESTCHAR, { rewrite = R.strip })
	T.settle(w)
	eq(#r.W.MissingParts(), 0, "the stripped addon names nothing: " .. names(r.W))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- b. Simple mode
---------------------------------------------------------------------------

local PLACE = "Booty Bay"

local function row(c, name, told)
	local key = c.W.Key(name)
	local d = { key = key, name = name, addr = name, state = "open", price = 5000, dest = PLACE, destWire = PLACE, destOk = true,
		heard = c.env.time(), ver = c.W.VERSION, proto = c.W.PROTO, via = "WHISPER" }
	if told then d.told, d.toldBy, d.toldAt, d.toldAge = true, "x", c.env.time(), 5 end
	c.W.drivers[key] = d
	return d
end

local function simpleHome(w, c)
	local W = c.W
	W.db.coach, W.db.advanced = true, false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
end

-- does "Where to?" offer this place as one with an open driver?
local function served(c, place)
	for _, t in ipairs(c.W.UI.RiderPlaces().tiles or {}) do if t.place == place and t.served then return true end end
	return false
end

test("rings simple mode: a told row alone is not offered as 'Summon me', and the booking agrees", function()
	local w = T.newWorld()
	local r = R.rider(w, TESTCHAR, { rewrite = R.onAll })
	T.settle(w)
	w:advance(12) -- (3.0.0: until Wuber has listened the page says "Searching...")
	row(r, "Told Driver", true)
	simpleHome(w, r)
	eq(r.W.UI.RiderPlaces().open, 0, "Simple mode shows Where to?, and a told row is not counted as an open driver")
	ok(P.says(r, "No driver is open right now."), "and it says so: " .. P.words(r))
	ok(not served(r, PLACE), "no tile offers " .. PLACE .. " as served")
	eq(P.button(r, "Summon me"), nil, "no 'Summon me' for a told row")
	eq(#r.W.Booking.Plan(PLACE, 100000).drivers, 0, "the booking finds nobody either")
	T.clean(w)
end)

test("rings simple mode: a first-hand row is offered as 'Summon me' and the booking finds her", function()
	local w = T.newWorld()
	local r = R.rider(w, TESTCHAR, { rewrite = R.onAll })
	T.settle(w)
	local d = row(r, "Direct Driver", false)
	row(r, "Told Driver", true)
	r.W.db.bookMaxGold = 10
	r.W.UI.wherePlace = PLACE
	simpleHome(w, r)
	eq(r.W.UI.RiderPlaces().open, 1, "only the first-hand row is counted")
	ok(P.says(r, "1 driver open right now"), "and it says so: " .. P.words(r))
	ok(served(r, PLACE), "the place is a served tile")
	ok(P.button(r, "Summon me"), "the button offers a summon")
	local plan = r.W.Booking.Plan(PLACE, 100000)
	eq(#plan.drivers, 1, "the booking finds one driver")
	eq(plan.drivers[1].key, d.key, "and it is the first-hand one")
	T.clean(w)
end)

test("rings simple mode: with the switches off a told row is counted as today", function()
	local w = T.newWorld()
	local r = R.rider(w, TESTCHAR, { rewrite = R.off })
	T.settle(w)
	row(r, "Told Driver", true)
	simpleHome(w, r)
	ok(P.says(r, "1 driver open right now"), "off = today's count: " .. P.words(r))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- c. the hook guard reads strings last
---------------------------------------------------------------------------

test("rings hook guard: a 'then' or an 'or' inside a string cannot hide an 'or' in the condition", function()
	local bad = {
		"if W.RINGS_ON and f(\"then\") or evil() then X() end -- rings",
		"if W.RINGS_ON and f('then') or evil() then X() end -- rings",
		"if W.RINGS_ON and f(\"a then b\") or evil() then X() end -- rings",
	}
	for _, line in ipairs(bad) do
		ok(not R.isHookLine(line), "fails: " .. line)
	end
	local good = {
		"if W.RINGS_ON and f(\"x or y\") then X() end -- rings",
		"if W.RINGS_ON and f(\"then\") then X() end -- rings",
		"if W.RINGS_ON and W.Mod(\"Net.Rings\").on() then X() end -- rings",
	}
	for _, line in ipairs(good) do
		local ok1, why = R.isHookLine(line)
		ok(ok1, "passes: " .. line .. " (" .. tostring(why) .. ")")
	end
end)
