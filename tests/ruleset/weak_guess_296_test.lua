-- 2.9.6: the realm type of the Wuber Helper's one list is the weakest guess (the list may be for another character). The
-- question "Which server type are you on?" (a row on Ride home, UI/InFlight.lua) is asked then too: until the character answers it or taps
-- Not now, never while a ride runs, never when the type comes from anything better. The answer counts at once, with no /reload: the VIG
-- proofs, the channel's memory, the Helper's list and the drivers listed.
-- (V.hear: rs is the wire code, "A" EU-PvE, "B" EU-PvP.) Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")
local P = dofile(T.dir .. "/lib/vig_proofs.lua")
local Row = assert(loadfile(T.dir .. "/ruleset/realm_row.lua"))()(T)

-- A client on server id `server` whose game names no realm. helper: the Helper's file (true: one list, EU-PvP).
local function add(w, name, server, helper, db)
	local c = w:addClient(name, { spot = "Orgrimmar", class = "MAGE", money = 100000, realm = "", saved = db and { Wuber = db } or nil, allowMissing = true })
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end
		return old(unit)
	end
	if helper then
		local at = c.env.time() - 60
		local names = { "Moxie Gearspark|d|0|0", "Bramble Tinkerwick|r|0|0" }
		c.env.WuberHelperData = type(helper) == "table" and helper or { ["EU-PvP"] = { A = names, H = names } }
		local h = c.env.WuberHelperData
		h.v, h.made, h.checked, h.helper = 1, at, at, "1.1.4"
		c.W.Mod("Net.Discovery").loadHelperList()
	end
	T.settle(w)
	c.W.db.coach = true -- (the first-open tips were read)
	return c
end
local function card(c) return (Row.shows(c)) end
local function why(c) return c.W.Mod("UI.Bird").RealmAskWhy(true) end
local function reopen(w, c)
	c.W.UI.Toggle(false)
	w:advance(1)
	c.W.UI.Toggle(true)
	w:advance(3)
end

