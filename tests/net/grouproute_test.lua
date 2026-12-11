-- Tests of Net.GroupRoute: the hidden guild and group question for drivers (Q and K over GUILD, PARTY and RAID).
-- Loaded by tests/run.lua with its helper table T. The route never counts a driver by itself: a K only names
-- unconfirmed drivers, a driver answers a Q by whisper with its own D, and old Wuber ignores both over these chats.
local T = ...
local ringsOff = dofile(T.dir .. "/lib/rings_off.lua")(T) -- these pin the closed-window and order rules from before Leylines
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, ANA, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.ANA, T.BEA, T.CAL
local ZED = "Zed Nobody"

-- (the game's clock does not start at 0: times are seconds since the world was made)
local function world() local w = T.newWorld() w.t0 = w.time return w end
local function upto(w, t) local target = (w.t0 or 0) + t if w.time < target then w:advance(target - w.time) end end
local function inGuild(c, name) c.player.guild = name or "Wuber" end
local function count(w, kind, from, chat) return #T.msgs(w, kind, from, chat) end
local function keys(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- a real D line of a driver (a world of its own, so no rider in the test world ever heard it)
local function sampleD()
	local w = world()
	local d = T.driver(w, ANITA)
	T.rider(w)
	T.settle(w)
	T.goOnline(d)
	w:advance(3)
	local m = T.msgs(w, "D", ANITA, "CHANNEL")
	ok(m[1], "a sample D was sent")
	local text = m[1] and m[1].text
	T.clean(w)
	return text
end

test("net.grouproute: contract; the setting is on by default; the route never calls SendAddonMessage itself", function()
	local W, w, r, Mod = T.contract("Net.GroupRoute", "tests/net/grouproute_test.lua", {
		["Mod.tick"] = "function",
		["W.Drive.GroupChannel"] = "function",
		["W.Mod(\"Net.Transport\").sendRoute"] = nil,
	})
	ok(Mod, "W.Mod(\"Net.GroupRoute\")")
	eq(type(W.Mod("Net.Transport").sendRoute), "function", "Transport's route sender")
	eq(W.DEFAULTS.groupShare, true, "default on")
	eq(W.db.groupShare, true, "on in a new player's saved data")
	for _, k in ipairs({ "GROUP_FIRST", "GROUP_EVERY", "GROUP_JITTER", "GROUP_K_EVERY", "GROUP_SOON", "GROUP_SOON_GAP" }) do
		eq(type(W.Mod("Net.Base").NETK[k]), "number", "NETK." .. k)
	end
	local src = T.readFile(T.dir .. "/../Wuber/Net/GroupRoute.lua") or ""
	ok(not src:find("SendAddonMessage", 1, true), "no direct send: only the outbox")
	ok(not src:find("SendChatMessage", 1, true), "no chat line")
	T.clean(w)
end)

test("net.grouproute: the harness delivers GUILD addon messages to the guild only, and refuses with NotInGuild", function()
	local w = world()
	local a, b, c = T.rider(w), T.driver(w, ANITA), T.rider(w, ANA)
	inGuild(a) inGuild(b)
	T.settle(w)
	local send = a.env.C_ChatInfo.SendAddonMessage
	eq(send("WUBER", "Q~1~1", "GUILD"), 0, "in a guild: sent")
	w:advance(1)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 1, "logged as GUILD")
	eq(c.player.guild, nil, "Ana has no guild")
	eq(c.env.C_ChatInfo.SendAddonMessage("WUBER", "Q~1~1", "GUILD"), 10, "no guild: NotInGuild (10)")
	T.clean(w)
end)

test("net.grouproute: the guild ask goes out through the outbox only: first about 60 s after login, then once per GROUP_EVERY", function()
	local w = world()
	local r = T.rider(w)
	inGuild(r)
	T.settle(w)
	upto(w, 58)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 0, "nothing in the first minute")
	upto(w, 100)
	local sent = T.msgs(w, "Q", TESTCHAR, "GUILD")
	eq(#sent, 1, "one ask by 100 s")
	eq(sent[1].prefix, "WUBER", "the Wuber prefix")
	eq(sent[1].target, nil, "no target")
	ok(#sent[1].text <= 250, "250 bytes at most")
	eq(count(w, "K", TESTCHAR, "GUILD"), 0, "no drivers heard: a Q, not a K")
	upto(w, 640)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 1, "not again within 10 minutes of the first")
	upto(w, 800)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 2, "the second within the next minute or so")
	upto(w, 1250)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 2, "never faster than one per 10 minutes")
	T.clean(w)
