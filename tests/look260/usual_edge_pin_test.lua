-- (2.6.0 look) "Your usual" on Home is outlined: a 1 px accent edge (u.edge; since 3.0.0 a line on the card's own edge, T.Edge, with
-- nothing filled in: a filled one shows through a glass card) that hovering and leaving do not take away, and a small accent pin (u.pin)
-- before the "Your usual" caption, inside the card and clear of the caption, the place and the price.
-- Before this change the card had no edge and no pin (every test here failed).
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function drv(env, name, dest, price)
	return { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
end

-- a rider with Home open, two drivers listed and Mia's ride to Thunder Bluff as the usual
local function homeWithUsual(glass)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	if not glass then c.W.Theme.PICTURES = nil end -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell/cards_test.lua
	local UI = c.W.UI
	local list = { drv(c.env, "Mia", "Thunder Bluff", 12000), drv(c.env, "Zed", "Undercity", 7500) }
	UI.Drivers = function() return list end
	UI.Driver = function(key)
		for _, d in ipairs(list) do if d.key == key then return d end end
	end
	c.W.Usual = function() return { dest = "Thunder Bluff", driverKey = "mia" } end
	c.W.AlreadyAt = function() return nil end
	UI.Toggle(true)
	w:advance(3)
	UI.Refresh(true)
	w:advance(2)
	return w, c, UI.state.screens.home
end

local function near(a, b) return math.abs(a - b) < 0.02 end

-- the edge is shown, drawn in the accent colour (the token and the tint of every part)
local function edgeOn(c, u, what)
	local e = u.edge
	ok(type(e) == "table" and type(e.parts) == "table", what .. ": the card has an edge")
	if not (e and e.parts) then return end
	eq(e.colour, "accent", what .. ": the edge is the accent token")
	local r, g, b = c.W.Theme.RGB("accent")
	for k, t in pairs(e.parts) do
		ok(H.visible(t), what .. ": edge part " .. k .. " shows")
		local tr, tg, tb = t:GetVertexColor()
		ok(near(tr, r) and near(tg, g) and near(tb, b), what .. ": edge part " .. k .. " is tinted accent")
	end
end

local function overlaps(a, b)
	return a.l < b.l + b.w and b.l < a.l + a.w and a.b < b.b + b.h and b.b < a.b + a.h
end

for _, glass in ipairs({ false, true }) do
test("usual edge 1: the Your usual card has a 1 px accent line on its own edge, over the fill, and nothing filled in: "
	.. (glass and "the glass" or "the older pictures"), function()
	local w, c, home = homeWithUsual(glass)
	local u = home.usual
	ok(H.visible(u), "the usual card shows")
	edgeOn(c, u, "at rest")
	eq(u.edge.parts.M, nil, "the edge has no middle: the card's words stand on the card, not on the accent")
	local U, TL, BR = H.rect(u), H.rect(u.edge.parts.TL), H.rect(u.edge.parts.BR)
	local px = U.w / u:GetWidth() -- one of the card's own units, in screen units
	ok(near((U.l - TL.l) / px, 0) and near((TL.b + TL.h - U.b - U.h) / px, 0), "the edge is the card's own, top left")
	ok(near((BR.l + BR.w - U.l - U.w) / px, 0) and near((U.b - BR.b) / px, 0), "and bottom right")
	local _, eSub = u.edge.parts.TL:GetDrawLayer()
	local _, fSub = u.bg.parts.TL:GetDrawLayer()
	ok((eSub or 0) > (fSub or 0), "the edge draws over the fill")
	T.clean(w)
end)
end

test("usual edge 2: a small accent pin before the caption, inside the card, clear of the caption, place and price", function()
	local w, c, home = homeWithUsual()
	local u = home.usual
	local pin = u.pin
	ok(pin ~= nil and H.visible(pin), "the pin shows")
	if pin then
		ok(tostring(pin:GetTextureFilePath()):find("pin", 1, true) ~= nil, "it is the pin glyph: " .. tostring(pin:GetTextureFilePath()))
		local r, g, b = c.W.Theme.RGB("accent")
		local tr, tg, tb = pin:GetVertexColor()
		ok(near(tr, r) and near(tg, g) and near(tb, b), "the pin is tinted accent")
		local P, U = H.rect(pin), H.rect(u)
		ok(near(pin:GetWidth(), 14) and near(pin:GetHeight(), 14), "14 px")
		ok(P.l >= U.l and P.l + P.w <= U.l + U.w and P.b >= U.b and P.b + P.h <= U.b + U.h, "inside the card")
		local K = H.rect(u.kicker)
		ok(P.l + P.w <= K.l, "before the caption")
		for _, part in ipairs({ { "caption", u.kicker }, { "place", u.title }, { "price", u.price } }) do
			ok(H.visible(part[2]), part[1] .. " shows")
			ok(not overlaps(P, H.rect(part[2])), "the pin does not overlap the " .. part[1])
		end
	end
	eq(u.kicker:GetText(), "Your usual", "the caption's words are unchanged")
	T.clean(w)
end)

test("usual edge 3: the edge stays on while the mouse is over the card and after it leaves", function()
	local w, c, home = homeWithUsual()
	local u = home.usual
	local top = c:hoverOn(u)
	eq(top, u, "the mouse is over the card")
	eq(u.bg.colour, "hover", "the fill takes the hover colour")
	edgeOn(c, u, "hovered")
	c:moveMouse(1, 1)
	eq(u.bg.colour, "panel", "the fill is back to its flat rest colour (the sheet's panel, flat cards)")
	edgeOn(c, u, "after leaving")
	T.clean(w)
end)