test("weak guess 296: with only the Helper's one list to go by the question is asked, also with drivers listed", function()
	local w = T.newWorld({ realm = "", seed = 3 })
	local c = add(w, "Weak Rider", 7801, true)
	eq(c.W.RulesetSource(), "helperlist", "the weakest guess")
	V.hear(w, c, "Pve Driver", { rs = "A", chat = "WHISPER" })
	eq(#c.W.DriversSorted(), 1, "a driver is listed")
	c.W.UI.Toggle(true)
	w:advance(5)
	eq(card(c), false, "not in the first minute")
	w:advance(60)
	ok(card(c), "asked once the first minute is over")
	eq(#c:findText("Which server type are you on?", false, true), 1, "the same question")
	T.clean(w)
end)

test("weak guess 296: never asked when the type comes from anything better", function()
	local w = T.newWorld({ realm = "", seed = 4 })
	local function better(source, c)
		eq(c.W.RulesetSource(), source, "the source")
		eq(why(c), "known", source .. ": not asked")
	end
	better("helper", add(w, "Table Rider", 7811, { ["EU-PvP"] = { H = {} }, servers = { [7811] = "EU-PvP" } }))
	better("founders", add(w, "Founder Rider", 6945, true))
	better("memory", add(w, "Memory Rider", 7812, true, { serverRuleset = { [7812] = "EU-PvE" } }))
	-- (2.9.9) what other players say is a guess to ask about, while nobody is listed: tests/v2961/server_type_test.lua
	local p = add(w, "Peers Rider", 7813, true, { serverRulesetHeard = { [7813] = "EU-PvE" } })
	eq(p.W.RulesetSource(), "peers", "the source")
	eq(why(p), nil, "peers: may be asked")
	local c = add(w, "Chosen Rider", 7814, true)
	eq(why(c), nil, "the weakest guess: asked")
	ok(c.W.SetRuleset("EU-PvE"), "picked in Settings")
	better("chosen", c)
	c = add(w, "Named Rider", 7815, true)
	c.env.GetRealmName = function() return "CAMWOW EU1 Realm 1 PvE" end
	better("named", c)
	T.clean(w)
end)

test("weak guess 296: it stands there until it is answered; Not now ends it for that character, not for another", function()
	local w = T.newWorld({ realm = "", seed = 5 })
	-- (the account was asked on this server before, by 2.9's card)
	local c = add(w, "Once Rider", 7821, true, { realmAsked = { [7821] = true } })
	w:advance(61)
	c.W.UI.Toggle(true)
	w:advance(2)
	eq(card(c), true, "asked")
	reopen(w, c)
	eq(card(c), true, "not answered: still there when the window opens again")
	Row.tap(w, c, "Not now")
	w:advance(1)
	eq(card(c), false, "put away")
	eq(why(c), "asked here", "not again")
	reopen(w, c)
	eq(card(c), false, "nor when the window opens again")
	local db = c.W.db
	w:logout(c)
	c = add(w, "Once Rider", 7821, true, db)
	w:advance(61)
	c.W.UI.Toggle(true)
	w:advance(2)
	eq(card(c), false, "nor in the next session")
	eq(why(c), "asked here")
	local other = add(w, "Second Rider", 7821, true, c.W.db)
	w:advance(61)
	other.W.UI.Toggle(true)
	w:advance(2)
	eq(card(other), true, "another character has the question too")
	T.clean(w)
end)

test("weak guess 296: never while a ride runs; a ride that starts takes it away, and it comes back later", function()
	local w = T.newWorld({ realm = "", seed = 6 })
	local c = add(w, "Riding Rider", 7831, true)
	local W = c.W
	w:advance(61)
	local lock = c.env.InCombatLockdown
	c.env.InCombatLockdown = function() return true end
	eq(why(c), nil, "a fight is no reason: it is a row in the window the player opened")
	c.env.InCombatLockdown = lock
	local active, busy = W.RideActive, W.Drive.Busy
	W.RideActive = function() return true end
	eq(why(c), "ride", "my own ride")
	W.RideActive = active
	W.incoming = { { id = "x" } }
	eq(why(c), "ride", "a rider asks me")
	W.incoming = {}
	W.Drive.Busy = function() return true end
	eq(why(c), "ride", "a rider I serve")
	W.UI.Toggle(true)
	w:advance(3)
	eq(card(c), false, "not shown")
	W.Drive.Busy = busy
	reopen(w, c)
	eq(card(c), true, "the ride is over: asked")
	W.Drive.Busy = function() return true end
	W.UI.Refresh(true)
	w:advance(1)
	eq(card(c), false, "a ride starts: gone")
	W.Drive.Busy = busy
	reopen(w, c)
	eq(card(c), true, "it was not answered: asked again")
	T.clean(w)
end)

test("weak guess 296: the answer counts at once: VIG gold, the channel's memory, the Helper's list, the drivers listed", function()
	local w = T.newWorld({ realm = "", seed = 7 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local c = add(w, "Picking Rider", 7841, true)
	local W = c.W
	W.Mod("Core.Proof").PUBLIC = P.public
	local C = W.Mod("Net.Channels")
	local names = { C.Name(2), C.Name(3) }
	local at = W.Mod("Net.Base").clock and W.Mod("Net.Base").clock() or c.env.time()
	C.state("EU-PvP|H").heardLive, C.state("EU-PvP|H").heardAt = names[1], at
	C.state("EU-PvE|H").heardLive, C.state("EU-PvE|H").heardAt = names[2], at
	w:advance(62)
	W.UI.Toggle(true) -- (the channel is joined on first use; a remembered name where nobody speaks is left after a minute)
	w:advance(3)
	eq(card(c), true, "asked")
	V.hear(w, c, "Plain Driver", { rs = "A", chat = "WHISPER", price = 5000 })
	V.hear(w, c, "Vig Lock", { rs = "A", chat = "WHISPER", price = 9000, flag = "1", held = "1" })
	V.hear(w, c, "Far Driver", { rs = "B", chat = "WHISPER", price = 6000 })
	V.prove(w, c, "Vig Lock", V.proof("Vig Lock"), { stamp = "1" })
	w:advance(10)
	-- before: all by the guess
	eq(C.world(), "EU-PvP|H", "the guessed world")
	eq(C.current(), names[1], "its channel")
	eq(W.IsVig(W.Key("Vig Lock")), false, "no proof is checked on a guess")
	eq(W.HelperStatus(), "ok", "the list is used")
	eq(#W.DriversSorted(), 3, "everybody is listed")
	-- one tap
	Row.tap(w, c, "PvE")
	eq(W.RulesetKnown(), "EU-PvE", "known")
	eq(card(c), false, "the row is gone")
	eq(W.HelperStatus(), "elsewhere", "the list for another type is not used any more")
	eq(W.HelperListInfo(), nil, "none of its names")
	eq(C.world(), "EU-PvE|H", "the picked world")
	eq(C.current(), names[2], "the channel remembered for it")
	eq(#W.DriversSorted(), 2, "the driver of another type is gone from the list, with no new word from them")
	eq(W.drivers[W.Key("Far Driver")], nil)
	w:advance(5)
	eq(W.IsVig(W.Key("Vig Lock")), true, "the proof that came before is checked now")
	eq(#W.DriversSorted(), 2, "and the list is the same")
	eq(W.DriversSorted()[1].name, "Plain Driver", "by the price, not by the mark")
	w:advance(60)
	local joined = false
	for _, ch in ipairs(c.player.channels) do if ch.name:lower() == names[2]:lower() then joined = true end end
	ok(joined, "and that channel is joined")
	T.clean(w)
end)

-- One rider, six drivers who say EU-PvE and one of an older version who says no type, heard on the channel, the older one by whisper; the
-- picks in turn, 20 s apart, the last one right.
for _, picks in ipairs({ { "EU-PvP", "EU-PvE" }, { "EU-PvP", "EU-RP", "EU-PvE" } }) do
	test("weak guess 296: " .. (#picks - 1 == 1 and "a wrong pick" or "two wrong picks") .. " put right: every driver is heard again at once, and what was saved counts", function()
		local w = T.newWorld({ realm = "", seed = 8 + #picks })
		local c = add(w, "Mistap Rider", 7851, false)
		local W = c.W
		local names = { "Ann Pve", "Ben Pve", "Cat Pve", "Dan Pve", "Eve Pve", "Fay Pve" }
		local function beat()
			for _, n in ipairs(names) do V.hear(w, c, n, { rs = "A" }) end
			V.hear(w, c, "Old Driver", { rs = false, ver = "2.6.4", chat = "WHISPER" })
		end
		local function n() local k = 0 for _ in pairs(W.drivers) do k = k + 1 end return k end
		beat()
		eq(n(), 7, "all listed")
		for i = 1, #picks - 1 do
			ok(W.SetRuleset(picks[i]))
			eq(n(), 1, "a wrong pick: only the one who says no type stays")
			beat()
			w:advance(16)
			eq(n(), 1, "and nobody of the six is taken")
		end
		local saved, old = W.db.seenDrivers, W.Key("Old Driver")
		eq(saved[old].ruleset, picks[#picks - 1], "saved with the wrong type meanwhile")
		ok(W.SetRuleset("EU-PvE"), "put right")
		beat()
		eq(n(), 7, "their next beacon on the channel lists them all")
		for _, name in ipairs({ "Ann Pve", "Old Driver" }) do
			local e = saved[W.Key(name)]
			eq(e.ruleset, "EU-PvE", name .. " is saved with the right type")
			ok(W.SeenHere(e), name .. " counts here")
		end
		local contact = W.db.peers[old]
		ok(contact and W.SeenHere(contact), "a contact too")
		T.clean(w)
	end)
end

test("weak guess 296: a wrong pick put right in a later session: what was saved under it counts again", function()
	local w = T.newWorld({ realm = "", seed = 12 })
	local c = add(w, "Later Rider", 7861, false)
	ok(c.W.SetRuleset("EU-PvP"), "the wrong type")
	V.hear(w, c, "Old Driver", { rs = false, ver = "2.6.4", chat = "WHISPER" })
	V.hear(w, c, "Pvp Driver", { rs = "B" })
	eq(c.W.db.peers[c.W.Key("Old Driver")].ruleset, "EU-PvP", "a contact is saved with my type")
	local db = c.W.db
	w:logout(c)
	c = add(w, "Later Rider", 7861, false, db)
	local W = c.W
	eq(W.RulesetKnown(), "EU-PvP", "remembered")
	ok(W.SetRuleset("EU-PvE"), "put right")
	local old, pvp = W.db.seenDrivers[W.Key("Old Driver")], W.db.seenDrivers[W.Key("Pvp Driver")]
	eq(old.ruleset, "EU-PvE", "no word of their own: the new type")
	ok(W.SeenHere(old))
	eq(W.db.peers[W.Key("Old Driver")].ruleset, "EU-PvE", "the contact too")
	eq(pvp.ruleset, "EU-PvP", "their own word stands")
	eq(W.SeenHere(pvp), false)
	T.clean(w)
end)
