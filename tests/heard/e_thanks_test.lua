-- "Say thanks" (the card after a summon from a seller heard in public chat): when it shows, when it never shows, and that nothing leaves
-- without the player's own Enter. Real buttons are clicked. Loaded by tests/run.lua with its helper table T.
-- Run: lua5.1 tests/run.lua --files=heard/e_thanks_test
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SELLER, MATE, OTHER = "Dan Seller", "Moe Clicker", "Bea Seller"
local THANKS = "Thanks for the summon! I found you with the Wuber addon."
local SAY = "Say thanks"
local RATCHET = { mapID = 1413, x = 0.63, y = 0.37, zone = "The Barrens", sub = "Ratchet" }

local function has(r, words)
	for _, t in ipairs(r:visibleTexts()) do if t:find(words, 1, true) then return true end end
	return false
end
local function said(r) return table.concat(r:visibleTexts(), " | ") end

-- A rider in Orgrimmar with nobody open on Wuber, and sellers (bots) who stand in Ratchet.
local function world(opts)
	local w = T.newWorld(opts)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	for _, name in ipairs({ SELLER, OTHER, MATE }) do
		w:addBot(name, { class = "WARLOCK" })
		w:placePlayer(w:player(name), RATCHET)
	end
	r.W.UI.Toggle(true)
	w:advance(3)
	if r.W.UI.CloseCoach then pcall(r.W.UI.CloseCoach) end
	w:advance(1)
	return w, r, r.W
end

