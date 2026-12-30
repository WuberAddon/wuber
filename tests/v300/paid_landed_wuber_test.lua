-- 3.0.0: a rider with Wuber has landed and pays. Their ride is over at once in every window of the crew, also in a captain's window that
-- does not see them there: one ride, one fare, and they are not offered for a second summon. (Without Wuber: paid_out_of_sight_test.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local CAP, LOCK, EVE = P.DRIVER, P.SECOND, P.RIDER

-- the captain's window does not see this player
local function outOfSight(c, name)
	local real = c.env.UnitIsVisible
	c.env.UnitIsVisible = function(unit)
		local u = c:unit(unit)
		if u and u.name == name then return false end
		return real(unit)
	end
end
local function pays(w, r, to)
	local p = r.player
	if not to.player.trade then
		if p.trade then w:tradeCancel(p) w:advance(0.5) end -- (the Warlock's window opens one by itself)
		ok(w:openTrade(p, to), "the trade opens")
	end
	w:advance(1)
	w:typeTradeMoney(p, 1, 0, 0)
	w:advance(0.5)
	w:tradeAccept(p)
	w:advance(0.5)
	if to.player.trade then w:tradeAccept(to) end
	w:advance(3)
end
local function over(c)
	eq(c.W.Drive.session.rides, 1, c.player.name .. ": rides")
	eq(c.W.Drive.session.copper, 10000, c.player.name .. ": gold")
	local r = P.row(c, EVE)
	ok(not r or r.state == "paid" or r.state == "done", c.player.name .. ": the ride is over, not " .. tostring(r and r.state))
	local n = c.W.Drive.NextSummon()
	ok(not n or n.key ~= P.key(EVE), c.player.name .. ": would summon them again")
end
local function crew()
	local w = T.newWorld()
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	local cap, lock = cs[1], cs[2]
	outOfSight(cap, EVE)
	local r = P.rider(w, EVE)
	T.settle(w)
	P.knows(w, r, CAP)
	r.W.db.tipPct = 0
	P.request(w, r, CAP)
	P.reach(w, r, "ingroup")
	P.wait(w, 20, "the Warlock's row", function() return P.rowState(lock, EVE) == "joined" end)
	P.cast(w, lock, EVE)
	P.portal(w, cap, P.CLICK1)
	P.takeSummon(w, r)
	return w, cap, lock, r
end

for _, stay in ipairs({ true, false }) do
	test("v300 paid by a rider with Wuber who landed out of the captain's sight: the ride is over in both windows, " .. (stay and "they stay" or "they leave"), function()
		local w, cap, lock, r = crew()
		pays(w, r, lock)
		if not stay then w:leave(EVE) w:advance(3) end
		over(cap) over(lock)
		w:advance(140)
		over(cap) over(lock)
		T.clean(w)
	end)
end
