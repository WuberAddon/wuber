-- Tests for 2.6.5: fewer bounced whispers, and a driver heard by whisper no longer drops off and comes back.
-- Real traffic (11 Dec 2026): a rider's client had 40 to 100 hidden whispers a session answered "No player named", and
-- a driver who was open all along left a founder's list at 11 minutes and came back minutes later.
--   1. A name that just bounced is not whispered again while its back-off runs: no question, names, "booked" note or
--      bounty (the last two went to every driver asked in the last 5.5 min, bounced or not). A ride's own messages go.
--   2. A name that bounces again is left alone longer each time (5 min, 30 min, an hour) until that player whispers.
--   3. A driver listed from her own whisper is asked once more shortly before her row would lapse, when her row
--      matters (a founder's client, an open window, a favourite or watched place): open, she answers and stays; closed,
--      she does not and leaves when she always did.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA, BOB, TESTCHAR = T.ANITA, T.BOB, T.TESTCHAR
-- WUBER_LIST_SEED=n runs the file with another seed for the world's random numbers (a sweep before a push: the hosted
-- runners draw other numbers).
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5

-- the whispers that left a client for one player since a place in the log (kind nil: any)
local function whispersTo(w, from, target, since, kind)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.target == target
			and (not kind or e.text == kind or e.text:find("^" .. kind .. "~")) then
			n = n + 1
		end
	end
	return n
end

test("bounce 2.6.5: a name that just bounced is not whispered again until she is heard from; a ride's own message still goes", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	local p = w:addBot("Gone Driver")
	p.online = false
	local key = a.W.Key("Gone Driver")
	local fb = a.W.fallback
	local mark = #w.addonLog
	ok(a.W.SendTo("Gone Driver", "Q", 0), "the first question goes")
	w:advance(3)
	eq(whispersTo(w, TESTCHAR, "Gone Driver", mark), 1, "one whisper left")
	ok(fb.offlineUntil[key] ~= nil, "it bounced: the name is left alone for a while")
	ok(not a.W.SendTo("Gone Driver", "Q", 0), "no second question")
	ok(not a.W.SendTo("Gone Driver", "K", "Some Driver:1"), "no names")
	ok(not a.W.SendTo("Gone Driver", "B"), "no 'booked' note")
	ok(not a.W.SendTo("Gone Driver", "W", "Orgrimmar", 5000), "no bounty")
	w:advance(5)
	eq(whispersTo(w, TESTCHAR, "Gone Driver", mark), 1, "nothing more was whispered to the bounced name")
	p.online = true
	w:inject("Gone Driver", "Q~1~0", "WHISPER", a)
	w:advance(1)
	eq(fb.offlineUntil[key], nil, "a whisper from her ends the back-off")
	eq(fb.bounced[key], nil, "and the row of her bounces")
	ok(a.W.SendTo("Gone Driver", "Q", 0), "now a question goes")
	w:advance(3)
	eq(whispersTo(w, TESTCHAR, "Gone Driver", mark, "Q"), 2, "and it left")
	T.clean(w)
end)

test("bounce 2.6.5: a ride's own message is never held back by a bounce", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	local p = w:addBot("Gone Driver")
	p.online = false
	local mark = #w.addonLog
	a.W.SendTo("Gone Driver", "Q", 0)
	w:advance(3)
	ok(a.W.fallback.offlineUntil[a.W.Key("Gone Driver")] ~= nil, "bounced")
	ok(a.W.SendTo("Gone Driver", "C", "ride1"), "a ride message is taken")
	w:advance(3)
	eq(whispersTo(w, TESTCHAR, "Gone Driver", mark, "C"), 1, "and whispered")
	T.clean(w)
end)

