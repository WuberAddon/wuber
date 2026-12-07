-- Wuber Eats E2, the Mage side (Wuber/Eats/Mage.lua, Wuber/UI/Eats/Console.lua), two windows: only a Mage signs up;
-- Delivering is off by default and nothing is beaconed then; on, the courier beacon E goes out at EATS.BEACON_EVERY with
-- stock, fee, zone and title rank; off (or Eats switched off) stops it at once; a Mage is never a driver; the buyer's
-- window lists the Mage in Eats.Couriers(); nothing is ever sent to a public channel. Loaded by tests/run.lua with its
-- helper table T; lua tests/run.lua "eats mage"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

-- SendChatMessage counted on a client (before Wuber loads, so any copy Wuber keeps is the spy)
local function spyChat(counter)
	return function(env)
		local real = env.SendChatMessage
		env.SendChatMessage = function(...)
			counter.n = counter.n + 1
			if real then return real(...) end
		end
	end
end

local function two(opts)
	opts = opts or {}
	local chat = { n = 0 }
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { prepare = spyChat(chat), saved = opts.saved })
	local b = T.rider(w, BUYER, { class = "WARRIOR", prepare = spyChat(chat) })
	T.settle(w)
	return w, m, b, chat
end

-- the E messages a player sent with the "on" state, as field lists
local function beacons(w, from, state)
	local out = {}
	for _, e in ipairs(T.msgs(w, "E", from)) do
		local f = T.fields(e)
		if state == nil or f[4] == state then out[#out + 1] = f end
	end
	return out
end

test("eats mage: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Mage", "tests/eats/mage_test.lua", {
		["W.Eats.IsMage"] = "function", ["W.Eats.SignedUp"] = "function", ["W.Eats.SignUp"] = "function",
		["W.Eats.Delivering"] = "function", ["W.Eats.SetDelivering"] = "function", ["W.Eats.Fee"] = "function",
		["W.Eats.SetFee"] = "function", ["W.Eats.BeaconFee"] = "function", ["W.Eats.Couriers"] = "function", ["W.Eats.DEFAULT_FEE"] = "number",
	})
	eq(W.Eats.DEFAULT_FEE, 5000, "the fee is 50s by default")
	T.clean(w)
end)

test("eats mage: a non-Mage cannot sign up; a Mage can, and the sign-up and the fee are saved", function()
	local w, m, b = two()
	local Eb, Em = b.W.Eats, m.W.Eats
	if not (type(Em) == "table" and type(Em.SignUp) == "function") then ok(false, "Eats.SignUp is there") return end
	eq(Eb.IsMage(), false, "the Warrior is not a Mage")
	local okB, why = Eb.SignUp()
	eq(okB, false, "the Warrior cannot sign up")
	eq(why, "class", "why")
	eq(Eb.SignedUp(), false, "not signed up")
	eq(Em.IsMage(), true, "a Mage")
	eq(Em.SignedUp(), false, "not signed up before")
	eq(Em.SignUp(), true, "the Mage signs up")
	eq(Em.SignedUp(), true, "signed up")
	eq(Em.Fee(), 5000, "50s by default")
	eq(Em.SetFee(7500), true, "the fee changes")
	eq(Em.Fee(), 7500, "75s")
	eq(Em.SetFee(0), false, "no free orders")
	eq(Em.SetFee(-5), false, "no negative fee")
	eq(Em.Fee(), 7500, "still 75s")
	m = w:reload(m)
	T.settle(w)
	eq(m.W.Eats.SignedUp(), true, "the sign-up is kept")
	eq(m.W.Eats.Fee(), 7500, "the fee is kept")
	eq(m.W.Eats.Delivering(), false, "Delivering is never kept: off after a reload")
	T.clean(w)
end)

