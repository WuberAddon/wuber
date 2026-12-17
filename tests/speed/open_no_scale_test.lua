-- Opening and closing Wuber's window runs no Scale animation: it has text in it, so a zoom would be 1 -> 1 and change
-- nothing, but in the game it cost over 4 s once every page had been drawn (Auto check, 2.6.5 and 2.7.5).
-- A frame with no text keeps its zoom; one that gets text later loses it at the next open.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function kinds(frame)
	local n = { Scale = 0, Alpha = 0, Translation = 0 }
	for _, g in pairs(frame.wuberAnims or {}) do
		for _, a in ipairs({ g:GetAnimations() }) do
			local k = a:GetObjectType()
			n[k] = (n[k] or 0) + 1
		end
	end
	return n
end

test("speed: opening and closing the window runs no zoom animation, and still fades and slides", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w, 5)
	local win = r.env.WuberFrame
	for _ = 1, 2 do
		r.W.UI.Toggle(false)
		w:advance(1)
		eq(win:IsShown(), false, "the window closed")
		r.W.UI.Toggle(true)
		w:advance(1)
		eq(win:IsShown(), true, "the window opened")
		eq(win:GetAlpha(), 1, "fully drawn")
	end
	local n = kinds(win)
	eq(n.Scale, 0, "no Scale animation on the window")
	ok(n.Alpha >= 3 and n.Translation >= 3, "the fades and slides are there")
	T.clean(w)
end)

test("speed: a frame without text keeps its zoom, and loses it once text is in it", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w, 5)
	local A, Th = r.W.Theme.Animate, r.W.Theme
	local f = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	f:SetSize(100, 100)
	f:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	A.ZoomIn(f, 0, 0)
	w:advance(6)
	eq(kinds(f).Scale, 3, "a plain frame zooms")
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	Th.allText[fs] = Th.allText[fs] or true
	A.ZoomIn(f, 0, 0)
	w:advance(1)
	eq(kinds(f).Scale, 0, "no zoom with text in it")
	eq(f:IsShown(), true, "shown")
	eq(f:GetAlpha(), 1, "fully drawn")
	T.clean(w)
end)
