-- The moving picture on the rider's ride page lies clear of the page: the portal (3.0.0; it was a circle, a rift, an hourglass and a key)
-- is wholly inside or wholly clear of every other box (no "half over" from the layout checker), never over the header row, and it opens
-- while the page watches, but is simply open on a page built at the portal, as after a /reload.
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

for _, state in ipairs({ "accepted", "ingroup", "summoning", "portal" }) do
	test("fx.arcane ride page (" .. state .. "): no fx frame half over another box", function()
		local w, c, untag = setup()
		ride(w, c, "accepted") -- the page sees the ride first, as a rider does
		ride(w, c, state)
		untag()
		local s = c.W.UI.state.screens.found
		ok(s and H.visible(s.frame), "the ride page shows")
		ok(s.portal and H.visible(s.portal), state .. ": the portal shows (mode " .. tostring(c.W.FX.Mode()) .. ")")
		local bad = fxProblems(c)
		eq(#bad, 0, "fx frames half over the page:\n  " .. table.concat(bad, "\n  "))
		T.clean(w)
	end)
end

test("fx.arcane ride page: the portal opens on the page that watches, and is open at once on a page built at the portal", function()
	local w, c, untag = setup()
	untag()
	ride(w, c, "ingroup")
	local p = c.W.UI.state.screens.found.portal
	local shut = p.swirl:GetWidth()
	ride(w, c, "portal", 0.1)
	local soon = p.swirl:GetWidth()
	w:advance(3)
	local open = p.swirl:GetWidth()
	ok(open > shut + 20, "it is wider once it is open: " .. shut .. " -> " .. open)
	ok(soon < open - 5, "and gets there step by step (mode " .. tostring(c.W.FX.Mode()) .. ", after a tenth of a second " .. soon .. ")")
	T.clean(w)
	local w2, c2, untag2 = setup()
	untag2()
	ride(w2, c2, "portal", 3) -- the first thing the page sees is the open portal (a /reload)
	local p2 = c2.W.UI.state.screens.found.portal
	ok(math.abs(p2.swirl:GetWidth() - open) < 6, "a page that opens at the portal shows it open: " .. p2.swirl:GetWidth())
	T.clean(w2)
end)
