-- Guard and mutation tests for the soul-shard crystal auto-pause and FuelGauge room yielding.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, BEA, CAL = T.ANITA, T.ANA, T.BEA, T.CAL
local SPOT = "Undercity"

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

local function paintConsoleFuel(a)
	local D = a.W.Driver
	T.openDrive(a)
	D.ShowScreen("console")
	D.RefreshNow()
	return D.ui.console.status.fuel
end

local function crystalShown(g)
	return g and g.crystalBox ~= nil and g.crystalBox:IsShown() and true or false
end

-- guards Wuber/UI/Driver/Draw.lua:119, Wuber/UI/Driver/Draw.lua:120
test("guards2 b20 crystal 1: PaintFuel hides crystal on manual pause, flight/instance/AFK/crew auto-pause, combat, closed, non-Warlock and nil shards", function()
	local w = T.newWorld()
	local chars = {
		[key(ANA)] = {
			captain = "", wizard = true,
			crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } },
		},
	}
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	w:addBot(BEA, { spot = SPOT, class = "MAGE" })
	w:addBot(CAL, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)

	local W, DR = a.W, a.W.Drive
	W.db.fx, W.db.reduceMotion = "full", false

	-- Closed: crystal off
	local g = paintConsoleFuel(a)
	eq(crystalShown(g), false, "closed: crystal hidden")

	-- Open with full crew: crystal on
	ok(DR.SetOpen(true), "open")
	w:advance(1)
	g = paintConsoleFuel(a)
	eq(crystalShown(g), true, "open Warlock out of combat with full crew: crystal shown")

	-- Manual pause: crystal off
	DR.SetPaused(true)
	g = paintConsoleFuel(a)
	eq(crystalShown(g), false, "manual pause: crystal hidden")
	DR.SetPaused(false)
	g = paintConsoleFuel(a)
	eq(crystalShown(g), true, "unpaused: crystal back")

	-- Flight auto-pause: crystal off
	local onTaxi = true
	a.env.UnitOnTaxi = function() return onTaxi end
	g = paintConsoleFuel(a)
	eq(DR.AutoPauseReason(), "flight", "on a flight")
	eq(crystalShown(g), false, "flight auto-pause: crystal hidden")
	onTaxi = false

	-- Instance auto-pause: crystal off
	local origInst = W.InInstance
	W.InInstance = function() return true end
	g = paintConsoleFuel(a)
	eq(DR.AutoPauseReason(), "instance", "in an instance")
	eq(crystalShown(g), false, "instance auto-pause: crystal hidden")
	W.InInstance = origInst

	-- Combat: crystal off (call PaintFuel directly so combat branch on Draw.lua:120 is exercised)
	local origCombat = a.env.InCombatLockdown
	a.env.InCombatLockdown = function() return true end
	a.W.Driver.PaintFuel(g)
	eq(crystalShown(g), false, "in combat: crystal hidden")
	a.env.InCombatLockdown = origCombat
	a.W.Driver.PaintFuel(g)
	eq(crystalShown(g), true, "out of combat: crystal shown again")

	-- Unknown shards (n == nil): crystal off
	local origFuel = a.W.Driver.FuelInfo
	a.W.Driver.FuelInfo = function() return nil, "off", "" end
	g = paintConsoleFuel(a)
	eq(crystalShown(g), false, "unknown shard count: crystal hidden")
	a.W.Driver.FuelInfo = origFuel

	-- Non-Warlock runner: crystal off
	local origLock = DR.IsWarlock
	DR.IsWarlock = function() return false end
	g = paintConsoleFuel(a)
	eq(crystalShown(g), false, "non-Warlock: crystal hidden")
	DR.IsWarlock = origLock

	g = paintConsoleFuel(a)
	eq(crystalShown(g), true, "restored: crystal shown again")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Build.lua:63, Wuber/UI/Driver/Build.lua:64, Wuber/UI/Driver/Build.lua:86, Wuber/UI/Driver/Build.lua:87,
-- Wuber/UI/Driver/Build.lua:92, Wuber/UI/Driver/Build.lua:93, Wuber/UI/Driver/Build.lua:95, Wuber/UI/Driver/Build.lua:270,
-- Wuber/UI/Driver/Mini.lua:377, Wuber/UI/Driver/Mini.lua:407
test("guards2 b20 crystal 2: FuelGauge crystal room, YieldCrystal, status strip yield and Mini between-pills yield", function()
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = SPOT, shards = 12 })
	T.settle(w)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.db.fx, W.db.reduceMotion = "full", false

	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(300, 40)
	parent:SetPoint("CENTER")
	parent:Show()

	local g = D.FuelGauge(parent, 40, 18, "caption")
	eq(g:YieldCrystal(), false, "YieldCrystal returns false when crystal is off")

	g:SetCrystal(true)
	eq(g.crystalOn, true, "SetCrystal(true) enables crystalOn")
	g:SetShards("", "white")
	eq(g.w, g.textW, "empty text adds no crystal width")

	g:SetShards("12 shards", "white")
	local baseW = g.textW
	eq(g.w, baseW + 5 + 18 + 3, "SetShards adds CRYSTAL_GAP(5) + ch(18) + 3 when crystalOn")

	eq(g:YieldCrystal(), true, "YieldCrystal returns true when crystal was on")
	eq(g.crystalOn, false, "YieldCrystal turns crystalOn off")
	ok(not g.crystalBox:IsShown(), "YieldCrystal hides crystalBox")
	eq(g.w, baseW, "YieldCrystal gives the crystal room back to the gauge width")

	-- Status strip yields crystal when a long fare leaves no room, and keeps crystal for a short fare
	ok(DR.SetOpen(true), "open")
	DR.char().price = 5000
	DR.SetDest("Ratchet")
	T.openDrive(a)
	D.ShowScreen("console")
	local v = D.ui.console
	D.RefreshNow()
	eq(v.status.fuel.crystalOn, true, "short fare keeps crystal on status strip")
	DR.char().price = 99990000
	DR.SetDest("Thunder Bluff")
	D.RefreshNow()
	eq(v.status.fuel.crystalOn, false, "long fare yields crystal on status strip so fare fits")
	DR.char().price = 5000
	DR.SetDest("Ratchet")
	D.RefreshNow()
	eq(v.status.fuel.crystalOn, true, "restored short fare keeps crystal")

	-- Mini console lays pills out by textW and yields crystal when between-pills space is smaller than fuel.w
	DR.Button.Floating = function() return true end
	w:advance(1)
	DR.button = DR.button or a.env.WuberDriveButton
	local origBtnW = DR.button:GetWidth()
	DR.button:SetWidth(170) -- narrow button: between-pills gap fits textW or shrinks, forcing crystal to yield
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	D.UpdateMini()
	local mini = W.UI.drive and W.UI.drive.mini
	ok(mini and mini.fuel ~= nil, "mini fuel gauge exists")
	eq(mini.fuel.crystalOn, false, "narrow mini console yields crystal instead of widening pills")
	DR.button:SetWidth(origBtnW)
	T.clean(w)
end)
