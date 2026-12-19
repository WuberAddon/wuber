-- Tests of UI.Settings.Pages Mod.creditsInfo. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	local W = c.W
	return w, W, W.Mod("UI.Settings.Pages")
end

test("creditsInfo: drivers and riders with singular and plural counts", function()
	local w, W, Mod = setup()
	W.PioneerNames = function()
		return { drivers = { "Anita Lift" }, riders = { "Testchar", "Bea Jones" } }
	end
	local info = Mod.creditsInfo()
	ok(type(info) == "table", "returns info table")
	ok(info.head:find("Thanks to our first riders and drivers", 1, true), "head includes thanks text")
	eq(info.head:sub(-2), "|r", "head closes color code")
	eq(info.count, "1 Pioneer Driver", "singular driver count")
	eq(info.body, "Drivers: Anita Lift\nRiders: Testchar, Bea Jones", "body lists drivers then riders")

	W.PioneerNames = function()
		return { drivers = { "Anita Lift", "Mia Runner" }, riders = { "Testchar" } }
	end
	info = Mod.creditsInfo()
	eq(info.count, "2 Pioneer Drivers", "plural driver count")
	eq(info.body, "Drivers: Anita Lift, Mia Runner\nRiders: Testchar", "body with multiple drivers and one rider")
	T.clean(w)
end)

test("creditsInfo: drivers only or riders only", function()
	local w, W, Mod = setup()
	W.PioneerNames = function()
		return { drivers = { "Anita Lift" } }
	end
	local info = Mod.creditsInfo()
	eq(info.count, "1 Pioneer Driver", "count present when drivers exist")
	eq(info.body, "Drivers: Anita Lift", "body has only drivers line")

	W.PioneerNames = function()
		return { drivers = {}, riders = { "Testchar" } }
	end
	info = Mod.creditsInfo()
	eq(info.count, nil, "count is nil when there are no drivers")
	eq(info.body, "Riders: Testchar", "body has only riders line")
	T.clean(w)
end)

test("creditsInfo: returns nil when PioneerNames is missing, non-table, or empty", function()
	local w, W, Mod = setup()
	W.PioneerNames = nil
	eq(Mod.creditsInfo(), nil, "nil when PioneerNames is missing")

	W.PioneerNames = function() return nil end
	eq(Mod.creditsInfo(), nil, "nil when PioneerNames returns nil")

	W.PioneerNames = function() return {} end
	eq(Mod.creditsInfo(), nil, "nil when PioneerNames returns empty table")

	W.PioneerNames = function() return { drivers = {}, riders = {} } end
	eq(Mod.creditsInfo(), nil, "nil when drivers and riders are both empty")
	T.clean(w)
end)
