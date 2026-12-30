-- Guard and mutation tests for the soul shard picture on the fuel gauge (2.6.0): it is the count's label (still, never turning),
-- so it shows with every known count whatever the driver is doing, never gives its room back, and the strip's words come back
-- only when the picture cannot be made. (Until 2.5 it was a turning crystal that left when the driver paused or room ran short.)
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

local function pictureShown(g)
	return g and g.crystal ~= nil and g.crystal:IsShown() and true or false
end

-- the gauge says what D.FuelInfo counts: with a count, its number and the picture; without one, nothing
local function label(g, a, what)
	local n = a.W.Driver.FuelInfo()
	eq(pictureShown(g), n ~= nil, what .. ": the picture shows exactly when the count is known")
	eq(g.num.wuberText, n ~= nil and tostring(n) or "", what .. ": the number alone, no word")
end

-- guards Wuber/UI/Driver/Build.lua PaintFuel
test("guards2 b20 crystal 1: PaintFuel shows the shard picture and the number in every state: closed, open, paused (by hand, flight, instance, away, crew), combat, any role; nothing for an unknown count", function()
	local w = T.newWorld()
	local chars = {
		[key(ANA)] = {
			captain = "", wizard = true,
			crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } },
		},
	}
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 12, saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	w:addBot(BEA, { spot = SPOT, class = "MAGE" })
	w:addBot(CAL, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)

	local W, DR = a.W, a.W.Drive
	W.db.fx, W.db.reduceMotion = "full", false

	local g = paintConsoleFuel(a)
	eq(g.num.wuberText, "12", "closed: the number")
	label(g, a, "closed")

	ok(DR.SetOpen(true), "open")
	w:advance(1)
	g = paintConsoleFuel(a)
	label(g, a, "open")

	DR.SetPaused(true)
	g = paintConsoleFuel(a)
	label(g, a, "manual pause")
	DR.SetPaused(false)

	local onTaxi = true
	a.env.UnitOnTaxi = function() return onTaxi end
	g = paintConsoleFuel(a)
	eq(DR.AutoPauseReason(), "flight", "on a flight")
	label(g, a, "flight auto-pause")
	onTaxi = false

	local origInst = W.InInstance
	W.InInstance = function() return true end
	g = paintConsoleFuel(a)
	eq(DR.AutoPauseReason(), "instance", "in an instance")
	label(g, a, "instance auto-pause")
	W.InInstance = origInst

	-- combat: PaintFuel itself, the label is the same
	local origCombat = a.env.InCombatLockdown
	a.env.InCombatLockdown = function() return true end
	a.W.Driver.PaintFuel(g)
	label(g, a, "in combat")
	a.env.InCombatLockdown = origCombat
	a.W.Driver.PaintFuel(g)
	label(g, a, "out of combat")

	-- unknown shards (n == nil): nothing at all, and no room taken
	local origFuel = a.W.Driver.FuelInfo
	a.W.Driver.FuelInfo = function() return nil, "off", "" end
	g = paintConsoleFuel(a)
	eq(pictureShown(g), false, "unknown shard count: no picture")
	eq(g.num.wuberText, "", "unknown shard count: no number")
	eq(g.w, 1, "unknown shard count: no room")
	a.W.Driver.FuelInfo = origFuel

	-- not a Warlock: the same label for the summoners' count
	local origLock = DR.IsWarlock
	DR.IsWarlock = function() return false end
	g = paintConsoleFuel(a)
	label(g, a, "not a Warlock")
	DR.IsWarlock = origLock

	g = paintConsoleFuel(a)
	label(g, a, "restored")
	T.clean(w)
end)

