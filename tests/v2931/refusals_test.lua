-- What a rider hears right after they picked an open driver, each a whole request between two windows. A driver whose row is open says yes, also
-- in a fight or inside an instance; an answer at once that it can't be comes only when something changed since the driver was last heard, or
-- when it lies with the rider (the invite turned away, away from the group twice), and the page says which.
local T = ...
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function scene(before)
	local w = H.NewWorld({})
	local d, r = P.driver(w), P.rider(w)
	P.noEats(d, r)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	if before then before(w, d, r) end
	return w, d, r
end
-- picks the driver and asks; the ride's state and reason once somebody has answered
local function ask(w, r, name)
	if not r.W.RequestRide(name or P.DRIVER) then return "not asked" end
	local stop = w.time + 5
	while r.W.ride and r.W.ride.state == "requesting" and w.time < stop do w:advance(0.2) end
	return r.W.ride and r.W.ride.state, r.W.ride and r.W.ride.reason
end

for name, late in pairs({
	["in a fight"] = function(w, d) w:enterCombat(d) end,
	["inside an instance"] = function(_, d) d.player.inInstance = true end,
	["who raised the price a moment ago"] = function(_, d) d.W.Char().price = 30000 end,
}) do
	test("refusals 2931: an open driver " .. name .. " takes the ride", function()
		local w, d, r = scene()
		late(w, d, r)
		local state = ask(w, r)
		ok(state ~= "declined" and state ~= "not asked", "taken: " .. tostring(state))
		P.reach(w, r, "ingroup")
		T.clean(w)
	end)
end

for name, case in pairs({
	["paused a moment ago"] = { "closed", "They've just closed for now.", function(_, d) d.W.Drive.SetPaused(true) end },
	["closed a moment ago"] = { "closed", "They've just closed for now.", function(_, d) d.W.Drive.SetOpen(false) end },
	["went away from the keyboard a moment ago"] = { "closed", "They've just closed for now.", function(_, d) d.player.afk = true end },
}) do
	test("refusals 2931: a driver who " .. name .. " says so, and their row is open no more", function()
		local w, d, r = scene()
		eq(r.W.drivers[P.key(P.DRIVER)].state, "open", "the row the rider picked")
		case[3](w, d, r)
		local state, reason = ask(w, r)
		eq(state, "declined", "answered at once")
		eq(reason, case[1], "why")
		w:advance(1)
		r.W.UI.Show("request")
		w:advance(0.5)
		ok(P.sees(r, case[2]), "the page says why (" .. T.list(r:visibleTexts()) .. ")")
		w:advance(5)
		local row = r.W.drivers[P.key(P.DRIVER)]
		ok(not row or row.state ~= "open", "nobody picks that row again")
		T.clean(w)
	end)
end

test("refusals 2931: a rider whose game turns every group invite away hears that from each driver, not that the driver is closed", function()
	local w, d, r = scene()
	local second = P.driver(w, P.SECOND, { clickerNames = { "Eli Helper", "Flo Helper" }, price = 12000 })
	P.noEats(second)
	P.open(w, second)
	P.knows(w, r, P.SECOND)
	local invite = w.invite
	function w.invite(self, client, name, ...)
		if H.key(name) ~= H.key(P.RIDER) then return invite(self, client, name, ...) end
		self:after(0.1, function() client:chatEvent("CHAT_MSG_SYSTEM", P.RIDER .. " declines your group invitation.") end, client, "no")
	end
	for _, who in ipairs({ P.DRIVER, P.SECOND }) do
		ask(w, r, who)
		w:advance(3)
		eq(r.W.ride.state, "declined", who .. ": over")
		eq(r.W.ride.reason, "invite", who .. ": why")
		r.W.UI.Show("request")
		w:advance(0.5)
		ok(P.sees(r, "Their group invite wasn't accepted. Ask again, then accept the invite."), "the page says it (" .. T.list(r:visibleTexts()) .. ")")
		r.W.ClearRide()
		w:advance(1)
	end
	T.clean(w)
end)
