local T = ...
-- Round 34 group O, HUNT-83: the shift card reopened after a fight must not show Post to party dimmed.
local test, eq, ok = T.test, T.eq, T.ok
test("r34 o: the shift card's share pill is worded and lit again when the card is painted after a fight", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	local D = W.Driver
	W.UI.Toggle(true)
	w:advance(3)
	local pill = W.Theme.Pill(W.UI.GetTab("Ride") or UIParent, "Post to party", "violet", 92, 30)
	local line = "a line"
	W.UI.Share.Register(pill, function() return line end, { label = "Post to party" })
	w:group({ T.ANITA, "Sly Fox" })
	w:advance(1.5)
	W.UI.RefreshNow()
	w:enterCombat(d)
	w:advance(1.2)
	eq(pill.label:GetText(), "Share after combat", "worded for the fight")
	-- the fight ends while the card is closed: no refresh has run yet
	w:leaveCombat(d)
	eq(W.UI.Share.State(pill), "ok", "state is ok")
	D.lastShift = { at = 1, rides = 2, copper = 10000, tips = 0, open = 3600, crewRides = 1, crewCopper = 5000,
		cut = { rows = { { key = "fay", name = "Fay", casts = 1, clicks = 0, share = 500 } }, rule = "clicks", pct = 10 } }
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	D.ShowSheet("shift")
	eq(W.UI.drive.screens.shift.post.label:GetText(), "Post to party", "the card's own pill is worded too")
	ok(W.UI.drive.screens.shift.post:GetAlpha() > 0.95, "and lit")
	-- (D.PaintSplit: the open card again)
	D.PaintSplit(W.UI.drive.screens.shift)
	eq(pill.label:GetText(), "Post to party", "plain words back")
	T.clean(w)
end)
