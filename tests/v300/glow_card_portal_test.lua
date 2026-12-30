-- The rider's GLOW UP card: its portal shines as everywhere else while the card stands there, other portals go on moving, and with calm
-- effects it stands still.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function scene(fx)
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider", { screenW = 1920, screenH = 1080 })
	local W = c.W
	W.db.fx, W.db.reduceMotion = fx, false
	W.Fire("SETTINGS", "fx")
	w:advance(30)
	local other = W.FX.Portal(c.env.UIParent, 120, { ring = true })
	other:SetPoint("LEFT")
	other:Show()
	w:advance(1)
	W.FX.OnGlow({ side = "rider", tier = 3, up = true }, "Bob")
	local M = W.Mod("FX.Moments")
	ok(M.GlowRun(), "control: it plays")
	return w, c, M.GlowCard(), other
end

test("v300 glow card: the portal has its lights and its sparks, and no other portal waits for the card", function()
	local w, c, card, other = scene("full")
	w:advance(0.7)
	ok(card:IsShown(), "control: on the screen")
	local p = card.portal
	ok(p.far:GetAlpha() <= 0.27, "the outer swirl is faint: " .. p.far:GetAlpha())
	ok(p.dust:GetAlpha() > 0.1, "the dust is there: " .. p.dust:GetAlpha())
	ok(p.sparks and #p.sparks > 0, "and the sparks")
	local was = other.dust:GetAlpha()
	other:Set({ open = 0.3 })
	w:advance(0.4)
	ok(math.abs(other.dust:GetAlpha() - was) > 0.1, "the other one follows at once")
	T.clean(w)
end)

test("v300 glow card: it slides up, stays there and is gone in its two seconds", function()
	local w, c, card = scene("full")
	w:advance(0.5)
	local _, _, _, _, y = card:GetPoint(1)
	eq(y, math.floor(c.env.UIParent:GetHeight() * 0.37))
	w:advance(1.3)
	ok(card:IsShown())
	w:advance(0.3)
	ok(not card:IsShown())
	T.clean(w)
end)

test("v300 glow card: with calm effects its portal stands still", function()
	local w, _, card = scene("light")
	w:advance(0.4)
	local was = card.portal.swirl:GetRotation()
	w:advance(1)
	ok(card:IsShown(), "control")
	eq(card.portal.swirl:GetRotation(), was)
	T.clean(w)
end)
