-- Cases taken out of tests/round13_c.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

test("r13 c: I15 - Earnings: a tapped heatmap hour stays tapped when the page folds or unfolds; its pill says g/h", function()
	local w = newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, env = d.W, d.W.Drive, d.env
	d.wide = true -- (as round8_d's console: the harness keeps old tests folded unless they opt in)
	W.db.coach = true
	W.UI.WindowWide(true)
	local l = DR.Log()
	local t = env.time()
	for k = 0, 40 do
		local at = t - k * 5 * 3600 - 600
		l.rides[#l.rides + 1] = table.concat({ at, 5000, "Rider" .. k, "Undercity", "t", 5000 }, ",")
		local hk = env.date("%Y%m%d%H", at)
		l.open[hk] = (l.open[hk] or 0) + 60
	end
	W.Fire("DRIVE_LOG")
	local D, UI = W.Driver, W.UI
	T.openDrive(d)
	D.ShowScreen("earnings")
	w:advance(1)
	eq(UI.Fold.Page(), "earnings", "the earnings page")
	local s = UI.drive.screens.earnings
	ok(UI.Fold.IsUnfolded(), "unfolded to start")
	UI.Fold.Toggle()
	w:advance(1)
	s.update()
	ok(not UI.Fold.IsUnfolded() and H.visible(s.heat), "folded: the heatmap under the numbers: "
		.. tostring(UI.Fold.IsUnfolded()) .. " " .. tostring(s.heat:IsShown()))
	local cell = s.heat.bestCell
	ok(cell, "a square with numbers")
	H.runScript(cell, "OnClick", "LeftButton")
	local said = s.heat.info:GetText()
	-- unfold: the other heatmap shows the same square tapped
	UI.Fold.Toggle()
	w:advance(1)
	s.update()
	ok(UI.Fold.IsUnfolded() and s.heatW and H.visible(s.heatW), "unfolded: the heatmap on the right")
	local p = s.heatW.picked
	ok(p and p.wday == cell.wday and p.hour == cell.hour, "the same hour tapped")
	ok(s.heatW.sel:IsShown(), "its white frame")
	eq(s.heatW.info:GetText(), said, "the same numbers")
	-- tap another there, fold: kept the other way too
	local other
	for _, b in ipairs(s.heatW.cells) do if b.wday ~= cell.wday or b.hour ~= cell.hour then other = b break end end
	H.runScript(other, "OnClick", "LeftButton")
	UI.Fold.Toggle()
	w:advance(1)
	s.update()
	local q = s.heat.picked
	ok(q and q.wday == other.wday and q.hour == other.hour, "folded again: the square tapped last")
	eq(s.heat.info:GetText(), s.heatW.info:GetText(), "the same numbers")
	-- per hour as the chart says it ("target 1g/h"), not "/hr"
	ok(said:find("/h ·", 1, true) and not said:find("/hr", 1, true), "/h, as the chart: " .. said)
	clean(w)
end)
