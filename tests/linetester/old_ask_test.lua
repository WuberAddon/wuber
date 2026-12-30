-- Version 3: a rider still waiting in the queue is as old after a /reload or a login as their request is: nobody is invited by
-- itself longer than DR.QUEUE_TTL after they asked.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local DAN = "Dan Miller"

local function asked(ago)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.char().price = 10000
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	a.env.UnitIsAFK = function() return true end -- (away: nobody is invited meanwhile)
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(2)
	w:addBot(DAN, { spot = "Ratchet", acceptsInvites = true, faction = "Horde" })
	w:chatFrom(DAN, "summon pls", "WHISPER", T.ANITA, "Horde")
	w:advance(ago)
	eq(DR.Find(DAN) and DR.Find(DAN).state, "queued", "waits")
	return w, a
end
local function login(w, a, away)
	local saved = w:logout(a)
	w:advance(away)
	return T.driver(w, T.ANITA, { spot = "Undercity", saved = saved })
end

for _, away in ipairs({ 90, 580 }) do
	test("old ask: 14 minutes before the logout, back after " .. away .. " s: nobody is invited", function()
		local w, a = asked(840)
		local b = login(w, a, away)
		w:advance(30)
		eq(#w.invites, 0, "no invite")
		eq(b.W.Drive.Find(DAN), nil, "off the list")
		T.clean(w)
	end)
end

test("old ask: one minute before the logout, back after a minute: invited as before", function()
	local w, a = asked(60)
	login(w, a, 60)
	w:advance(30)
	eq(#w.invites, 1, "invited")
	T.clean(w)
end)

test("old ask: a /reload does not begin the time again", function()
	local w, a = asked(600)
	local b = w:reload(a)
	b.env.UnitIsAFK = function() return true end
	b:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(2)
	local DR = b.W.Drive
	local c = DR.Find(DAN)
	ok(c and c.state == "queued", "back in the queue")
	local age = b.env.GetTime() - c.at
	ok(age >= 600 and age < 640, "ten minutes old: " .. age)
	w:advance(330)
	eq(DR.Find(DAN), nil, "gone a quarter of an hour after they asked")
	eq(#w.invites, 0, "never invited")
	T.clean(w)
end)
