-- Cases taken out of tests/mutation/b14_booking_map_guards_test.lua when version 3 was split up: they look at the screens of the part "world" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/Rider/SeaRoute.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/SeaRoute.lua:30 (local value -> nil: Split ignores same-continent boat/zeppelin and flight legs)
-- guards Wuber/UI/Rider/SeaRoute.lua:34 (drop statement: Split sets word to zeppelin vs boat)
test("mutation b14 booking SeaRoute Split requires cross-continent sea leg and sets crossing word", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local SR = r.W.Mod("UI.Rider.SeaRoute")

	local sameCont = SR.Split({
		{ kind = "boat", cont = 0, to = 0, pts = { 0, 0, 10, 10 } },
		{ kind = "flight", cont = 0, to = 1, pts = { 10, 10, 20, 20 } },
	}, 0)
	eq(sameCont.cross, nil, "same-continent boat and flight legs do not count as crossing")
	eq(#sameCont.mine, 2, "both legs remain in mine")

	local zepp = SR.Split({
		{ kind = "flight", cont = 0, to = 0, pts = { 10, 20, 50, 40 } },
		{ kind = "zeppelin", cont = 0, to = 1, pts = { 50, 40, 100, 40 } },
		{ kind = "flight", cont = 1, to = 1, pts = { 200, 40, 250, 60 } },
	}, 0)
	eq(zepp.word, "zeppelin", "zeppelin crossing sets word='zeppelin'")
	eq(#zepp.other, 1, "post-crossing leg goes to other")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/SeaRoute.lua:66 (local value -> nil: Arrow uses cut edge ex when >= GAP away)
test("mutation b14 booking SeaRoute Arrow starts from last mine point and ends at cut edge", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local SR = r.W.Mod("UI.Rider.SeaRoute")

	local split = SR.Split({
		{ kind = "flight", cont = 0, to = 0, pts = { 10, 20, 80, 55 } },
		{ kind = "boat", cont = 0, to = 1, pts = { 30, 30, 120, 30 } },
	}, 0)
	local spec = SR.Arrow(split, 140)
	eq(spec.x1, 80, "Arrow starts at lastPoint x of mine")
	eq(spec.y1, 55, "Arrow starts at lastPoint y of mine")
	eq(spec.x2, 140, "Arrow ends at cut edge ex")
	T.clean(w)
end)

-- (3.0.0) the map looks for the free place, SeaRoute puts the words there
test("mutation b14 booking SeaRoute puts the words where the map says", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local SR = r.W.Mod("UI.Rider.SeaRoute")

	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(300, 200)
	local spec = { x1 = 40, y1 = 50, x2 = 100, y2 = 50, dir = 1, kind = "boat", label = "continues by boat",
		head = { 94, 47, 100, 50, 94, 53 } }
	local drawn = SR.Draw(parent, spec)
	eq(drawn.label:GetText(), "continues by boat", "the words")
	SR.PlaceWords(drawn, parent, 30, 92)
	local _, rel, _, ox, oy = drawn.tag:GetPoint(1)
	eq(rel, parent) eq(ox, 30, "the words' left edge") eq(oy, -92, "the words' upper edge")
	T.clean(w)
end)
