-- 3.0.0, the rider's screens: landed with Wuber open on another tab, the ride's own toast, a trade with nothing to pay, a group whose
-- names are still to come, and the card beside the flight map when the driver on it changes.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

-- up to the landing; where: what the player opens before accepting the summon
local function landed(where)
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	r.W.db.tipPct = 0
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "summon box", function() return r.player.pendingSummon end)
	w:advance(1)
	local said, toast = {}, r.W.UI.Toast
	r.W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return toast(text, ...) end
	if where then where(r.W.UI) end
	w:advance(1)
	r.env.C_SummonInfo.ConfirmSummon()
	P.reach(w, r, "arrived")
	w:advance(2)
	return w, d, r, said
end
local function heard(said, words)
	for _, s in ipairs(said) do if s:find(words, 1, true) then return true end end
	return false
end

local WHERE = { Trips = function(UI) UI.SelectTab("Trips") end, Drive = function(UI) UI.SelectTab("Drive") end, Settings = function(UI) UI.Show("settings") end }
for _, name in ipairs({ "Trips", "Drive", "Settings" }) do
	test("v300 landed and the fare is due, with Wuber open on " .. name .. ": a line says so, and its click leads to the ride", function()
		local w, _, r, said = landed(WHERE[name])
		local UI = r.W.UI
		ok(heard(said, "You've arrived in"), "said: " .. table.concat(said, " | "))
		ok(UI.state.tab ~= "Ride" or UI.state.settingsOpen, "nothing moved under the mouse")
		ok(r:clickText("^You've arrived in", { pattern = true }), "the click")
		w:advance(1.5)
		eq(UI.state.tab, "Ride", "the ride's page") ok(not UI.state.settingsOpen, "not Settings")
		T.clean(w)
	end)
end
for _, name in ipairs({ "shut", "on the ride" }) do
	test("v300 landed and the fare is due, with Wuber " .. name .. ": the pay page shows, and no line beside it", function()
		local w, _, r, said = landed(name == "shut" and function(UI) UI.Toggle(false) end or nil)
		ok(not heard(said, "You've arrived in"), "said: " .. table.concat(said, " | "))
		eq(r.W.UI.IsShown(), true, "open") eq(r.W.UI.state.tab, "Ride", "on the ride")
		T.clean(w)
	end)
end

test("v300 a trade on a ride with nothing to pay: nobody is told to trade", function()
	local w, d, r, said = landed()
	local ride = r.W.ride
	ride.gifted, ride.guildRide, ride.price = true, true, 0
	eq(r.W.UI.PayTotal(ride), 0, "control: nothing to pay")
	ok(w:openTrade(d, r), "control: a trade")
	w:advance(1)
	eq(P.state(r), "paying", "control")
	ok(not heard(said, "Trade "), "said: " .. table.concat(said, " | "))
	T.clean(w)
end)
test("v300 a trade on a ride with a fare: what to pay is said as before", function()
	local w, d, r, said = landed()
	ok(w:openTrade(d, r), "control: a trade")
	w:advance(1)
	ok(heard(said, "Trade "), "said: " .. table.concat(said, " | "))
	T.clean(w)
end)

for _, late in ipairs({ true, false }) do
	test("v300 waiting for the driver's invite in a group " .. (late and "whose names are still to come: no Leave group" or "of others: Leave group as before"), function()
		local w = T.newWorld()
		local d, r = P.driver(w), P.rider(w)
		w:addBot("Eve Other", { spot = "Orgrimmar" })
		T.settle(w)
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		r.W.db.autoAccept = false
		P.request(w, r, P.DRIVER)
		w:advance(0.5)
		local real = r.env.UnitName
		if late then
			-- stub: the game has no name yet for the others in the group
			r.env.UnitName = function(u, ...) if tostring(u):find("^party%d") then return nil end return real(u, ...) end
		end
		w:group({ "Eve Other", P.RIDER })
		local D = r.W.Mod("UI.Rider.Ride").Data({}, {})
		eq(D.main and D.main.act == "leave", not late, "the big button: " .. tostring(D.main and D.main.label))
		r.env.UnitName = real
		w:advance(3)
		D = r.W.Mod("UI.Rider.Ride").Data({}, {})
		eq(D.main and D.main.act, "leave", "with the names there")
		T.clean(w)
	end)
end

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }
for _, what in ipairs({ "price", "same", "gone", "paused", "place" }) do
	test("v300 the card beside the flight map, and its driver changes: " .. what, function()
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
		w:advance(15)
		local W = r.W
		local mia = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 20000, state = "open", team = 3, service = "Mia's Rides", heard = r.env.GetTime() }
		W.drivers["mia runner"] = mia
		W.FlightCost = function() return 2300, 1 end -- stub: known flights
		W.FlightTime = function() return 540, "est" end -- stub
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		local c = W.Mod("UI.Bird").Card()
		ok(c and H.visible(c), "control: the card")
		eq(c.fare.wuberText, "2g", "control")
		if what == "price" then mia.price = 30000 elseif what == "gone" then W.drivers["mia runner"] = nil elseif what == "paused" then mia.state = "paused"
		elseif what == "place" then mia.dest = "Ratchet" end
		W.Fire("DRIVERS")
		w:advance(1)
		local stays = what == "price" or what == "same"
		eq(H.visible(c) == true, stays, "the card")
		if stays then
			eq(c.fare.wuberText, what == "price" and "3g" or "2g", "its fare")
			ok(c.wuberShown.tip:find(what == "price" and "for 3g" or "for 2g", 1, true), "and its tooltip")
		end
		T.clean(w)
	end)
end
