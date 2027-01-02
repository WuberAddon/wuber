-- 2.9.6, a name spelled with a hyphen too many ("Ana Smith-", "Ana- Smith", "Ana--Smith"). No character is called so, but W.Key
-- folds it onto Ana Smith. It is not taken when it is passed on, and the game's "No player named" line about it says nothing
-- about Ana: she stays in the list, in the queue and in a ride. Both games are played: one that bounces such a whisper, one that
-- forgives the hyphen.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 odd name"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local S = dofile(T.dir .. "/lib/strangers.lua")
local ME, ANA, FAY, PAL = T.TESTCHAR, "Ana Smith", "Fay Reed", "Pal Friend"
local LINE = "No player named '%s' is currently playing."

local function k2(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function odd(name) return name:find("%-$") ~= nil or name:find("%-[ %-]") ~= nil end

-- a game that takes a name to the letter: a whisper to an odd spelling comes back
local function toTheLetter(w)
	local real = w.sendAddon
	w.sendAddon = function(self, c, prefix, text, chat, target, ...)
		if chat == "WHISPER" and odd(tostring(target)) then
			self:after(0.3, function() c:chatEvent("CHAT_MSG_SYSTEM", LINE:format(target)) end, c, "bounce")
			return 0
		end
		return real(self, c, prefix, text, chat, target, ...)
	end
end
local function oddWhispers(w, from)
	local n = 0
	for _, m in ipairs(w.addonLog) do
		if m.chatType == "WHISPER" and m.from == from and odd(tostring(m.target)) then n = n + 1 end
	end
	return n
end

test("296 odd name: which spellings are odd", function()
	local W = T.rider(T.newWorld(), ME).W
	for _, n in ipairs({ "Ana Smith", "Ana-Smith", "Jean-Luc Picard", "Jean-Luc-Picard", "Ana Smith-Jones", "Ana Smith-CAMWOW EU4 Realm 5",
		"Ana-Smith-CAMWOWEU4Realm7PvE", "O'Ana Smith" }) do
		eq(W.OddSpelling(n), false, n)
		eq(W.NotFoundKey(LINE:format(n)), W.Key(n), "the line about " .. n)
	end
	for _, n in ipairs({ "Ana Smith-", "Ana- Smith", "Ana -Smith", "Ana--Smith", "Ana-Smith-", "Ana Smith--", "-Ana Smith", "Jean--Luc Picard" }) do
		eq(W.OddSpelling(n), true, n)
		eq(W.NotFoundKey(LINE:format(n)), nil, "the line about " .. n)
		eq(W.Mod("Net.Discovery").goodName(n) == nil or not odd(W.Mod("Net.Discovery").goodName(n)), true, "no name to whisper: " .. n)
	end
	eq(W.NotFoundKey("Hello there."), nil, "another line")
end)

for _, letter in ipairs({ true, false }) do
	local game = letter and "a game that bounces them" or "a game that forgives them"
	test("296 odd name: drivers named so in a passed-on list stay in the list, " .. game, function()
		local w = T.newWorld({ seed = 11 })
		local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
		T.settle(w)
		if letter then toTheLetter(w) end
		local names = {}
		for i = 1, 6 do names[i] = "Hon" .. string.char(96 + i) .. " Est" .. string.char(96 + i) S.online(w, names[i]) end
		S.online(w, PAL)
		r.W.UI.Toggle(true)
		local function beacon(name)
			local f = {}
			for i = 1, 34 do f[i] = "" end
			f[1], f[2], f[3], f[4], f[5], f[7], f[8], f[9], f[11], f[13], f[14], f[16] =
				"Ratchet", "1413", "500", "500", "6000", "open", "1", "4", r.W.VERSION, "0", "1", "1"
			w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL", r)
		end
		for s = 1, 200 do
			w:advance(1)
			for i, n in ipairs(names) do if s % 60 == i * 2 then beacon(n) end end
			if s == 5 or s == 100 then
				local said = {}
				for i, n in ipairs(names) do said[i] = i % 2 == 0 and n .. "-" or (n:gsub(" ", "- ")) end
				w:inject(PAL, "K~1~" .. table.concat(said, "~"), "WHISPER", r)
			end
		end
		eq(oddWhispers(w, ME), 0, "no whisper to such a name")
		for _, n in ipairs(names) do ok(r.W.drivers[r.W.Key(n)], n .. " is listed") end
	end)
end

test("296 odd name: the line about it leaves the list and a ride alone, the line about the driver does not", function()
	local w = T.newWorld()
	local d, r = T.driver(w, ANA, { spot = "Undercity" }), T.rider(w, ME)
	T.goOnline(d, { price = 20000 })
	w:advance(5)
	local W, key = r.W, k2(ANA)
	ok(W.drivers[key], "setup: Ana is listed")
	for _, n in ipairs({ ANA .. "-", "Ana- Smith" }) do
		r:chatEvent("CHAT_MSG_SYSTEM", LINE:format(n))
		ok(W.drivers[key], "still listed after the line about " .. n)
	end
	local t = W.Now()
	W.ride = { id = "rideOdd", driver = ANA, addr = ANA, driverKey = key, service = ANA, dest = "Undercity", price = 20000,
		state = "requesting", at = t, changed = t }
	r:chatEvent("CHAT_MSG_SYSTEM", LINE:format(ANA .. "-"))
	eq(W.ride.state, "requesting", "the ride goes on")
	r:chatEvent("CHAT_MSG_SYSTEM", LINE:format(ANA))
	eq(W.ride.state, "declined", "her own name: she is gone")
	eq(W.drivers[key], nil, "and off the list")
end)

-- Ana drives with a full group; Fay waits in her queue.
local function queued()
	local w = T.H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10,
		saved = { Wuber = { chars = { [k2(ANA)] = { wizard = true } } } } })
	local names = { ANA }
	for i = 1, 4 do names[i + 1] = "Gu" .. ("abcd"):sub(i, i) .. " Stone" w:addBot(names[i + 1], { spot = "Undercity", class = "WARRIOR" }) end
	w:group(names)
	w:addBot(PAL, { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	a.W.Drive.SetPrice(50000)
	ok(a.W.Drive.SetOpen(true), "setup: Ana opens")
	w:advance(5)
	local r = w:addClient(FAY, { spot = "Orgrimmar", class = "WARRIOR", money = 1000000 })
	w:advance(15)
	ok(r.W.RequestRide(k2(ANA)), "setup: Fay asks")
	w:advance(9)
	ok(a.W.Drive.customers[k2(FAY)], "setup: Ana has Fay")
	return w, a, r, a.W.Drive
end

for _, letter in ipairs({ true, false }) do
	test("296 odd name: a rider in the queue stays when a table question names her so, " .. (letter and "a game that bounces them" or "a game that forgives them"), function()
		local w, a, r, A = queued()
		if letter then toTheLetter(w) end
		w:inject(PAL, a.W.Encode("Q", "", "", "", "", "l", "", a.W.VERSION, "", FAY .. "-"), "WHISPER", a)
		w:advance(5)
		a:chatEvent("CHAT_MSG_SYSTEM", LINE:format(FAY .. "-"))
		w:advance(75)
		eq(oddWhispers(w, ANA), 0, "no whisper to such a name")
		ok(A.customers[k2(FAY)], "Fay is still in Ana's queue")
		ok(r.W.RideActive(), "and her ride runs: " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason))
	end)
end

for _, speaks in ipairs({ true, false }) do
	test("296 odd name: a queued rider whose own name bounced " .. (speaks and "stays when she is heard again" or "goes when she stays silent"), function()
		local w, a, _, A = queued()
		w:player(FAY).online = false
		a.W.SendTo(FAY, "P", "x", 1, 60) -- (any whisper to her: the game's own line comes back)
		w:advance(3)
		local c = A.customers[k2(FAY)]
		ok(c and c.offlineAt, "setup: her name bounced")
		w:player(FAY).online = speaks
		if speaks then w:inject(FAY, a.W.Encode("Q", "", "", "", "", "", "", a.W.VERSION), "WHISPER", a) end
		w:advance(75)
		eq(A.customers[k2(FAY)] ~= nil, speaks, "in Ana's queue")
	end)
end
