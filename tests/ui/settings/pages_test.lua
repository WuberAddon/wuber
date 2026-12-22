-- Tests of the Settings split (issue 8, and the cut for 3.0): UI.Settings.Panel keeps a size limit, and what moved
-- between UI.Settings.Pages and UI.Settings.Panel is reached by its old name too. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function lineCount(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local n = 0
	for _ in f:lines() do n = n + 1 end
	f:close()
	return n
end

-- (the cut for 3.0: the pages frame, its moves, the Options page and the credits came here from Pages.lua; the rows went
-- to the files of their sections: a new row belongs there)
test("settings panel: Panel.lua keeps to its size limit", function()
	local n = lineCount("Wuber/UI/Settings/Panel.lua")
	ok(n ~= nil, "Panel.lua is found from the repository root")
	ok(n and n < 1700, "Panel.lua has " .. tostring(n) .. " lines, its limit is 1,700")
end)

test("settings panel: the pages frame and the section moves are on UI.Settings.Panel, UI.Settings.Pages keeps their names", function()
	local W, w = T.contract("UI.Settings.Pages", "tests/ui/settings/pages_test.lua", {
		["UI.HELP_TITLE"] = "string", ["UI.HELP"] = "table", ["UI.HELP_FOOTER"] = "string",
		["Mod.pagesOf"] = "function", ["Mod.mayTravel"] = "function", ["Mod.coverTab"] = "function",
		["Mod.coverSoon"] = "function", ["Mod.panelMove"] = "function", ["Mod.sectionMove"] = "function",
		["Mod.SECTIONS"] = "table", ["Mod.sectionRanges"] = "function",
	})
	local Pages, Panel = W.Mod("UI.Settings.Pages"), W.Mod("UI.Settings.Panel")
	eq(Panel.sectionMove, Pages.sectionMove, "Panel.sectionMove is the same function")
	eq(Panel.SECTIONS, Pages.SECTIONS, "Panel.SECTIONS is the same table")
	eq(Panel.sectionRanges, Pages.sectionRanges, "Panel.sectionRanges is the same function")
	T.clean(w)
end)
