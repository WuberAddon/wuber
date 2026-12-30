-- Tests of the lead sound for a whispered request (version 3): once for a player who newly asks, silent for every other whisper.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ASKER, WAITING = "Dan Miller", "Eve Stone"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function count(client, which)
	local n = 0
	for _, id in ipairs(client.sounds or {}) do
		if id == client.W.SOUND[which] then n = n + 1 end
	end
	return n
end

-- An open driver. busy: somebody is on the list already, so the sound of a first request (it plays while nobody is) stays silent.
local function openDriver(busy)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, false
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	if busy then
		w:addBot(WAITING, { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
		DR.Create(WAITING, "queued", "manual")
	end
	w:addBot(ASKER, { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	return w, a, DR
end

local function whisper(w, name, text)
	w:chatFrom(name, text, "WHISPER", T.ANITA, "Horde")
	w:advance(0.5)
end

test("whisper sound: a question that waits for a click rings once, chatting on is silent, asking again after 20 s rings again", function()
	local w, a, DR = openDriver()
	whisper(w, ASKER, "how much for summon?")
	eq(DR.Find(ASKER).state, "lead", "they wait for the driver")
	eq(count(a, "lead"), 1, "one sound for the new asker")
	w:advance(5)
	whisper(w, ASKER, "can u do summons to org?")
	eq(count(a, "lead"), 1, "5 s later: the same request, no second sound")
	w:advance(20)
	whisper(w, ASKER, "hello are you there")
	eq(count(a, "lead"), 1, "chat after 20 s is no request")
	whisper(w, ASKER, "summons still going?")
	eq(count(a, "lead"), 2, "asking again after 20 s rings again, as in public chat")
	eq(count(a, "request"), 0, "and no other sound beside it")
	T.clean(w)
end)

test("whisper sound: a rider Wuber invites by itself rings too, then never again while they are on the list", function()
	local w, a, DR = openDriver(true)
	whisper(w, ASKER, "can i get a summon to orgrimmar")
	ok(DR.Find(ASKER).state ~= "lead", "on the list, no click needed")
	eq(count(a, "lead"), 1, "the driver hears it")
	w:advance(25)
	eq(DR.Find(ASKER).state, "invited", "invited by itself")
	whisper(w, ASKER, "summon pls")
	eq(count(a, "lead"), 1, "a rider who chats on is silent")
	T.clean(w)
end)

test("whisper sound: the first request on an empty list keeps its own sound, and only that one", function()
	local w, a, DR = openDriver()
	whisper(w, ASKER, "can i get a summon to orgrimmar")
	eq(DR.Find(ASKER).state, "invited", "invited by itself")
	eq(count(a, "request"), 1, "the request sound")
	eq(count(a, "lead"), 0, "and no second sound at the same moment")
	T.clean(w)
end)

test("whisper sound: ordinary whispers, thanks, adverts and guild invites stay silent; a request after them rings", function()
	local w, a, DR = openDriver()
	for i, line in ipairs({ "hi", "nice transmog", "ty", "thanks for the summon!", "thank you for the summon", "nvm i got a ride",
		"WTS summon to org 1g", "want an invite to our guild?", "[Wuber] summon to org 1g", "cancel my summon pls" }) do
		local name = "Quiet " .. ("abcdefghij"):sub(i, i):upper() .. "one"
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
		whisper(w, name, line)
		w:advance(4)
		eq(count(a, "lead"), 0, "silent: " .. line)
	end
	whisper(w, ASKER, "hi")
	w:advance(4)
	eq(count(a, "lead"), 0, "a greeting is silent")
	whisper(w, ASKER, "is summon available?")
	eq(count(a, "lead"), 1, "their request rings, 4 s after the greeting")
	T.clean(w)
end)

test("whisper sound: what counts as asking", function()
	local w, a, DR = openDriver()
	for _, line in ipairs({ "summon pls", "inv", "summon?", "price?", "how much do you sell them for", "do you do summon service to org?",
		"u selling summons", "are you summoning to org", "can summon org?", "summon my guild mate pls", "WTB summon to Orgrimmar for 1g" }) do
		eq(DR.WhisperAsks(line), true, "asks: " .. line)
	end
	for _, line in ipairs({ "hi", "omw", "ty for summ", "cheers for the summon", "tyvm summon was quick", "already got a summon", "selling summons 1g",
		"our guild is recruiting, inv?", "[Wuber] summon to org 1g" }) do
		eq(DR.WhisperAsks(line), false, "does not ask: " .. line)
	end
	T.clean(w)
end)

test("whisper sound: public chat and a whisper from the same player are one request", function()
	local w, a, DR = openDriver()
	w:chatFrom(ASKER, "WTB summon to Orgrimmar", "CHANNEL", "Trade", "Horde")
	w:advance(5)
	eq(count(a, "lead"), 1, "the public line rings")
	whisper(w, ASKER, "how much is a summon?")
	eq(count(a, "lead"), 1, "their whisper 5 s later does not")
	T.clean(w)
end)

test("whisper sound: after their ride a thank-you is silent and a new request rings", function()
	local w, a, DR = openDriver(true)
	local c = DR.Create(ASKER, "joined", "whisper")
	DR.SetState(c, "arrived")
	DR.SetState(c, "done")
	DR.Remove(c, "done")
	w:advance(10)
	whisper(w, ASKER, "that was a great summon")
	eq(count(a, "lead"), 0, "talk about the ride they had")
	w:advance(5)
	whisper(w, ASKER, "can i get a summon to orgrimmar")
	eq(count(a, "lead"), 1, "asking for the next one")
	T.clean(w)
end)

test("whisper sound: a request through the app and its whisper make one sound, in either order", function()
	for _, busy in ipairs({ false, true }) do
		for _, first in ipairs({ "app", "whisper" }) do
			local w, a, DR = openDriver(busy)
			local function app()
				DR.ENGINE.onRequest({ id = "AAAAAA", buyer = ASKER, dest = "Orgrimmar", price = DR.char().price, riderVer = a.W.VERSION })
				w:advance(0.5)
			end
			local function line() whisper(w, ASKER, "WTB summon to Orgrimmar for " .. a.W.Money(DR.char().price)) end
			if first == "app" then app() line() else line() app() end
			w:advance(5)
			local c = DR.Find(ASKER)
			ok(c and c.state == "invited" and c.wuberRide == "AAAAAA", "one rider, on the app's ride")
			local heard = count(a, "lead") + count(a, "request")
			-- (somebody waiting and the app first: a request through the app is silent then, as before)
			eq(heard, (busy and first == "app") and 0 or 1, ("one sound (%s first, %s)"):format(first, busy and "list in use" or "empty list"))
			T.clean(w)
		end
	end
end)

test("whisper sound: closed, blocked, crew, the switches, a fight and the 3 s gap", function()
	local w, a, DR = openDriver(true)
	local n = 0
	local function ask(why, want)
		n = n + 1
		local name = "Asker " .. ("abcdefghijkl"):sub(n, n):upper() .. "two"
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
		local was = count(a, "lead")
		if why == "blocked" then DR.db.blocklist[key(name)] = { name = name } end
		if why == "crew" then DR.SetCrewMember(name, "lock", true) end
		whisper(w, name, "how much for summon?")
		eq(count(a, "lead") - was, want, why)
		return name
	end
	ask("a driver who is open", 1)
	ask("another player within 3 s", 0)
	w:advance(4)
	ask("blocked", 0)
	ask("crew", 0)
	a.W.db.leadSound = false
	ask("the sound's own switch off", 0)
	a.W.db.leadSound = true
	for _, mode in ipairs({ "fares", "off" }) do
		a.W.db.driverSounds = mode
		ask("Driver sounds: " .. mode, 0)
	end
	a.W.db.driverSounds = "all"
	w:enterCombat(a)
	ask("a fight", 0)
	w:leaveCombat(a)
	w:advance(4)
	ask("the fight is over", 1)
	w:advance(4)
	DR.SetOpen(false)
	w:advance(1)
	ask("closed", 0)
	T.clean(w)
end)
