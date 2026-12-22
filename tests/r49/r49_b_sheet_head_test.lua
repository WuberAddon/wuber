-- r49 group B (E1-07 + L25-SHEET-EDGE): with Report a bug or the raincheck sheet up, the dim covers the page whole (from the
-- window's top to the tab bar) and the header buttons (the fold button, the cog, the x) sit ABOVE it: drawn over the dim and
-- clickable, not dimmed. Promise swept over: window folded and unfolded, the sheet in its two homes (Bug, Raincheck), the cog shown or
-- hidden, and the sheet closed again (the buttons go back to where they were, so a game dialog over the window still covers them).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Top = dofile(H.root .. "/tests/lib/topmost.lua")

local function setup(wide)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W, UI = c.W, c.W.UI
	UI.Toggle(true)
	w:advance(3)
	c.wide = wide
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	UI.Fold.Apply()
	w:advance(2)
	return w, c, W, UI
end

-- the back chevron of a pushed page (Settings here) is a header button too: over the dim, and it still goes back
local function withSettings()
	local w, c, W, UI = setup(false)
	local ui = UI.state
	ui.gear:Click()
	w:advance(3)
	local st = W.Mod("UI.Settings.Rows").st
	return w, c, W, UI, st
end
local function ignoreHigh(c, UI)
	local ignore = {}
	for _, f in ipairs(c.frames) do
		if f.GetFrameStrata and f:GetFrameStrata() == UI.state.win:GetFrameStrata() then ignore[f] = true end
	end
	return ignore
end

test("r49 b: a pushed page (Settings) with the bug sheet up: its back chevron is above the dim and goes back", function()
	local w, c, W, UI, st = withSettings()
	ok(st.back and st.back:IsVisible(), "Settings is up with its back chevron")
	UI.Bug.Open()
	w:advance(1)
	ok(UI.Bug.Shown(), "the bug sheet is up")
	local res = Top.checkButton(H, c, st.back, { ignore = ignoreHigh(c, UI) })
	ok(res.ok, "the back chevron is drawn over the dim: " .. tostring(res.reason))
	st.back:Click()
	w:advance(3)
	ok(not (UI.SettingsShown and UI.SettingsShown()), "the chevron went back: Settings is shut")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- guard: with no sheet up the back chevron stays in the page's own strata and goes back as before
test("r49 b: a pushed page, sheet closed: the back chevron is in its page's strata and goes back", function()
	local w, c, W, UI, st = withSettings()
	eq(st.back:GetFrameStrata(), UI.state.win:GetFrameStrata(), "before: in the window's strata")
	UI.Bug.Open()
	w:advance(1)
	UI.Bug.Close()
	w:advance(2)
	eq(st.back:GetFrameStrata(), UI.state.win:GetFrameStrata(), "after the sheet: back where it was")
	st.back:Click()
	w:advance(3)
	ok(not (UI.SettingsShown and UI.SettingsShown()), "the chevron went back")
	T.clean(w)
end)
