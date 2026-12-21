-- 20261220-083745-H-Wuber-Net-Heading-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setPlayerPos(c, mapID, x, y)
	c.env.C_Map.GetBestMapForUnit = function(unit)
		if unit == "player" then return mapID end
		return nil
	end
	c.env.C_Map.GetPlayerMapPosition = function(m, unit)
		if unit == "player" and m == mapID and x and y then
			return { GetXY = function() return x, y end }
		end
		return nil
	end
end

test("pitrickle moving login pin within the same place makes it live", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, {
		prepare = function(_, c)
			c.userWaypoint = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } } -- Gadgetzan
		end,
	})
	T.settle(w)

	setPlayerPos(r, 1413, 0.5, 0.5) -- The Barrens
	r.W.TravelSaved = function() return 300 end

	r.W.Heading.Register({
		id = "guidelime",
		read = function() return { map = 1452, x = 0.615, y = 0.385, far = true } end, -- Everlook
	})
	r.W.Heading.OnChange(function() end)

	local openGadgetzan = function(place) return place == "Gadgetzan" end
	local t0 = r.W.Heading.Targets()
	local pin0
	for i = 1, #t0 do
		if t0[i].source == "pin" then pin0 = t0[i] end
	end
	ok(pin0 ~= nil, "login pin present")
	eq(pin0.since, nil, "login pin starts old (since is nil)")
	eq(r.W.Heading.Best(openGadgetzan).place, "Everlook", "old login pin does not beat guide step")

	w:advance(3)
	r.userWaypoint = { uiMapID = 1446, position = { x = 0.516, y = 0.286 } } -- moved, still Gadgetzan
	r:fire("USER_WAYPOINT_UPDATED")
	w:advance(0.05)

	local t1 = r.W.Heading.Targets()
	local pin1
	for i = 1, #t1 do
		if t1[i].source == "pin" then pin1 = t1[i] end
	end
	ok(pin1 ~= nil, "moved pin present")
	ok(pin1.since ~= nil, "moved pin in same place gains a timestamp")
	eq(r.W.Heading.Best(openGadgetzan).place, "Gadgetzan", "moved pin with open driver now beats guide step")

	T.clean(w)
end)
