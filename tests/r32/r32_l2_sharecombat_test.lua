local T = ...
-- Round 32 group L (wave 2), HUNT-97: the Share pill is wide enough for "Share after combat".
-- (2.6.0, text fit) It is sized for those words where it is built (T.Reserve) and keeps that size in a fight: the
-- secure share overlay lies on it, so it no longer widens for them and goes back.
local test, eq, ok = T.test, T.eq, T.ok
test("r32 l2: the Share pill is sized for 'Share after combat' where it is built and holds that size in a fight", function()
	local w = T.newWorld()
	local r = T.rider(w)
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(3)
	local host = W.UI.GetTab("Ride")
	local pill = W.Theme.Pill(host, "Share", "violet", 92, 30)
	pill:SetPoint("TOPRIGHT", host, "TOPRIGHT", -20, -60)
	W.Theme.Reserve(pill, { "Share", "Share after combat" })
	local wide = pill:GetWidth()
	ok(wide - 30 >= W.Theme.MeasureText("Share after combat", "sub", "medium"), "room for the words: " .. tostring(wide))
	W.UI.Share.Register(pill, function() return "a line" end, { label = "Share" })
	w:group({ "Wuber TestCharacter", "Sly Fox" })
	w:advance(1.5)
	W.UI.RefreshNow()
	eq(pill:GetWidth(), wide, "its width with Share")
	w:enterCombat(r)
	w:advance(1.2)
	eq(pill.label:GetText(), "Share after combat", "its words")
	eq(pill:GetWidth(), wide, "the same width in combat")
	w:leaveCombat(r)
	w:advance(1.5)
	eq(pill:GetWidth(), wide, "the same width after")
	T.clean(w)
end)
