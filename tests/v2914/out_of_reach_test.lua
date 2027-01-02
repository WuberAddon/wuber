-- 2.9.14: a driver no whisper of mine gets to is not offered again and again. The channel carries drivers of other server types; to
-- them the game answers every whisper "No player named", as if they were offline. A player met it as "They've just closed for now",
-- five times in a row, and as a list that emptied by itself until the next /reload (Net/Beacons.lua, Reach).
-- What must hold: one failure hides nobody else; a whisper that gets there brings a driver back; nobody who can be reached goes.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local MINE, OTHER = 7401, 7402
local CODE = { ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RPPvP"] = "D", ["US-PvP"] = "G" }
local FAR = { "Far Aa", "Far Bb", "Far Cc", "Far Dd", "Far Ee", "Far Ff" }
local NEAR = { "Near Aa", "Near Bb", "Near Cc" }

-- One rider; type: the server type they picked (nil: never asked, not known). The game's "No player named" takes its way to the server.
-- helper: what the servers table of the Wuber Helper says about the rider's server (an old file may be wrong).
local function rider(pick, helper)
	local w = T.newWorld({ seed = 1, realm = "" })
	w.serverNo = MINE
	local function server(env)
		local real = env.UnitGUID
		env.UnitGUID = function(u) if u == "player" then return "Player-" .. w.serverNo .. "-0A1B2C3D" end return real(u) end
		if helper then env.WuberHelperData = { v = 1, servers = { [MINE] = helper } } end
	end
	local add = w.addClient -- (a /reload makes the client anew: on the same server)
	function w.addClient(self, name, o)
		if name == T.TESTCHAR then o.prepare = server end
		return add(self, name, o)
	end
	-- the game's answer to a whisper to nobody comes after its way to the server and back, not inside the click
	local say = w.whisper
	function w.whisper(self, client, target, text, how)
		local p = self:player(target)
		if p and p.online then return say(self, client, target, text, how) end
		self:after(self:whisperDelay(), function() client:chatEvent("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(target)) end, client, "whisper bounce")
		return false
	end
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "", money = 9000000 })
	T.settle(w)
	if pick then ok(r.W.SetRuleset(pick), "setup: picked") end
	eq(r.W.Ruleset(), pick or helper, "setup: the rider's type")
	return w, r
end
-- A driver's word on the channel. o: price, type, server (as they travel; nil: not said), mark (the gold mark of an older release, proven)
local function say(w, r, name, o)
	o = o or {}
	local f = { "Ratchet", "1413", "620", "380", tostring(o.price or 10000), "", "open", "1", "3", "A", "2.9.11", "", "0", "0", "", "1" }
	for i = 17, 32 do f[i] = "" end
	local code = o.type and CODE[o.type]
	f[29] = code or ""
	f[32] = code and o.server and code .. o.server or ""
	if o.mark then f[25], f[33], f[34] = "1", "", "1" end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL", r, "WUBER", r.W.CHANNEL)
end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end
local function questions(w, name)
	local n = 0
	for _, e in ipairs(T.msgs(w, "Q", T.TESTCHAR, "WHISPER")) do if H.key(e.target) == H.key(name) then n = n + 1 end end
	return n
end
local function offered(r)
	for _, d in ipairs(r.W.DriverList.Sorted("offer")) do if d.state == "open" then return d end end
end

-- The rider asks the driver Wuber puts first, and the next one after a no, `clicks` times; every driver speaks once a minute.
-- (Fares within 1g of each other share the riders, so the prices lie further apart.)
-- far: nobody any whisper gets to; near: on, and a whisper gets there. Returns how many requests went to somebody out of reach.
local function play(w, r, far, near, clicks)
	for _, n in ipairs(NEAR) do w:addBot(n, { faction = "Alliance" }) end
	local isFar, bad = {}, 0
	for _, n in ipairs(FAR) do isFar[r.W.Key(n)] = true end
	for click = 1, clicks do
		for i, n in ipairs(FAR) do say(w, r, n, { price = 10000 + i * 100, type = far, server = OTHER }) end -- (the cheaper ones)
		for i, n in ipairs(NEAR) do say(w, r, n, { price = 40000 + i * 100, type = near[1], server = near[2] }) end
		w:advance(4)
		local d = offered(r)
		if d and isFar[d.key] then
			bad = bad + 1
			ok(r.W.RequestRide(d.key), "setup: asked")
			w:advance(5)
			ok(not r.W.RideActive(), "setup: no such player")
			r.W.ClearRide()
		end
		w:advance(56)
		if click > 1 then for _, n in ipairs(NEAR) do ok(row(r, n), n .. " can be reached and is listed, minute " .. click) end end
	end
	return bad
end

for _, c in ipairs({
	{ "the rider picked the wrong type, and the far ones are of that type", "EU-PvE", "EU-PvE", {} },
	{ "the far ones say the rider's right type, wrongly", "EU-PvP", "EU-PvP", { "EU-PvP", OTHER + 1 } },
	{ "the rider's type is not known", nil, "EU-PvE", {} },
	{ "the right type, and the far ones say none", "EU-RPPvP", nil, { "EU-RPPvP", OTHER + 1 } },
	{ "the right type, in doubt for an old servers table, and the far ones say theirs", "EU-RPPvP", "EU-PvP", { "EU-RPPvP", OTHER + 1 }, "EU-PvP" },
	{ "a wrong type, in doubt, and the near ones say the real one", "EU-RPPvP", "EU-RPPvP", { "EU-PvP", OTHER + 1 }, "EU-PvP" },
	{ "no type picked, one guessed from the servers table, and the far ones say another", nil, "EU-RPPvP", { "EU-PvP", OTHER + 1 }, "EU-PvP" },
}) do
	test("out of reach 2914: " .. c[1] .. ": at most one request goes to somebody no whisper gets to", function()
		local w, r = rider(c[2], c[5])
		local bad = play(w, r, c[3], c[4], 8)
		ok(bad <= (c[5] and c[3] ~= c[2] and 0 or 1), "requests to somebody out of reach: " .. bad)
		for _, n in ipairs(FAR) do eq(row(r, n), nil, n .. " is not listed") end
		T.clean(w)
	end)
end

test("out of reach 2914: a driver who logged out hides nobody else, and is back at their next word", function()
	for _, pick in ipairs({ "EU-PvE", false }) do
		local w, r = rider(pick or nil)
		local p = {}
		for _, n in ipairs(NEAR) do p[n] = w:addBot(n, { faction = "Alliance" }) end
		local function all() for i, n in ipairs(NEAR) do if p[n].online ~= false then say(w, r, n, { price = i * 20000, type = "EU-PvE", server = OTHER }) end end end
		all() w:advance(5)
		p[NEAR[1]].online = false
		eq(offered(r).key, r.W.Key(NEAR[1]), "setup: the cheapest")
		ok(r.W.RequestRide(r.W.Key(NEAR[1])), "setup: asked")
		w:advance(5)
		r.W.ClearRide()
		eq(row(r, NEAR[1]), nil, "gone")
		for m = 1, 3 do
			all() w:advance(5)
			for i = 2, 3 do ok(row(r, NEAR[i]), NEAR[i] .. " is listed") eq(r.W.Unchecked(r.W.Key(NEAR[i])), false, "and not set back") end
			eq(offered(r).key, r.W.Key(NEAR[2]), "in the order of their fares")
			w:advance(55)
		end
		p[NEAR[1]].online = true
		all() w:advance(12)
		ok(row(r, NEAR[1]), "on again: listed within 12 s of the first word")
		eq(offered(r).key, r.W.Key(NEAR[1]), "at their old place")
		for _, n in ipairs(NEAR) do ok(questions(w, n) <= 2, n .. " was asked " .. questions(w, n) .. " times") end
		T.clean(w)
	end
end)

test("out of reach 2914: after a /reload whoever was out of reach stays out until a whisper gets there; who is back on is listed at their next word", function()
	for _, c in ipairs({ { "EU-PvE", "EU-PvE" }, { "EU-RPPvP", nil }, { nil, "EU-PvE" } }) do
		local w, r = rider(c[1])
		ok(play(w, r, c[2], {}, 3) <= 1, "setup")
		local p = w:addBot("Near Dd", { faction = "Alliance" })
		say(w, r, "Near Dd", { type = c[2], server = c[2] and OTHER })
		w:advance(5)
		ok(row(r, "Near Dd"), "setup: listed")
		p.online = false
		r.W.SendTo("Near Dd", "Q", "1")
		w:advance(5)
		eq(row(r, "Near Dd"), nil, "setup: logged out, and gone")
		r = w:reload(r) or r
		T.settle(w)
		eq(r.W.Ruleset(), c[1], "setup: the type is kept")
		w:advance(45)
		p.online = true
		for _ = 1, 10 do
			for i, n in ipairs(FAR) do say(w, r, n, { price = 10000 + i * 100, type = c[2], server = OTHER }) end
			say(w, r, "Near Dd", { price = 50000, type = c[2], server = c[2] and OTHER })
			for _, n in ipairs(FAR) do eq(row(r, n), nil, n .. " is not listed") end
			w:advance(12)
			ok(row(r, "Near Dd"), "whoever is back on is listed within 12 s of a word")
			for _, n in ipairs(FAR) do eq(row(r, n), nil, n .. " is not listed") end
			w:advance(48)
		end
		T.clean(w)
	end
end)

-- (My Wuber goes on asking the names it knows, whoever is offline: none of that says that they are out of reach.)
test("out of reach 2914: a driver who was offline while my Wuber whispered them again and again is listed at once when they are back, also after a /reload", function()
	for _, c in ipairs({ { nil, false }, { nil, true }, { "EU-RPPvP", true }, { "EU-RPPvP", false, 65 } }) do
		local w, r = rider("EU-RPPvP")
		local n, key = NEAR[1], r.W.Key(NEAR[1])
		local p = w:addBot(n, { faction = "Alliance" })
		say(w, r, n, { type = c[1], server = c[1] and OTHER }) w:advance(5)
		ok(row(r, n), "setup: listed")
		p.online = false
		for _ = 1, 5 do r.W.SendTo(n, "Q", "1") w:advance(2) r.W.fallback.offlineUntil[key] = nil w:advance((c[3] or 330) - 2) end
		eq(row(r, n), nil, "setup: gone")
		if c[2] then r = w:reload(r) or r T.settle(w) end
		p.online = true
		say(w, r, n, { type = c[1], server = c[1] and OTHER })
		w:advance(6)
		ok(row(r, n), "listed within 6 s of their first word")
		T.clean(w)
	end
end)

test("out of reach 2914: a driver whose line drops again and again is back within 45 s of the bounce or 6 s of their word, every time", function()
	for _, off in ipairs({ 10, 30, 50, 100 }) do
		local w, r = rider("EU-RPPvP")
		local n = NEAR[1]
		local p = w:addBot(n, { faction = "Alliance" })
		say(w, r, n) w:advance(5)
		for time = 1, 6 do
			ok(row(r, n), "setup: listed, " .. time)
			p.online = false
			r.W.SendTo(n, "Q", "1") w:advance(off)
			eq(row(r, n), nil, "setup: gone, " .. time)
			p.online = true
			say(w, r, n) w:advance(math.max(6, 50 - off))
			ok(row(r, n), "listed again: " .. off .. " s offline, time " .. time)
			w:advance(8)
		end
		T.clean(w)
	end
end)

-- (Their word was kept until its question was due, and by then they were off again: that bounce is no sign that nothing gets to them.)
test("out of reach 2914: a driver who is on for 25 s and off for 20 s, over and over, is not taken for one out of reach", function()
	for _, c in ipairs({ { 25, 20 }, { 15, 20 }, { 20, 26 } }) do
		local w, r = rider("EU-RPPvP")
		local n, gone, longest = NEAR[1], 0, 0
		local p = w:addBot(n, { faction = "Alliance" })
		say(w, r, n) w:advance(5)
		for time = 1, 16 do
			p.online = false
			if time == 1 then r.W.SendTo(n, "Q", "1") end
			for s = 1, c[1] + c[2] do
				if s == c[2] + 1 then p.online = true say(w, r, n) end
				w:advance(1)
				gone = row(r, n) and 0 or gone + 1
				longest = math.max(longest, gone)
			end
		end
		ok(longest <= 90, "on " .. c[1] .. " s, off " .. c[2] .. " s: off the list for " .. longest .. " s at a time")
		T.clean(w)
	end
end)

test("out of reach 2914: a favourite nothing vouches for keeps their place until the question is answered, and is asked before the others", function()
	local w, r = rider("EU-RPPvP")
	local fb = r.W.fallback
	for _, n in ipairs(NEAR) do w:addBot(n, { faction = "Alliance" }) end
	w:addBot("Near Dd", { faction = "Alliance" })
	r.W.ToggleFav(r.W.Key("Near Dd"))
	for i = 1, 16 do fb.qSent[i] = r.env.GetTime() end -- (no room for a question for the next minute)
	r.W.SendTo(FAR[1], "Q", "1")
	say(w, r, FAR[1]) -- (one bounced who is heard: from now on everybody is asked once)
	w:advance(3)
	for i, n in ipairs(NEAR) do say(w, r, n, { price = 30000 + i }) end
	say(w, r, "Near Dd", { price = 10000 })
	w:advance(3)
	eq(r.W.Unchecked(r.W.Key(NEAR[1])), true, "setup: not asked yet")
	eq(r.W.Unchecked(r.W.Key("Near Dd")), false, "the favourite keeps their place")
	eq(offered(r).key, r.W.Key("Near Dd"), "and is offered first")
	r.W.net.cantSend = true
	eq(r.W.Unchecked(r.W.Key(NEAR[1])), false, "nobody waits for a question I can't send")
	r.W.net.cantSend = nil
	for _ = 1, 5 do table.remove(fb.qSent) end -- (room for one question)
	w:advance(3)
	eq(questions(w, "Near Dd"), 1, "the favourite is asked first")
	for _, n in ipairs(NEAR) do eq(questions(w, n), 0, n .. " waits") end
	local function order()
		local out = {}
		for i, d in ipairs(r.W.DriverList.Sorted("best")) do out[i] = d.key end
		return table.concat(out, ",")
	end
	local before = order()
	say(w, r, NEAR[3], { price = 30003, mark = true })
	eq(r.W.Unchecked(r.W.Key(NEAR[3])), true, "a driver with the gold mark of an older release waits like everybody")
	eq(order(), before, "and is where they stood without it")
	eq(offered(r).key, r.W.Key("Near Dd"), "and the favourite is still the first (3.0.0: a mark is no turn)")
	T.clean(w)
end)

test("out of reach 2914: what is kept over a /reload is for four hours and for this server, and at most 100 names", function()
	local w, r = rider("EU-PvE")
	play(w, r, "EU-PvE", {}, 2)
	local key, db = r.W.Key(FAR[1]), r.W.db
	ok(db.unreached and db.unreached[key], "kept")
	local function login(server)
		w.serverNo = server
		r = w:reload(r) or r
		T.settle(w)
		return r.W.fallback.unreached[key] ~= nil
	end
	eq(login(OTHER), false, "a character on another server starts anew")
	eq(login(MINE), true, "and on this one it still counts")
	r.W.db.unreached[key].at = r.W.db.unreached[key].at - 4 * 3600
	eq(login(MINE), false, "over after four hours")
	eq(r.W.db.unreached[key], nil, "and no longer kept")
	local t = r.env.time()
	for i = 1, 130 do r.W.db.unreached["gone " .. i] = { at = t - i, n = 1, server = MINE } end
	for _, junk in ipairs({ { "a", 5 }, { "b", { at = "x" } }, { "c", { at = t + 9999 } }, { 7, { at = t } } }) do r.W.db.unreached[junk[1]] = junk[2] end
	login(MINE)
	local n = 0
	for _ in pairs(r.W.db.unreached) do n = n + 1 end
	eq(n, 100, "the latest hundred")
	eq(#w.errors, 0, "no Lua error: " .. tostring(w.errors[1]))
	T.clean(w)
end)

test("out of reach 2914: when whispers do cross, nobody goes: every driver stays listed, with one question at most", function()
	for _, pick in ipairs({ "EU-RPPvP", false }) do
		local w, r = rider(pick or nil)
		for _, n in ipairs(FAR) do w:addBot(n, { faction = "Alliance" }) end
		for _ = 1, 25 do
			for i, n in ipairs(FAR) do say(w, r, n, { price = i * 20000 }) end
			w:advance(5)
			for _, n in ipairs(FAR) do ok(row(r, n), n .. " is listed") end
			eq(offered(r).key, r.W.Key(FAR[1]), "the cheapest first")
			w:advance(55)
		end
		for _, n in ipairs(FAR) do ok(questions(w, n) <= 1, n .. ": one question") end
		T.clean(w)
	end
end)

test("out of reach 2914: right after the login the opening round's questions leave room for the ones that check a driver", function()
	local w, r = rider("EU-RPPvP")
	local fb, D = r.W.fallback, r.W.Mod("Net.Discovery")
	local NETK = r.W.Mod("Net.Base").NETK
	local function used(n) D.round.lastOpen = r.env.GetTime() for i = #fb.qSent, 1, -1 do fb.qSent[i] = nil end for i = 1, n do fb.qSent[i] = r.env.GetTime() end end
	used(NETK.Q_CAP) -- (the known names of an opening round)
	say(w, r, FAR[1], { price = 9000 })
	w:advance(5)
	eq(questions(w, FAR[1]), 1, "asked all the same")
	eq(row(r, FAR[1]), nil, "and gone before anybody clicks")
	-- the round's own limit holds: nothing is sent, the driver is shown, and offered after those a whisper got to
	used(NETK.OPEN_MAX)
	w:addBot(NEAR[1], { faction = "Alliance" })
	say(w, r, FAR[2], { price = 9000 })
	say(w, r, NEAR[1], { price = 40000, type = "EU-RPPvP", server = OTHER })
	w:advance(5)
	eq(questions(w, FAR[2]), 0, "no room")
	ok(row(r, FAR[2]), "shown")
	eq(r.W.Unchecked(r.W.Key(FAR[2])), true, "not known yet")
	eq(offered(r).key, r.W.Key(NEAR[1]), "offered after the dearer one who can be reached")
	w:advance(100)
	eq(questions(w, FAR[2]), 1, "asked as soon as there is room")
	eq(row(r, FAR[2]), nil, "and gone")
	T.clean(w)
end)

test("out of reach 2914: a public [Wuber] line of a driver no whisper gets to does not bring the row back", function()
	local w, r = rider("EU-RPPvP")
	say(w, r, FAR[1])
	w:advance(5)
	eq(row(r, FAR[1]), nil, "setup: asked, and no such player")
	for m = 1, 40 do
		if m % 7 == 1 then r:fire("CHAT_MSG_CHANNEL", "[Wuber] Selling summons to Ratchet, 1g", FAR[1], "", "2. Trade - City", "", "", 2, 2, "Trade - City") end
		w:advance(10)
		say(w, r, FAR[1])
		for _ = 1, 50 do w:advance(1) eq(row(r, FAR[1]), nil, "minute " .. m) end
	end
	ok(questions(w, FAR[1]) <= 12, "asked now and then: " .. questions(w, FAR[1]))
	T.clean(w)
end)

test("out of reach 2914: the screen says that the driver can't be reached, not that they closed; a real no stays as it was", function()
	for _, there in ipairs({ false, true }) do
		local w, r = rider("EU-PvE")
		local n = there and NEAR[1] or FAR[1]
		if there then w:addBot(n, { faction = "Alliance" }) end
		say(w, r, n, { type = "EU-PvE", server = OTHER })
		w:advance(5)
		r.W.UI.Toggle(true)
		local ride = r.W.RequestRide(r.W.Key(n))
		ok(ride, "setup: asked")
		w:advance(1)
		if there then w:inject(n, r.W.Encode("N", ride.id, "closed"), "WHISPER", r) end
		w:advance(5)
		eq(ride.state, "declined", "setup: the ride is over")
		eq(#r:findText("They can't be reached from here right now.", nil, true) > 0, not there, "out of reach")
		eq(#r:findText("They've just closed for now.", nil, true) > 0, there, "closed")
		T.clean(w)
	end
end)

-- (The ride comes back by their late yes, or because the rider is in their group by now.)
test("out of reach 2914: a ride that goes on after the bounce and ends with a real no says that they closed", function()
	for _, how in ipairs({ "yes", "group" }) do
		local w, r = rider("EU-PvE")
		local n = NEAR[1]
		local p = w:addBot(n, { faction = "Alliance" })
		say(w, r, n, { type = "EU-PvE", server = OTHER })
		w:advance(5)
		p.online = false
		r.W.UI.Toggle(true)
		local ride = r.W.RequestRide(r.W.Key(n))
		ok(ride, "setup: asked")
		w:advance(5)
		eq(ride.state, "declined", "setup: no such player")
		eq(ride.unreached, true, "setup: out of reach")
		p.online = true
		if how == "yes" then
			w:inject(n, r.W.Encode("A", ride.id), "WHISPER", r)
		else
			w:group({ n, T.TESTCHAR })
		end
		w:advance(2)
		eq(ride.state, how == "yes" and "accepted" or "ingroup", "setup: the ride goes on, by " .. how)
		eq(ride.unreached, nil, "they were reached")
		if how == "yes" then
			w:inject(n, r.W.Encode("N", ride.id, "closed"), "WHISPER", r)
			w:advance(5)
			eq(ride.state, "declined", "setup: a real no")
			ok(#r:findText("They've just closed for now.", nil, true) > 0, "closed")
			eq(#r:findText("They can't be reached from here right now.", nil, true), 0, "and not out of reach")
		end
		T.clean(w)
	end
end)

test("out of reach 2914: the new words are in all nine languages", function()
	for _, code in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local f = assert(io.open(T.dir .. "/../Wuber/Locales/" .. code .. ".lua", "rb"))
		local s = f:read("*a")
		f:close()
		local at = s:find("\nL[\"They can't be reached from here right now.\"] = \"", 1, true)
		ok(at and at < (s:find("No longer in the code", 1, true) or math.huge), code)
	end
end)