-- The rider whispers a seller with the real Whisper button.
local function whisper(w, r, name)
	w:chatFrom(name or SELLER, "WTS summons to Ratchet 2g", "CHANNEL", "Trade")
	w:advance(3)
	local key, n = r.W.Key(name or SELLER), #w.whispers
	for _, row in ipairs(r.W.UI.state.screens.home.heardPool or {}) do
		if row:IsShown() and row.heardKey == key then
			ok(r:scrollIntoView(row.button), "scrolled to the row")
			w:advance(1.5)
			r:clickOn(row.button)
			w:advance(1)
		end
	end
	eq(#w.whispers, n + 1, "the request whisper went from the click")
end

local function groupWith(w, r, ...)
	for _, name in ipairs({ ... }) do w:join(w:player(name), r.player) end
	w:advance(1)
end

-- The box comes up; the rider answers with the game's own button ("accept", "decline" or nothing).
local function summon(w, r, by, answer, opts)
	w:summon(w:player(by), r.player.name, opts)
	w:advance(2)
	if answer == "accept" then r.env.C_SummonInfo.ConfirmSummon()
	elseif answer == "decline" then r.env.C_SummonInfo.CancelSummon() end
	w:advance(8)
end

local function ready(opts)
	local w, r, W = world(opts)
	whisper(w, r)
	groupWith(w, r, SELLER)
	summon(w, r, SELLER, "accept")
	return w, r, W
end

local function card(r) return has(r, SAY) end

test("say thanks: the seller the rider whispered summons them: the card shows, with the approved words", function()
	local w, r = ready()
	ok(card(r), "the button: " .. said(r))
	for _, words in ipairs({ "Ratchet", "You're here", "Good summon from Dan?", "Dan sells summons in chat and isn't on Wuber yet.",
		"Puts a message in your chat box. You press Enter.", "You found Dan in \"Heard in chat\"", "Done" }) do
		ok(has(r, words), words .. ": " .. said(r))
	end
	T.clean(w)
end)

test("say thanks: the button only fills the chat box; nothing is sent until the player presses Enter", function()
	local w, r, W = ready()
	local n = #w.whispers
	r:clickText(SAY)
	w:advance(60)
	eq(r.chatBox, "/w Dan-Seller " .. THANKS, "the line waits in the chat box")
	eq(#w.whispers, n, "nothing was sent by the click, nor a minute later")
	ok(card(r), "still there: nothing has been said yet")
	r:enter()
	w:advance(2)
	eq(#w.whispers, n + 1, "one whisper, from Enter")
	local m = w.whispers[#w.whispers]
	eq(m.to, SELLER) eq(m.text, THANKS) eq(m.how, "user", "the player's own")
	ok(not card(r), "said: the card is gone")
	eq(W.UI.state.screen, "home", "back on Home")
	T.clean(w)
end)

test("say thanks: the words are exactly the approved ones and no advert", function()
	local w, r, W = world()
	eq(W.Heard.THANKS, THANKS)
	for _, bad in ipairs({ "get ", "try ", "curseforge", "http" }) do ok(not W.Heard.THANKS:lower():find(bad, 1, true), bad) end
	T.clean(w)
end)

test("say thanks: with no click the card sends and writes nothing, however long it is up", function()
	local w, r = ready()
	local n = #w.whispers
	w:advance(300)
	eq(#w.whispers, n, "no whisper") eq(r.chatBox, nil, "nothing in the chat box")
	T.clean(w)
end)

test("say thanks: a summon cast by someone in the seller's group counts", function()
	local w, r = world()
	whisper(w, r)
	groupWith(w, r, SELLER)
	w:join(w:player(SELLER), w:player(MATE))
	w:advance(1)
	summon(w, r, MATE, "accept")
	ok(has(r, "Good summon from Dan?"), "it thanks the seller the rider found: " .. said(r))
	T.clean(w)
end)

test("say thanks: the summoner's name comes late: the card still shows", function()
	local w, r = world()
	whisper(w, r) groupWith(w, r, SELLER)
	w:summon(w:player(SELLER), r.player.name, { nameLate = 3, lateWord = "Unknown" })
	w:advance(4.5)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(8)
	ok(card(r), said(r))
	T.clean(w)
end)

test("say thanks: summoned by a stranger whose group the seller is not in: no card", function()
	local w, r = world()
	whisper(w, r)
	groupWith(w, r, MATE)
	summon(w, r, MATE, "accept")
	ok(not card(r), said(r))
	T.clean(w)
end)

test("say thanks: a seller the rider never whispered: no card", function()
	local w, r = world()
	w:chatFrom(SELLER, "WTS summons to Ratchet 2g", "CHANNEL", "Trade")
	w:advance(3)
	groupWith(w, r, SELLER)
	summon(w, r, SELLER, "accept")
	ok(not card(r), said(r))
	T.clean(w)
end)

test("say thanks: declined, or left to run out, and then at the place another way: no card", function()
	for _, answer in ipairs({ "decline", "nothing" }) do
		local w, r = world()
		whisper(w, r) groupWith(w, r, SELLER)
		summon(w, r, SELLER, answer)
		if answer == "nothing" then w:advance(120) end
		w:move(r.player.name, RATCHET)
		w:advance(6)
		ok(not card(r), answer .. ": " .. said(r))
		T.clean(w)
	end
end)

test("say thanks: accepted but not there yet: no card before the landing", function()
	local w, r = world({ summonFar = 30 })
	whisper(w, r) groupWith(w, r, SELLER)
	summon(w, r, SELLER, "accept")
	ok(not card(r), "still on the way: " .. said(r))
	w:advance(30)
	ok(card(r), "landed: " .. said(r))
	T.clean(w)
end)

test("say thanks: the whisper is remembered for 30 minutes", function()
	local w, r = world()
	whisper(w, r)
	w:advance(31 * 60)
	groupWith(w, r, SELLER)
	summon(w, r, SELLER, "accept")
	ok(not card(r), said(r))
	T.clean(w)
end)

test("say thanks: two sellers whispered, one summons: the card names the one who summoned", function()
	for _, who in ipairs({ SELLER, OTHER }) do
		local w, r = world()
		whisper(w, r, SELLER)
		whisper(w, r, OTHER)
		groupWith(w, r, who)
		summon(w, r, who, "accept")
		ok(has(r, "Good summon from " .. who:match("^%S+") .. "?"), who .. ": " .. said(r))
		T.clean(w)
	end
end)

test("say thanks: a Wuber driver's ride never shows it, also with a seller whispered before", function()
	local w, r, W = world()
	whisper(w, r)
	local d = T.driver(w, T.ANITA)
	w:placePlayer(d.player, RATCHET)
	T.settle(w)
	d.W.Drive.SetOpen(true)
	w:advance(10)
	W.ride = { id = "t1", driver = d.player.name, driverKey = W.Key(d.player.name), dest = "Ratchet", price = 5000, state = "ingroup",
		at = W.Now(), changed = W.Now(), from = "Orgrimmar" }
	w:join(d.player, r.player)
	w:advance(1)
	w:join(d.player, w:player(SELLER)) -- the seller clicks for the driver: in the same group, and still no card
	w:advance(1)
	summon(w, r, d.player.name, "accept")
	eq(W.ZoneHere(), "The Barrens", "the summon landed")
	ok(not card(r), "during the ride: " .. said(r))
	W.UI.Dismiss()
	W.ClearRide()
	w:advance(5)
	ok(not card(r), "after the ride: " .. said(r))
	T.clean(w)
end)

test("say thanks: a Wuber ride asked for while the card is up takes the window and the card is gone for good", function()
	local w, r, W = ready()
	ok(card(r), "up first")
	W.ride = { id = "t2", driver = "Mia Runner", driverKey = "mia runner", dest = "Orgrimmar", price = 5000, state = "requesting",
		at = W.Now(), changed = W.Now(), from = "Ratchet" }
	W.Fire("RIDE")
	w:advance(1)
	eq(W.UI.state.screen, "finding", "the ride's own screen")
	W.UI.Dismiss() W.ClearRide()
	w:advance(2)
	ok(not card(r), said(r))
	T.clean(w)
end)

test("say thanks: a seller Wuber knows as a user gets no card, whoever of their group casts", function()
	for _, by in ipairs({ SELLER, MATE }) do
		local w, r, W = world()
		whisper(w, r) groupWith(w, r, SELLER)
		w:join(w:player(SELLER), w:player(MATE))
		w:advance(1)
		W.db.peers = W.db.peers or {}
		W.db.peers[W.Key(SELLER)] = { name = SELLER }
		summon(w, r, by, "accept")
		ok(not card(r), by .. ": " .. said(r))
		T.clean(w)
	end
end)

test("say thanks: a Wuber driver casts with no ride on, the whispered seller in the same group: no card", function()
	local w, r, W = world()
	whisper(w, r)
	local d = T.driver(w, T.ANITA)
	w:placePlayer(d.player, RATCHET)
	T.settle(w)
	d.W.Drive.SetOpen(true)
	w:advance(10)
	ok(W.drivers[W.Key(d.player.name)], "the rider's Wuber knows the driver")
	w:join(d.player, r.player)
	w:join(d.player, w:player(SELLER))
	w:advance(1)
	summon(w, r, d.player.name, "accept")
	eq(W.ZoneHere(), "The Barrens", "the summon landed")
	ok(not card(r), said(r))
	T.clean(w)
end)

test("say thanks: Done puts the card away for this seller for good, kept past a reload", function()
	local w, r, W = ready()
	r:clickText("Done")
	w:advance(2)
	eq(W.UI.state.screen, "home", "Home after Done")
	eq(type(W.db.sellersThanked[W.Key(SELLER)]), "number", "saved by key")
	r = w:reload(r)
	w:advance(15)
	w:placePlayer(r.player, { mapID = 1454, x = 0.5, y = 0.5, zone = "Orgrimmar", sub = "" })
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(3)
	whisper(w, r)
	summon(w, r, SELLER, "accept")
	ok(not card(r), "not asked twice: " .. said(r))
	T.clean(w)
end)

test("say thanks: the saved list holds 200 sellers; the oldest goes first", function()
	local w, r, W = world()
	local kept = {}
	for i = 1, 200 do kept["seller " .. i] = 1000 + i end
	W.db.sellersThanked = kept
	whisper(w, r) groupWith(w, r, SELLER)
	summon(w, r, SELLER, "accept")
	r:clickText("Done")
	w:advance(1)
	local n = 0
	for _ in pairs(W.db.sellersThanked) do n = n + 1 end
	eq(n, 200, "capped")
	eq(W.db.sellersThanked["seller 1"], nil, "the oldest is gone")
	ok(W.db.sellersThanked["seller 2"] and W.db.sellersThanked[W.Key(SELLER)], "the others stay")
	T.clean(w)
end)

test("say thanks: /reload between the whisper and the summon: the whisper is forgotten, so no card", function()
	local w, r = world()
	whisper(w, r)
	r = w:reload(r)
	w:advance(15)
	r.W.UI.Toggle(true)
	w:advance(3)
	groupWith(w, r, SELLER)
	summon(w, r, SELLER, "accept")
	ok(not card(r), said(r))
	eq(r.W.db.sellersThanked, nil, "and nothing was saved about the seller")
	T.clean(w)
end)

test("say thanks: off in Settings, whispers off, in combat, in an instance: no card", function()
	local w, r, W = ready()
	ok(card(r), "on")
	W.UI.OpenSettings("riding")
	w:advance(1)
	local ctl = W.UI.settings.controls.thankSellers
	ok(ctl and r:scrollIntoView(ctl), "the switch is on the Riding page")
	r:clickOn(ctl)
	w:advance(1)
	eq(W.db.thankSellers, false, "off after the click")
	W.UI.CloseSettings(true)
	w:advance(1)
	ok(not card(r), "switched off: " .. said(r))
	W.db.thankSellers = true W.Fire("SETTINGS", "thankSellers") w:advance(1)
	ok(card(r), "on again")
	local mode = W.Drive.ChatMode
	W.Drive.ChatMode = function() return "off" end -- stub: the real one gives the driver's whisper mode ("off": whispers switched off); only its answer matters here
	W.UI.Refresh(true) w:advance(1)
	ok(not card(r), "whispers off")
	W.Drive.ChatMode = mode
	w:enterCombat(r) w:advance(1)
	ok(not card(r), "in combat: " .. said(r))
	w:leaveCombat(r) w:advance(1)
	ok(card(r), "after the fight")
	local inside = W.InInstance
	W.InInstance = function() return true end -- stub: the real one asks IsInInstance, and the fake game has no dungeon to walk into
	W.UI.Refresh(true) w:advance(1)
	ok(not card(r), "in an instance")
	W.InInstance = inside
	T.clean(w)
end)

test("say thanks: it never opens the window by itself and is there when the player opens it", function()
	local w, r, W = world()
	whisper(w, r) groupWith(w, r, SELLER)
	W.UI.Toggle(false)
	w:advance(2)
	summon(w, r, SELLER, "accept")
	ok(not W.UI.IsShown(), "the window stayed shut")
	W.UI.Toggle(true)
	w:advance(3)
	ok(card(r), said(r))
	T.clean(w)
end)

test("say thanks: the card is not true any more once the rider has left the zone", function()
	local w, r = ready()
	ok(card(r), "up")
	w:move(r.player.name, { mapID = 1454, x = 0.5, y = 0.5, zone = "Orgrimmar", sub = "" })
	w:advance(2)
	ok(not card(r), "You're here would be wrong: " .. said(r))
	T.clean(w)
end)

test("say thanks: the card blocks no way out: a place, the Ride tab and Home open without pressing Done", function()
	local w, r, W = ready()
	ok(card(r), "up")
	W.UI.Show("place", "Booty Bay")
	w:advance(1)
	eq(W.UI.state.screen, "confirm", "a place page opens over it")
	W.UI.Show("home")
	w:advance(1)
	eq(W.UI.state.screen, "home", "and Home after that, not the card again")
	T.clean(w)
	for _, way in ipairs({ "home", "book", "tab" }) do
		local w2, r2, W2 = ready()
		ok(card(r2), "up")
		if way == "tab" then r2:clickText("Ride") elseif way == "book" then W2.UI.Show("book", "Orgrimmar") else W2.UI.Show("home") end
		w2:advance(1)
		eq(W2.UI.state.screen, "home", way)
		W2.UI.Toggle(false) w2:advance(1) W2.UI.Toggle(true) w2:advance(2)
		eq(W2.UI.state.screen, "home", way .. ", and after closing and opening the window")
		T.clean(w2)
	end
end)

test("say thanks: with names hidden for a stream the card shows the alias, never the name", function()
	local w, r, W = world()
	W.db.streamHide = true
	whisper(w, r) groupWith(w, r, SELLER)
	summon(w, r, SELLER, "accept")
	ok(has(r, "Good summon from Seller 1?"), said(r))
	ok(not has(r, "Dan"), "no name anywhere: " .. said(r))
	ok(not W.Heard.THANKS:find("Dan", 1, true), "and none in the words that go into the chat box")
	T.clean(w)
end)

test("say thanks: a seller who runs Wuber after all does not take the thank you for a new request", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local DR = d.W.Drive
	DR.SetOpen(true)
	w:advance(5)
	w:addBot("Dan Rider", {})
	w:botWhisper("Dan Rider", d, THANKS)
	w:advance(20)
	local c = DR.customers[d.W.Key("Dan Rider")]
	ok(c == nil or c.state == "lead", "at most a line to read, like any whisper: " .. tostring(c and c.state))
	eq(#w.invites, 0, "nobody is invited")
	w:botWhisper("Dan Rider", d, "summon pls")
	w:advance(20)
	ok(#w.invites > 0, "a real request still is")
	T.clean(w)
end)