end)

test("net.grouproute: nothing when not in a guild, with the setting off, in combat or in an instance; refusals never count as can't send", function()
	local function run(setup, secs)
		local w = world()
		local r = T.rider(w)
		inGuild(r)
		setup(r, w)
		T.settle(w)
		upto(w, secs or 200)
		return w, r
	end
	local w, r = run(function(c) c.player.guild = nil end)
	eq(count(w, "Q", TESTCHAR, "GUILD") + count(w, "K", TESTCHAR, "GUILD"), 0, "no guild: nothing")
	T.clean(w)
	w, r = run(function(c) c.W.db.groupShare = false end)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 0, "setting off: nothing")
	T.clean(w)
	w, r = run(function(c) c.player.combat = true end)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 0, "in combat: nothing")
	r.player.combat = false
	w:advance(3)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 1, "it goes once combat is over")
	T.clean(w)
	w, r = run(function(c) c.player.instance = true end)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 0, "in an instance: nothing")
	r.player.instance = nil
	w:advance(3)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 1, "it goes once outside")
	T.clean(w)
	-- a refused group send (no guild any more) is dropped and never makes the account look unable to send
	w, r = run(function() end, 20)
	local TR = r.W.Mod("Net.Transport")
	r.player.guild = nil
	for _ = 1, 5 do
		TR.sendRoute("GUILD", "Q", "1")
		w:advance(3)
	end
	ok(not r.W.net.cantSend, "not marked as unable to send")
	ok((r.W.net.hardFails or 0) == 0, "no hard failure counted: " .. tostring(r.W.net.hardFails))
	eq(r.W.Mod("Net.Transport").sendRoute("WHISPER", "Q", "1"), false, "only GUILD, PARTY and RAID")
	eq(r.W.Mod("Net.Transport").sendRoute("GUILD", "D", "1"), false, "only Q and K")
	T.clean(w)
end)

test("net.grouproute: a D or X heard over GUILD, PARTY or RAID from anyone is never counted", function()
	local D = sampleD()
	local w = world()
	local r = T.rider(w)
	inGuild(r)
	T.settle(w)
	local W = r.W
	ok(W.modules["Net.GroupRoute"], "the route exists")
	local before = keys(W.drivers)
	for _, chat in ipairs({ "GUILD", "PARTY", "RAID" }) do
		w:inject(ZED, D, chat, r)
		w:inject(ANITA, D, chat, r)
		w:inject(ANITA, "X~1", chat, r)
		w:inject(ZED, "R~1~abc~Ratchet~5000~0~", chat, r)
	end
	eq(keys(W.drivers), before, "W.drivers unchanged")
	eq(W.drivers[W.Key(ZED)], nil, "not Zed")
	eq(W.drivers[W.Key(ANITA)], nil, "not Anita")
	eq(keys(W.incoming or {}), 0, "no request taken from the route")
	-- the same D by whisper from the driver itself does count (the test is not blind)
	w:inject(ANITA, D, "WHISPER", r)
	ok(W.drivers[W.Key(ANITA)], "by whisper it counts")
	T.clean(w)
end)

test("net.grouproute: a K over GUILD only makes names unconfirmed; they are drivers after their own D, by whisper", function()
	local D = sampleD()
	local w = world()
	local r = T.rider(w)
	inGuild(r)
	w:addBot(ZED)
	T.settle(w)
	local W = r.W
	local fb = W.Mod("Net.Base").fb
	local zk = W.Key(ZED)
	w:inject(BOB, W.Encode("K", ZED), "GUILD", r)
	eq(W.drivers[zk], nil, "not a driver yet")
	ok(fb.unconfirmed[zk], "a name to ask")
	eq(fb.peers and fb.peers[W.Key(BOB)], nil, "no contact made from the route")
	w:inject(ZED, D, "GUILD", r)
	eq(W.drivers[zk], nil, "his D over the guild does not count either")
	w:inject(ZED, D, "WHISPER", r)
	ok(W.drivers[zk], "his own D by whisper does")
	T.clean(w)
end)

