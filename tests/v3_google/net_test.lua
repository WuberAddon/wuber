-- 3.0.0: Net under the event orders and answers of the real game: a driver who is just back, chat lines we leave alone, a driver
-- who opens again.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("google net: a booking goes out to a driver in the group who was offline a moment ago and has just been heard", function()
	local w = T.newWorld({ whisperCheck = { delay = 0.05 } })
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:group({ T.TESTCHAR, T.ANITA })
	T.settle(w, 15)
	d.player.online = false
	r.W.SendTo(T.ANITA, "Q", "p1")
	w:advance(1)
	eq(r.W.Mod("Net.Transport").ask.proven, true, "the scene: the game's offline answer has proven right")
	d.player.online = true
	r:fire("CHAT_MSG_ADDON", "WUBER", "D~1~Ratchet~50000", "WHISPER", T.ANITA, T.TESTCHAR, 0, 0, "", 0)
	w:advance(0.5)
	local n = r.W.net.notSent or 0
	r.W.SendTo(T.ANITA, "R", "id-back", "Ratchet", 50000, "s", 0, "3.0.0")
	w:advance(0.5)
	eq(r.W.net.notSent or 0, n, "the booking is sent")
	T.clean(w)
end)

test("google net: a chat line without a Book link is not rewritten: the filter gives back false alone", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local f = r.W.BookChatFilter
	for _, line in ipairs({ "WTS [Black Lotus] 40g", "[Wuber] Selling summons to Undercity, 50s.", "[Wuber Eats] water 10s" }) do
		eq(select("#", f(nil, "CHAT_MSG_CHANNEL", line, "Bob Stone", "", "2. Trade - City", "", "", 0, 2, "Trade")), 1, line)
		eq(select("#", f(nil, "CHAT_MSG_SAY", line, "Bob Stone")), 1, "said: " .. line)
	end
	T.clean(w)
end)

test("google net: a rider with no channel finds a driver who was paused and opens again, also with a saved name that is silent", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.wuberNamesDead = true -- (every name refuses: whispers are all there is)
	local d = T.driver(w, T.BOB, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	local quiet = w:addClient("Cal Reed", { spot = "Ratchet", class = "WARLOCK" }) -- (runs Wuber, does not drive)
	w:advance(20)
	T.goOnline(d)
	T.goOnline(quiet)
	r.W.SendTo(T.BOB, "Q", 0) -- (both are saved: heard open)
	r.W.SendTo("Cal Reed", "Q", 0)
	w:advance(5)
	w:closeClient(quiet, false) -- (cut off, and back without driving: the rider never hears a goodbye)
	w:advance(5)
	w:addClient("Cal Reed", { spot = "Ratchet", class = "WARLOCK" })
	d.W.Drive.SetPaused(true)
	w:advance(50)
	r.W.SendTo(T.BOB, "Q", 0)
	w:advance(60)
	r.W.UI.Toggle(true)
	w:advance(20)
	local key = r.W.Key(T.BOB)
	eq(r.W.OnNetwork() and true or false, false, "the scene: the rider is in no channel")
	eq(r.W.drivers[key] and r.W.drivers[key].state, "paused", "the scene: the driver is heard as paused")
	d.W.Drive.SetPaused(false)
	local after
	for s = 1, 400 do
		w:advance(1)
		if r.W.drivers[key] and r.W.drivers[key].state == "open" then after = s break end
	end
	ok(after and after <= 180, "seconds until the rider sees the driver open again: " .. tostring(after))
	T.clean(w)
end)
