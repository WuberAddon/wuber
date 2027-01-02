-- 2.8.2 BALLER MODE shades (the maintainer's in-game test of 2.8.1, 18 Dec): one over-head stack (crown or badge, then the
-- Pioneer emblem, then the shades, none pushing another off, on a nameplate and over your own head), the shades for 3 days
-- of real time after a paid BALLER ride (saved for the account, told again after login), the time left in words, and the
-- two settings ("Show my BALLER shades", "Show shades on other players"). Hidden in combat and inside instances.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local DAYS3 = 3 * 86400

local function setupArrivedRide(rider, driverName, price)
	local W = rider.W
	W.db.tipPct = 0
	local wall = (rider.env.time and rider.env.time()) or W.Now()
	W.ride = { id = "Stkone", driver = driverName, addr = driverName, driverKey = W.Key(driverName), service = driverName,
		dest = "Undercity", price = price or 5000, state = "arrived", at = wall, acceptedAt = wall - 60, arrivedAt = wall - 5 }
	W.Fire("RIDE", W.ride)
	return W.ride
end

local function payTrade(w, rider, copper)
	local purse = { v = 500000 }
	rider.env.GetMoney = function() return purse.v end
	rider.env.UnitName = function(u) return u == "npc" and BOB or TESTCHAR end
	rider:fire("TRADE_SHOW")
	rider:fire("TRADE_ACCEPT_UPDATE", 1, 1)
	purse.v = purse.v - copper
	rider:fire("TRADE_CLOSED")
	rider:fire("PLAYER_MONEY")
	w:advance(0.5)
end

-- the BOTTOM offset of a frame anchored to rel (its y), or nil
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
		if f.plateKind then return f end
	end
end

