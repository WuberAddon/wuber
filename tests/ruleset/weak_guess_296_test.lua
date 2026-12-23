-- 2.9.6: the realm type of the Wuber Helper's one list is the weakest guess (the list may be for another character). The
-- question "Which server type are you on?" (UI.Bird) is asked then too: once per character and once a session, never in a
-- fight or a ride, never when the type comes from anything better. The answer counts at once, with no /reload: the VIG
-- proofs, the channel's memory, the Helper's list and the drivers listed.
-- (V.hear: rs is the wire code, "A" EU-PvE, "B" EU-PvP.) Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")
local P = dofile(T.dir .. "/lib/vig_proofs.lua")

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
local function card(c)
	local f = c.W.Mod("UI.Bird").RealmAskCard()
	return f ~= nil and f:IsShown() == true, f
end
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
	local shown, f = card(c)
	ok(shown, "asked once the first minute is over")
	eq(f and f.words.title, "Which server type are you on?", "the same card")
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
	better("peers", add(w, "Peers Rider", 7813, true, { serverRulesetHeard = { [7813] = "EU-PvE" } }))
	local c = add(w, "Chosen Rider", 7814, true)
	eq(why(c), nil, "the weakest guess: asked")
	ok(c.W.SetRuleset("EU-PvE"), "picked in Settings")
	better("chosen", c)
	c = add(w, "Named Rider", 7815, true)
	c.env.GetRealmName = function() return "CAMWOW EU1 Realm 1 PvE" end
	better("named", c)
	T.clean(w)
end)

test("weak guess 296: once a session and once per character; Not now ends it for that character", function()
	local w = T.newWorld({ realm = "", seed = 5 })
	-- (the account was asked on this server before, when nothing said a type)
	local c = add(w, "Once Rider", 7821, true, { realmAsked = { [7821] = true } })
	w:advance(61)
	c.W.UI.Toggle(true)
	w:advance(2)
	eq(card(c), true, "asked")
	ok(c:clickText("Not now"), "Not now")
	w:advance(1)
	eq(card(c), false, "put away")
	eq(why(c), "this session", "not again this session")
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
	eq(card(other), true, "another character is asked once")
	T.clean(w)
end)

test("weak guess 296: never in a fight or a ride; a ride that starts puts it away, and it comes back later", function()
	local w = T.newWorld({ realm = "", seed = 6 })
	local c = add(w, "Riding Rider", 7831, true)
	local W = c.W
	w:advance(61)
	local lock = c.env.InCombatLockdown
	c.env.InCombatLockdown = function() return true end
	eq(why(c), "combat", "a fight")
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
	W.Fire("REQUESTS", W.incoming)
	eq(card(c), false, "a ride starts: put away")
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
	ok(c:clickText("PvE"), "PvE")
	eq(W.RulesetKnown(), "EU-PvE", "known")
	eq(card(c), false, "the card is gone")
	eq(W.HelperStatus(), "elsewhere", "the list for another type is not used any more")
	eq(W.HelperListInfo(), nil, "none of its names")
	eq(C.world(), "EU-PvE|H", "the picked world")
	eq(C.current(), names[2], "the channel remembered for it")
	eq(#W.DriversSorted(), 2, "the driver of another type is gone from the list, with no new word from them")
	eq(W.drivers[W.Key("Far Driver")], nil)
	w:advance(5)
	eq(W.IsVig(W.Key("Vig Lock")), true, "the proof that came before is checked now")
	eq(W.DriversSorted()[1] and W.DriversSorted()[1].name, "Vig Lock", "first in the list")
	w:advance(60)
	local joined = false
	for _, ch in ipairs(c.player.channels) do if ch.name:lower() == names[2]:lower() then joined = true end end
	ok(joined, "and that channel is joined")
	T.clean(w)
end)
