local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- (3.0.0: the set-up's first step with its three choices is gone; the picked message in the wide window's list is such a card)
test("r47 d7: AUD-200 a picked choice loses its highlighted background when the mouse leaves it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.openDrive(d)
	d.wide, d.W.db.fold = true, nil -- (the wide window: list and editor side by side)
	d.W.UI.Fold.Apply() w:advance(1)
	d.W.Driver.ShowScreen("messages") w:advance(1)
	local b = d.W.Driver.ui.subs.messages.rows[2]
	d:clickOn(b) w:advance(0.5)
	ok(b.picked, "control: it is picked")
	eq(b.wuberSurface.kind, "picked", "control: with the violet card after the click")
	b:GetScript("OnEnter")(b) -- the mouse is on it
	b:GetScript("OnLeave")(b) -- and moves away
	eq(b.wuberSurface.kind, "picked", "the picked choice should keep its highlighted background after the mouse leaves; it went back to the plain card colour")
	ok(b.wuberSurface.fill.parts.TL:IsShown(), "and it shows")
	T.clean(w)
end)