test("baller stack: on a nameplate the shades sit above the founder's crown, and move up when it comes later", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.rider(w, TESTCHAR)
	T.settle(w)
	local DW, DP = driver.W, driver.W.Plates
	local key = DW.Key(TESTCHAR)
	driver:showPlate(TESTCHAR, { force = true })
	w:advance(0.5)

	DW.BallerMark(TESTCHAR, "2")
	local h = shadesOn(driver, TESTCHAR)
	ok(h and h:IsShown(), "shades on the rider's plate")
	local plate = h.plate
	eq(lift(h, plate), DP.StackBottom(key, "shades"), "placed at the stack's shades layer")
	eq(lift(h, plate), 2, "nothing under them: just over the plate")

	-- the rider turns out to be the founder: the crown comes onto the plate, the shades go above it
	DW.IsCreator = function(k) return k == key end
	DP.Sweep()
	DP.BallerSweep()
	local crown = markOn(driver, TESTCHAR)
	ok(crown and crown.plateKind == "crown", "the crown is on the plate")
	local crownTop = lift(crown, plate) + 46
	ok(lift(h, plate) >= crownTop, "shades above the crown's top (" .. tostring(lift(h, plate)) .. " >= " .. crownTop .. ")")
	eq(DP.MarkTop(key), crownTop, "MarkTop is the crown's top")

	-- a Pioneer emblem over the crown (FX.Emblem's top): the shades go above that too
	local E = DW.Emblem
	local oldTop = E.PlateTop
	E.PlateTop = function(k) return k == key and 140 or nil end
	DP.BallerSweep()
	ok(lift(h, plate) >= 140, "shades above the emblem's top")
	E.PlateTop = oldTop
	-- the emblem's own base is the crown's top (one stack, not the old fixed lifts)
	eq(E.PlateBottom(key), 2 + E.LOOKS[E.Look()].lift + crownTop + 2, "the emblem starts above the crown")

	-- "Badges over heads" off: no crown drawn, and (3.0.0) no shades either
	DW.db.plates = false
	DW.Fire("SETTINGS", "plates")
	DP.BallerSweep()
	eq(DP.MarkTop(key), 0, "no mark with badges off")
	eq(shadesOn(driver, TESTCHAR) and shadesOn(driver, TESTCHAR):IsShown() or false, false, "nor the shades")
	DW.db.plates = true
	DW.Fire("SETTINGS", "plates")
	DP.BallerSweep()
	ok(shadesOn(driver, TESTCHAR) and shadesOn(driver, TESTCHAR):IsShown(), "on again: they are back")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller stack: your own shades over your head, above your crown and your emblem, hidden in combat, instances, first person", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local W, P = rider.W, rider.W.Plates
	local me = W.myKey or W.Key(TESTCHAR)

	W.BallerMark(me, "2")
	local h = P.BallerSelf()
	ok(h and h:IsShown(), "your own shades show with no nameplate")
	eq(h:IsMouseEnabled(), false, "mouse-off")
	local _, rel, relPt = h:GetPoint(1)
	ok(rel == rider.env.UIParent and relPt == "CENTER", "over the middle of the screen")

	-- (3.0.0) "Badges over heads" off is off for one's own head too
	W.db.plates = false
	W.Fire("SETTINGS", "plates")
	w:advance(0.5)
	eq(P.BallerSelf() and P.BallerSelf():IsShown() or false, false, "badges off: not over your own head")
	W.db.plates = true
	W.Fire("SETTINGS", "plates")
	w:advance(0.5)
	h = P.BallerSelf()
	ok(h and h:IsShown(), "on again: they are back")

	-- the founder's own crown over the head: the shades sit above it
	W.IsCreator = function(k) return k == me end -- stub: the test character is no founder
	P.EnsureSelf()
	local crown = P.SelfCrown()
	ok(crown and crown:IsShown(), "your crown shows")
	w:advance(0.5)
	ok(h.lastUp >= crown.lastUp + 46, "shades above your crown (" .. tostring(h.lastUp) .. " >= " .. tostring(crown.lastUp + 46) .. ")")
	eq(h:GetScale(), crown:GetScale(), "one scale for the stack")

	-- your emblem over the crown (the preview stands in for a Pioneer's own): crown < emblem < shades
	W.Emblem.Preview(true)
	w:advance(0.5)
	local e = W.Emblem.SelfHolder()
	ok(e and e:IsShown(), "your emblem shows")
	ok(e.lastUp >= crown.lastUp + 46, "the emblem sits above the crown")
	ok(h.lastUp >= e.lastUp + e.stackSize, "the shades sit above the emblem (" .. tostring(h.lastUp) .. " >= " .. tostring(e.lastUp + e.stackSize) .. ")")

	-- mounted: the whole stack goes up, still in order
	rider.mounted = true
	w:advance(0.5)
	ok(h.lastUp >= e.lastUp + e.stackSize and e.lastUp >= crown.lastUp + 46, "mounted: still in order")
	rider.mounted = false
	W.Emblem.Preview(false)

	-- first person: nothing over the head
	rider.cameraZoom = 0.5
	w:advance(0.5)
	eq(h:GetAlpha(), 0, "first person: shades hidden")
	rider.cameraZoom = 15
	w:advance(0.5)
	eq(h:GetAlpha(), 1, "back from first person")

	-- combat: hidden at once, back after
	rider.inCombat = true
	rider:fire("PLAYER_REGEN_DISABLED")
	ok(not h:IsShown(), "hidden in combat")
	rider.inCombat = false
	rider:fire("PLAYER_REGEN_ENABLED")
	ok(h:IsShown(), "back after combat")

	-- an instance: hidden
	local oldInst = W.InInstance
	W.InInstance = function() return true end -- stub: W.InInstance reads IsInInstance; the fake game has no instance to walk into
	P.BallerSweep()
	ok(not h:IsShown(), "hidden inside an instance")
	W.InInstance = oldInst
	P.BallerSweep()
	ok(h:IsShown(), "back outside")

	-- "Show my BALLER shades" off: gone; on: back
	W.db.ballerShades = false
	W.Fire("SETTINGS", "ballerShades")
	eq(P.BallerSelf(), nil, "off: no shades over your head")
	W.db.ballerShades = true
	W.Fire("SETTINGS", "ballerShades")
	ok(P.BallerSelf() ~= nil, "on: back")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: 3 days after a paid BALLER ride, for everyone around, then gone", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)
	local RW, DW, OW = rider.W, driver.W, obs.W
	eq(RW.BALLER_SHADES_SECS, DAYS3, "the shades last 3 days")

	setupArrivedRide(rider, BOB, 5000)
	RW.SetBaller(true)
	w:advance(0.5)
	payTrade(w, rider, 5000 + RW.BALLER_TIP)
	eq(RW.HasBallerBadge(), true, "paid BALLER ride")
	local left = RW.BallerShadesLeft()
	ok(left and left > DAYS3 - 10 and left <= DAYS3, "3 days saved for the account: " .. tostring(left))
	eq(RW.db.ballerShadesRide, "Stkone", "the ride's id kept")
	ok(RW.Plates.BallerSelf() ~= nil, "your own shades over your head")
	local oLeft = OW.BallerMarkLeft(TESTCHAR)
	ok(oLeft and oLeft > DAYS3 - 10, "an onlooker sees them for 3 days: " .. tostring(oLeft))
	ok(DW.BallerMarked(TESTCHAR), "the driver sees them")
	ok(OW.db.ballerHeard and OW.db.ballerHeard[OW.Key(TESTCHAR)], "the onlooker keeps them over a /reload")

	-- 2 days later: still on, the words say so
	w.realShift = (w.realShift or 0) + 2 * 86400
	ok(OW.BallerMarked(TESTCHAR), "still on after 2 days")
	local line = RW.BallerShadesLine()
	ok(line and line:find("Gold Aviator Shades: ", 1, true) and line:find(" left", 1, true), "time-left line: " .. tostring(line))

	-- past 3 days: gone everywhere
	w.realShift = w.realShift + 86400 + 60
	RW.Plates.BallerSweep()
	OW.Plates.BallerSweep()
	eq(RW.BallerShadesLeft(), nil, "over after 3 days")
	eq(RW.BallerShadesLine(), nil, "no line when over")
	eq(OW.BallerMarked(TESTCHAR), false, "the onlooker's are gone")
	eq(RW.Plates.BallerSelf(), nil, "yours are gone")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: told again after login (4), hidden by their owner (3), old 2.8.1 senders keep 10 minutes", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)
	local RW, DW, OW = rider.W, driver.W, obs.W
	local DR = DW.Drive
	local c = { name = TESTCHAR, key = DW.Key(TESTCHAR), state = "arrived", price = 5000, paid = 0, at = DW.Now(), source = "chat" }
	DR.customers[c.key] = c

	-- an earlier ride's shades, 1000 s left (a login on another character of the account reads the same)
	RW.db.ballerShadesUntil, RW.db.ballerShadesRide = RW.WallNow() + 1000, "Oldone"
	ok(RW.BallerAnnounce(), "told to the channel")
	w:advance(0.5)
	local oLeft = OW.BallerMarkLeft(TESTCHAR)
	ok(oLeft and oLeft > 990 and oLeft <= 1000, "the onlooker has the time left: " .. tostring(oLeft))
	eq(c.baller, nil, "the driver's row is not touched by a 4")

	-- owner turns "Show my BALLER shades" off: theirs go at once
	RW.db.ballerShades = false
	RW.Fire("SETTINGS", "ballerShades")
	w:advance(0.5)
	eq(OW.BallerMarked(TESTCHAR), false, "off: gone for the onlooker")
	eq(RW.BallerAnnounce(), false, "off: nothing is sent about them")
	RW.db.ballerShades = true
	RW.Fire("SETTINGS", "ballerShades")
	w:advance(0.5)
	ok(OW.BallerMarked(TESTCHAR), "on again: back for the onlooker")

	-- a 2.8.1 copy's "2" (no seconds): its own 10 minutes
	local RM = OW.Mod("Net.Rides")
	RM.heardBaller(nil, "Zedd", "Zedd", { "Rnines", "2" })
	local zl = OW.BallerMarkLeft("Zedd")
	ok(zl and zl > 590 and zl <= 600, "old sender: 10 minutes (" .. tostring(zl) .. ")")
	-- a silly number is held to 3 days
	RM.heardBaller(nil, "Yan", "Yan", { "Reight", "4", "999999999" })
	ok(OW.BallerMarkLeft("Yan") <= DAYS3, "never more than 3 days")
	eq(RM.heardBaller(nil, "Xi", "Xi", { "Rseven", "4" }), false, "a 4 without seconds is dropped")

	-- after a /reload: the saved heard ones come back
	OW.db.ballerHeard = OW.db.ballerHeard or {}
	OW.db.ballerHeard[OW.Key("Kaz")] = OW.WallNow() + 500
	OW.db.ballerHeard[OW.Key("Old")] = OW.WallNow() - 5
	eq(OW.Plates.BallerRestore(), 1, "one restored")
	ok(OW.BallerMarked("Kaz"), "Kaz's shades back after a reload")
	eq(OW.db.ballerHeard[OW.Key("Old")], nil, "an ended one is dropped")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: Show shades on other players off hides theirs, keeps yours; nobody BALLER = no plate walk", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.rider(w, TESTCHAR)
	T.settle(w)
	local DW, DP = driver.W, driver.W.Plates
	driver:showPlate(TESTCHAR, { force = true })
	w:advance(0.5)

	-- nobody BALLER: the sweep reads no plate
	local NP = driver.env.C_NamePlate
	local get, n = NP.GetNamePlateForUnit, 0
	NP.GetNamePlateForUnit = function(...) n = n + 1 return get(...) end
	DP.BallerSweep()
	eq(n, 0, "no plate read with nobody BALLER")
	-- only myself BALLER: still no plate walk (mine is mid-screen)
	DW.BallerMark(DW.myKey or DW.Key(BOB), "2")
	n = 0
	DP.BallerSweep()
	eq(n, 0, "no plate read with only my own shades")
	NP.GetNamePlateForUnit = get
	ok(DP.BallerSelf() ~= nil, "my own shades show")

	DW.BallerMark(TESTCHAR, "2")
	ok(shadesOn(driver, TESTCHAR), "theirs show")
	DW.db.ballerOthers = false
	DW.Fire("SETTINGS", "ballerOthers")
	eq(shadesOn(driver, TESTCHAR), nil, "off: theirs gone")
	eq(DP.BallerCount(), 0, "no plate holders")
	ok(DP.BallerSelf() ~= nil, "mine stay")
	DW.db.ballerOthers = true
	DW.Fire("SETTINGS", "ballerOthers")
	ok(shadesOn(driver, TESTCHAR), "on: theirs back")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: time left in words, and on the Silver Badge's tooltip", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = rider.W
	eq(W.ShadesLeftWords(2 * 86400 + 14 * 3600 + 50), "2 days 14 hours", "days and hours")
	eq(W.ShadesLeftWords(86400), "1 day", "one day")
	eq(W.ShadesLeftWords(5 * 3600 + 20 * 60), "5 hours 20 minutes", "hours and minutes")
	eq(W.ShadesLeftWords(59), "1 minute", "under a minute reads 1 minute")
	W.db.ballerShadesUntil = W.WallNow() + 2 * 86400 + 14 * 3600 + 30
	eq(W.BallerShadesLine(), "Gold Aviator Shades: 2 days 14 hours left", "the line")

	W.db.ballerBadge = 1
	W.UI.Show("trips")
	W.UI.Refresh(true)
	w:advance(0.1)
	local bb = W.UI.trips and W.UI.trips.level and W.UI.trips.level.ballerBadge
	ok(bb and bb:IsShown(), "Silver Badge on the level medal")
	local tip = bb.wuberTip
	local lines = type(tip.text) == "function" and tip.text(bb) or tip.text
	eq(type(lines), "table", "the tip's lines")
	eq(lines[1], "Earned by going BALLER MODE on a ride.", "how it was earned")
	eq(lines[2] and lines[2][1], "Gold Aviator Shades: 2 days 14 hours left", "and how long the shades last")
	W.db.ballerShadesUntil = nil
	lines = tip.text(bb)
	eq(lines[2], nil, "no shades: no line")

	if w.missingFiles then w.missingFiles[W.BALLER_BADGE_TEX] = nil end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: the time left in a German client's own words", function()
	local w = T.newWorld()
	w:setLocale("deDE")
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = rider.W
	W.db.ballerShadesUntil = W.WallNow() + 2 * 86400 + 14 * 3600 + 30
	local de = W.BallerShadesLine()
	ok(de and de:find("Goldene Fliegerbrille", 1, true) and de:find("2 Tage", 1, true) and de:find("14 Stunden", 1, true), "German words: " .. tostring(de))
	w:setLocale(nil)
	T.clean(w)
end)

-- the second PC's review of the shades (three findings), each proved here first
test("baller shades: undoing BALLER on a new ride keeps the shades of an earlier paid ride", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)
	local RW, DW, OW = rider.W, driver.W, obs.W
	local DR = DW.Drive

	-- the shades of an earlier paid BALLER ride, 1000 s left, told to the channel
	RW.db.ballerShadesUntil, RW.db.ballerShadesRide = RW.WallNow() + 1000, "Oldone"
	ok(RW.BallerAnnounce(), "told to the channel")
	w:advance(0.5)
	ok(OW.BallerMarked(TESTCHAR), "the onlooker sees the earlier shades")
	-- the driver's row for this ride ("invited": the fake game has no group, and the roster sync drops a row past
	-- "joined" whose rider is not in it)
	local c = { name = TESTCHAR, key = DW.Key(TESTCHAR), state = "invited", price = 5000, paid = 0, at = DW.Now(), source = "wuber", wuberRide = "Stkone" }
	DR.customers[c.key] = c

	-- a new ride: BALLER pressed, then undone before the trade
	setupArrivedRide(rider, BOB, 5000)
	RW.SetBaller(true)
	w:advance(0.5)
	eq(c.baller, true, "the driver's row says BALLER")
	RW.SetBaller(false)
	w:advance(0.5)
	eq(c.baller, nil, "undone: the driver's row is cleared")
	ok(RW.Plates.BallerSelf() ~= nil, "undone: your earlier shades stay over your head")
	ok(RW.BallerMarked(TESTCHAR), "undone: your own mark stays")
	local oLeft = OW.BallerMarkLeft(TESTCHAR)
	ok(oLeft and oLeft > 900 and oLeft <= 1000, "undone: the onlooker still sees them with the time left: " .. tostring(oLeft))
	ok(DW.BallerMarked(TESTCHAR), "undone: the driver still sees them")

	-- the ride ends unpaid with BALLER on: the same
	RW.SetBaller(true)
	w:advance(0.5)
	RW.EndRide("rider")
	w:advance(0.5)
	ok(RW.Plates.BallerSelf() ~= nil, "ended unpaid: your earlier shades stay")
	ok(OW.BallerMarked(TESTCHAR), "ended unpaid: the onlooker still sees them")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: with Show my BALLER shades off nobody else sees or keeps them, the driver still gets the tip", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)
	local RW, DW, OW = rider.W, driver.W, obs.W
	local DR = DW.Drive
	local key = DW.Key(TESTCHAR)
	local c = { name = TESTCHAR, key = key, state = "invited", price = 5000, paid = 0, at = DW.Now(), source = "wuber", wuberRide = "Stkone" } -- ("invited": see above)
	DR.customers[c.key] = c
	RW.db.ballerShades = false

	setupArrivedRide(rider, BOB, 5000)
	RW.SetBaller(true)
	w:advance(0.5)
	eq(c.baller, true, "the driver's row still says BALLER (+5g)")
	eq(DW.BallerMarked(TESTCHAR), false, "off: the driver sees no shades during the ride")
	eq(OW.BallerMarked(TESTCHAR), false, "off: the onlooker sees none")

	payTrade(w, rider, 5000 + RW.BALLER_TIP)
	eq(RW.HasBallerBadge(), true, "paid BALLER ride")
	ok(RW.BallerShadesLeft() ~= nil, "the 3 days are still saved (on again: they show)")
	eq(c.baller, true, "the driver's row keeps the tip")
	eq(DW.BallerMarked(TESTCHAR), false, "off: the driver sees no shades after the trade")
	eq(DW.db.ballerHeard and DW.db.ballerHeard[key] or nil, nil, "off: the driver keeps nothing for 3 days")
	eq(OW.BallerMarked(TESTCHAR), false, "off: the onlooker sees none after the trade")
	eq(RW.Plates.BallerSelf(), nil, "off: none over your own head")

	-- a 2.8.2 driver who saw them before the owner hid them: the hidden "1" clears them
	DW.BallerMark(TESTCHAR, "2")
	local RM = DW.Mod("Net.Rides")
	RM.heardBaller(nil, TESTCHAR, TESTCHAR, { "Stkone", "1", "0" })
	eq(DW.BallerMarked(TESTCHAR), false, "a hidden 1 clears the shades")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: combat stops your own shades' ticker; ended or switched off in combat, they do not come back", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local W, P = rider.W, rider.W.Plates
	local me = W.myKey or W.Key(TESTCHAR)

	W.db.ballerShadesUntil = W.WallNow() + 1000
	W.BallerMark(me, "4", W.WallNow() + 1000)
	ok(P.BallerSelf() ~= nil, "your shades show")
	eq(P.BallerSelfTicking(), true, "their ticker runs")

	rider.player.combat = true
	rider:fire("PLAYER_REGEN_DISABLED")
	eq(P.BallerSelf(), nil, "hidden in combat")
	eq(P.BallerSelfTicking(), false, "combat stops the ticker")
	rider.player.combat = false
	rider:fire("PLAYER_REGEN_ENABLED")
	ok(P.BallerSelf() ~= nil, "back after combat")
	eq(P.BallerSelfTicking(), true, "the ticker runs again")

	-- they end during a fight: not back after it, no ticker
	rider.player.combat = true
	rider:fire("PLAYER_REGEN_DISABLED")
	w.realShift = (w.realShift or 0) + 1100
	P.BallerSweep()
	P.BallerEnsureSelf()
	rider.player.combat = false
	rider:fire("PLAYER_REGEN_ENABLED")
	eq(P.BallerSelf(), nil, "ended in combat: not back")
	eq(P.BallerSelfTicking(), false, "ended in combat: no ticker")

	-- switched off during a fight: not back after it
	W.db.ballerShadesUntil = W.WallNow() + 1000
	W.BallerMark(me, "4", W.WallNow() + 1000)
	ok(P.BallerSelf() ~= nil, "new shades show")
	rider.player.combat = true
	rider:fire("PLAYER_REGEN_DISABLED")
	W.db.ballerShades = false
	W.Fire("SETTINGS", "ballerShades")
	rider.player.combat = false
	rider:fire("PLAYER_REGEN_ENABLED")
	eq(P.BallerSelf(), nil, "off in combat: not back")
	eq(P.BallerSelfTicking(), false, "off in combat: no ticker")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller shades: the channel reminder is polite (not in combat, an instance or while this account cannot send)", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)
	local RW, OW = rider.W, obs.W
	RW.db.ballerShadesUntil, RW.db.ballerShadesRide = RW.WallNow() + 1000, "Oldone"

	rider.player.combat = true
	eq(RW.BallerAnnounce(), false, "in combat: not sent")
	ok(RW.Plates.BallerSelf() == nil, "in combat: nothing drawn over your head either")
	rider.player.combat = false

	local oldInst = RW.InInstance
	RW.InInstance = function() return true end -- stub: W.InInstance reads IsInInstance; the fake game has no instance to walk into
	eq(RW.BallerAnnounce(), false, "in an instance: not sent")
	RW.InInstance = oldInst

	RW.net.cantSend = true
	eq(RW.BallerAnnounce(), false, "while this account cannot send: not sent")
	RW.net.cantSend = false
	w:advance(0.5)
	eq(OW.BallerMarked(TESTCHAR), false, "nothing reached the onlooker")

	ok(RW.BallerAnnounce(), "out of combat, outside, able to send: sent")
	w:advance(0.5)
	ok(OW.BallerMarked(TESTCHAR), "the onlooker has them")
	RW.db.ballerShades = false
	eq(RW.BallerAnnounce(), false, "setting off: not sent")
	RW.db.ballerShades = nil
	RW.db.ballerShadesUntil = RW.WallNow() - 1
	eq(RW.BallerAnnounce(), false, "shades over: not sent")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