test("bounce 2.6.5: a name that bounces again is left alone longer each time: 5 min, 30 min, an hour", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	local p = w:addBot("Gone Driver")
	p.online = false
	local key = a.W.Key("Gone Driver")
	local fb = a.W.fallback
	local want = { 300, 1800, 3600, 3600 }
	for i, secs in ipairs(want) do
		ok(a.W.SendTo("Gone Driver", "Q", 0), "question " .. i .. " goes (the back-off before it is over)")
		w:advance(2)
		local off = fb.bounced[key] and fb.bounced[key].till
		ok(off ~= nil, "bounce " .. i .. " noted")
		local left = off and (off - a.env.GetTime()) or 0
		ok(left > secs - 5 and left <= secs, "bounce " .. i .. ": left alone for " .. secs .. " s (got " .. string.format("%.0f", left) .. ")")
		-- the flag other code reads as "her name bounced just now" keeps its 5 minutes
		local flag = fb.offlineUntil[key] and (fb.offlineUntil[key] - a.env.GetTime()) or 0
		ok(flag > 295 and flag <= 300, "bounce " .. i .. ": the just-bounced flag stays 5 minutes (got " .. string.format("%.0f", flag) .. ")")
		if secs > 300 then
			w:advance(400)
			ok(not a.W.SendTo("Gone Driver", "Q", 0), "bounce " .. i .. ": no question 400 s later (the longer wait runs)")
			ok(not a.W.Mod("Net.Base").away(key, a.env.GetTime() + secs) , "bounce " .. i .. ": and it ends")
			w:advance(secs - 400)
		else
			w:advance(secs)
		end
	end
	-- heard from: the row starts again
	p.online = true
	w:inject("Gone Driver", "Q~1~0", "WHISPER", a)
	w:advance(1)
	p.online = false
	ok(a.W.SendTo("Gone Driver", "Q", 0), "a question after she was heard from")
	w:advance(2)
	local off = fb.bounced[key] and fb.bounced[key].till
	local left = off and (off - a.env.GetTime()) or 0
	ok(left > 295 and left <= 300, "after a whisper from her the next bounce is a first one again (got " .. string.format("%.0f", left) .. ")")
	T.clean(w)
end)

-- (a guard: it passes on the code before 2.6.5 too) Leylines asks a name again on purpose: a told name that bounces twice is an
-- invented one, and its strikes are how a lying driver is found out. The hold-back must not swallow those questions.
test("bounce 2.6.5 guard: a whisper Leylines hands over still goes to a name that bounced", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	if not (a.W.RINGS_ON and a.W.modules and a.W.modules["Net.RingBudget"]) then T.clean(w) return end
	local p = w:addBot("Gone Driver")
	p.online = false
	local key = a.W.Key("Gone Driver")
	local mark = #w.addonLog
	a.W.SendTo("Gone Driver", "Q", 0)
	w:advance(3)
	ok(a.W.Mod("Net.Base").away(key, a.env.GetTime()), "bounced: left alone")
	ok(not a.W.SendTo("Gone Driver", "Q", 0), "a plain question is refused")
	local outcome
	local staged = a.W.Mod("Net.RingBudget").offer("check", key .. ":v", "Gone Driver", "Q", function() return { 0 } end, function(o) outcome = o end)
	ok(staged ~= false, "the ring's check is taken")
	w:advance(8)
	eq(outcome, "sent", "and it left")
	eq(whispersTo(w, TESTCHAR, "Gone Driver", mark, "Q"), 2, "two questions reached the game: the first and the ring's check")
	T.clean(w)
end)

-- A founder's client that cannot hear the channel (another copy of it): it knows a driver only from her whispers.
local function founderAndDriver(w)
	local a = T.rider(w, ANITA)
	local d = T.driver(w, BOB, { spot = "Ratchet" })
	w:splitChannel(d, "elsewhere")
	T.settle(w)
	T.goOnline(d)
	w:advance(10)
	return a, d, a.W.Key(BOB)
end

test("flicker 2.6.5: a driver who stays open stays on a founder's list (no drop at 11 min and return at 15)", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = SEED })
	local a, d, key = founderAndDriver(w)
	ok(a.W.drivers[key] ~= nil, "the founder's client lists the driver from her announce")
	eq(a.W.drivers[key].via, "WHISPER", "heard by whisper only")
	local mark = #w.addonLog
	local gone, firstGone = 0, nil
	for _ = 1, 400 do
		w:advance(5)
		if a.W.drivers[key] == nil then
			gone = gone + 1
			firstGone = firstGone or w.time
		end
	end
	eq(gone, 0, "she never leaves the list in 33 min (first gone at " .. tostring(firstGone) .. ")")
	local asked = whispersTo(w, ANITA, BOB, mark, "Q")
	ok(asked >= 1 and asked <= 5, "at the cost of a question now and then (" .. asked .. " in 33 min)")
	ok(d.W.Driver ~= nil, "(the driver is a full client)")
	T.clean(w)
end)

