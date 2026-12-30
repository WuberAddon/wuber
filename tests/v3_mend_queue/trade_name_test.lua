-- The game may name the trade partner a moment after the window has opened: the driver's window asks again while the trade is open, so the
-- fare is the rider's (Wuber/Drive/Trade.lua, update). A name that is there is never changed.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)
local DAN, EVE = S.DAN, S.EVE

-- UnitName("NPC") says name (false: nothing) until it is let go
local function partner(d)
	local real, now = d.env.UnitName, nil
	d.env.UnitName = function(u, ...)
		if now ~= nil and type(u) == "string" and u:lower() == "npc" then return now or nil end
		return real(u, ...)
	end
	return function(name) now = name end
end
local function landed(o)
	local w, d, DR = S.start(o)
	S.join(w, d, DAN)
	S.bring(w, d, DAN)
	return w, d, DR, DR.Due(S.row(d, DAN))
end

test("trade: a name that comes late is read while the trade is open, and the fare counts", function()
	local w, d, DR, due = landed()
	local say = partner(d)
	say(false)
	w:openTrade(d, w:player(DAN))
	w:advance(0.5)
	eq(DR.trade and DR.trade.key, nil, "control: no name yet")
	say(nil)
	w:tradeMoney(w:player(DAN), due)
	w:advance(0.3)
	eq(DR.trade.key, S.key(DAN), "read again")
	eq(S.says(d):find("Accept", 1, true), 1, "the button takes the gold: " .. S.says(d))
	w:tradeAccept(w:player(DAN))
	w:advance(0.3)
	S.click(d)
	w:advance(3)
	eq(DR.Due(S.row(d, DAN)), 0, "paid")
	eq(DR.session.rides, 1, "a ride")
	eq(DR.session.copper, due, "its gold, once")
	w:leave(DAN)
	w:advance(15)
	eq(DR.BlockEntry(S.key(DAN)), nil, "who paid is not blocked")
	T.clean(w)
end)

test("trade: the first name stands for the whole trade", function()
	local w, d, DR, due = landed()
	local say = partner(d)
	w:openTrade(d, w:player(DAN))
	w:advance(0.5)
	eq(DR.trade.key, S.key(DAN), "control: named at once")
	say(EVE)
	w:tradeMoney(w:player(DAN), due)
	w:advance(0.3)
	eq(DR.trade.key, S.key(DAN), "still Dan's trade")
	eq(DR.trade.name, DAN)
	T.clean(w)
end)

test("trade: raid summons are free: a late name does not make a payment of a trade there", function()
	local w, d, DR = S.start({ near = { [EVE] = true } })
	local say = partner(d)
	say(false)
	w:openTrade(d, w:player(EVE))
	w:advance(0.5)
	ok(DR.trade and not DR.trade.key, "control: a trade without a name")
	local mode = DR.Mode
	DR.Mode = function() return "raid" end
	say(nil)
	w:tradeMoney(w:player(EVE), 10000)
	w:advance(0.3)
	eq(DR.trade, nil, "not read")
	DR.Mode = mode
	T.clean(w)
end)
