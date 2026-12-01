-- Mutation guard tests for Wuber/Core/Registry.lua, Wuber/Core/Wrapped.lua,
-- Wuber/Net/Bounty.lua, Wuber/Drive/Danger.lua, Wuber/Drive/Kitchen.lua, Wuber/Drive/Trade.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W
end

---------------------------------------------------------------------------
-- Core.Registry (Wuber/Core/Registry.lua)
---------------------------------------------------------------------------

-- guards Wuber/Core/Registry.lua:31 (negate if: duplicate module definition must error)
test("mutation b16 registry duplicate module name raises an error", function()
	local w, _, W = setupClient()
	local passed = pcall(W.Module, "Core.Registry", {})
	eq(passed, false, "defining an existing module twice errors")
	T.clean(w)
end)

-- guards Wuber/Core/Registry.lua:54 (negate if: missing dependency reported by CheckModules)
test("mutation b16 registry CheckModules reports missing dependency", function()
	local w, _, W = setupClient()
	W.Module("Test.MissingDep", { "Test.DoesNotExist" })
	local origErr = W.Error
	local errs = {}
	W.Error = function(where, msg) errs[#errs + 1] = msg end
	local problems = W.CheckModules()
	W.Error = origErr
	local found = false
	for _, p in ipairs(problems) do
		if p:find("Test.MissingDep needs Test.DoesNotExist", 1, true) then found = true end
	end
	ok(found, "missing dependency is reported")
	ok(#errs > 0, "W.Error called for missing dependency")
	T.clean(w)
end)

-- guards Wuber/Core/Registry.lua:56 (cmp >=-> <: dependency loaded after dependent reported)
test("mutation b16 registry CheckModules reports dependency loaded after dependent", function()
	local w, _, W = setupClient()
	W.Module("Test.SelfDep", { "Test.SelfDep" })
	local origErr = W.Error
	W.Error = function() end
	local problems = W.CheckModules()
	W.Error = origErr
	local found = false
	for _, p in ipairs(problems) do
		if p:find("Test.SelfDep loads before its dependency Test.SelfDep", 1, true) then found = true end
	end
	ok(found, "self-dependency load order violation is reported")
	T.clean(w)
end)

-- guards Wuber/Core/Registry.lua:61 (negate if: partialLoad skips missing W.Mod check)
test("mutation b16 registry CheckModules skips missing W.Mod targets when partialLoad is true", function()
	local w, _, W = setupClient()
	W.Mod("Test.UnloadedTarget")
	local origPartial, origErr = W.partialLoad, W.Error
	W.partialLoad = true
	W.Error = function() end
	local problems = W.CheckModules()
	W.partialLoad, W.Error = origPartial, origErr
	local found = false
	for _, p in ipairs(problems) do
		if p:find("no module named Test.UnloadedTarget", 1, true) then found = true end
	end
	eq(found, false, "partialLoad suppresses missing W.Mod error")
	T.clean(w)
end)

-- guards Wuber/Core/Registry.lua:63 (negate if: missing W.Mod target reported when partialLoad is false)
test("mutation b16 registry CheckModules reports missing W.Mod target when partialLoad is false", function()
	local w, _, W = setupClient()
	W.Mod("Test.GhostMod")
	local origPartial, origErr = W.partialLoad, W.Error
	W.partialLoad = false
	W.Error = function() end
	local problems = W.CheckModules()
	W.partialLoad, W.Error = origPartial, origErr
	local found = false
	for _, p in ipairs(problems) do
		if p:find("no module named Test.GhostMod", 1, true) then found = true end
	end
	eq(found, true, "missing W.Mod target is reported when partialLoad is false")
	T.clean(w)
end)

-- guards Wuber/Core/Registry.lua:66 (drop statement: problems list is sorted)
test("mutation b16 registry CheckModules returns problems in sorted order", function()
	local w, _, W = setupClient()
	W.Module("Test.ZMod", { "Test.NoZ" })
	W.Module("Test.AMod", { "Test.NoA" })
	local origErr = W.Error
	W.Error = function() end
	local problems = W.CheckModules()
	W.Error = origErr
	ok(#problems >= 2, "at least two problems reported")
	for i = 2, #problems do
		ok(problems[i - 1] <= problems[i], "problems list is sorted")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Core.Wrapped (Wuber/Core/Wrapped.lua)
---------------------------------------------------------------------------

-- guards Wuber/Core/Wrapped.lua:37 (return -> nil: MonthName returns empty string for invalid month)
test("mutation b16 wrapped MonthName returns empty string for out-of-range month", function()
	local w, _, W = setupClient()
	local Wrapped = W.Mod("Core.Wrapped")
	eq(Wrapped.MonthName(1), "January", "month 1 is January")
	eq(Wrapped.MonthName(13), "", "out-of-range month returns empty string")
	T.clean(w)
end)

-- guards Wuber/Core/Wrapped.lua:142 (cmp >-> >=: Month rejects out-of-range months)
test("mutation b16 wrapped Month returns nil for out-of-range month numbers", function()
	local w, _, W = setupClient()
	local Wrapped = W.Mod("Core.Wrapped")
	eq(Wrapped.Month(2026, 0), nil, "month 0 returns nil")
	eq(Wrapped.Month(2026, 13), nil, "month 13 returns nil")
	ok(Wrapped.Month(2026, 12) ~= nil, "month 12 is valid")
	T.clean(w)
end)

-- guards Wuber/Core/Wrapped.lua:87 (swap and->or / drop unpaid check: unpaid rides excluded)
test("mutation b16 wrapped Month excludes unpaid rides from rides and spent", function()
	local w, _, W = setupClient()
	local Wrapped = W.Mod("Core.Wrapped")
	local a = Wrapped.Range(2026, 6)
	W.db.rides = {
		{ dest = "Booty Bay", price = 5000, at = a + 100 },
		{ dest = "Ratchet", price = 9000, at = a + 200, unpaid = true },
	}
	local m = Wrapped.Month(2026, 6)
	eq(m.rides, 1, "only paid ride counted")
	eq(m.spent, 5000, "unpaid ride price excluded")
	T.clean(w)
end)

-- guards Wuber/Core/Wrapped.lua:97 (cmp <-> >: tie-breaking for topPlace picks alphabetical first)
test("mutation b16 wrapped Month breaks topPlace ties alphabetically", function()
	local w, _, W = setupClient()
	local Wrapped = W.Mod("Core.Wrapped")
	local a = Wrapped.Range(2026, 7)
	W.db.rides = {
		{ dest = "Ratchet", price = 5000, at = a + 100 },
		{ dest = "Booty Bay", price = 5000, at = a + 200 },
	}
	local m = Wrapped.Month(2026, 7)
	eq(m.topPlace, "Booty Bay", "alphabetically first place wins tie")
	T.clean(w)
end)

-- guards Wuber/Core/Wrapped.lua:130 (cmp >-> >=: driverMonth ignores 0-click helpers and deduplicates)
test("mutation b16 wrapped driverMonth counts unique helpers with positive clicks", function()
	local w, _, W = setupClient()
	local Wrapped = W.Mod("Core.Wrapped")
	local a = Wrapped.Range(2026, 8)
	W.db.drive = W.db.drive or {}
	W.db.drive.log = {
		rides = { tostring(a + 100) .. ",5000,Dan,Booty Bay,wuber,5000" },
		cut = {
			{ at = a + 120, clicks = { bea = 2, cal = 0 } },
			{ at = a + 240, clicks = { bea = 1 } },
		},
	}
	local m = Wrapped.Month(2026, 8)
	ok(m.driver ~= nil, "driver summary present")
	eq(m.driver.helpers, 1, "only bea with positive clicks counted once")
	T.clean(w)
end)

-- guards Wuber/Core/Wrapped.lua:181 (cmp ~=->==: savedHow shared is exact, not about)
test("mutation b16 wrapped Month keeps about false for shared savedHow and true for estimated", function()
	local w, _, W = setupClient()
	local Wrapped = W.Mod("Core.Wrapped")
	local a = Wrapped.Range(2026, 9)
	W.db.rides = {
		{ dest = "Booty Bay", price = 5000, at = a + 100, saved = 300, savedHow = "shared" },
	}
	local m1 = Wrapped.Month(2026, 9)
	eq(m1.about, false, "shared timing is not marked about")
	W.db.rides[1].savedHow = "est"
	local m2 = Wrapped.Month(2026, 9)
	eq(m2.about, true, "estimated timing sets about true")
	T.clean(w)
end)

-- guards Wuber/Core/Wrapped.lua:183 (cmp ==->~=: only flightExact == 1 adds to flightSaved)
test("mutation b16 wrapped Month adds flightCost to flightSaved only when flightExact is 1", function()
	local w, _, W = setupClient()
	local Wrapped = W.Mod("Core.Wrapped")
	local a = Wrapped.Range(2026, 10)
	W.db.rides = {
		{ dest = "Booty Bay", price = 5000, at = a + 100, flightCost = 1500, flightExact = 1 },
		{ dest = "Ratchet", price = 5000, at = a + 200, flightCost = 900, flightExact = 0 },
	}
	local m = Wrapped.Month(2026, 10)
	eq(m.flightSaved, 1500, "only exact flightCost added")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Net.Bounty (Wuber/Net/Bounty.lua)
---------------------------------------------------------------------------

-- guards Wuber/Net/Bounty.lua:84 (cmp ~=->==: whole zones rejected by Bounty.Place and Pin)
test("mutation b16 bounty Place rejects whole zones and accepts towns", function()
	local w, _, W = setupClient()
	eq(W.Bounty.Place("Elwynn Forest"), nil, "whole zone is not a valid bounty place")
	eq(W.Bounty.Place("Booty Bay"), "Booty Bay", "town is a valid bounty place")
	local pinned, why = W.Bounty.Pin("Elwynn Forest", 5000)
	eq(pinned, false, "pinning a zone fails")
	eq(why, "place", "reason is place")
	T.clean(w)
end)

-- guards Wuber/Net/Bounty.lua:195 (negate if: pinning a place served by an open driver returns served)
test("mutation b16 bounty Pin returns served when an open driver serves that place", function()
	local w, _, W = setupClient()
	W.drivers["bea jones"] = { name = "Bea Jones", state = "open", dest = "Booty Bay" }
	local pinned, why = W.Bounty.Pin("Booty Bay", 5000)
	eq(pinned, false, "cannot pin already served place")
	eq(why, "served", "reason is served")
	T.clean(w)
end)

-- guards Wuber/Net/Bounty.lua:216 (negate if: Cancel returns false with no bounty and true with active bounty)
test("mutation b16 bounty Cancel returns false when none active and true when active", function()
	local w, _, W = setupClient()
	W.db.bounty = nil
	eq(W.Bounty.Cancel(), false, "cancel with no bounty returns false")
	eq(W.Bounty.Pin("Booty Bay", 5000), true, "pin succeeds")
	eq(W.Bounty.Cancel(), true, "cancel with active bounty returns true")
	T.clean(w)
end)

-- guards Wuber/Net/Bounty.lua:284 (cmp ==->~=: watchBounty false ignores incoming W messages)
test("mutation b16 bounty heard ignores incoming wishes when watchBounty is false", function()
	local w, _, W = setupClient()
	local BMod = W.Mod("Net.Bounty")
	W.db.drive = W.db.drive or {}
	W.db.drive.opts = W.db.drive.opts or {}
	W.db.drive.opts.watchBounty = false
	BMod.heard("Bea-Realm", "Bea", "bea", { "Booty Bay", "6000", "H", "30" })
	eq(#W.Bounty.Demand(), 0, "bounty ignored when watchBounty is false")
	T.clean(w)
end)

-- guards Wuber/Net/Bounty.lua:299 (cmp <-> >: same sender change accepted after CHANGE_GAP but blocked before)
test("mutation b16 bounty heard enforces CHANGE_GAP for changed wish from same sender", function()
	local w, _, W = setupClient()
	local BMod = W.Mod("Net.Bounty")
	BMod.heard("Bea-Realm", "Bea", "bea", { "Booty Bay", "6000", "H", "30" })
	w:advance(10)
	BMod.heard("Bea-Realm", "Bea", "bea", { "Ratchet", "7000", "H", "30" })
	local d1 = W.Bounty.Demand()
	eq(d1[1].place, "Booty Bay", "change within CHANGE_GAP is ignored")
	w:advance(25)
	BMod.heard("Bea-Realm", "Bea", "bea", { "Ratchet", "7000", "H", "30" })
	local d2 = W.Bounty.Demand()
	eq(d2[1].place, "Ratchet", "change after CHANGE_GAP replaces old wish")
	T.clean(w)
end)

-- guards Wuber/Net/Bounty.lua:338 (cmp <=-> >: outlier pledge above 3x median excluded from high)
test("mutation b16 bounty Demand excludes outlier pledges above 3x median from high", function()
	local w, _, W = setupClient()
	local BMod = W.Mod("Net.Bounty")
	BMod.heard("Bea-Realm", "Bea", "bea", { "Booty Bay", "5000", "H", "30" })
	BMod.heard("Cal-Realm", "Cal", "cal", { "Booty Bay", "5000", "H", "30" })
	BMod.heard("Dan-Realm", "Dan", "dan", { "Booty Bay", "50000", "H", "30" })
	local d = W.Bounty.Demand()
	eq(#d, 1, "one place in demand")
	eq(d[1].low, 5000, "median is 5000")
	eq(d[1].high, 5000, "outlier 50000 excluded from high")
	T.clean(w)
end)

-- guards Wuber/Net/Bounty.lua:344 (cmp >-> <: Demand sorts most wanted place first)
test("mutation b16 bounty Demand sorts places with more riders first", function()
	local w, _, W = setupClient()
	local BMod = W.Mod("Net.Bounty")
	BMod.heard("Bea-Realm", "Bea", "bea", { "Booty Bay", "5000", "H", "30" })
	BMod.heard("Cal-Realm", "Cal", "cal", { "Ratchet", "5000", "H", "30" })
	BMod.heard("Dan-Realm", "Dan", "dan", { "Ratchet", "6000", "H", "30" })
	local d = W.Bounty.Demand()
	eq(#d, 2, "two places in demand")
	eq(d[1].place, "Ratchet", "place with 2 riders comes first")
	eq(d[2].place, "Booty Bay", "place with 1 rider comes second")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Drive.Danger (Wuber/Drive/Danger.lua)
---------------------------------------------------------------------------

local function setupOpenDriver()
	local w, c, W = setupClient()
	local DR = W.Drive
	DR.SetOpen(true)
	w:advance(2)
	return w, c, W, DR
end

-- guards Wuber/Drive/Danger.lua:94 (swap or->and: enemy player who cannot attack or be attacked is not danger)
test("mutation b16 danger unflagged enemy player who cannot fight is not counted", function()
	local w, c, _, DR = setupOpenDriver()
	c.env.UnitIsPlayer = function() return true end
	c.env.UnitIsEnemy = function() return true end
	c.env.UnitCanAttack = function() return false end
	DR.DangerPlate("nameplate1")
	eq(DR.MyDanger(), 0, "unflagged enemy player does not raise danger")
	c.env.UnitCanAttack = function(a) return a == "player" end
	DR.DangerPlate("nameplate1")
	eq(DR.MyDanger(), 1, "attackable enemy player raises danger to 1")
	T.clean(w)
end)

-- guards Wuber/Drive/Danger.lua:109 (cmp <-> >=: fight within GAP does not overwrite fightAt)
test("mutation b16 danger fought throttles updates within GAP seconds", function()
	local w, c, _, DR = setupOpenDriver()
	c.env.UnitIsPlayer = function() return true end
	c.env.UnitIsEnemy = function() return true end
	c.env.UnitCanAttack = function() return true end
	DR.DangerCombat()
	local first = DR.danger.fightAt
	ok(first ~= nil, "first fight recorded")
	w:advance(1)
	DR.DangerCombat()
	eq(DR.danger.fightAt, first, "second fight within GAP does not overwrite fightAt")
	T.clean(w)
end)

-- guards Wuber/Drive/Danger.lua:137 (swap and->or: nameplate of fighting enemy while I am in combat raises level 2)
test("mutation b16 danger DangerPlate raises level 2 only when both driver and enemy are fighting", function()
	local w, c, _, DR = setupOpenDriver()
	c.env.UnitIsPlayer = function() return true end
	c.env.UnitIsEnemy = function() return true end
	c.env.UnitCanAttack = function() return true end
	c.env.InCombatLockdown = function() return false end
	c.env.UnitAffectingCombat = function() return true end
	DR.DangerPlate("nameplate1")
	eq(DR.MyDanger(), 1, "not in combat stays level 1")
	c.env.InCombatLockdown = function() return true end
	DR.DangerPlate("nameplate1")
	eq(DR.MyDanger(), 2, "both in combat escalates to level 2")
	T.clean(w)
end)

-- guards Wuber/Drive/Danger.lua:181 (cmp <-> >: level 2 fight expires after FIGHT seconds)
test("mutation b16 danger MyDanger expires level 2 after FIGHT seconds", function()
	local w, c, _, DR = setupOpenDriver()
	c.env.UnitIsPlayer = function() return true end
	c.env.UnitIsEnemy = function() return true end
	c.env.UnitCanAttack = function() return true end
	DR.DangerCombat()
	local t0 = DR.danger.fightAt
	eq(DR.MyDanger(t0 + DR.DANGER.FIGHT - 1), 2, "still level 2 before FIGHT")
	eq(DR.MyDanger(t0 + DR.DANGER.FIGHT + 1), 0, "drops to 0 after FIGHT")
	T.clean(w)
end)

-- guards Wuber/Drive/Danger.lua:189 (cmp <=-> <: DangerWire returns nil when level is 0)
test("mutation b16 danger DangerWire returns nil at level 0 and formatted string at level 2", function()
	local w, c, _, DR = setupOpenDriver()
	eq(DR.DangerWire(), nil, "nil when level is 0")
	c.env.UnitIsPlayer = function() return true end
	c.env.UnitIsEnemy = function() return true end
	c.env.UnitCanAttack = function() return true end
	DR.DangerCombat()
	local wire = DR.DangerWire()
	ok(type(wire) == "string" and wire:match("^2:%d+:$") ~= nil, "formatted wire string at level 2")
	T.clean(w)
end)

-- guards Wuber/Drive/Danger.lua:203 (cmp <-> >=: DangerHeard clears peer danger on empty field)
test("mutation b16 danger DangerHeard clears peer danger when field is empty", function()
	local w, _, _, DR = setupOpenDriver()
	DR.DangerHeard("bea jones", "2:5:")
	ok(DR.danger.peers["bea jones"] ~= nil, "peer danger recorded")
	DR.DangerHeard("bea jones", "")
	eq(DR.danger.peers["bea jones"], nil, "empty field clears peer danger")
	T.clean(w)
end)

-- guards Wuber/Drive/Danger.lua:225 (cmp >-> <: stale peer danger past PEER_TTL drops to 0)
test("mutation b16 danger DangerLevel ignores stale peer report past PEER_TTL", function()
	local w, _, _, DR = setupOpenDriver()
	local origCrew = DR.IsCrewKey
	DR.IsCrewKey = function(k) return k == "bea jones" end
	DR.peers = { ["bea jones"] = { place = "" } }
	DR.DangerHeard("bea jones", "2:5:")
	eq(DR.DangerLevel(), 2, "fresh peer report raises crew danger to 2")
	w:advance(DR.DANGER.PEER_TTL + 2)
	eq(DR.DangerLevel(), 0, "stale peer report past PEER_TTL drops to 0")
	DR.IsCrewKey = origCrew
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Drive.Kitchen (Wuber/Drive/Kitchen.lua)
---------------------------------------------------------------------------

-- guards Wuber/Drive/Kitchen.lua:59 (return -> true: non-numeric version rejected by RiderVersionOk)
test("mutation b16 kitchen RiderVersionOk rejects empty or non-numeric versions", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	eq(DR.RiderVersionOk(""), false, "empty string rejected")
	eq(DR.RiderVersionOk("abc"), false, "non-numeric string rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/Kitchen.lua:62 (cmp >-> <: RiderVersionOk compares major.minor.patch properly)
test("mutation b16 kitchen RiderVersionOk enforces minimum version 2.3.0", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	eq(DR.RiderVersionOk("2.2.9"), false, "2.2.9 is below 2.3.0")
	eq(DR.RiderVersionOk("2.3.0"), true, "2.3.0 meets minimum")
	eq(DR.RiderVersionOk("2.3.1"), true, "2.3.1 exceeds minimum")
	T.clean(w)
end)

-- guards Wuber/Drive/Kitchen.lua:79 (cmp ~=->==: caster excluded from tapped helper count)
test("mutation b16 kitchen KitchenSend excludes caster from tapped helper count", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	local origNet, origSend = DR.NetDriver, W.SendRitual
	local gotTapped
	DR.NetDriver = function() return true end
	W.SendRitual = function(_, _, _, tapped) gotTapped = tapped end
	local cust = {
		wuberRide = "r-help-1", wuberBuyer = "Dan-Realm", wuberVer = "2.3.0",
		caster = "ana smith", helps = { ["ana smith"] = true, ["bea jones"] = true, ["cal brown"] = true },
	}
	DR.KitchenSend(cust, "h")
	DR.NetDriver, W.SendRitual = origNet, origSend
	eq(gotTapped, 2, "caster excluded so tapped is 2")
	T.clean(w)
end)

-- guards Wuber/Drive/Kitchen.lua:104 (swap or->and: phases q and t clear caster name)
test("mutation b16 kitchen KitchenSend sends empty caster for q and t phases", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	local origNet, origSend = DR.NetDriver, W.SendRitual
	local gotCaster
	DR.NetDriver = function() return true end
	W.SendRitual = function(_, _, _, _, _, caster) gotCaster = caster end
	local cust = {
		wuberRide = "r-qt-1", wuberBuyer = "Dan-Realm", wuberVer = "2.3.0",
		caster = W.myKey,
	}
	DR.KitchenSend(cust, "q")
	DR.NetDriver, W.SendRitual = origNet, origSend
	eq(gotCaster, "", "q phase clears caster")
	T.clean(w)
end)

-- guards Wuber/Drive/Kitchen.lua:112 (swap or->and: duplicate sig suppressed and MAX cap enforced)
test("mutation b16 kitchen KitchenSend suppresses duplicate signature", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	local origNet, origSend = DR.NetDriver, W.SendRitual
	local count = 0
	DR.NetDriver = function() return true end
	W.SendRitual = function() count = count + 1 end
	local cust = { wuberRide = "r-dup-1", wuberBuyer = "Dan-Realm", wuberVer = "2.3.0" }
	eq(DR.KitchenSend(cust, "q"), true, "first send goes")
	w:advance(2)
	eq(DR.KitchenSend(cust, "q"), nil, "duplicate sig suppressed")
	eq(count, 1, "SendRitual called only once")
	DR.NetDriver, W.SendRitual = origNet, origSend
	T.clean(w)
end)

-- guards Wuber/Drive/Kitchen.lua:114 (cmp >=-> <: s phase bypasses GAP while h phase is held)
test("mutation b16 kitchen KitchenSend holds h within GAP but sends s immediately", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	local origNet, origSend = DR.NetDriver, W.SendRitual
	DR.NetDriver = function() return true end
	W.SendRitual = function() end
	local cust = { wuberRide = "r-gap-1", wuberBuyer = "Dan-Realm", wuberVer = "2.3.0" }
	eq(DR.KitchenSend(cust, "q"), true, "initial q sent")
	eq(DR.KitchenSend(cust, "h"), "held", "h within GAP is held")
	eq(DR.KitchenSend(cust, "s"), true, "s bypasses GAP and sends immediately")
	DR.NetDriver, W.SendRitual = origNet, origSend
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Drive.Trade (Wuber/Drive/Trade.lua)
---------------------------------------------------------------------------

-- guards Wuber/Drive/Trade.lua:105 (drop not t.giving: trade is not ready when driver puts gold in)
test("mutation b16 trade TradeUpdate sets ready false when driver is giving gold", function()
	local w, c, W = setupClient()
	local DR = W.Drive
	DR.customers = { ["dan miller"] = { name = "Dan Miller", key = "dan miller" } }
	local origDue = DR.Due
	DR.Due = function() return 5000 end
	c.env.GetTargetTradeMoney = function() return 5000 end
	c.env.GetPlayerTradeMoney = function() return 100 end
	DR.trade = { name = "Dan Miller", key = "dan miller", money = 0, due = 0, mine = 0, theirs = 0 }
	DR.TradeUpdate()
	eq(DR.trade.ready, false, "not ready when driver puts money in")
	c.env.GetPlayerTradeMoney = function() return 0 end
	DR.TradeUpdate()
	eq(DR.trade.ready, true, "ready when rider pays due and driver gives nothing")
	DR.Due = origDue
	T.clean(w)
end)

-- guards Wuber/Drive/Trade.lua:124 (negate if: TRADE_SHOW in raid mode leaves DR.trade nil)
test("mutation b16 trade TRADE_SHOW ignores trade in raid mode", function()
	local w, c, W = setupClient()
	local DR = W.Drive
	local origMode = DR.Mode
	DR.Mode = function() return "raid" end
	c:fire("TRADE_SHOW")
	eq(DR.trade, nil, "DR.trade stays nil in raid mode")
	DR.Mode = origMode
	T.clean(w)
end)

-- guards Wuber/Drive/Trade.lua:146 (negate if: failed trade is never counted by TradeDone)
test("mutation b16 trade TradeDone ignores trade marked failed", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	local t = { name = "Dan Miller", key = "dan miller", money = 5000, mine_money = 0, closedBoth = true, failed = true }
	DR.TradeDone(t)
	eq(t.counted, nil, "failed trade is not counted")
	T.clean(w)
end)

-- guards Wuber/Drive/Trade.lua:152 (arith -> +: change given back is subtracted from payment)
test("mutation b16 trade TradeDone subtracts driver change from counted amount", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	local paidAmt
	local origDo = DR.Do
	DR.customers = { ["dan miller"] = { name = "Dan Miller", key = "dan miller" } }
	DR.Do = function(action, _, amt)
		if action == "PAID" then paidAmt = amt end
	end
	local t = { name = "Dan Miller", key = "dan miller", money = 10000, mine_money = 5000, complete = true }
	DR.TradeDone(t)
	DR.Do = origDo
	eq(paidAmt, 5000, "driver change subtracted from payment")
	T.clean(w)
end)

-- guards Wuber/Drive/Trade.lua:160 (negate if: gold from a crew member is not counted as summon payment)
test("mutation b16 trade TradeDone ignores gold traded from a crew member", function()
	local w, _, W = setupClient()
	local DR = W.Drive
	local paidCalled = false
	local origCrew, origDo = DR.IsCrewKey, DR.Do
	DR.customers = { ["bea jones"] = { name = "Bea Jones", key = "bea jones" } }
	DR.IsCrewKey = function(k) return k == "bea jones" end
	DR.Do = function(action)
		if action == "PAID" then paidCalled = true end
	end
	local t = { name = "Bea Jones", key = "bea jones", money = 5000, mine_money = 0, complete = true }
	DR.TradeDone(t)
	DR.IsCrewKey, DR.Do = origCrew, origDo
	eq(paidCalled, false, "crew gold transfer is not counted as payment")
	T.clean(w)
end)

-- guards Wuber/Drive/Trade.lua:199 (swap and->or: TRADE_CLOSED sets closedBoth only when both accepted)
test("mutation b16 trade TRADE_CLOSED sets closedBoth only when both sides accepted", function()
	local w, c, W = setupClient()
	local DR = W.Drive
	DR.trade = { name = "Dan Miller", key = "dan miller", money = 5000, mine = 1, theirs = 0 }
	c:fire("TRADE_CLOSED")
	eq(DR.lastTrade.closedBoth, nil, "only one side accepted does not set closedBoth")
	DR.trade = { name = "Dan Miller", key = "dan miller", money = 5000, mine = 1, theirs = 1 }
	c:fire("TRADE_CLOSED")
	eq(DR.lastTrade.closedBoth, true, "both sides accepted sets closedBoth")
	T.clean(w)
end)

-- guards Wuber/Drive/Trade.lua:229 (cmp >-> <: ERR_TRADE_COMPLETE more than 5s after close is ignored)
test("mutation b16 trade UI_INFO_MESSAGE ignores trade complete more than 5s after close", function()
	local w, c, W = setupClient()
	local DR = W.Drive
	c.env.ERR_TRADE_COMPLETE = "Trade complete."
	DR.trade = nil
	DR.lastTrade = { name = "Dan Miller", key = "dan miller", money = 5000, closedAt = W.Now() - 6 }
	c:fire("UI_INFO_MESSAGE", 1, "Trade complete.")
	eq(DR.lastTrade.complete, nil, "late trade complete message is ignored")
	T.clean(w)
end)
