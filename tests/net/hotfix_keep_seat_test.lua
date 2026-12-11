-- Tests for 2.6.3 fix step 04: a client whose channel works never leaves it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, ANA, TESTCHAR = T.ANITA, T.BOB, T.ANA, T.TESTCHAR

local function refuseChannel(client)
	local prev = client.fire
	client.fire = function(self, event, ...)
		if event == "CHAT_MSG_ADDON" and select(3, ...) == "CHANNEL" then return end
		return prev(self, event, ...)
	end
end

local function dropOwnEcho(client)
	local prev = client.fire
	local me = client.W.Key(client.player.name)
	client.fire = function(self, event, ...)
		if event == "CHAT_MSG_ADDON" and select(3, ...) == "CHANNEL" then
			local sender = select(4, ...)
			if type(sender) == "string" and client.W.Key(sender) == me then return end
		end
		return prev(self, event, ...)
	end
end

local function whisperedQs(w, from, to)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		if not to or (m.target and string.lower(m.target) == string.lower(to)) then
			out[#out + 1] = m
		end
	end
	return out
end

test("hotfix keep seat (1): rider with working channel and peer hearing others never leaves (case a closed)", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(r, "lonely")
	w:addBot("PeerBot")
	T.settle(w)
	for _ = 1, 10 do
		w:inject("PeerBot", "Q~1~1", "WHISPER", r)
		r.W.Ping()
		w:advance(60)
	end
	ok(r.W.fallback.echoAt ~= nil, "rider heard its own channel echo")
	eq(r.leftChannels, nil, "working channel never leaves even when peer hears others")
	eq(r.W.net.rejoined, false, "rejoined remains false")
	T.clean(w)
end)

test("hotfix keep seat (2): rider with working channel and nobody else never leaves, still runs silent-ping whisper round", function()
	local w = dofile(T.dir .. "/lib/rings_off.lua")(T)(T.newWorld({ realm = T.H.FOUNDER_REALM }))
	for _, name in ipairs({ ANITA, BOB, ANA }) do
		local c = T.rider(w, name)
		w:splitChannel(c, "other")
	end
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(r, "lonely")
	local stamp = r.env.time()
	r.W.db.seenDrivers = {
		[r.W.Key(ANITA)] = { name = ANITA, addr = ANITA, at = stamp - 10 },
		[r.W.Key(BOB)]   = { name = BOB,   addr = BOB,   at = stamp - 20 },
		[r.W.Key(ANA)]   = { name = ANA,   addr = ANA,   at = stamp - 30 },
	}
	T.settle(w)
	eq(#whisperedQs(w, TESTCHAR, ANITA), 1, "initial login round asked Anita once")
	ok(r.W.fallback.echoAt ~= nil, "rider heard its own channel echo")

	w:advance(90)
	eq(#whisperedQs(w, TESTCHAR, ANITA), 2, "silent-ping whisper round still runs after 75 s")
	eq(#whisperedQs(w, TESTCHAR, BOB), 2, "silent-ping whisper round asked Bob too")
	eq(#whisperedQs(w, TESTCHAR, ANA), 2, "silent-ping whisper round asked Ana too")

	w:advance(510)
	eq(r.leftChannels, nil, "working channel with echo never leaves")
	eq(r.W.net.rejoined, false, "rejoined remains false")
	T.clean(w)
end)

test("hotfix keep seat (3): refused rider keeps its one retry per session", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR)
	refuseChannel(r)
	T.settle(w)
	if not r.W.fallback.pingAt then r.W.Ping() end
	ok(r.W.fallback.pingAt ~= nil, "rider pingAt is set")

	w:advance(90)
	eq(r.leftChannels, 1, "refused rider leaves once within 90 s")
	eq(r.W.net.rejoined, true, "rejoined is true after retry")

	w:advance(600)
	eq(r.leftChannels, 1, "refused rider never retries a second time in the session")
	T.clean(w)
end)

test("hotfix keep seat (4): rider with no own echo but others heard never leaves", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	dropOwnEcho(r)
	T.settle(w)
	T.goOnline(d)
	w:advance(600)
	ok(r.W.fallback.chanOthersAt ~= nil, "rider heard another player on channel")
	eq(r.leftChannels, nil, "never leaves when others are heard")
	eq(r.W.net.rejoined, false, "rejoined remains false")
	T.clean(w)
end)

test("hotfix keep seat (5): driver with working channel and peer hearing others never leaves", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, ANITA, { copy = "lonely" })
	w:splitChannel(d, "lonely", { healOnRejoin = true })
	local dan = T.driver(w, "Dan Driver")
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	T.goOnline(dan)
	for _ = 1, 4 do
		r.W.Ping()
		w:advance(60)
	end
	ok(r.W.drivers["anita lift"] and r.W.drivers["anita lift"].via == "WHISPER", "rider hears Anita by whisper")
	ok(r.W.drivers["dan driver"] and r.W.drivers["dan driver"].via == "CHANNEL", "and Dan on the channel")
	for _ = 1, 4 do
		r.W.Ping()
		w:advance(60)
	end
	eq(d.leftChannels, nil, "driver with working channel never leaves")
	eq(d.W.net.rejoined, false, "driver rejoined remains false")
	T.clean(w)
end)

test("hotfix keep seat (6): combat guard blocks refused rider rejoin until combat ends", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR)
	refuseChannel(r)
	T.settle(w)
	if not r.W.fallback.pingAt then r.W.Ping() end
	ok(r.W.fallback.pingAt ~= nil, "rider pingAt is set")

	w:advance(30)
	eq(r.leftChannels, nil, "not yet rejoined before 75 s")

	w:enterCombat(r)
	w:advance(120)
	eq(r.leftChannels, nil, "never leaves channel while in combat")
	eq(r.W.net.rejoined, false, "rejoined flag stays false in combat")

	w:leaveCombat(r)
	w:advance(10)
	eq(r.leftChannels, 1, "rejoins once out of combat")
	eq(r.W.net.rejoined, true, "rejoined flag is set after leaving combat")
	T.clean(w)
end)
