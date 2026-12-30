-- 3.0.0: a summon on the rider's screen has run for a while when the driver does a /reload. The time goes on from there: it does not
-- begin again, and it does not end before the window has had a look at who has landed.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function waiting()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the box", function() return r.player.pendingSummon and P.rowState(d, P.RIDER) == "waiting" end)
	return w, d, r
end
-- seconds until the row waits no more
local function over(w, d, limit)
	for i = 1, limit do
		if P.rowState(d, P.RIDER) ~= "waiting" then return i - 1 end
		w:advance(1)
	end
end

for _, at in ipairs({ 0, 40, 100 }) do
	test("v300 the summon runs out, a /reload after " .. at .. " s: the driver waits no longer than without one", function()
		local w, d = waiting()
		w:advance(at)
		if at > 0 then d = w:reload(d) end
		local n = over(w, d, 300)
		ok(n and at + n >= 118 and at + n <= 142, "waited " .. tostring(n and at + n) .. " s")
		eq(P.rowState(d, P.RIDER), "joined", "to be summoned again")
		T.clean(w)
	end)
end

test("v300 the driver is away for minutes with a summon out: back, there is a moment to see who has landed", function()
	local w, d = waiting()
	d.W.Drive.Snapshot()
	local q = d.W.Drive.char().queue
	eq(q.list[1].state, "waiting", "control: saved")
	q.at = q.at - 400
	d.W.Drive.customers[P.key(P.RIDER)] = nil
	d.W.Drive.RestoreQueue()
	eq(P.rowState(d, P.RIDER), "waiting", "control: back")
	local n = over(w, d, 60)
	ok(n and n >= 5 and n <= 20, "over after " .. tostring(n) .. " s")
	T.clean(w)
end)

test("v300 a list saved by the Wuber from before has no such time: it waits as it did", function()
	local w, d = waiting()
	w:advance(50)
	d.W.Drive.Snapshot()
	d.W.Drive.char().queue.list[1].waitAge = nil
	d.W.Drive.customers[P.key(P.RIDER)] = nil
	d.W.Drive.RestoreQueue()
	w:advance(20)
	eq(P.rowState(d, P.RIDER), "waiting", "still waiting")
	T.clean(w)
end)