test("flicker 2.6.5: guard - a driver who closed without a word still leaves the list when she always did", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = SEED })
	local a, d, key = founderAndDriver(w)
	ok(a.W.drivers[key] ~= nil, "listed")
	local heardAt = a.W.drivers[key].whisperAt
	ok(type(heardAt) == "number", "from a whisper")
	w:logout(d) -- she is gone without an X reaching this client
	local mark = #w.addonLog
	local leftAt
	for _ = 1, 150 do
		w:advance(5)
		if not leftAt and a.W.drivers[key] == nil then leftAt = a.env.GetTime() end
	end
	ok(leftAt ~= nil, "she left the list")
	ok(leftAt and leftAt - heardAt <= a.W.Mod("Net.Base").NETK.DRIVER_TTL_WHISPER + 10, "no later than before: " .. string.format("%.0f", (leftAt or 0) - heardAt) .. " s after her last word")
	ok(whispersTo(w, ANITA, BOB, mark, "Q") <= 1, "asked once at most")
	T.clean(w)
end)

test("flicker 2.6.5: guard - an ordinary rider with the window closed asks nothing extra", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	w:addBot("New Lock", { spot = "Gadgetzan" })
	w:inject("New Lock", "D~1~Gadgetzan~1446~515~285~5000~Rides~open~1~1~H~2.6.4", "WHISPER", a)
	w:advance(2)
	local key = a.W.Key("New Lock")
	ok(a.W.drivers[key] ~= nil, "listed from her whisper")
	local mark = #w.addonLog
	w:advance(700)
	eq(whispersTo(w, TESTCHAR, "New Lock", mark, "Q"), 0, "no question: nobody is looking")
	eq(a.W.drivers[key], nil, "and the row lapsed as before")
	T.clean(w)
end)

-- The second PC's review of #788: a name that bounced and is then online again must not stay held back. Every sign she is
-- there ends the back-off (Net.Base Mod.backOnline).
local ADVERT = "[Wuber] Selling summons to Orgrimmar, 50s"

local function bouncedClient()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	local p = w:addBot("Gone Driver")
	p.online = false
	return w, a, p, a.W.Key("Gone Driver")
end

test("bounce 2.6.5: a driver who bounced, then logs on and advertises, gets the confirmation question at once", function()
	local w, a, p, key = bouncedClient()
	local fb = a.W.fallback
	-- her first advert: the question finds her gone already (she is a name we had not confirmed, so she is set aside too)
	a:fire("CHAT_MSG_CHANNEL", ADVERT, "Gone Driver", "", "2. Trade - City", "", "", 2, 2, "Trade - City")
	w:advance(5)
	ok(fb.bounced[key] ~= nil, "the question bounced")
	w:advance(60)
	p.online = true
	local mark = #w.addonLog
	a:fire("CHAT_MSG_CHANNEL", ADVERT, "Gone Driver", "", "2. Trade - City", "", "", 2, 2, "Trade - City")
	w:advance(5)
	eq(whispersTo(w, TESTCHAR, "Gone Driver", mark, "Q"), 1, "asked within seconds of her advert")
	eq(fb.bounced[key], nil, "the row of her bounces is over")
	T.clean(w)
end)

local SIGNS = {
	{ "a chat whisper", function(_, a) a:fire("CHAT_MSG_WHISPER", "hi", "Gone Driver") end },
	{ "a public line that names Wuber", function(_, a) a:fire("CHAT_MSG_SAY", "wuber is up", "Gone Driver") end },
	{ "a D over the channel", function(w, a) w:inject("Gone Driver", "D~1~Gadgetzan~1446~515~285~5000~Rides~open~1~1~H~2.6.4", "CHANNEL", a) end },
	{ "a Q over the channel", function(w, a) w:inject("Gone Driver", "Q~1~0", "CHANNEL", a) end },
	{ "a guild message", function(w, a) w:inject("Gone Driver", "Q~1~0", "GUILD", a) end },
	{ "a group message", function(w, a) w:inject("Gone Driver", "Q~1~0", "PARTY", a) end },
}
for _, sign in ipairs(SIGNS) do
	test("bounce 2.6.5: " .. sign[1] .. " from a name that bounced ends the back-off", function()
		local w, a, p, key = bouncedClient()
		local fb = a.W.fallback
		a.W.SendTo("Gone Driver", "Q", 0)
		w:advance(3)
		a.W.SendTo("Gone Driver", "Q", 0) -- refused
		ok(a.W.Mod("Net.Base").away(key, a.env.GetTime()), "bounced: left alone")
		p.online = true
		sign[2](w, a)
		w:advance(1)
		ok(not a.W.Mod("Net.Base").away(key, a.env.GetTime()), "no longer left alone")
		eq(fb.offlineUntil[key], nil, "the flag is gone")
		eq(fb.bounced[key], nil, "and the row")
		ok(a.W.SendTo("Gone Driver", "Q", 0), "a question goes")
		T.clean(w)
	end)
end
