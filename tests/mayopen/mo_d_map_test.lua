-- May-I-open, group d: nothing that opens by itself covers the world map the player is reading (P8, P9).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


test("mayopen d: P8 nothing self-opening covers the player's world map", function()
	local w, c = L.settled()
	local UI = c.W.UI
	L.playerMap(w, c, true)
	for _, what in ipairs({ "news", "tip", "coach", "milestone", "rank" }) do
		local okNow, why = UI.MayOpen(what)
		eq(okNow, false, what .. " waits for the map")
		eq(why, "map", what .. ": the reason is the map")
	end
	c.W.Fire("MILESTONE", "first", { "first" })
	L.rankDue(c, 2)
	c.W.Fire("DRIVE_NEWS")
	w:advance(3)
	ok(not L.pop(c), "no milestone card over the map")
	ok(not L.up(UI.state.rankCard), "no title card over the map")
	L.playerMap(w, c, false)
	w:advance(5)
	ok(not L.pop(c) and not L.up(UI.state.rankCard), "(3.0.0) the milestone and the title wait for the window")
	UI.Toggle(true)
	w:advance(3)
	ok(L.pop(c), "the open window says the milestone")
	T.clean(w)
end)

-- guard: holds the exemption (Skip the bird lives on the flight map), passes before the change
test("mayopen d: P9 Skip the bird is not held by the map", function()
	local w, c = L.settled()
	L.playerMap(w, c, true)
	eq(c.W.UI.MayOpen("bird"), true, "bird is not held by the world map")
	T.clean(w)
end)
