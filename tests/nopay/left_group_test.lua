-- (3.0.0) A rider who comes out of the driver's group before the summon: the page says what happened, not that the driver is busy, and has
-- one button to ask the same driver again. Asked again once within half an hour they are a rider again; the second time the driver
-- decides, as before. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local FARE = 20000

local function setup()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar", prepare = function(env)
		env.C_PartyInfo.UninviteUnit = function(name) w:leave(name, "removed") end
	end })
	local r = T.rider(w, RIDER, { spot = "Ratchet", money = 500000 })
	T.settle(w)
	T.goOnline(d, { price = FARE })
	d.W.Drive.SetOpt("autoTrade", false)
	w:addBot("Hayley Clicks", { spot = "Orgrimmar" })
	w:group({ ANITA, "Hayley Clicks" })
	w:advance(2)
	r.W.UI.Toggle(true)
	ok(r.W.RequestRide("anita lift"), "asked")
	w:advance(8)
	eq((d.W.Drive.Find(RIDER) or {}).state, "joined", "control: in the group, on the list")
	return w, d, r, d.W.Drive
end
local function sees(c, words) return c:findText("^" .. words:gsub("%p", "%%%0") .. "$")[1] ~= nil end
local function page(r) return T.list(r:visibleTexts()) end
local function truthful(r, words)
	ok(sees(r, words), "what happened: " .. page(r))
	ok(sees(r, "Nothing to pay."), "nothing is owed: " .. page(r))
	ok(not r:findText("busy")[1] and not r:findText("can't take")[1], "the driver is not blamed: " .. page(r))
end

test("left the group before the summon: the page says so, and Ask again is a ride again, once", function()
	local w, d, r, DR = setup()
	w:leave(RIDER)
	w:advance(6)
	ok(not r.W.RideActive(), "the ride is over")
	truthful(r, "You left the group")
	local old = r.W.ride.id
	r:clickText("Ask again")
	w:advance(8)
	ok(r.W.ride.id ~= old, "asked again")
	eq(r.W.ride.price, FARE, "at the same fare")
	eq(r.W.ride.state, "ingroup", "back in the group")
	eq((DR.customers[KEY] or {}).state, "joined", "a rider again")
	-- and once more: the driver decides now, as before
	w:leave(RIDER)
	w:advance(6)
	truthful(r, "You left the group")
	r:clickText("Ask again")
	w:advance(8)
	eq((DR.customers[KEY] or {}).state, "lead", "listed for the driver to decide")
	eq(r.W.ride.state, "declined")
	eq(r.W.ride.reason, "hold", "and the rider reads to try later")
	eq(#DR.LeftUnpaidList(), 0)
	eq(DR.BlockEntry(KEY), nil, "nobody is blocked")
	T.clean(w)
end)

test("left the group before the summon: removed by the driver is not the rider's doing: no gold Ask again", function()
	local w, d, r = setup()
	w:leave(RIDER, "removed")
	w:advance(6)
	ok(not r.W.RideActive(), "the ride is over")
	truthful(r, "Removed from the group")
	ok(not sees(r, "Ask again"), "no second try with who threw them out")
	ok(sees(r, "Try another driver"), "the way on")
	T.clean(w)
end)

test("left the group before the summon: thrown out by the driver's own hand, asking again is for the driver to decide", function()
	local w, d, r, DR = setup()
	d.env.C_PartyInfo.UninviteUnit(RIDER)
	w:advance(8)
	r.W.ClearRide()
	ok(r.W.RequestRide("anita lift"), "asked again")
	w:advance(8)
	eq((DR.customers[KEY] or {}).state, "lead", "listed only")
	eq(r.W.ride.reason, "hold")
	T.clean(w)
end)

test("left the group before the summon: their driver's own busy still reads as busy", function()
	local w, d, r = setup()
	r.W.Mod("Net.Rides").heardDecline("anita lift", { r.W.ride.id, "busy" })
	eq(r.W.ride.reason, "busy")
	T.clean(w)
end)
