-- (3.0.2) The line in the game's own tooltip over a driver's character names no fare of a driver who is not offered: one under 1g.
-- FX.Nameplates TooltipLine. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LOW, FAIR = "Low Lock", "Fair Lock"

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W
end
-- a D of that driver on the channel
local function hear(w, r, name, price, o)
	o = o or {}
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(price), "Svc", o.state or "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.33", "0", "1", "1"
	f[29] = ({ ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D" })[r.W.Ruleset() or ""] or ""
	f[33] = o.hour or ""
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

test("302 hover fare: the line over a driver's character shows a fare of 1g and more, never one under it", function()
	local w, r, W = rider()
	local line = W.Plates.TooltipLine
	hear(w, r, FAIR, 10000)
	hear(w, r, LOW, 10000)
	local low, fair = W.Key(LOW), W.Key(FAIR)
	ok(tostring(line(fair)):find(W.Money(10000), 1, true), "1g is named: " .. tostring(line(fair)))
	-- a row known from others' tables follows what they say of the fare, and is offered no more when it falls under 1g
	W.drivers[low].told, W.drivers[low].price = true, 9900
	eq(W.IsHidden(low), true, "setup")
	local said = tostring(line(low))
	ok(not said:find(W.Money(9900), 1, true), "99s is not: " .. said)
	ok(said:find(W.L["Wuber driver"], 1, true) and said:find("Ratchet", 1, true), "still a Wuber driver, and where to: " .. said)
	W.drivers[low].price = 10000
	ok(tostring(line(low)):find(W.Money(10000), 1, true), "a fare put right is named at once")
	T.clean(w)
end)
