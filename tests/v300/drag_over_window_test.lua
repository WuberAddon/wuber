-- 3.0.0: the floating big button stays in the player's hand while they drag it, also over the Wuber window; let go, it is placed again.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S

test("v300 drag: nothing places the big button while it is dragged, also when the window opens under it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	T.goOnline(d, { price = 20000 })
	local W, B, b = d.W, d.W.Drive.Button, d.env.WuberDriveButton
	if W.UI.IsShown() then W.UI.Toggle(false) end
	w:advance(2)
	ok(b:IsShown() and not B.Docked(), "control: the button floats")
	local placed = 0
	local real = b.SetPoint
	b.SetPoint = function(...) placed = placed + 1 return real(...) end
	eq(B.StartDrag(), true, "control: the drag starts")
	W.UI.Toggle(true)
	w:advance(3)
	B.Refresh()
	eq(placed, 0, "placed during the drag")
	eq(S[b].moving, true, "it still follows the mouse")
	eq(B.StopDrag(), true)
	w:advance(3)
	B.Refresh()
	ok(placed > 0, "let go: it is placed again")
	W.Drive.Button.SetShown(true)
	T.clean(w)
end)

test("v300 drag: a button switched off during the drag is gone once it is let go", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	T.goOnline(d, { price = 20000 })
	local W, B, b = d.W, d.W.Drive.Button, d.env.WuberDriveButton
	if W.UI.IsShown() then W.UI.Toggle(false) end
	w:advance(2)
	eq(B.StartDrag(), true, "control: the drag starts")
	B.SetShown(false)
	B.StopDrag()
	w:advance(3)
	ok(not b:IsVisible(), "not on the screen")
	T.clean(w)
end)
