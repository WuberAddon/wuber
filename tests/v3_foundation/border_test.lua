-- tests/v3_foundation/border_test.lua: the thin line round a card (Theme/Tokens.lua, Shape:Fit). The game puts every edge of a texture on a
-- whole pixel by itself, so a line meets its corners on every card, wherever it stands, only when both have the very same edges: then
-- there is no way of rounding that parts them. tools/test_gallery.py ("Borders") measures the same cards in the pixels of a picture.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local KINDS = { "plain", "picked", "field", "typing", "raised", "alert", "warn", "gold", "founder", "sheet", "float" }

local function edges(t)
	local r = H.rect(t)
	return { l = r.l, r = r.l + r.w, t = r.b + r.h, b = r.b }
end
-- the part of its sheet a texture shows, in pixels: from, to (backwards when it is mirrored)
local function window(t)
	local c, n = { t:GetTexCoord() }, 1024
	return c[1] * n, c[2] * n, c[3] * n, c[4] * n -- left, right, top, bottom
end

test("v3 border: a line's straight sides have the edges of its corners, at every scale and on broken pixels, and show the same line", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Th, env = c.W.Theme, c.env
	eq(Th.HasArt(), true, "control: drawn with the new pictures")
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetPoint("CENTER") host:SetSize(10, 10)
	local seen = 0
	for _, look in ipairs({ "mix", "slab" }) do
		Th.SetLook(look)
		for _, scale in ipairs({ 0.64, 0.8, 1, 1.15, 1.3 }) do
			host:SetScale(scale)
			local px = Th.PixelScale(host)
			for i, kind in ipairs(KINDS) do
				local card = Th.Card(host, (120 + 0.3 * i) / px, (70 + 0.7 * i) / px, { kind = kind })
				card:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", (10.5 + i * 0.25) / px, -(20.5 + i * 0.37) / px)
				local p, name = card.border.parts, look .. " " .. kind .. " at " .. scale .. ": "
				local TL, TR, BL, BR, top, bottom, left, right = edges(p.TL), edges(p.TR), edges(p.BL), edges(p.BR), edges(p.T), edges(p.B), edges(p.L), edges(p.R)
				-- the very same numbers, not nearly the same ones
				ok(top.t == TL.t and top.b == TL.b and top.l == TL.r and top.r == TR.l, name .. "the top")
				ok(bottom.t == BL.t and bottom.b == BL.b and bottom.l == BL.r and bottom.r == BR.l, name .. "the foot")
				ok(left.l == TL.l and left.r == TL.r and left.t == TL.b and left.b == BL.t, name .. "the left side")
				ok(right.l == TR.l and right.r == TR.r and right.t == TR.b and right.b == BR.t, name .. "the right side")
				-- a corner is whole pixels, shown one for one; the sides show the row next to the bend
				local l, r, t, b = window(p.TL)
				ok(math.abs((TL.r - TL.l) * px / scale - (r - l)) < 1e-6 and math.abs((r - l) - math.floor(r - l + 0.5)) < 1e-6, name .. "the corner pixel for pixel")
				local l2, r2, t2, b2 = window(p.T)
				ok(t2 == t and b2 == b and l2 > r and r2 < r + 1, name .. "the top shows the line where the bend ends")
				l2, r2, t2, b2 = window(p.R)
				ok(l2 == r and r2 == l and t2 > b and b2 < b + 1, name .. "the right side, mirrored")
				for k, tex in pairs(p) do eq(tex:GetTexture(), p.TL:GetTexture(), name .. k .. " is of the same picture") end
				-- the fill under it lies on the same edges
				local fill = edges(card.bg.parts.TL)
				ok(fill.l == TL.l and fill.t == TL.t and fill.r == TL.r, name .. "the fill's corner lies under the line's")
				if card.bg.parts.L then eq(fill.b, TL.b, name .. "and ends with it")
				else -- (a low card: the upper corner goes on for the last pixel, down to the lower one)
					ok(math.abs(fill.b - edges(card.bg.parts.BL).t) < 1e-6 and (TL.b - fill.b) * px / scale < 2, name .. "and meets the lower one")
				end
				seen = seen + 1
				card:Hide()
			end
		end
	end
	eq(seen, 2 * 5 * #KINDS, "control: every look, scale and kind")
	T.clean(w)
end)