test("net.grouproute: a driving client answers a guild Q by whisper with its own D; the asker is not on the push list", function()
	local w = world()
	local d = T.driver(w, ANITA)
	local r = T.rider(w)
	w:addBot(BOB)
	inGuild(d) inGuild(r)
	T.settle(w)
	T.goOnline(d)
	local DW = d.W
	local fb = DW.Mod("Net.Base").fb
	local function answersTo(name)
		local n = 0
		for _, e in ipairs(T.msgs(w, "D", ANITA, "WHISPER")) do
			if e.target:lower():find(name:lower(), 1, true) then n = n + 1 end
		end
		return n
	end
	local before = answersTo(BOB)
	w:inject(BOB, "Q~1~1", "GUILD", d)
	w:advance(5)
	ok(answersTo(BOB) > before, "Anita whispered her D to the asker")
	eq(count(w, "D", ANITA, "GUILD") + count(w, "D", ANITA, "PARTY") + count(w, "D", ANITA, "RAID"), 0, "never a D over the route")
	eq(fb.riders[DW.Key(BOB)], nil, "the asker is not on the push list")
	-- the same ask again at once: the usual one-answer-per-rider-per-15-s cap holds
	local once = answersTo(BOB)
	w:inject(BOB, "Q~1~1", "GUILD", d)
	w:advance(3)
	eq(answersTo(BOB), once, "the reply cap applies")
	-- a rider who heard her sends a K (the names), not a Q, and only once per 30 minutes
	upto(w, 100)
	eq(count(w, "K", TESTCHAR, "GUILD"), 1, "the rider passes on the driver it heard")
	eq(count(w, "Q", TESTCHAR, "GUILD"), 0, "not a Q this time")
	ok(r.W.drivers[r.W.Key(ANITA)], "the rider lists her")
	upto(w, 1000)
	eq(count(w, "K", TESTCHAR, "GUILD"), 1, "no second K within 30 minutes")
	ok(count(w, "Q", TESTCHAR, "GUILD") >= 1, "a Q goes in between")
	T.clean(w)
end)

