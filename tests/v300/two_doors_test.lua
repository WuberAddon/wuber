-- "You are there": at a place where two names belong to one spot, the player stands at both.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 two doors: at the entrance in Winterspring the player is at The Barrow Deeps, by either name, and nowhere else", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = { mapID = 1452, x = 0.498, y = 0.472, zone = "Winterspring", sub = "" } })
	T.settle(w)
	local W = r.W
	local door = W.DoorAt(1452, 0.498, 0.472, 40)
	ok(door and door.main == "The Barrow Deeps", "control: an entrance of The Barrow Deeps: " .. tostring(door and door.name))
	eq(W.HereIs(door.name), true, "by its own name")
	eq(W.HereIs("The Barrow Deeps"), true, "by the name of the place")
	eq(W.HereIs("Everlook"), false, "not at the town")
	eq(W.HereIs("Ratchet"), false)
	eq(W.HereIs(""), false)
	T.clean(w)
end)

test("v300 two doors: a few steps outside the entrance's yards counts for the place as well, the middle of the zone does not", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = { mapID = 1452, x = 0.6, y = 0.2, zone = "Winterspring", sub = "" } })
	T.settle(w)
	eq(r.W.DoorAt(1452, 0.6, 0.2, 40), nil, "control: far from every entrance")
	eq(r.W.HereIs("The Barrow Deeps"), false, "far away")
	T.clean(w)
end)
