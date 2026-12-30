-- Design round 2, group E: the tip card (UI.Tips), one of the floating things that took the sheets' look: no outline, no violet fill, flat
-- in the sheet colour, one primary button. (The offer in the air, the other one tested here, went in 3.0.0.)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function rectsCross(a, b)
	return not (a.l + a.w <= b.l or b.l + b.w <= a.l or a.b + a.h <= b.b or b.b + b.h <= a.b)
end

local function primaries(list)
	local n = 0
	for _, b in ipairs(list) do if b.style == "primary" then n = n + 1 end end
	return n
end

-- the tip
local FAKE = {
	{ id = "fly_or_summon", text = "Fly or summon? Wuber shows what flying costs and how long, before you book.", driver = false, screen = "home" },
	{ id = "world_view", text = "Tap World to see every driver on the whole map.", driver = false, screen = "world" },
}

-- (3.0.0) with the glass a sheet in the window and a card beside it have the look table's own colours
local function sheetColour(W, beside) return W.Theme.GlassWindow() and W.Theme.Look(beside and "float.fill" or "sheet.fill") or "panel" end

test("d2 e: the tip is a card beside the phone: grey sentence-case caption, one main button and a second one", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	w:advance(2)
	local W = c.W
	local m = W.Mod("UI.TipTexts")
	m.list = FAKE
	m.Show = function() return true end
	local Fold = W.UI and W.UI.Fold
	if Fold then Fold.Fits = function() return true end end
	W.UI.Toggle(true)
	w:advance(5)
	local Mod = W.Mod("UI.Tips")
	ok(Mod.ShowNow(), "asked for (3.0.0: none comes by itself)")
	w:advance(1)
	local card = Mod.Card()
	ok(card and H.visible(card), "the tip shows")
	eq(card:GetParent(), c.env.UIParent, "(3.0.0) a card of its own")
	eq(card.step:GetText(), "Tip 1 of 2", "the caption in sentence case")
	eq(card.text:GetText() .. " " .. card.line:GetText(), FAKE[1].text, "the tip's words unchanged, the question large")
	eq(card.show.style, "primary", "Show me is the main button")
	eq(card.next.style, "dark", "Next tip is the second button")
	eq(primaries({ card.show, card.next }), 1, "one primary button")
	eq(card.show.label:GetText(), "Show me")
	eq(card.next.label:GetText(), "Next tip")
	ok(not rectsCross(H.rect(card), H.rect(c.env.WuberFrame)), "the card stands clear of the phone")
	card.next:Click()
	eq(card.step:GetText(), "Tip 2 of 2", "Next tip: the next caption")
	T.clean(w)
end)
