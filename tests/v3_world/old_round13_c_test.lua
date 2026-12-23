-- Cases taken out of tests/round13_c.lua when version 3 was split up: they look at the screens of the part "world" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

local MIA = "Mia Runner"
local function R(f) return H.rect(f) end

local function driverEntry(r, name, dest, state, extra)
	local key = name:lower()
	local e = { name = name, key = key, dest = dest, price = 5000, state = state or "open", team = 3,
		service = name:match("^(%S+)") .. "'s Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	for k, v in pairs(extra or {}) do e[k] = v end
	r.W.drivers[key] = e
	return e
end

-- a rider in Orgrimmar with Mia open to Undercity; folded unless wide
local function riderWorld(wide)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, wide and { screenW = 2560, screenH = 1440 } or { screenW = 1365, screenH = 768 })
	if wide then r.wide = true end
	w:advance(15)
	r.W.drivers = r.W.drivers or {}
	driverEntry(r, MIA, "Undercity")
	if wide then r.W.db.coach = true else r.W.db.fold = { v = 1, pages = {}, narrow = true } end
	return w, r
end

---------------------------------------------------------------------------
-- I21. The world map
---------------------------------------------------------------------------

test("r13 c: I21 - world map: a busy driver's pin shows (above a bounty coin there); the legend names zeppelins; the art band", function()
	local w, r = riderWorld(true)
	local W = r.W
	driverEntry(r, "Ivy Express", "Booty Bay", "busy", { price = 7500, queue = 2 })
	W.FlightCost = function() return nil end
	W.Bounty = { Mine = function() return nil end, Demand = function() return { { place = "Booty Bay", riders = 2 } } end }
	W.UI.Toggle(true)
	w:advance(3)
	local Map = W.Mod("UI.Rider.WorldMap")
	local wm = Map.cache.last
	ok(wm and wm.mode == "world" and wm.built, "the world view")
	Map.Refresh()
	w:advance(1)
	eq(wm.pinCount, 2, "two places, two pins (Mia open, Ivy busy)")
	eq(wm.coinCount, 1, "the bounty coin at Booty Bay")
	local coin = wm.coins[1]
	for i = 1, wm.pinCount do
		local p = wm.pins[i]
		ok(H.visible(p), "pin " .. i)
		ok((p:GetFrameLevel() or 0) > (coin:GetFrameLevel() or 0), "pins above coins")
	end
	local legend = {}
	for _, fs in ipairs(wm.legend) do legend[#legend + 1] = fs.wuberText end
	eq(table.concat(legend, ", "), "Flight, Boat or zeppelin, Driver, Bounty", "the legend (Horde)")
	local last = R(wm.legend[#wm.legend])
	ok(last.l + last.w <= R(wm.view).l + R(wm.view).w, "the legend inside the pane")
	for cont, box in pairs(wm.boxes) do
		local game = wm.kind ~= "fallback"
		if game then ok(#box.haze > 0, "the haze over the art's lettering, box " .. cont) end
		for _, t in ipairs(box.haze) do eq(H.visible(t) == true, game, "shown with game art only (" .. tostring(wm.kind) .. ")") end
	end
	clean(w)
end)
