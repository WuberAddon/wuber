-- A note at the edge of the screen never lies on the card with a driver's new title, wherever the window stands. (3.0.0: a
-- milestone is a line in the window and has no card any more; the driver's news has one, from a click on its line.)
local T = ...
local test, ok, H = T.test, T.ok, T.H

local function box(c, f)
	local k = f:GetEffectiveScale() / c.env.UIParent:GetEffectiveScale()
	return f:GetLeft() * k, f:GetRight() * k, f:GetBottom() * k, f:GetTop() * k
end
local function over(c, a, b)
	local l1, r1, b1, t1 = box(c, a)
	local l2, r2, b2, t2 = box(c, b)
	return math.min(r1, r2) - math.max(l1, l2) > 0.5 and math.min(t1, t2) - math.max(b1, b2) > 0.5
end
local function world(size, dx)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "99.0.0", scale = 1 } } })
	local U = H.state[c.env.UIParent]
	U.w, U.h = size[1], size[2]
	c:fire("DISPLAY_SIZE_CHANGED")
	w:advance(15)
	if dx then
		c.W.UI.Toggle(true)
		w:advance(3)
		c:drag(c.W.Mod("UI.Kit").ui.top, dx, 0)
		w:advance(1)
	end
	return w, c, c.W.UI
end
local function check(c, w, name, what)
	local card = rawget(c.env, name)
	ok(card and card:IsVisible(), what .. ": the card is up")
	c.W.UI.Toast("Mia Runner is online and summons to Orgrimmar. This is a longer note that takes two lines.", "info")
	w:advance(1)
	local n = 0
	for _, t in ipairs(c.W.UI.ToastFrames()) do
		if t:IsVisible() then
			n = n + 1
			ok(not over(c, t, card), what .. ": the note lies on " .. name)
		end
	end
	ok(n > 0, what .. ": the note is up")
end

for _, size in ipairs({ { 1365, 768 }, { 1920, 1080 }, { 1024, 768 } }) do
	for _, dx in ipairs({ false, -400, -150, 0, 150, 400 }) do
		local what = ("%d wide, window %s"):format(size[1], tostring(dx))
		test("a note and the card of a new title: " .. what, function()
			local w, c, UI = world(size, dx)
			local ch = c.W.Char()
			ch.rank, ch.pioneerClaimSeen, ch.firstFareSeen = { n = 10, seen = {}, cardRung = 2 }, true, true
			ok(UI.RankCard(), "control: the card comes")
			w:advance(1)
			check(c, w, "WuberTitleCard", what)
		end)
	end
end