test("eats mage: Delivering is off by default and nothing is beaconed; on: E every EATS.BEACON_EVERY with stock, fee, zone, rank", function()
	local w, m, b, chat = two()
	local Em = m.W.Eats
	if not (type(Em) == "table" and type(Em.SetDelivering) == "function") then ok(false, "Eats.SetDelivering is there") return end
	eq(Em.Delivering(), false, "off by default")
	local okNo, why = Em.SetDelivering(true)
	eq(okNo, false, "not signed up: refused")
	eq(why, "signup", "why")
	Em.SignUp()
	w:advance(180)
	eq(#beacons(w, MAGE), 0, "signed up, Delivering off: no beacon in 3 minutes")
	m:setBag(5350, 40)
	m:setBag(1113, 20)
	eq(Em.SetDelivering(true), true, "Delivering: on")
	eq(Em.Delivering(), true, "on")
	w:advance(1)
	local every = Em.EATS.BEACON_EVERY
	w:advance(2 * every + 2)
	local list = beacons(w, MAGE, "1")
	eq(#list, 3, "one at once and one every " .. every .. " s")
	local f = list[1] or {}
	eq(f[3], "e1", "the protocol letter")
	eq(f[5], "H", "faction")
	eq(f[6], "40", "40 water")
	eq(f[7], "20", "20 food")
	eq(f[8], "5000", "the fee in copper")
	local mapID = m.env.C_Map.GetBestMapForUnit("player")
	eq(f[9], tostring(mapID), "the zone's map id")
	eq(f[10], "0", "title rank 0")
	for _, e in ipairs(T.msgs(w, "E", MAGE)) do ok(#e.text < 80, "a beacon is under 80 bytes") end
	eq(chat.n, 0, "nothing posted to a public channel when Delivering went on")
	T.clean(w)
end)

test("eats mage: Delivering off, or Eats switched off, stops the beacons at once", function()
	local w, m, b = two()
	local Em = m.W.Eats
	if not (type(Em) == "table" and type(Em.SetDelivering) == "function") then ok(false, "Eats.SetDelivering is there") return end
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(5)
	local n = #beacons(w, MAGE, "1")
	eq(n, 1, "one beacon")
	Em.SetDelivering(false)
	w:advance(5 * Em.EATS.BEACON_EVERY)
	eq(#beacons(w, MAGE, "1"), n, "off: no more beacons")
	eq(#b.W.Eats.Couriers(), 0, "the buyer's list is empty at once (the off beacon)")
	Em.SetDelivering(true)
	w:advance(5)
	n = #beacons(w, MAGE, "1")
	m:slash("/wuber eats off")
	eq(Em.Delivering(), false, "EATS off ends Delivering")
	w:advance(5 * Em.EATS.BEACON_EVERY)
	eq(#beacons(w, MAGE, "1"), n, "Eats off: no more beacons")
	local okOn, why = Em.SetDelivering(true)
	eq(okOn, false, "Eats off: Delivering cannot go on")
	eq(why, "off", "why")
	T.clean(w)
end)

test("eats mage: the buyer's window lists the Mage in Eats.Couriers(); a Mage is never a driver", function()
	local w, m, b, chat = two()
	local Em, Eb = m.W.Eats, b.W.Eats
	if not (type(Em) == "table" and type(Em.SetDelivering) == "function") then ok(false, "Eats.SetDelivering is there") return end
	m:setBag(8079, 60)
	Em.SignUp()
	Em.SetFee(4000)
	Em.SetDelivering(true)
	w:advance(3)
	local list = Eb.Couriers()
	eq(#list, 1, "one courier")
	local c = list[1] or {}
	eq(c.key, b.W.Key(MAGE), "the Mage")
	eq(c.name, MAGE, "by name")
	eq(c.water, 60, "60 water")
	eq(c.food, 0, "no food")
	eq(c.fee, 4000, "40s")
	eq(c.rank, 0, "rank 0")
	eq(c.maxWater, 7, "maxWater from 2.6.1 beacon")
	eq(c.readyWater, 64, "readyWater bitmask (rank 7 = 2^6 = 64)")
	eq(c.readyFood, 0, "readyFood bitmask (none)")
	eq(c.map, m.env.C_Map.GetBestMapForUnit("player"), "the zone")
	eq(c.sameZone, true, "in the buyer's zone")
	eq(b.W.drivers[b.W.Key(MAGE)], nil, "never in W.drivers")
	eq(next(b.W.drivers), nil, "no driver at all")
	eq(#Em.Couriers(), 0, "the Mage does not list itself")
	-- a courier goes like a driver does, some time after its last beacon
	w:closeClient(m)
	w:advance(Eb.EATS.COURIER_TTL + 5)
	eq(#Eb.Couriers(), 0, "gone after its last beacon")
	eq(chat.n, 0, "nothing sent to a public channel (SendChatMessage never called)")
	T.clean(w)
end)

test("eats mage: the console: sign-up, Delivering on/off, holders for later; every button refuses in combat", function()
	if not T.HAVE_UI then return end
	local w, m, b, chat = two()
	local Em = m.W.Eats
	if not (type(Em) == "table" and type(Em.Console) == "function") then ok(false, "Eats.Console is there") return end
	local L = m.W.L
	local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	holder:SetSize(360, 700)
	holder:SetPoint("CENTER")
	local con = Em.Console(holder, 340)
	ok(con, "the console")
	if not con then return end
	con:ClearAllPoints() -- (the caller places the console, as a screen will)
	con:SetPoint("TOPLEFT", holder, "TOPLEFT", 10, -10)
	for _, k in ipairs({ "offer", "handover", "track", "advert", "title" }) do
		ok(type(con[k]) == "table" and type(con[k].GetObjectType) == "function", "holder console." .. k)
	end
	ok(con.signup and H.visible(con.signup), "the sign-up button shows")
	eq(E.text(con.signup.label), L["Sign up as a Mage courier"], "its words")
	w:enterCombat(m)
	m:clickOn(con.signup)
	eq(Em.SignedUp(), false, "in combat: refused")
	eq(E.text(con.status), L["After combat"], "says After combat")
	w:leaveCombat(m)
	w:advance(1)
	m:clickOn(con.signup)
	eq(Em.SignedUp(), true, "signed up by the click")
	ok(con.deliver and H.visible(con.deliver), "the Delivering button shows")
	eq(E.text(con.deliver.label), L["Delivering: off"], "off")
	w:enterCombat(m)
	m:clickOn(con.deliver)
	eq(Em.Delivering(), false, "in combat: refused")
	w:leaveCombat(m)
	w:advance(1)
	m:clickOn(con.deliver)
	eq(Em.Delivering(), true, "on by the click")
	eq(E.text(con.deliver.label), L["Delivering: on"], "the words follow")
	eq(E.text(con.feeLabel), L["Fee per order"], "the fee label")
	m:clickOn(con.deliver)
	eq(Em.Delivering(), false, "off by the click")
	eq(chat.n, 0, "no public line")
	T.clean(w)
end)

test("eats mage: SetFee with same fee does not send an extra beacon; BeaconFee falls back when stackSize is nil", function()
	local w, m, b = two()
	local Em = m.W.Eats
	Em.SignUp()
	m:setBag(8079, 20)
	Em.SetDelivering(true)
	w:advance(1)
	local n1 = #beacons(w, MAGE, "1")
	eq(n1, 1, "one initial beacon")
	-- calling SetFee with the same fee (5000) does not send an extra beacon
	Em.SetFee(5000)
	w:advance(1)
	eq(#beacons(w, MAGE, "1"), 1, "same fee: no extra beacon")
	-- calling SetFee with a new fee (8000) sends an immediate beacon
	Em.SetFee(8000)
	w:advance(1)
	eq(#beacons(w, MAGE, "1"), 2, "new fee: immediate beacon")
	eq(Em.BeaconFee(), 8000, "BeaconFee updated to 8000")
	-- readyBits works even if Eats.TUNE.stackSize is nil
	local savedStack = Em.TUNE.stackSize
	Em.TUNE.stackSize = nil
	Em.SetFee(9000)
	w:advance(1)
	Em.TUNE.stackSize = savedStack
	eq(#w.errors, 0, "no error when TUNE.stackSize is nil")
	T.clean(w)
end)
