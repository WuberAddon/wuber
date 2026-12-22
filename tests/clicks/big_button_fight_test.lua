-- The big button in a fight: nothing can move, hide or lift it then, so the window has to go in front of it on another tab and behind it on Drive.
-- For each layer the world map can have (tests/lib/big_button.lua); out of a fight: big_button_test.lua.
local T = ...
local test = T.test
local B = assert(loadfile(T.dir .. "/lib/big_button.lua"))(T)
local red = dofile(T.dir .. "/lib/known_red.lua")(T)
local MAPS, setup = B.MAPS, B.setup

-- in a fight, the button's old place on another tab
local function DEAD(m)
	return { fails = m[1] .. ", in the fight, on Ride: the big button, left behind and clear, takes the click on",
		turns = "when the window goes over the button in the button's own strata (UI/Window.lua raise lifts it to FULLSCREEN_DIALOG, the button can be on TOOLTIP)" }
end
for _, m in ipairs(MAPS) do
	local f = function()
		local S = setup(m, nil, true)
		S.w:enterCombat(S.d)
		S.w:advance(1)
		S.front("in the fight")
		S.tab("Ride")
		S.gone("in the fight, on Ride")
		S.tab("Trips")
		S.gone("in the fight, on Trips")
		S.w:leaveCombat(S.d)
		S.w:advance(1.5)
		S.gone("after the fight, on Trips")
		S.tab("Drive")
		S.front("after the fight, back on Drive")
		S.done()
	end
	local name = "clicks big button: in a fight, " .. m[1] .. ": on another tab its old place clicks what is drawn there"
	if m[3] and m[3] >= 9950 then red(name, DEAD(m), f) else test(name, f) end
end

-- in a fight, to another tab and back
local function BEHIND(m)
	-- (at 9950 both end at the last level, a tie the fake game gives to the button and the game gave to the window: O.above)
	return { fails = m[1] .. ", in the fight, back on Drive: the big button " .. (m[3] == 9950 and "is strictly above the window (FULLSCREEN_DIALOG/10000 and"
		or "takes the click at 0 of 29"),
		turns = "when the window goes back down under the button as its slot returns (UI/Window.lua DRIVE_BUTTON_STALE: with the map open only the strata is put back)" }
end
for _, m in ipairs(MAPS) do
	local f = function()
		local S = setup(m, nil, true)
		S.w:enterCombat(S.d)
		S.w:advance(1)
		S.tab("Ride")
		S.tab("Drive")
		S.front("in the fight, back on Drive")
		S.w:leaveCombat(S.d)
		S.w:advance(1.5)
		S.front("after the fight")
		S.done()
	end
	local name = "clicks big button: in a fight, " .. m[1] .. ": to another tab and back, it is in front of its slot again"
	if m[2] and m[3] < 10000 then red(name, BEHIND(m), f) else test(name, f) end
end
