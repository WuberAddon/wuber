-- 2.9.14 (Net/Beacons.lua, Reach): the questions to drivers whose name bounced, at the pace drivers really speak. On the walk's names an
-- unchanged driver says a word every 300 s (Net.ChannelScale K.EVERY), not every minute.
-- What must hold: who is out of reach is asked less and less, not at every word; and a driver whose question found no room for minutes
-- is asked at their next word, not left out for as long as the name is remembered (four hours).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local NAME = "Crowd Aa"

local function rider()
	local w = T.newWorld({ seed = 1, realm = "" })
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "", money = 9000000 })
	T.settle(w)
	ok(r.W.SetRuleset("EU-PvE"), "setup: picked")
	return w, r
end
local function say(w, r)
	local f = { "Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", "A", "2.9.13", "", "0", "0", "", "1" }
	for i = 17, 32 do f[i] = "" end
	f[29], f[32] = "A", "A7402"
	w:inject(NAME, "D~1~" .. table.concat(f, "~"), "CHANNEL", r, "WUBER", r.W.CHANNEL)
end
local function row(r) return r.W.drivers[r.W.Key(NAME)] end
local function questions(w)
	local n = 0
	for _, e in ipairs(T.msgs(w, "Q", T.TESTCHAR, "WHISPER")) do if H.key(e.target) == H.key(NAME) then n = n + 1 end end
	return n
end

test("crowd reload 2914: a driver out of reach who says a word every 5 minutes is asked less and less, not at every word", function()
	local w, r = rider()
	say(w, r) w:advance(3)
	r.W.SendTo(NAME, "Q", "1") w:advance(5)
	eq(row(r), nil, "setup: gone")
	local before = questions(w)
	for _ = 1, 24 do -- (two hours)
		w:advance(300)
		say(w, r)
		w:advance(5)
		eq(row(r), nil, "never listed")
	end
	local n = questions(w) - before
	ok(n >= 3 and n <= 7, "questions in two hours: " .. n)
	T.clean(w)
end)

test("crowd reload 2914: a driver whose question found no room for minutes is asked at their next word, and listed", function()
	local w, r = rider()
	local fb = r.W.fallback
	local p = w:addBot(NAME, { faction = "Alliance" })
	say(w, r) w:advance(3)
	p.online = false
	r.W.SendTo(NAME, "Q", "1") w:advance(5)
	eq(row(r), nil, "setup: logged out, and gone")
	p.online = true
	w:advance(300)
	local function full() for i = 1, 16 do fb.qSent[i] = r.env.GetTime() end end -- (the questions to a crowd take all the room)
	full()
	local before = questions(w)
	say(w, r)
	for _ = 1, 200 do full() w:advance(1) end
	eq(questions(w), before, "setup: no room")
	eq(row(r), nil, "setup: not listed yet")
	for i = #fb.qSent, 1, -1 do fb.qSent[i] = nil end
	w:advance(100)
	say(w, r)
	w:advance(6)
	eq(questions(w), before + 1, "asked at the next word")
	ok(row(r), "and listed")
	T.clean(w)
end)
