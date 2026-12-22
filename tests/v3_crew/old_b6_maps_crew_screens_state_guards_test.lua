-- Cases taken out of tests/mutation/b6_maps_crew_screens_state_guards_test.lua when version 3 was split up: they look at the screens of the part "crew" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	return w, c
end

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Crew.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Crew.lua:156 (drop statement: Crew station row omits ready text)
test("mutation b6 maps: Crew screen builds cleanly and updates station rows", function()
	local w, c = setupClient()
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.UI.SelectTab("Drive")
	local origStations = c.W.Drive.Stations
	c.W.Drive.Stations = function()
		return {
			{ place = "Orgrimmar", summoners = { "ana smith" }, helpers = { "bea jones" }, ready = true, enabled = true },
			{ place = "Undercity", summoners = { "dan miller" }, helpers = {}, ready = false, enabled = true },
		}
	end
	local scr = c.W.Driver.screens.crew
	ok(type(scr) == "function", "crew screen builder registered")
	local parent = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local built = scr(parent)
	ok(built ~= nil and built.frame ~= nil, "crew screen built")
	if built.update then built.update() end
	local function findReady(f)
		if f.who and f.who.GetText and tostring(f.who:GetText()):find("ready", 1, true) then return true end
		for _, ch in ipairs({ f:GetChildren() }) do
			if findReady(ch) then return true end
		end
		return false
	end
	ok(findReady(built.frame), "station row displays ready status text")
	c.W.Drive.Stations = origStations
	T.clean(w)
end)