test("net.grouproute: nothing is printed to chat and nothing is posted by the route", function()
	local w = world()
	local d = T.driver(w, ANITA)
	local r = T.rider(w)
	inGuild(d) inGuild(r)
	T.settle(w)
	T.goOnline(d)
	upto(w, 58)
	local rl, dl, wh = #r.chatLines, #d.chatLines, #w.whispers
	upto(w, 800)
	ok(count(w, "Q", TESTCHAR, "GUILD") >= 1, "the route ran")
	eq(#r.chatLines, rl, "no new line for the rider: " .. table.concat(r.chatLines, " | "))
	eq(#d.chatLines, dl, "no new line for the driver: " .. table.concat(d.chatLines, " | "))
	eq(#w.whispers, wh, "no visible whisper")
	eq(#(w.guildPosts or {}), 0, "no guild chat line")
	T.clean(w)
end)

test("net.grouproute: group messages wait in the one outbox queue and one budget with the others; a newer one replaces a waiting one", function()
	local w = world()
	local r = T.rider(w)
	inGuild(r)
	local names = { ANA, BEA, CAL, BOB, "Dee Four" }
	for _, n in ipairs(names) do w:addBot(n) end
	T.settle(w)
	local W = r.W
	local TR = W.Mod("Net.Transport")
	local q0 = W.QueueLength()
	for _, n in ipairs(names) do W.SendTo(n, "Q", "1") end
	ok(TR.sendRoute("GUILD", "Q", "1"), "queued")
	ok(TR.sendRoute("GUILD", "Q", "1"), "a second one replaces the first")
	ok(W.QueueLength() >= q0 + 2, "waiting in the same queue (" .. W.QueueLength() .. ")")
	eq(count(w, "Q", TESTCHAR, "GUILD"), 0, "not sent past the budget")
	w:advance(8)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 1, "sent once")
	local lastWhisper, group = 0, 0
	for i, e in ipairs(w.addonLog) do
		if e.from == TESTCHAR and e.result == 0 then
			if e.chatType == "GUILD" and group == 0 then group = i end
			if e.chatType == "WHISPER" and e.text:find("^Q") then lastWhisper = i end
		end
	end
	ok(group > lastWhisper, "the whispers (priority 2) went first")
	eq(W.QueueLength(), 0, "queue empty")
	T.clean(w)
end)

test("net.grouproute: a client with the route off, and a round-one client without it, neither answer nor list anything", function()
	local w = world()
	local d = T.driver(w, ANITA, { roundOne = true })
	local r = T.rider(w)
	w:addBot(ZED)
	inGuild(d) inGuild(r)
	T.settle(w)
	T.goOnline(d)
	ok(d.W.modules["Net.GroupRoute"], "the route exists")
	d.W.db.groupShare = false -- (the fake game's round-one flag only trims what a client sends; the switch stands for an old build)
	local DW = d.W
	local fb = DW.Mod("Net.Base").fb
	local whispers = #T.msgs(w, "D", ANITA, "WHISPER")
	w:inject(BOB, "Q~1~1", "GUILD", d)
	w:inject(BOB, DW.Encode("K", ZED), "GUILD", d)
	w:advance(10)
	eq(#T.msgs(w, "D", ANITA, "WHISPER"), whispers, "no answer")
	eq(keys(fb.unconfirmed), 0, "no name listed")
	eq(fb.riders[DW.Key(BOB)], nil, "no rider kept")
	upto(w, 300)
	eq(count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD"), 0, "and it asks nothing")
	r.W.db.groupShare = false
	upto(w, 400)
	eq(count(w, "Q", TESTCHAR, "GUILD"), 0, "the rider's switch stops asking too")
	T.clean(w)
end)

test("net.grouproute: PARTY or RAID: Team's own pick (DR.GroupChannel); skipped for crew and for own characters; soon after a roster change", function()
	-- party
	local w = world()
	local r = T.rider(w)
	w:addBot(BOB)
	T.settle(w)
	local DR = r.W.Drive
	eq(DR.GroupChannel(), nil, "no group: no channel")
	upto(w, 100)
	eq(count(w, "Q", TESTCHAR, "PARTY") + count(w, "Q", TESTCHAR, "RAID"), 0, "alone: nothing")
	w:group({ TESTCHAR, BOB })
	eq(DR.GroupChannel(), "PARTY", "a party")
	w:advance(5)
	eq(count(w, "Q", TESTCHAR, "PARTY"), 0, "a roster change waits about 10 s")
	w:advance(8)
	eq(count(w, "Q", TESTCHAR, "PARTY"), 1, "then it asks the party")
	eq(count(w, "Q", TESTCHAR, "RAID"), 0, "not the raid")
	w:advance(100)
	eq(count(w, "Q", TESTCHAR, "PARTY"), 1, "not again soon")
	T.clean(w)
	-- raid
	w = world()
	r = T.rider(w)
	local names = { TESTCHAR, BOB, ANA, BEA, CAL, "Dee Four" }
	for i = 2, #names do w:addBot(names[i]) end
	T.settle(w)
	w:group(names)
	eq(r.W.Drive.GroupChannel(), "RAID", "a raid")
	upto(w, 120)
	eq(count(w, "Q", TESTCHAR, "RAID"), 1, "it asks the raid")
	eq(count(w, "Q", TESTCHAR, "PARTY"), 0, "not the party")
	T.clean(w)
	-- only crew
	w = world()
	r = T.rider(w)
	w:addBot(BOB)
	T.settle(w)
	r.W.Char().captain = BOB
	ok(r.W.Drive.IsCrewKey(r.W.Key(BOB)), "Bob is crew")
	w:group({ TESTCHAR, BOB })
	upto(w, 300)
	eq(count(w, "Q", TESTCHAR, "PARTY"), 0, "a crew-only group: nothing (Team already shares)")
	T.clean(w)
	-- only my own characters
	w = world()
	r = T.rider(w)
	w:addBot(BOB)
	T.settle(w)
	r.W.db.chars[r.W.Key(BOB)] = {}
	w:group({ TESTCHAR, BOB })
	upto(w, 300)
	eq(count(w, "Q", TESTCHAR, "PARTY"), 0, "own characters only: nothing")
	T.clean(w)
end)

test("net.grouproute: opening a shift in a guild brings the next guild ask forward to GROUP_SOON, capped by GROUP_SOON_GAP, and never in combat", function()
	local w = world()
	local d = T.driver(w, ANITA)
	inGuild(d)
	T.settle(w)
	upto(w, 100)
	local base = count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD")
	eq(base, 1, "one initial guild ask after login")
	upto(w, 300)
	eq(count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD"), base, "no second ask yet at 5 min")
	-- open a shift 5 min after login -> guild Q or K goes out within GROUP_SOON s
	local soon = d.W.Mod("Net.Base").NETK.GROUP_SOON
	T.goOnline(d, { wait = 0 })
	w:advance(soon + 2)
	local afterOpen = count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD")
	eq(afterOpen, base + 1, "guild Q or K goes out within GROUP_SOON s of opening a shift")
	-- opening, closing and reopening 3 times in a minute sends at most one extra (0 more here)
	for _ = 1, 3 do
		d.W.Driver.SetOnline(false)
		w:advance(5)
		d.W.Driver.SetOnline(true)
		w:advance(15)
	end
	eq(count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD"), afterOpen, "rapid close/reopen sends no extra within GROUP_SOON_GAP")
	T.clean(w)

	-- in combat: waits until combat ends
	w = world()
	d = T.driver(w, ANITA)
	inGuild(d)
	T.settle(w)
	upto(w, 300)
	local before = count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD")
	w:enterCombat(d)
	T.goOnline(d, { wait = 0 })
	w:advance(soon + 5)
	eq(count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD"), before, "nothing sent while in combat")
	w:leaveCombat(d)
	w:advance(3)
	eq(count(w, "Q", ANITA, "GUILD") + count(w, "K", ANITA, "GUILD"), before + 1, "sent once combat ends")
	T.clean(w)
end)

test("net.grouproute: guildmate rider on another layer learns of and lists driver within seconds of shift open", function()
	local w = ringsOff(world())
	local d = T.driver(w, BOB)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	inGuild(d)
	inGuild(r)
	T.settle(w)
	upto(w, 300)
	eq(r.W.drivers[r.W.Key(BOB)], nil, "Bob not listed before opening shift")
	local soon = d.W.Mod("Net.Base").NETK.GROUP_SOON
	T.goOnline(d, { wait = 0 })
	w:advance(soon + 12)
	ok(r.W.drivers[r.W.Key(BOB)] ~= nil, "guildmate rider lists Bob after shift open")
	T.clean(w)
end)

test("net.grouproute: guildmate rider with driver already in seenDrivers still prompts quick Q on shift open, and skips when listed or on cooldown", function()
	local w = ringsOff(world())
	local d = T.driver(w, BOB)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	inGuild(d)
	inGuild(r)
	T.settle(w)
	local bobKey = r.W.Key(BOB)
	r.W.db.seenDrivers[bobKey] = { name = BOB, addr = BOB, at = r.env.time() - 120, ruleset = r.W.Ruleset() }
	ok(r.W.IsKeptKnown(bobKey), "Bob is in kept KnownDrivers")
	eq(r.W.drivers[bobKey], nil, "Bob not listed before opening shift")
	upto(w, 430)
	d.W.Mod("Net.Base").fb.riders[r.W.Key(TESTCHAR)] = nil
	local function qToBob()
		local n = 0
		for _, m in ipairs(T.msgs(w, "Q", TESTCHAR, "WHISPER")) do
			if m.target == BOB then n = n + 1 end
		end
		return n
	end
	local qBefore = qToBob()
	local soon = d.W.Mod("Net.Base").NETK.GROUP_SOON
	T.goOnline(d, { wait = 0 })
	w:advance(soon + 12)
	ok(qToBob() > qBefore, "rider prompts a quick Q even when Bob was already in seenDrivers")
	ok(r.W.drivers[bobKey] ~= nil, "guildmate rider lists previously seen Bob after shift open")

	-- negative 1: driver IS already listed in W.drivers -> no extra Q when another GUILD K arrives
	local qListed = qToBob()
	r.W.Mod("Net.Discovery").heardGossip(bobKey, { BOB }, true)
	w:advance(10)
	eq(qToBob(), qListed, "no extra Q when driver is already listed in W.drivers")

	-- negative 2: driver not listed, but within Q_GAP cooldown -> no extra Q
	r.W.drivers[bobKey] = nil
	local fb = r.W.Mod("Net.Base").fb
	fb.qAt[bobKey] = r.W.Mod("Net.Base").now() - 5
	local qCool = qToBob()
	r.W.Mod("Net.Discovery").heardGossip(bobKey, { BOB }, true)
	w:advance(10)
	eq(qToBob(), qCool, "no extra Q while driver is within Q_GAP cooldown")

	-- negative 3: driver not listed, but backed off in offlineUntil -> no extra Q
	fb.qAt[bobKey] = nil
	fb.offlineUntil[bobKey] = r.W.Mod("Net.Base").now() + 300
	local qOff = qToBob()
	r.W.Mod("Net.Discovery").heardGossip(bobKey, { BOB }, true)
	w:advance(10)
	eq(qToBob(), qOff, "no extra Q while driver is backed off in offlineUntil")
	T.clean(w)
end)

test("net.grouproute: guildmate rider with favourite (not in seenDrivers) prompts quick Q on shift open", function()
	local w = ringsOff(world())
	local d = T.driver(w, BOB)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	inGuild(d)
	inGuild(r)
	T.settle(w)
	local bobKey = r.W.Key(BOB)
	r.W.db.favs[bobKey] = BOB
	eq(r.W.db.seenDrivers[bobKey], nil, "Bob not in seenDrivers")
	eq(r.W.drivers[bobKey], nil, "Bob not listed before opening shift")
	upto(w, 430)
	d.W.Mod("Net.Base").fb.riders[r.W.Key(TESTCHAR)] = nil
	local function qToBob()
		local n = 0
		for _, m in ipairs(T.msgs(w, "Q", TESTCHAR, "WHISPER")) do
			if m.target == BOB then n = n + 1 end
		end
		return n
	end
	local qBefore = qToBob()
	local soon = d.W.Mod("Net.Base").NETK.GROUP_SOON
	T.goOnline(d, { wait = 0 })
	w:advance(soon + 12)
	ok(qToBob() > qBefore, "rider prompts a quick Q when favourite Bob (not in seenDrivers) opens shift")
	ok(r.W.drivers[bobKey] ~= nil, "guildmate rider lists favourite Bob after shift open")
	T.clean(w)
end)

test("net.grouproute: guildmate rider with contact-only driver prompts quick Q on shift open and respects cooldowns", function()
	local w = ringsOff(world())
	local d = T.driver(w, BOB)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	inGuild(d)
	inGuild(r)
	T.settle(w)
	local bobKey = r.W.Key(BOB)
	r.W.db.peers[bobKey] = { name = BOB, addr = BOB, at = r.env.time() - 60 }
	eq(r.W.drivers[bobKey], nil, "Bob not listed before opening shift")
	upto(w, 430)
	d.W.Mod("Net.Base").fb.riders[r.W.Key(TESTCHAR)] = nil
	local function qToBob()
		local n = 0
		for _, m in ipairs(T.msgs(w, "Q", TESTCHAR, "WHISPER")) do
			if m.target == BOB then n = n + 1 end
		end
		return n
	end
	local qBefore = qToBob()
	local soon = d.W.Mod("Net.Base").NETK.GROUP_SOON
	T.goOnline(d, { wait = 0 })
	w:advance(soon + 12)
	ok(qToBob() > qBefore, "rider prompts a quick Q when contact-only Bob opens shift")
	ok(r.W.drivers[bobKey] ~= nil, "guildmate rider lists contact-only Bob after shift open")

	-- direct confirm-round check for contact-only name with fresh routeHeard (not in unconfirmed or KnownDrivers)
	r.W.drivers[bobKey] = nil
	r.W.db.seenDrivers[bobKey] = nil
	local fb = r.W.Mod("Net.Base").fb
	fb.unconfirmed[bobKey] = nil
	fb.qAt[bobKey] = r.W.Mod("Net.Base").now() - 60
	fb.routeHeard[bobKey] = r.W.Mod("Net.Base").now()
	eq(r.W.WhisperRound("confirm"), 1, "confirm round includes contact-only driver with fresh routeHeard")

	-- negative: contact-only driver within Q_GAP cooldown -> no extra Q
	r.W.drivers[bobKey] = nil
	fb.qAt[bobKey] = r.W.Mod("Net.Base").now() - 5
	local qCool = qToBob()
	r.W.Mod("Net.Discovery").heardGossip(bobKey, { BOB }, true)
	w:advance(10)
	eq(qToBob(), qCool, "no extra Q for contact-only driver within Q_GAP cooldown")

	-- contact-only driver asked 60s ago: heardGossip sets routeHeard so confirm round asks now (45s), not 300s/600s
	r.W.drivers[bobKey] = nil
	r.W.db.seenDrivers[bobKey] = nil
	fb.unconfirmed[bobKey] = nil
	fb.routeHeard[bobKey] = nil
	fb.qAt[bobKey] = r.W.Mod("Net.Base").now() - 60
	r.W.Mod("Net.Discovery").heardGossip(bobKey, { BOB }, true, "guild")
	ok(fb.routeHeard[bobKey] ~= nil, "heardGossip sets routeHeard for contact-only driver")
	eq(r.W.WhisperRound("confirm"), 1, "confirm round immediately queues Q for contact-only driver")
	T.clean(w)
end)
