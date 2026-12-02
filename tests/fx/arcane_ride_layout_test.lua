-- The arcane fx on the rider's ride page lie clear of the page: the summoning circle, the rift, the hourglass, the
-- portal key and the step-bar tether are each wholly inside or wholly clear of every other box (no "half over" from the
-- layout checker), never over the dark header bar or the route chip on it, and the rift plays only when the portal
-- opens while the page watches (not again on a page built at the portal, as after a /reload).
-- Judged with the layout checker's own engine (tests/layout/engine.lua), at the hosted sweep's 1920x1080.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)

local function setup(scale)
	local untag = E.tag({ Wuber = H.ADDONS.Wuber })
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080, uiScale = scale })
	w:advance(15)
	c.W.UI.Toggle(true)
	w:advance(3)
	return w, c, untag -- kept tagging: the fx frames are made later, the first time a ride state wants them
end

local function ride(w, c, state, after)
	c.W.ride = { id = "fxride", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = state,
		at = c.env.GetTime(), service = "Bea's Rides" }
	c.W.Fire("RIDE")
	c.W.UI.RefreshNow()
	w:advance(after or 2)
end

-- the checker's problems that name an fx frame (made through Wuber/FX/Effects.lua)
local function fxProblems(c)
	local bad = {}
	for _, p in ipairs(E.check(c) or {}) do
		local s = tostring(p.kind) .. ": " .. tostring(p.what) .. " | " .. tostring(p.detail)
		if s:find("Effects.lua", 1, true) then bad[#bad + 1] = s end
	end
	return bad
end

-- the pieces each state shows (the tether once the step bar has reached the second step)
local WANT = { accepted = { "glass" }, ingroup = { "glass", "tether" }, summoning = { "circle", "tether" }, portal = { "circle", "key", "tether" } }

for _, state in ipairs({ "accepted", "ingroup", "summoning", "portal" }) do
	test("fx.arcane ride page (" .. state .. "): no fx frame half over another box", function()
		local w, c, untag = setup()
		ride(w, c, "accepted") -- the page sees the ride first, as a rider does
		ride(w, c, state)
		untag()
		local s = c.W.UI.state.screens.found
		ok(s and H.visible(s.frame), "the ride page shows")
		local want = WANT[state]
		for _, k in ipairs(want) do ok(s[k] and H.visible(s[k]), state .. ": the " .. k .. " shows (mode " .. tostring(c.W.FX.Mode()) .. ")") end
		local bad = fxProblems(c)
		eq(#bad, 0, "fx frames half over the page:\n  " .. table.concat(bad, "\n  "))
		T.clean(w)
	end)
end

test("fx.arcane ride page: the rift tears open when the portal opens on the page, not on a page built at the portal", function()
	local w, c, untag = setup()
	untag()
	ride(w, c, "ingroup")
	local s = c.W.UI.state.screens.found
	local p0 = c.W.FX.Stats().playing
	ride(w, c, "portal", 0.2) -- (the rift is a 1.6 s one-shot)
	eq(s.riftFor, "fxride", "the rift is marked for this ride")
	ok(c.W.FX.Stats().playing > p0, "the rift plays as the portal opens (mode " .. tostring(c.W.FX.Mode()) .. ", playing " .. tostring(p0) .. " -> " .. tostring(c.W.FX.Stats().playing) .. ")")
	T.clean(w)
	local w2, c2, untag2 = setup()
	untag2()
	ride(w2, c2, "portal", 0.2) -- the first thing the page sees is the open portal (a /reload)
	local s2 = c2.W.UI.state.screens.found
	eq(s2.riftFor, nil, "no rift on a page that opens at the portal")
	eq(c2.W.FX.Stats().playing, 0, "nothing plays on a page that opens at the portal")
	T.clean(w2)
end)
