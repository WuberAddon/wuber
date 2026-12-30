-- Cases taken out of tests/mutation/b10_ui_settings_panel_guards_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W, c.W.UI
end

-- guards Wuber/UI/Settings/Panel.lua:754 (if cond negated: OpenSettings closes Help when shown)
-- guards Wuber/UI/Settings/Panel.lua:775 (if cond negated: OpenSettings opens requested section)
-- guards Wuber/UI/Settings/Panel.lua:807 (if cond negated: CloseSettings closes Help when shown)
-- guards Wuber/UI/Settings/Panel.lua:819 (swap or->and: CloseSettings(true) hides panel immediately)
-- guards Wuber/UI/Settings/Panel.lua:830 (SettingsShown reflects panel visibility)
test("mutation b10 ui settings: OpenSettings and CloseSettings manage panel, section, and Help", function()
	local w, c, W, UI = setupClient()
	eq(UI.SettingsShown(), false, "Settings initially hidden")

	UI.OpenHelp()
	eq(UI.HelpShown(), true, "Help opened")

	eq(UI.OpenSettings("driving"), true, "OpenSettings(driving) succeeds")
	eq(UI.HelpShown(), false, "OpenSettings closes Help")
	eq(UI.SettingsShown(), true, "SettingsShown is true")
	local st = W.Mod("UI.Settings.Rows").st
	eq(st.sec, "driving", "opened driving section")

	UI.CloseSettings(true)
	eq(UI.SettingsShown(), false, "CloseSettings(true) hides panel")

	T.clean(w)
end)

-- guards Wuber/UI/Settings/Panel.lua:1307 (if cond negated: search trims whitespace-only query to empty)
-- guards Wuber/UI/Settings/Panel.lua:1311 (cmp ~=->==: search sets view to results when non-empty)
-- guards Wuber/UI/Settings/Panel.lua:1313 (cmp ==->~=: search returns from results to home when cleared)
-- guards Wuber/UI/Settings/Panel.lua:1326 (openSection sets view to section)
-- guards Wuber/UI/Settings/Panel.lua:1370 (swap and->or: back from section in folded mode)
-- guards Wuber/UI/Settings/Panel.lua:1372 (swap and->or: back returns to results if query non-empty)
-- guards Wuber/UI/Settings/Panel.lua:1375 (swap and->or: back from results clears search)
test("mutation b10 ui settings: search, openSection, and back navigate views in folded mode", function()
	local w, c, W, UI = setupClient()
	UI.OpenSettings()
	local Panel = W.Mod("UI.Settings.Panel")
	local st = W.Mod("UI.Settings.Rows").st
	st.wide = false

	Panel.search("   ")
	eq(st.query, "", "whitespace-only query normalizes to empty")
	eq(st.view, "home", "empty search stays on home")

	Panel.search("sound")
	eq(st.view, "results", "non-empty search switches to results")

	Panel.openSection("sound", true)
	eq(st.view, "section", "openSection switches to section")
	eq(st.sec, "sound", "section key updated")

	Panel.back()
	eq(st.view, "results", "back from section returns to results when query active")

	Panel.back()
	eq(st.view, "home", "back from results returns to home")
	eq(st.query, "", "back from results clears query")

	T.clean(w)
end)
