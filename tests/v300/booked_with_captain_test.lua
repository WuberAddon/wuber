-- 3.0.0: a rider booked a ride with the crew's captain in Wuber. What they whisper to the crew's other Warlock changes nothing about the
-- place: that window still offers their summon.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local CAP, LOCK = P.DRIVER, P.SECOND

test("v300 booked with the captain: another place whispered to the second Warlock keeps the summon on offer", function()
	local w = T.newWorld()
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	local cap, lock = cs[1], cs[2]
	local r = P.rider(w, P.RIDER)
	P.knows(w, r, CAP)
	P.request(w, r, CAP)
	P.reach(w, r, "ingroup")
	w:advance(4)
	local c = P.row(lock, P.RIDER)
	ok(c and c.rideId and not c.wuberRide, "control: the second window knows of the booking")
	w:botWhisper(P.RIDER, lock, "summon to Undercity pls") -- (typed by hand)
	w:advance(3)
	eq(lock.W.Drive.WantsElsewhere(c), nil, "no other place")
	local plan = lock.W.Drive.Plan()
	ok(plan.summon == c, "the button offers the summon: " .. tostring(plan.title))
	T.clean(w)
end)
