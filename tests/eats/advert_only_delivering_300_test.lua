-- (3.0.0, last polish) "I come to you" is posted only by a Mage who does: not while Delivering is off, not while away, not without the means
-- to serve anybody. The console then has Start delivering as its gold button, in the advert's place.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function mage(goods)
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, { spot = { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" } })
	T.settle(w)
	if goods then m:setBag(5350, 40) end
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	return w, m, m.W.Eats
end
local function refused(Eats, why, said)
	local plan, got = Eats.AdvertPlan()
	eq(plan, nil, said) eq(got, why, said)
end

test("eats advert only while delivering: off, away or without the spell nothing can be posted, and it is back when that is over", function()
	local w, m, Eats = mage(true)
	ok(Eats.AdvertPlan(), "delivering: it can go")
	Eats.SetDelivering(false)
	refused(Eats, "resting", "delivering is off")
	Eats.SetDelivering(true)
	ok(Eats.AdvertPlan(), "on again: it can go")
	local pause, can = Eats.PauseReason, Eats.CanDeliver
	Eats.PauseReason = function() return "away" end
	refused(Eats, "paused", "away")
	Eats.PauseReason = pause
	Eats.CanDeliver = function() return false end
	refused(Eats, "spell", "nothing to serve")
	Eats.CanDeliver = can
	ok(Eats.AdvertPlan(), "all well: it can go")
	T.clean(w)
end)

test("eats advert only while delivering: the console has Start delivering as its main button while it is off, and no advert", function()
	local w, m, Eats = mage(true)
	local Mod = m.W.Mod("UI.Eats.Console")
	local d = Mod.Data({})
	eq(d.start, nil) ok(d.advert and d.advert.on, "delivering: the advert is the main button")
	Eats.SetDelivering(false)
	d = Mod.Data({})
	ok(d.start, "off: Start delivering") eq(d.start.act, "deliver") eq(d.start.arg, true) eq(d.start.off, nil)
	eq(d.advert, nil, "and no advert")
	Eats.SetDelivering(true)
	local pause = Eats.PauseReason
	Eats.PauseReason = function() return "away" end
	d = Mod.Data({})
	ok(d.advert and not d.advert.on and type(d.advert.off) == "string", "away: the advert is off and says why")
	Eats.PauseReason = pause
	T.clean(w)
end)
