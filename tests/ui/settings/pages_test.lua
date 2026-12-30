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
	ok(n and n <= 1500, "Panel.lua has " .. tostring(n) .. " lines, its limit is 1,500")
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

-- (the cut for 3.0) The rows of This window went to ThemePicker.lua, a file of 2.9.0. A player who updates from an older Wuber
-- and types /reload gets the changed old files and not that one until he restarts the game. That costs him this one page; it
-- must not put red error lines in his chat, and every other page and the old names must work.
test("settings panel: a file list without ThemePicker.lua (a /reload after an update from before 2.9.0) costs one page, no error", function()
	local GONE = "UI/Settings/ThemePicker.lua"
	local w = T.newWorld()
	local left = false
	local d = T.driver(w, T.BOB, { prepare = function(_, c)
		c.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == GONE then left = true return "" end
			return text
		end
	end })
	local W = d.W
	T.settle(w)
	ok(left and not W.modules["UI.Settings.ThemePicker"], "control: the file is left out")
	eq(table.concat(W.CheckModules(), "; "), "", "no module asks the registry for the missing one")
	ok(not d:said("error"), "no error line in chat after the login")
	W.UI.Toggle(true)
	w:advance(3)
	local st
	for _, adv in ipairs({ true, false }) do
		W.SetAdvanced(adv)
		for _, key in ipairs({ "riding", "driving", "map", "sound", "window" }) do
			ok(W.UI.OpenSettings(key), key .. " opens")
			w:advance(1)
			st = W.UI.settings
			W.UI.UpdateSettings()
			ok((st.contentH or 0) > 0, key .. ": the pages are laid out")
		end
	end
	for _, name in ipairs({ "autoInvite", "mapPins", "sound", "check" }) do
		ok(st.controls[name] or st.controls["drive." .. name], "the row " .. name .. " is there")
	end
	ok(st.winChk and st.winFoot, "This window still has the check and the footer")
	W.Fire("SETTINGS", "scale")
	W.Fire("SETTINGS", "ruleset")
	W.Mod("UI.Settings.Pages").SetRealmTypePickerOpen(true)
	W.UI.OpenHelp()
	w:advance(1)
	W.UI.CloseSettings(true)
	w:advance(1)
	eq(W.lastError, nil, "no error on the way")
	eq(#w.errors, 0, "no Lua error: " .. table.concat(w.errors, "\n"))
	T.clean(w)
end)
