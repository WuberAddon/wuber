-- What gets another strength while its page fades in: the game does not take it then (tests/ui/alpha_test.lua), so it is painted once more
-- when the fade is over (T.AfterFade). Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- a page that fades in for that many seconds
local function page(c, seconds)
	local env = c.env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetSize(400, 400)
	f:SetPoint("CENTER")
	local group = f:CreateAnimationGroup()
	local a = group:CreateAnimation("Alpha")
	a:SetFromAlpha(0)
	a:SetToAlpha(1)
	a:SetDuration(seconds)
	return f, group
end
local function drawn(parts)
	local _, piece = next(parts)
	return math.floor(select(4, piece:GetVertexColor()) * 100 + 0.5) / 100
end

test("v3 fade: a button and a card that change under a fade have their own strength when it is over", function()
	local w = T.newWorld()
	local c = T.rider(w)
	w:advance(2)
	local Th = c.W.Theme
	Th.GlassWindow(true)
	local f, group = page(c, 1)
	local pill = Th.Pill(f, "Order", "primary", 160, 36)
	pill:SetPoint("TOP", f, "TOP", 0, -20)
	local edge = Th.Edge(f, { 1, 1, 1, 0.5 }, 14)
	w:advance(0.5)
	eq(drawn(pill.fill.parts), 1, "a main button is solid")
	group:Play()
	w:advance(0.2)
	ok(H.underAlphaAnim(f), "the page fades")
	pill:SetStyle("dark")
	edge:SetColor({ 1, 1, 1, 0.2 })
	eq(drawn(pill.fill.parts), 1, "the game does not take it yet")
	w:advance(2)
	local want = select(4, Th.RGB(pill.fill.colour, pill.fill.alpha))
	ok(want < 0.99, "the second button lets the glass through")
	eq(drawn(pill.fill.parts), math.floor(want * 100 + 0.5) / 100, "the button's own strength")
	eq(drawn(edge.parts), 0.2, "the line's own strength")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("v3 fade: T.AfterFade runs once, in the next frame without a fade, and in the end whatever still plays", function()
	local w = T.newWorld()
	local c = T.rider(w)
	w:advance(2)
	local Th = c.W.Theme
	local still, slow = {}, {}
	local f, group = page(c, 60)
	local n = 0
	Th.AfterFade(f, still, function(key) ok(key == still, "it gets its key") n = n + 1 end)
	Th.AfterFade(f, still, function() n = n + 1 end)
	eq(n, 0, "not at once")
	w:advance(0.2)
	eq(n, 1, "once for one key")
	group:Play()
	n = 0
	Th.AfterFade(f, slow, function() n = n + 1 end)
	w:advance(2)
	eq(n, 0, "it waits")
	w:advance(3)
	eq(n, 1, "four seconds at most")
	T.clean(w)
end)

test("v3 fade: a flat card made on a glass page has the glass's thin line from its first moment", function()
	local w = T.newWorld()
	local c = T.rider(w)
	w:advance(2)
	local Th = c.W.Theme
	Th.GlassWindow(true)
	local f, group = page(c, 5)
	group:Play()
	local card = c.env.CreateFrame("Frame", nil, f)
	card:SetSize(300, 80)
	card:SetPoint("TOP", f, "TOP")
	card.bg = Th.Rounded(card, "card", 14)
	Th.FlatCard(card)
	w:advance(0.2)
	ok(card.edge, "it has its line")
	for name, t in pairs(card.edge.parts) do
		local _, _, _, a = t:GetVertexColor()
		local _, _, _, asked = H.vertexAsked(t)
		ok(math.abs(a - asked) < 1e-6, name .. ": drawn at the strength asked for")
	end
	T.clean(w)
end)

test("v3 fade: a card that goes from one colour to another has it the same all across, also when it got its size last", function()
	local w = T.newWorld()
	local c = T.rider(w)
	w:advance(2)
	local Th = c.W.Theme
	Th.GlassWindow(true)
	local f = page(c, 1)
	local card = Th.Card(f, nil, nil, { kind = "sheet" }) -- (no size yet)
	card:SetAllPoints(f)
	card.surface.fill:Fade({ 0, 0, 0, 1 }, { 1, 1, 1, 1 })
	local p = card.surface.fill.parts
	-- how red a piece is at a height, from the two ends of its gradient
	local function red(t, y)
		local g = H.state[t].gradient
		local low, high = g[2], g[3]
		local a, b = t:GetBottom(), t:GetTop()
		return low.r + (high.r - low.r) * (y - a) / (b - a)
	end
	ok(p.L and p.M, "it has a middle and a left side")
	for _, k in ipairs({ "TL", "L", "BL" }) do
		local y = (p[k]:GetBottom() + p[k]:GetTop()) / 2
		ok(math.abs(red(p[k], y) - red(p.M, y)) < 0.01, k .. (": %.3f, beside the middle's %.3f"):format(red(p[k], y), red(p.M, y)))
	end
	T.clean(w)
end)
