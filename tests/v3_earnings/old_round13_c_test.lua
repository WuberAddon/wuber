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
	local cell = s.heat.byId[s.heat.data.best or -1]
	ok(cell, "a square with numbers")
	H.runScript(cell, "OnClick", "LeftButton")
	w:advance(1)
	local said = s.heat.info:GetText()
	-- unfold: the map (3.0.0: one, it moves) keeps the square tapped
	UI.Fold.Toggle()
	w:advance(1)
	s.update()
	ok(UI.Fold.IsUnfolded() and H.visible(s.heat) and s.heat.wuberIn == s.side, "unfolded: the heatmap on the right")
	local p = s.heat.picked
	ok(p and p.wday == cell.wday and p.hour == cell.hour, "the same hour tapped")
	ok(s.heat.sel:IsShown(), "its white frame")
	eq(s.heat.info:GetText(), said, "the same numbers")
	-- tap another there, fold: kept the other way too
	local other
	for _, b in ipairs(s.heat.cells) do if b.wday ~= cell.wday or b.hour ~= cell.hour then other = b break end end
	H.runScript(other, "OnClick", "LeftButton")
	w:advance(1)
	local saidThere = s.heat.info:GetText()
	ok(saidThere ~= said, "another square, other numbers")
	UI.Fold.Toggle()
	w:advance(1)
	s.update()
	local q = s.heat.picked
	ok(q and q.wday == other.wday and q.hour == other.hour, "folded again: the square tapped last")
	ok(s.heat.wuberIn == s.column, "under the numbers again")
	eq(s.heat.info:GetText(), saidThere, "the same numbers")
	-- per hour as the chart says it ("target 1g/h"), not "/hr"
	ok(said:find("/h ·", 1, true) and not said:find("/hr", 1, true), "/h, as the chart: " .. said)
	clean(w)
end)
