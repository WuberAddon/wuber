-- Cases taken out of tests/mutation/b6_maps_crew_screens_state_guards_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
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
-- Wuber/UI/Rider/HomeMap.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/HomeMap.lua:627 (drop statement: Mod.buildMapPanel not exported)
test("mutation b6 maps: HomeMap builds panel cleanly even when frame height is zero", function()
	local w, c = setupClient()
	local HM = c.W.Mod("UI.Rider.HomeMap")
	local parent = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local m = HM.buildMapPanel(parent, 120, 120)
	ok(m ~= nil and m.hero ~= nil, "map panel and hero texture created")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/HomeMap.lua:577 (drop statement: Dock does not reparent panel to holder)
-- guards Wuber/UI/Rider/HomeMap.lua:604 (drop statement: Undock does not restore original parent)
test("mutation b6 maps: HomeMap.Dock and Undock reparent panel idempotently", function()
	local w, c = setupClient()
	local HM = c.W.Mod("UI.Rider.HomeMap")
	local home = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local m = HM.buildMapPanel(home)
	HM.Dock(m, holder)
	eq(m:GetParent(), holder, "Dock reparents map panel to holder")
	HM.Undock(m)
	eq(m:GetParent(), home, "Undock restores original parent")
	T.clean(w)
end)
