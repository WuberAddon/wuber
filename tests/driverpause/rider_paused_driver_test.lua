-- (Decision: rider words while the booked driver is paused) A rider the driver accepted but has not invited yet
-- (the group is full) read "A group invite is on its way shortly." and "You're next · any moment now" for as long as
-- the driver stayed paused (by hand, away, or since 2.4.8 the crew not complete), although no invite comes then.
-- While the driver's beacon says paused the ride page says so; when the driver is back the invite goes as before.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL, DEE = "Ana Smith", "Bea Jones", "Cal Brown", "Dee Grey"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function has(c, s)
	for _, e in ipairs(H.drawnTexts(c)) do if e.text:find(s, 1, true) then return true end end
	return false
end

-- a driver with a full group (maxGroup 4: the crew of three and one other), a Wuber rider accepted and waiting
local function queued()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK",
		saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } } } } })
	a.crewRule = true
	for _, n in ipairs({ BEA, CAL, DEE }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	local r = T.rider(w)
	T.settle(w)
	w:group({ ANA, BEA, CAL, DEE })
	w:advance(2)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().maxGroup = 4
	ok(DR.SetOpen(true), "open")
	w:advance(8)
	ok(r.W.RequestRide("ana smith"), "the rider books")
	w:advance(4)
	eq(r.W.ride and r.W.ride.state, "accepted", "accepted, waiting for room")
	r.W.UI.Toggle(true)
	w:advance(2)
	return w, a, r, DR
end

for _, how in ipairs({ "hand", "crew" }) do
	test("rider paused driver (" .. how .. "): the ride page says the driver paused, not that the invite is on its way", function()
		local w, a, r, DR = queued()
		ok(has(r, "on its way"), "before the pause: the invite is on its way")
		if how == "hand" then DR.SetPaused(true) else w:leave(CAL) end
		w:advance(8)
		eq(r.W.ride and r.W.ride.state, "accepted", "the rider keeps the ride")
		ok(not has(r, "on its way"), "paused: no invite on its way")
		ok(not has(r, "any moment now"), "paused: no any moment now")
		ok(has(r, "Ana has paused for now. You keep your place in line."), "paused: the page says so")
		if how == "hand" then DR.SetPaused(false) else w:join(w:player(ANA), w:player(CAL)) end
		w:leave(DEE)
		w:advance(8)
		ok(r.W.ride and (r.W.ride.state == "invited" or r.W.ride.state == "ingroup"), "back: invited (" .. tostring(r.W.ride and r.W.ride.state) .. ")")
		T.clean(w)
	end)
end
