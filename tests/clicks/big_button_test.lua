-- The big button and the window, one in front of the other: the map open and shut, in a fight and out of it, after a tab switch.
-- The big button is a secure button on UIParent. In a fight nothing can move, hide or lift it, so the window (a plain frame) has to do the moving:
--   * the Drive tab shows: the button is in front of its slot, at every point of it;
--   * another tab shows: the button is left where it was, made clear, and the window must lie in front of it, or its old place is a dead spot.
-- In a fight: big_button_fight_test.lua. Every line is asked of the fake game's hit test (tests/lib/overlays.lua), for each layer the world map can have. Levels stop at 10000.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local B = assert(loadfile(T.dir .. "/lib/big_button.lua"))(T)
local red = dofile(T.dir .. "/lib/known_red.lua")(T)
local MAPS, setup = B.MAPS, B.setup

for _, m in ipairs(MAPS) do
	test("clicks big button: out of a fight, " .. m[1] .. ": in front of its slot, out of the way on the other tabs, in front again, and a second after each click in the window", function()
		local S = setup(m)
		S.front("at first")
		for _, tab in ipairs({ "Ride", "Trips" }) do
			S.tab(tab)
			S.gone("on " .. tab)
			S.tab("Drive")
			S.front("back from " .. tab)
		end
		for i = 1, 3 do
			S.clickWindow()
			S.w:advance(1.2)
			S.front("a second after click " .. i .. " in the window")
		end
		S.done()
	end)
end

-- the map open (a driver looks where the riders come from), the window clicked: the game raises the window over everything in its layer, the button too
for _, m in ipairs(MAPS) do
	if m[2] and m[2] ~= "FULLSCREEN_DIALOG" then -- (a map in that strata lies over this window: the click is the map's)
		red("clicks big button: out of a fight, " .. m[1] .. ": right after a click in the window the button is still in front",
			{ fails = "right after a click in the window: the big button takes the click at 0 of 21",
				turns = "when the button is a strata above the window with the map open too (Drive/Button.lua placeDocked), as Request's is" }, function()
			local S = setup(m)
			local win = S.W.UI.state.win
			local was = win:GetFrameLevel()
			S.clickWindow()
			ok(win:GetFrameLevel() > was, "the game raised the window")
			S.front("right after a click in the window")
			S.done()
		end)
	end
end

test("clicks big button: the map is open first, then the window: in front of its slot whatever the map's layer, with the window at the last level", function()
	for _, m in ipairs(MAPS) do
		if m[2] then
			local S = setup(m, true)
			S.front("the window opened over the map")
			eq(S.W.UI.state.win:GetFrameLevel(), 10000, "the window is at the last level")
			S.tab("Ride")
			S.gone("on Ride")
			S.tab("Drive")
			S.front("back on Drive")
			S.done()
		end
	end
end)

test("clicks big button: the map opens and shuts while the Drive tab is up: in front within a second each time", function()
	local S = setup(MAPS[1])
	local map = S.d.env.WorldMapFrame
	for i, m in ipairs(MAPS) do
		if m[2] then
			map:SetFrameStrata(m[2])
			map:SetFrameLevel(m[3])
			map:EnableMouse(true)
			map:Show()
			S.w:advance(1.2)
			S.front(m[1] .. " just opened")
			map:Hide()
			S.w:advance(1.2)
			S.front(m[1] .. " shut (" .. i .. ")")
		end
	end
	S.done()
end)
