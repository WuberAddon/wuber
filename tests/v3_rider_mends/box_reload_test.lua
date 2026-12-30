-- (3.0.0) A /reload of the rider's window while the summon box is up. The game puts its box up again without a new CONFIRM_SUMMON
-- (Blizzard_Game/Vanilla/EventImplementation.lua:123): a yes or a no in it counts all the same, and a summon that was taken is never
-- called one that did not come. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

-- how often the rider's window told the driver this kind (V: only with that word)
local function said(w, kind, word)
	local n = 0
	for _, e in ipairs(w.addonLog or {}) do
		local f = T.fields(e)
		if e.from == P.RIDER and e.target and f[1] == kind and (not word or f[3] == word) then n = n + 1 end
	end
	return n
end

-- after: seconds between the new window and the answer; far: how long the way there takes
local function boxThenReload(after, far)
	local w = T.newWorld()
	w.summonFar = far
	local add = w.addClient
	w.addClient = function(self, name, o) o.version = "3.0.0" return add(self, name, o) end
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
	w:advance(2)
	eq(r.W.ride.summonUp, true, "control: the box is known")
	r = w:reload(r)
	w:advance(after)
	eq(P.state(r), "portal", "control: the ride is back")
	ok(r.player.pendingSummon, "control: the box is still up")
	return w, d, r
end

for _, after in ipairs({ 0, 1, 3, 20 }) do
	test("v3 box reload: Accept in the game's box " .. after .. " s after a /reload: the yes is noted, the fare is paid once", function()
		local w, d, r = boxThenReload(after)
		r.env.C_SummonInfo.ConfirmSummon()
		w:advance(1)
		eq(r.W.ride.tookBox, true, "taken")
		eq(said(w, "V", "nosummon"), 0)
		P.reach(w, r, "arrived", 10)
		P.pay(w, d, r, 10000)
		eq(P.state(r), "done")
		eq(r.W.ride.paid, 10000, "paid")
		eq((r.W.FareLeft()), 0, "nothing more is asked")
		eq(d.W.Drive.session.copper, 10000)
		T.clean(w)
	end)
end

-- the game says 0 seconds left as soon as the summon is taken, and the way there is long
test("v3 box reload: taken, and still in the loading screen when the ride is looked at again: nobody is told that no summon came", function()
	local w, d, r = boxThenReload(2, 9)
	local SI = r.env.C_SummonInfo
	SI.ConfirmSummon()
	SI.GetSummonConfirmTimeLeft = function() return 0 end
	w:advance(6)
	eq(said(w, "V", "nosummon"), 0)
	eq(P.state(r), "portal", "on the way")
	eq(P.rowState(d, P.RIDER) == "joined", false, "nobody summons them again")
	P.reach(w, r, "arrived", 15)
	P.pay(w, d, r, 10000)
	eq(P.state(r), "done")
	T.clean(w)
end)

test("v3 box reload: Cancel in the game's box after a /reload is a no, as before", function()
	local w, d, r = boxThenReload(3)
	r.env.C_SummonInfo.CancelSummon()
	w:advance(3)
	eq(P.state(r), "cancelled")
	eq(r.W.ride.refused, true)
	eq(said(w, "Y"), 0)
	ok(r.player.group, "who only declines stays in the group")
	eq(d.W.Drive.BlockEntry(P.key(P.RIDER)), nil)
	T.clean(w)
end)

test("v3 box reload: the box ran out while there was no window: no yes, and the driver hears that no summon came", function()
	local w, _, r = boxThenReload(0)
	r.player.pendingSummon = nil -- (gone at once, without its event)
	w:advance(8)
	eq(P.state(r), "ingroup")
	eq(said(w, "Y"), 0)
	eq(said(w, "V", "nosummon"), 1)
	T.clean(w)
end)
