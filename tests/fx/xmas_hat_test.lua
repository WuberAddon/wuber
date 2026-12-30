-- 2.9.0 Christmas hat: 24 & 25 Dec (realm/server time with local date fallback), repeats every year,
-- turns off on 26 Dec, replaces all other over-head emblems/badges/crowns/Pioneer/GLOW UP except
-- BALLER shades (shown together with hat above shades), Settings toggle ("Christmas hat"), and /wuber xmas.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setDate(client, y, m, d, h)
	local ts = os.time({ year = y, month = m, day = d, hour = h or 12, min = 0, sec = 0 })
	client.env.GetServerTime = function() return ts end
	client.env.date = function(fmt, t) return os.date(fmt, t or ts) end
	return ts
end

local function lift(f, rel)
	local _, r, _, _, y = f:GetPoint(1)
	if rel and r ~= rel then return nil end
	return y
end

local function shadesOn(client, name)
	for _, f in ipairs(client:onPlate(name)) do
		if f.art and f.sparkle then return f end
	end
end

local function markOn(client, name)
	for _, f in ipairs(client:onPlate(name)) do
		if f.plateKind and f.plateKind ~= "xmas" then return f end
	end
end

local function hatOn(client, name)
	for _, f in ipairs(client:onPlate(name)) do
		if f.plateKind == "xmas" then return f end
	end
end

-- (2.9.7) a hat that hangs on no nameplate: it would stand at one place on the screen, whatever the camera does
local function looseHat(client)
	for _, f in ipairs({ client.env.UIParent:GetChildren() }) do
		if f.plateKind == "xmas" and f:IsShown() then return f end
	end
end

