-- Mutation run guards for Wuber/UI/Rider/{HomeMap,WorldMap,SeaRoute}.lua,
-- Wuber/UI/Map/Base.lua, and Wuber/UI/Driver/{Crew,Screens,State}.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	return w, c
end

---------------------------------------------------------------------------
-- Wuber/UI/Rider/SeaRoute.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/SeaRoute.lua:31 (if cond negated: Split fails to separate legs at sea crossing on cont)
test("mutation b6 maps: SeaRoute.Split splits mine cross and other at sea leg on cont", function()
	local w, c = setupClient()
	local SR = c.W.Mod("UI.Rider.SeaRoute")
	local legs = {
		{ cont = 1, to = 1, kind = "flight", pts = { 10, 10, 20, 20 } },
		{ cont = 1, to = 0, kind = "zeppelin", pts = { 20, 20, 100, 20 } },
		{ cont = 0, to = 0, kind = "flight", pts = { 100, 20, 150, 40 } },
	}
	local sp = SR.Split(legs, 1)
	eq(#sp.mine, 1, "one leg before crossing")
	eq(sp.cross, legs[2], "zeppelin leg is the crossing")
	eq(sp.word, "zeppelin", "word is zeppelin")
	eq(#sp.other, 1, "one leg after crossing")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/SeaRoute.lua:57 (cmp ~=->==: Arrow returns table when split.cross is nil)
test("mutation b6 maps: SeaRoute.Arrow returns nil when there is no crossing", function()
	local w, c = setupClient()
	local SR = c.W.Mod("UI.Rider.SeaRoute")
	eq(SR.Arrow({ mine = {}, other = {}, cross = nil }, 100), nil, "nil when cross is nil")
	eq(SR.Arrow(nil, 100), nil, "nil when split is nil")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/SeaRoute.lua:67 (cmp <->>=: Arrow skips minimum GAP when edge is close to start)
test("mutation b6 maps: SeaRoute.Arrow enforces minimum GAP length", function()
	local w, c = setupClient()
	local SR = c.W.Mod("UI.Rider.SeaRoute")
	local sp = {
		mine = { { pts = { 10, 10, 50, 20 } } },
		cross = { pts = { 50, 20, 100, 20 } },
		word = "boat",
	}
	local arr = SR.Arrow(sp, 52)
	ok(arr ~= nil, "arrow created")
	ok(math.abs(arr.x2 - arr.x1) >= SR.GAP, "arrow length is at least SeaRoute.GAP")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Rider/WorldMap.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/WorldMap.lua:1486 (swap and->or: WorldMap.Wanted ignores saved mapView)
test("mutation b6 maps: WorldMap.Wanted defaults to world and honours saved db.mapView", function()
	local w, c = setupClient()
	local WM = c.W.Mod("UI.Rider.WorldMap")
	c.W.db.mapView = nil
	eq(WM.Wanted(), "world", "defaults to world")
	c.W.db.mapView = "here"
	eq(WM.Wanted(), "here", "returns saved here")
	c.W.db.mapView = "bogus"
	eq(WM.Wanted(), "world", "invalid value falls back to world")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/WorldMap.lua:1538 (cmp ==->~=: WorldMap.Show ignores mode argument)
test("mutation b6 maps: WorldMap.Show draws both continents and CutEdge gives opposing dirs", function()
	local w, c = setupClient()
	c.wide = true
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	local WM = c.W.Mod("UI.Rider.WorldMap")
	local holder = c.W.UI.Fold.Pane()
	ok(holder ~= nil, "fold pane exists")
	local hereFrame = c.env.CreateFrame("Frame", nil, holder)
	local view = WM.Build(holder, { mode = "world", here = hereFrame })
	WM.Show("world", { holder = holder })
	local x1, _, _, dir1 = WM.CutEdge(1)
	local x0, _, _, dir0 = WM.CutEdge(0)
	ok(x1 ~= nil and x0 ~= nil, "both continent cut edges exist")
	eq(dir1, 1, "Kalimdor cut edge points right (+1)")
	eq(dir0, -1, "Eastern Kingdoms cut edge points left (-1)")
	WM.Show("here", { holder = holder })
	eq(view:IsShown(), false, "Show('here') hides world view")
	T.clean(w)
end)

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

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Crew.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Crew.lua:156 (drop statement: Crew station row omits ready text)
test("mutation b6 maps: Crew screen builds cleanly and updates station rows", function()
	local w, c = setupClient()
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.UI.SelectTab("Drive")
	local origStations = c.W.Drive.Stations
	c.W.Drive.Stations = function()
		return {
			{ place = "Orgrimmar", summoners = { "ana smith" }, helpers = { "bea jones" }, ready = true, enabled = true },
			{ place = "Undercity", summoners = { "dan miller" }, helpers = {}, ready = false, enabled = true },
		}
	end
	local scr = c.W.Driver.screens.crew
	ok(type(scr) == "function", "crew screen builder registered")
	local parent = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local built = scr(parent)
	ok(built ~= nil and built.frame ~= nil, "crew screen built")
	if built.update then built.update() end
	local function findReady(f)
		if f.who and f.who.GetText and tostring(f.who:GetText()):find("ready", 1, true) then return true end
		for _, ch in ipairs({ f:GetChildren() }) do
			if findReady(ch) then return true end
		end
		return false
	end
	ok(findReady(built.frame), "station row displays ready status text")
	c.W.Drive.Stations = origStations
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Screens.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Screens.lua:51 (cmp ~=->==: Screens call helper rejects functions)
-- guards Wuber/UI/Driver/Screens.lua:88 (return -> nil: nameOf returns nil instead of title case)
test("mutation b6 maps: Driver.Screens helpers call and nameOf work on valid and invalid inputs", function()
	local w, c = setupClient()
	local SM = c.W.Mod("UI.Driver.Screens")
	eq(SM.call(nil), nil, "call(nil) returns nil")
	eq(SM.call(function(x) return x + 1 end, 4), 5, "call invokes function and returns result")
	eq(SM.nameOf("dan miller"), "Dan Miller", "nameOf title-cases multi-word key")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Driver/State.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/State.lua:141 (cmp <->>=: Price returns raw low price below MIN_PRICE)
test("mutation b6 maps: Driver.State Price clamps below MIN_PRICE up to floor", function()
	local w, c = setupClient()
	local D = c.W.Driver
	local ch = c.W.Char()
	ch.price = 100
	eq(D.kit.Price(), c.W.MIN_PRICE or 5000, "clamps low price to MIN_PRICE")
	ch.price = 12345.6
	eq(D.kit.Price(), 12346, "rounds valid price above floor")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/State.lua:132 (cmp ==->~=: Provider treats nil provider as another addon)
test("mutation b6 maps: Driver.State Provider returns nil when no provider and name when set", function()
	local w, c = setupClient()
	local D = c.W.Driver
	local orig = c.W.provider
	c.W.provider = nil
	eq(D.kit.Provider(), nil, "nil when W.provider is nil")
	c.W.provider = { name = "OtherAddon" }
	eq(D.kit.Provider(), "OtherAddon", "returns provider table name")
	c.W.provider = orig
	T.clean(w)
end)

-- guards Wuber/UI/Driver/State.lua:188 (cmp >=-><: CrewShards ignores zero-shard warlock or counts negative)
test("mutation b6 maps: Driver.State CrewShards sums non-negative lock shards with app", function()
	local w, c = setupClient()
	local D = c.W.Driver
	local sum = D.CrewShards({
		{ role = "lock", app = true, shards = 0 },
		{ role = "lock", app = true, shards = 5 },
		{ role = "lock", app = false, shards = 9 },
		{ role = "helper", app = true, shards = 4 },
	})
	eq(sum, 5, "sums only warlocks with app ~= false and shards >= 0")
	eq(D.CrewShards({}), nil, "returns nil when no warlock shards known")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/State.lua:207 (cmp ~=->==: D.Fix accepts entry without function run)
test("mutation b6 maps: Driver.State Fix validates label and run function", function()
	local w, c = setupClient()
	local D = c.W.Driver
	eq(D.Fix({ "NoRun", "not-a-fn" }), nil, "rejects non-function run")
	local fn = function() end
	local fx = D.Fix({ label = "Go", run = fn })
	ok(fx ~= nil and fx.label == "Go" and fx.run == fn, "accepts valid fix")
	T.clean(w)
end)
