local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Row = dofile(T.dir .. "/v3_drivers/row.lua")
local function mkcard(r, extra)
	local row, it, host = Row(r, extra)
	return row, it.view, host
end

test("r47 g6: the PvP shield on a driver card passes hover and clicks to the card", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	local c = mkcard(r, { danger = 2 })
	local sh = c.shield
	ok(sh and sh:IsShown(), "control: a hot-drop driver card shows the shield")
	ok(sh.wuberTip, "control: the shield carries its tooltip")
	local clicks = {}
	r.mouseOver = sh
	c:ClearAllPoints() c:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	c:SetScript("OnClick", function(_, b) clicks[#clicks + 1] = b end)
	ok(not c.over, "control: nothing under the mouse")
	local up = sh:GetScript("OnMouseUp")
	if up then up(sh, "LeftButton") end
	eq(#clicks, 1, "a click on the shield does not book or open the card menu (same as the Founder chip does)")
	local en = sh:GetScript("OnEnter")
	-- the shield's tooltip hook may run; the card must also see the hover
	if en then en(sh) end
	ok(c.over, "hovering the shield: the card loses its hover highlight")
	T.clean(w)
end)

test("r47 g6: pressing the danger shield and releasing off the card is not a click", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	local c = mkcard(r, { danger = 2 })
	local chip = c.shield
	ok(chip, "control: the shield exists")
	local clicks = {}
	c:SetScript("OnClick", function(_, b) clicks[#clicks + 1] = b end)
	-- cursor on the card: a release there is a click (control)
	r.mouseOver = chip
	ok(c:IsMouseOver(), "control: the cursor is over the card")
	chip:GetScript("OnMouseDown")(chip, "LeftButton")
	chip:GetScript("OnMouseUp")(chip, "LeftButton")
	eq(#clicks, 1, "control: press and release on the shield is one click on the card")
	-- the player drags off the card to cancel, then lets go (the game still sends OnMouseUp to the chip)
	r.mouseOver = nil
	ok(not c:IsMouseOver(), "the cursor is now off the card")
	chip:GetScript("OnMouseDown")(chip, "LeftButton")
	chip:GetScript("OnMouseUp")(chip, "LeftButton")
	eq(#clicks, 1, "the player pressed the shield, dragged off the card and let go, and the card still took it as a click (booking)")
	T.clean(w)
end)