test("xmas hat: date rule 23/24/25/26 Dec, repeats every year, and missing server time fallback", function()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = c.W

	-- Default saved setting is true; sanitise resets non-booleans to true
	eq(W.DEFAULTS.xmasHat, true, "default xmasHat is true")
	eq(W.db.xmasHat, true, "db.xmasHat starts true")
	c.env.WuberDB.xmasHat = "bad"
	W.InitDB()
	eq(W.db.xmasHat, true, "InitDB sanitises non-boolean xmasHat to true")

	-- 23 Dec -> off
	setDate(c, 2026, 12, 23)
	eq(W.IsXmasDay(), false, "23 Dec is not Christmas")
	eq(W.XmasHatOn(), false, "hat off on 23 Dec")

	-- 24 Dec -> on
	setDate(c, 2026, 12, 24)
	eq(W.IsXmasDay(), true, "24 Dec is Christmas Eve")
	eq(W.XmasHatOn(), true, "hat on on 24 Dec")

	-- 25 Dec -> on
	setDate(c, 2026, 12, 25)
	eq(W.IsXmasDay(), true, "25 Dec is Christmas Day")
	eq(W.XmasHatOn(), true, "hat on on 25 Dec")

	-- 26 Dec -> off
	setDate(c, 2026, 12, 26)
	eq(W.IsXmasDay(), false, "26 Dec turns off")
	eq(W.XmasHatOn(), false, "hat off on 26 Dec")

	-- Future years repeat automatically with no code change
	setDate(c, 2027, 12, 24)
	eq(W.IsXmasDay(), true, "24 Dec 2027 on")
	setDate(c, 2030, 12, 25)
	eq(W.IsXmasDay(), true, "25 Dec 2030 on")
	setDate(c, 2030, 12, 26)
	eq(W.IsXmasDay(), false, "26 Dec 2030 off")

	-- Missing server time falls back to local date()
	local ts25 = os.time({ year = 2026, month = 12, day = 25, hour = 10, min = 0, sec = 0 })
	c.env.GetServerTime = false
	c.env.date = function(fmt, t) return os.date(fmt, t or ts25) end
	eq(W.IsXmasDay(), true, "missing GetServerTime falls back to local date (25 Dec)")

	local ts23 = os.time({ year = 2026, month = 12, day = 23, hour = 10, min = 0, sec = 0 })
	c.env.GetServerTime = function() return nil end
	c.env.date = function(fmt, t) return os.date(fmt, t or ts23) end
	eq(W.IsXmasDay(), false, "nil GetServerTime falls back to local date (23 Dec)")

	-- Bad / nil date() never errors
	c.env.date = function() return nil end
	eq(W.IsXmasDay(), false, "nil date() returns false safely")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("xmas hat: overrides crown, VIG, badge, Pioneer emblem, GLOW UP; keeps BALLER shades together", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local DW, DP = driver.W, driver.W.Plates
	local RW, RP = rider.W, rider.W.Plates
	local rKey = DW.Key(TESTCHAR)
	local dKey = RW.Key(BOB)

	-- Start on 23 Dec (off): normal marks show
	setDate(driver, 2026, 12, 23)
	setDate(rider, 2026, 12, 23)
	w:addBot("Stranger")
	driver:showPlate(TESTCHAR, { force = true })
	driver:showPlate("Stranger", { force = true })
	rider:showPlate(BOB, { force = true })
	w:advance(0.5)

	-- Make TESTCHAR a VIG + Pioneer + BALLER on driver's screen
	DW.IsVig = function(k) return k == rKey end
	local rs = (type(DW.Ruleset) == "function" and DW.Ruleset()) or "EU-PvE"
	DW.PIONEERS = { riders = { [rs] = { TESTCHAR } }, drivers = {} }
	DW.PioneerKind = function(k) return k == rKey and "rider" or k == (DW.myKey or DW.Key(BOB)) and "driver" or nil end
	DW.BallerMark(TESTCHAR, "2")
	-- Make driver herself a VIG + BALLER + GLOW UP tier 2
	local myKey = DW.myKey or DW.Key(BOB)
	DW.IsVig = function(k) return k == rKey or k == myKey end
	DW.BallerMark(myKey, "2")
	local origGlowTier = DW.Drive and DW.Drive.GlowTierNow
	local origSelling = DW.Drive and DW.Drive.Selling
	if DW.Drive then
		DW.Drive.GlowTierNow = function() return 2, 3 end
		DW.Drive.Selling = function() return true end
	end
	-- Make BOB a GLOW UP tier 2 driver on rider's screen
	RW.drivers = RW.drivers or {}
	RW.drivers[dKey] = RW.drivers[dKey] or { name = BOB, key = dKey, state = "open" }
	RW.drivers[dKey].glow = "2"
	RW.GlowOf = function(k) return k == dKey and 2 or 0 end
	RW.Fire("DRIVERS")
	DP.Refresh()
	DP.BallerSweep()
	DP.GlowSweep()
	DP.XmasSweep()
	DW.Emblem.Sweep()
	RP.Refresh()
	RP.GlowSweep()
	RP.XmasSweep()

	ok(markOn(driver, TESTCHAR) ~= nil, "their usual mark shows on 23 Dec")
	ok(shadesOn(driver, TESTCHAR) ~= nil, "BALLER shades show on 23 Dec")
	ok(hatOn(driver, TESTCHAR) == nil, "no Santa hat on 23 Dec")
	eq(DP.SelfCrown(), nil, "a VIG has no crown over their own head (3.0.0)")
	ok(DP.GlowSelf() ~= nil, "self GLOW UP shows on 23 Dec")
	local function selfEmblem() local h = DW.Emblem.SelfHolder() return h ~= nil and h:IsShown() == true end
	ok(selfEmblem(), "self emblem shows on 23 Dec")
	ok(RP.GlowCount() >= 1, "driver GLOW UP shows on rider screen on 23 Dec")

	-- Switch to 24 Dec: Santa hat takes over!
	setDate(driver, 2026, 12, 24)
	setDate(rider, 2026, 12, 24)
	DW.Fire("SETTINGS", "xmasHat")
	RW.Fire("SETTINGS", "xmasHat")
	w:advance(0.5)

	-- Other Wuber player (TESTCHAR): crown & Pioneer suppressed, BALLER shades KEPT, Santa hat ABOVE shades
	eq(markOn(driver, TESTCHAR), nil, "their usual mark is suppressed on 24 Dec")
	eq(DW.Emblem.Kind(rKey), nil, "Pioneer emblem suppressed on 24 Dec")
	local sh = shadesOn(driver, TESTCHAR)
	local ht = hatOn(driver, TESTCHAR)
	ok(sh and sh:IsShown(), "BALLER shades kept on 24 Dec")
	ok(ht and ht:IsShown(), "Santa hat shown on 24 Dec")
	ok(lift(ht, ht.plate) > lift(sh, sh.plate), "Santa hat sits above BALLER shades (" .. tostring(lift(ht, ht.plate)) .. " > " .. tostring(lift(sh, sh.plate)) .. ")")

	-- Non-Wuber stranger gets NO Santa hat
	eq(hatOn(driver, "Stranger"), nil, "non-Wuber player does not get Santa hat")

	-- Driver's own head: no hat (the game gives it no plate), so crown, GLOW UP, emblem and BALLER shades stay
	eq(DP.SelfCrown(), nil, "nor on 24 Dec")
	ok(DP.GlowSelf() ~= nil, "self GLOW UP stays on 24 Dec")
	DW.Emblem.Sweep()
	ok(selfEmblem(), "self emblem stays on 24 Dec")
	local selfSh = DP.BallerSelf()
	ok(selfSh and selfSh:IsShown(), "self BALLER shades kept on 24 Dec")
	eq(looseHat(driver), nil, "no hat that stands on the screen by itself")

	-- Rider's screen: BOB's GLOW UP suppressed, Santa hat shown on BOB
	eq(RP.GlowCount(), 0, "driver GLOW UP suppressed on 24 Dec")
	ok(hatOn(rider, BOB) ~= nil, "driver gets Santa hat on rider screen on 24 Dec")

	-- Turn off Settings toggle: Santa hats vanish, normal marks & GLOW UP return
	DW.db.xmasHat = false
	DW.Fire("SETTINGS", "xmasHat")
	w:advance(0.5)
	eq(hatOn(driver, TESTCHAR), nil, "setting off hides plate Santa hat")
	ok(markOn(driver, TESTCHAR) ~= nil, "setting off restores their usual mark")
	eq(DP.SelfCrown(), nil, "nor with the setting off")
	ok(DP.GlowSelf() ~= nil, "setting off restores self GLOW UP")

	-- Restore
	if DW.Drive then
		DW.Drive.GlowTierNow = origGlowTier
		DW.Drive.Selling = origSelling
	end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("xmas hat: /wuber xmas (on/off/toggle), Settings toggle, and combat safety", function()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR)
	T.settle(w)
	local W, P = c.W, c.W.Plates

	-- Non-Christmas date: 15 Jun
	setDate(c, 2026, 6, 15)
	eq(W.XmasHatOn(), false, "off on 15 Jun")

	-- /wuber xmas on
	W.SlashCommand("xmas on")
	eq(W.XmasPreview(), true, "xmas on sets preview override")
	eq(W.XmasHatOn(), true, "XmasHatOn is true under preview override")
	w:addBot("Snow Friend")
	W.drivers = W.drivers or {}
	W.IsVig = function(k) return k == W.Key("Snow Friend") end
	c:showPlate("Snow Friend", { force = true })
	P.XmasSweep()
	local hat = hatOn(c, "Snow Friend")
	ok(hat and hat:IsShown(), "another Wuber player has one under preview override")
	eq(looseHat(c), nil, "the player's own screen has none by itself")

	-- Combat hides self hat, leaving combat brings it back
	c.combat = true
	c:fire("PLAYER_REGEN_DISABLED")
	ok(not hat:IsShown(), "hidden in combat")
	c.combat = false
	c:fire("PLAYER_REGEN_ENABLED")
	hat = hatOn(c, "Snow Friend")
	ok(hat and hat:IsShown(), "back after combat")
	eq(looseHat(c), nil, "and still none by itself")

	-- Settings toggle "Christmas hat" exists, starts on, turns hat off even with preview override on
	W.UI.OpenSettings("sound")
	local ctl = W.UI.settings.controls.xmasHat
	ok(ctl ~= nil, "Settings has xmasHat toggle")
	eq(ctl.on, true, "xmasHat toggle starts on")
	ctl:SetOn(false)
	if ctl.put then ctl.put(false, ctl) end
	eq(W.db.xmasHat, false, "toggle sets db.xmasHat = false")
	eq(W.XmasHatOn(), false, "XmasHatOn false when setting off even with preview on")
	eq(hatOn(c, "Snow Friend"), nil, "gone when the setting is off")

	-- Turn setting back on
	ctl:SetOn(true)
	if ctl.put then ctl.put(true, ctl) end
	eq(W.XmasHatOn(), true, "XmasHatOn true when setting back on")

	-- /wuber xmas toggle -> off, then toggle -> on, then off
	W.SlashCommand("xmas toggle")
	eq(W.XmasPreview(), false, "xmas toggle turns off")
	eq(hatOn(c, "Snow Friend"), nil, "gone when the preview is off")
	W.SlashCommand("xmas")
	eq(W.XmasPreview(), true, "bare /wuber xmas toggles on")
	W.SlashCommand("xmas off")
	eq(W.XmasPreview(), false, "xmas off turns off")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

