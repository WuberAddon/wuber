local T = ...
-- Round 32 group L (wave 2), HUNT-97: the Share pill shows "Share after combat" in a fight.
-- (text fit) It no longer widens for those words: the secure share overlay lies on the pill, so its size is decided once
-- when it is registered (T.Reserve, UI.Share.Register) and holds through the fight.
local test, eq, ok = T.test, T.eq, T.ok
test("r32 l2: the Share pill reads 'Share after combat' in a fight and keeps its size throughout", function()
	local w = T.newWorld()
	local r = T.rider(w)
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(3)
	local pill = W.Theme.Pill(W.UI.GetTab("Ride"), "Share", "violet", 92, 30)
	W.UI.Share.Register(pill, function() return "a line" end, { label = "Share" })
	w:group({ "Wuber TestCharacter", "Sly Fox" })
	w:advance(1.5)
	W.UI.RefreshNow()
	eq(pill:GetWidth(), 92, "plain width")
	w:enterCombat(r)
	w:advance(1.2)
	eq(pill.label:GetText(), "Share after combat", "its words")
	eq(pill:GetWidth(), 92, "the same width in combat (the overlay stays on it)")
	w:leaveCombat(r)
	w:advance(1.5)
	eq(pill:GetWidth(), 92, "the same width after")
	T.clean(w)
end)