-- guards Build.lua D.FuelGauge: SetShards, SetCrystal; the status strip's plan; Mini.lua's pills
test("guards2 b20 crystal 2: FuelGauge room: the picture takes its room, never yields, and the words come back only without it", function()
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
	eq(g.YieldCrystal, nil, "the picture has no way to give its room back")

	g:SetCrystal(true)
	eq(g.crystalOn, true, "SetCrystal(true): the picture is the label")
	g:SetShards("", "white", nil)
	eq(g.w, g.textW, "no count: no picture width")
	ok(not g.crystal:IsShown(), "no count: no picture")

	g:SetShards("12 shards", "white", "12")
	eq(g.num.wuberText, "12", "with the picture: the number alone")
	ok(g.crystal:IsShown(), "with the picture: it shows")
	local numW = g.textW
	eq(g.w, numW + 5 + 18 + 3, "SetShards adds the gap (5) + the picture (the gauge's height, 18) + 3")
	eq(g:GetWidth(), g.w, "the frame is as wide as the gauge says")

	-- no picture: the words, so the count is never a bare number
	g:SetCrystal(false)
	g:SetShards("12 shards", "white", "12")
	eq(g.num.wuberText, "12 shards", "no picture: the words")
	ok(not g.crystal:IsShown(), "no picture: nothing drawn")
	eq(g.w, g.textW, "no picture: the words' own room")
	ok(g.w > numW, "the words need more room than the number")

	-- a count given without its number is shown in words as well
	g:SetCrystal(true)
	g:SetShards("12 shards", "white", nil)
	eq(g.num.wuberText, "12 shards", "no number to go with the words: the words")

	-- a texture that cannot be made: the words, in a fresh gauge
	local Th = W.Theme
	local origTex = Th.Tex
	Th.Tex = function(parent, name, ...) if name == "soulshard" then error("no such texture") end return origTex(parent, name, ...) end
	local bare = D.FuelGauge(parent, 40, 18, "caption")
	bare:SetCrystal(true)
	eq(bare.crystalOn, false, "no texture: the picture is not on")
	bare:SetShards("12 shards", "white", "12")
	eq(bare.num.wuberText, "12 shards", "no texture: the words come back")
	Th.Tex = function(parent, name, ...) if name == "soulshard" then return nil end return origTex(parent, name, ...) end
	local bare2 = D.FuelGauge(parent, 40, 18, "caption")
	bare2:SetCrystal(true)
	bare2:SetShards("1 shard", "white", "1")
	eq(bare2.num.wuberText, "1 shard", "a texture that is not returned: the words come back")
	Th.Tex = origTex

	-- no W.FX at all: the picture does not depend on it
	local origFX = W.FX
	W.FX = nil
	local plain = D.FuelGauge(parent, 40, 18, "caption")
	plain:SetCrystal(true)
	plain:SetShards("12 shards", "white", "12")
	eq(plain.num.wuberText, "12", "no W.FX: still the number")
	ok(plain.crystal and plain.crystal:IsShown(), "no W.FX: still the picture")
	W.FX = origFX

	-- the status strip: a long fare takes its own row, the picture stays; a short fare and the picture share row one
	ok(DR.SetOpen(true), "open")
	DR.char().price = 5000
	DR.SetDest("Ratchet")
	T.openDrive(a)
	D.ShowScreen("console")
	local v = D.ui.console
	D.RefreshNow()
	ok(pictureShown(v.status.fuel), "short fare: the picture is on the status strip")
	DR.char().price = 99990000
	DR.SetDest("Thunder Bluff")
	D.RefreshNow()
	ok(pictureShown(v.status.fuel), "long fare: the picture stays, the fare finds its room another way")
	eq(v.status.fuel.num.wuberText, "12", "long fare: the number stays")
	DR.char().price = 5000
	DR.SetDest("Ratchet")
	D.RefreshNow()
	ok(pictureShown(v.status.fuel), "short fare again: the picture")

	-- the mini console lays its pills out by the gauge's whole width and keeps the picture on a narrow button
	DR.Button.Floating = function() return true end
	w:advance(1)
	DR.button = DR.button or a.env.WuberDriveButton
	local origBtnW = DR.button:GetWidth()
	DR.button:SetWidth(170)
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	D.UpdateMini()
	local mini = W.UI.drive and W.UI.drive.mini
	ok(mini and mini.fuel ~= nil, "mini fuel gauge exists")
	ok(pictureShown(mini.fuel), "narrow mini console: the picture stays")
	eq(mini.fuel.num.wuberText, "12", "narrow mini console: the number")
	DR.button:SetWidth(origBtnW)
	T.clean(w)
end)
