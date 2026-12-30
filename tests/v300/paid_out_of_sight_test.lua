-- 3.0.0: a rider without Wuber has landed and pays the Warlock beside them, while the captain's window does not see them there (round the
-- corner in the same town, or at the crew's other place). That ride is over in both windows: they are not offered for a second summon.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local CAP, LOCK, DAN, EVE = P.DRIVER, P.SECOND, P.RIDER2, P.RIDER3
local HOME = "Orgrimmar"

-- the captain's window does not see this player
local function outOfSight(c, name)
	local real = c.env.UnitIsVisible
	c.env.UnitIsVisible = function(unit)
		local u = c:unit(unit)
		if u and u.name == name then return false end
		return real(unit)
	end
end
local function asks(w, cap, lock, name)
	w:addBot(name, { spot = HOME, class = "ROGUE", money = 500000 })
	w:botWhisper(name, cap, "summon to ratchet pls")
	P.wait(w, 60, name .. " joins", function() return P.rowState(cap, name) == "joined" and P.rowState(lock, name) == "joined" end)
	w:advance(2)
end
local function pays(w, name, to)
	local p = w:player(name)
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
-- one ride, one fare, and nothing left to summon
local function over(c)
	eq(c.W.Drive.session.rides, 1, c.player.name .. ": rides")
	eq(c.W.Drive.session.copper, 10000, c.player.name .. ": gold")
	local r = P.row(c, DAN)
	ok(not r or r.state == "paid" or r.state == "done", c.player.name .. ": the ride is over, not " .. tostring(r and r.state))
	local n = c.W.Drive.NextSummon()
	ok(not n or n.key ~= P.key(DAN), c.player.name .. ": would summon them again")
end
local function lands(w, cap, lock)
	asks(w, cap, lock, DAN)
	P.cast(w, lock, DAN)
	P.portal(w, cap, P.CLICK1)
	P.wait(w, 40, "Dan lands", function() return w:player(DAN).zone ~= HOME end)
	w:advance(3)
end

test("v300 paid out of the captain's sight: the ride is over in both windows, and the captain summons the next rider", function()
	local w = T.newWorld()
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	local cap, lock = cs[1], cs[2]
	outOfSight(cap, DAN)
	lands(w, cap, lock)
	eq(P.rowState(cap, DAN), "waiting", "control: the captain did not see the landing")
	pays(w, DAN, lock)
	over(cap) over(lock)
	w:advance(100)
	asks(w, cap, lock, EVE)
	w:advance(45)
	over(cap) over(lock)
	P.cast(w, cap, EVE)
	T.clean(w)
end)

test("v300 paid out of the captain's sight, to a clicker with Wuber at the Warlock's place: the ride is over there, too", function()
	local w = T.newWorld()
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	local cap, lock, helper = cs[1], cs[2], cs[3]
	outOfSight(cap, DAN)
	lands(w, cap, lock)
	eq(P.rowState(cap, DAN), "waiting", "control: the captain did not see the landing")
	pays(w, DAN, helper)
	w:advance(140)
	over(cap) over(lock)
	T.clean(w)
end)

test("v300 paid at the crew's other place, where the Warlock there summoned them: the ride is over in both windows", function()
	local w = T.newWorld()
	local locks, helpers = { CAP, LOCK }, { P.CLICK1, P.CLICK2 }
	local cs, names = {}, { CAP, LOCK, P.CLICK1, P.CLICK2 }
	for i, n in ipairs(names) do
		cs[i] = w:addClient(n, { spot = i == 1 and "Ratchet" or "Undercity", class = i <= 2 and "WARLOCK" or "MAGE", shards = i <= 2 and 20 or 0,
			saved = P.crewSaved(n, locks, helpers) })
	end
	w:group(names)
	T.settle(w)
	local cap, lock = cs[1], cs[2]
	ok(cap.W.Drive.SetOpen(true) ~= false, "the crew opens")
	w:advance(5)
	eq(cap.W.Drive.MultiStation(), true, "control: two places")
	asks(w, cap, lock, DAN)
	w:botCast(LOCK, DAN) -- (by hand: the button would leave them to the captain's place)
	w:advance(2)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 40, "Dan lands", function() return w:player(DAN).zone ~= HOME end)
	w:advance(3)
	eq(P.rowState(cap, DAN), "waiting", "control: the captain did not see the landing")
	pays(w, DAN, lock)
	over(cap) over(lock)
	w:advance(140)
	over(cap) over(lock)
	T.clean(w)
end)
