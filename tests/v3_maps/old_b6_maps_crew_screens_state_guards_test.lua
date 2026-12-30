-- Cases taken out of tests/mutation/b6_maps_crew_screens_state_guards_test.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	return w, c
end

---------------------------------------------------------------------------
-- Wuber/UI/Map/Base.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Map/Base.lua:174 (cmp ==->~=: map helper call rejects non-nil or accepts nil)
test("mutation b6 maps: W.Map.SetShown updates mapPins setting", function()
	local w, c = setupClient()
	c.W.Map.SetShown(false)
	eq(c.W.db.mapPins, false, "SetShown(false) sets db.mapPins to false")
	c.W.Map.SetShown(true)
	eq(c.W.db.mapPins, true, "SetShown(true) sets db.mapPins to true")
	T.clean(w)
end)

-- guards Wuber/UI/Map/Base.lua:448 (cmp ==->~=: Chosen returns stale driverKey when ride is ended)
test("mutation b6 maps: Map.Base BadgeInfo prepends Media path and Chosen respects live ride state", function()
	local w, c = setupClient()
	local MB = c.W.Mod("UI.Map.Base")
	local origBadges = c.W.BADGES
	c.W.BADGES = { skull = { name = "Skull", tex = "badge_skull" } }
	local bi = MB.BadgeInfo("skull")
	c.W.BADGES = origBadges
	ok(bi ~= nil and bi.tex == "Interface\\AddOns\\Wuber\\Media\\badge_skull", "prepends Media path to bare badge tex")
	c.W.drivers["d1"] = { name = "Dan", dest = "Orgrimmar", state = "open", price = 5000 }
	c.W.ride = { state = "done", driverKey = "d1" }
	c.W.Map.focus = nil
	eq(MB.Chosen(), nil, "ended ride does not return driverKey from Chosen")
	c.W.ride = { state = "summoning", driverKey = "d1" }
	eq(MB.Chosen(), "d1", "live ride returns driverKey from Chosen")
	T.clean(w)
end)
