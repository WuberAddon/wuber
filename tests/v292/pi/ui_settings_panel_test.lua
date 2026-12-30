local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle settings rebuild after unknown key refreshes badges and hidden row", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	local W = c.W
	local st = W.Mod("UI.Settings.Rows").st

	local realKey = W.myKey
	ok(realKey and realKey ~= "?", "player key is known after login")

	-- Simulate Settings being built and updated while the player key was still "?"
	local origUnitName = W.UnitName
	W.myKey = "?"
	W.UnitName = function() return nil end
	if st.panel then st.builtKey = "?" end
	W.UI.OpenSettings("driving")
	W.UnitName = origUnitName
	local oldPanel = st.panel
	eq(st.builtKey, "?", "initial build recorded unknown key")

	-- Player key becomes known; reopening Settings rebuilds the panel
	W.myKey = realKey
	W.UI.OpenSettings("driving")
	ok(st.panel ~= oldPanel, "panel was rebuilt once player key became known")

	-- Rebuilt controls must be synced, not skipped due to stale caches
	eq(st.badges[1].chosen, true, "default badge tile is marked chosen on the rebuilt panel")
	eq(st.badges[1].ring:IsShown(), true, "chosen badge ring is shown on the rebuilt panel")
	eq(st.badgeName:GetText(), st.badges[1].badgeName, "badge name text is populated on the rebuilt panel")

	-- (3.0.0: a page of the rebuilt panel is made when it opens; the hidden drivers' row is on the Riding page)
	W.UI.OpenSettings("riding")
	w:advance(1)
	local function there() return T.list(c:visibleTexts()):find("Blocked drivers", 1, true) ~= nil end
	ok(st.riding:IsVisible(), "control: the Riding page of the rebuilt panel is in view")
	ok(not there() and not (st.hiddenRowFrame and st.hiddenRowFrame:IsShown()), "hidden drivers row stays hidden when 0 drivers are hidden")
	W.HideDriver("Mia")
	W.UI.OpenSettings("riding")
	w:advance(1)
	ok(there() and st.hiddenRowFrame:IsShown(), "control: with one driver hidden the rebuilt panel has the row")

	T.clean(w)
end)
