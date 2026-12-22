-- Round 24 B1: the Skip-the-bird card's layout. The Book pill stays inside the card at any word width or
-- UI scale (no "Don't show again" link shares its row any more), the card stays on screen, and keeps clear
-- of MinimapCluster (other side of the map first, then below it).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function setup(screenW, scale, screenH)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = screenW or 1365, screenH = screenH or 768 })
	w:advance(15)
	local W = r.W
	local Mod = W.Mod("UI.Bird")
	if scale then r.env.UIParent:SetScale(scale) end
	w:openTaxiMap(r, { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 } })
	local t0 = r.env.GetTime()
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3, service = "Mia", heard = t0 }
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	return w, r, W, Mod
end

local function overlaps(a, b)
	return not (a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5)
end

test("r24 B1: the Book pill sits alone on its row and inside the card, whatever its word's width", function()
	local w, r, W, Mod = setup()
	w:advance(0.5)
	local c = Mod.Card()
	ok(c, "card built")
	eq(c.never, nil, "no link beside it")
	for _, word in ipairs({ "Book", "Reservieren", "Забронировать", "Prenotare adesso ora" }) do
		c.book:SetLabel(word)
		local cw, ch = Mod.Layout(c)
		local cr, p = H.rect(c), H.rect(c.book)
		ok(p.l >= cr.l - 0.5 and p.l + p.w <= cr.l + cr.w + 0.5, "the pill is inside the card at '" .. word .. "' (" .. p.w .. " in " .. cw .. ")")
		ok(cw >= 34 + 76 + 10, "wide enough for the pill at '" .. word .. "'")
		ok(p.b - cr.b < 20, "no second row under Book at '" .. word .. "'")
		ok(ch < 143 + 20, "no second row: the card stays " .. ch .. " high at '" .. word .. "'") -- (143: the card's usual height)
	end
	T.clean(w)
end)

test("r24 B1: placement stays on screen at several UI scales and never overlaps the map", function()
	for _, sc in ipairs({ 0.64, 1, 1.4 }) do
		local w, r, W, Mod = setup(1365, sc)
		w:advance(0.5)
		local c = Mod.Card()
		ok(c and H.visible(c), "shown at scale " .. sc)
		local cr, mr = H.rect(c), H.rect(r.env.TaxiFrame)
		ok(not overlaps(cr, mr), "not over the map at " .. sc)
		ok(cr.l >= -0.5 and cr.b >= -0.5, "on screen (left, bottom) at " .. sc)
		T.clean(w)
	end
end)

test("r24 B1: clear of the minimap cluster: other side of the map, then below", function()
	-- (3.0.0) the real flight map is 638 high and the card 143, so the place below the map needs a screen of 900; on one of
	-- 768 there is none, and with both sides taken as well the card stays off the map and on the screen
	for _, screenH in ipairs({ 900, 768 }) do
	local w, r, W, Mod = setup(1365, nil, screenH)
	w:advance(0.5)
	local c, env = Mod.Card(), r.env
	local map = env.TaxiFrame
	map:ClearAllPoints()
	-- (rec) near the top: the real TaxiFrame is 638 high, so centred on this 768-high screen it leaves no
	-- room for the card below it (the case this test checks); the 384 x 512 fake one did
	map:SetPoint("TOP", env.UIParent, "TOP", 0, -10)
	local m = H.rect(map)
	eq(m.h, 638, "as tall as the real one")
	local function mini(l, b, wd, ht)
		env.MinimapCluster:ClearAllPoints()
		env.MinimapCluster:SetSize(wd, ht)
		env.MinimapCluster:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", l, b)
		env.MinimapCluster:Show()
	end
	local function side()
		Mod.Place(c, map)
		local cr = H.rect(c)
		return cr.l >= m.l + m.w - 0.5 and "right" or (cr.l + cr.w <= m.l + 0.5 and "left" or (cr.b + cr.h <= m.b + 0.5 and "below" or "over"))
	end
	mini(0, 0, 1, 1) -- far corner: no clash
	local first = side()
	eq(first, "right", "right when clear")
	do
		mini(m.l + m.w + 2, m.b, 210, m.h) -- covers the right spot
		eq(side(), "left", "right blocked: left (map " .. m.l .. "," .. m.w .. "," .. m.b .. "," .. m.h .. ")")
		mini(0, m.b, m.l + m.w + 230, m.h) -- covers both sides
		local s = side()
		local cr = H.rect(c)
		if screenH == 900 then eq(s, "below", "both sides blocked: below") else ok(not overlaps(cr, H.rect(map)), "both sides blocked, no room below: never on the map") end
		ok(cr.l >= -0.5 and cr.b >= -0.5 and cr.l + cr.w <= 1365.5 and cr.b + cr.h <= screenH + 0.5, "on the screen")
	end
	T.clean(w)
	end
end)
