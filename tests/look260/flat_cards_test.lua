-- (2.6.0 look) Flat cards: on the Ride tab's driver list and the Drive tab's seller console a card is no longer a lighter
-- "card" fill on a darker surface. Its fill is the colour of what is behind it (Home's sheet, the "panel" token; on the
-- console the window's own art, so a see-through fill, alpha 0) and it has a 1 px edge in the "line" token (frame.edge,
-- T.FlatCard of Theme.Forms: the rounded_edge outline at the card's own edge, one sublevel over the fill, so a see-through
-- card shows only a ring, never a filled panel). A driver
-- row's hover fill still changes under the mouse; "Your usual" keeps its accent edge and only its fill turns flat; under
-- a second theme the fill and edge follow that theme's tokens.
-- Before this change every card here was filled with "card" and had no line edge (every test here failed).
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function near(a, b) return math.abs((a or -1e9) - (b or 1e9)) < 0.02 end

-- every part of slice s is tinted as token tok (at alpha, when given) in the theme now in use
local function tinted(Th, s, tok, alpha)
	local R, G, B, A = Th.RGB(tok, alpha)
	for _, t in pairs(s.parts) do
		local r, g, b, a = t:GetVertexColor()
		if not (near(r, R) and near(g, G) and near(b, B) and near(a or 1, A)) then return false end
	end
	return true
end

-- the card's fill is the surface's colour (tok, alpha) and its edge a shown 1 px "line" outline under the fill
local function flat(Th, card, tok, alpha, what)
	ok(card and card.bg and card.bg.parts, what .. ": the card has a fill")
	if not (card and card.bg and card.bg.parts) then return end
	eq(card.bg.colour, tok, what .. ": the fill is the surface's token")
	ok(tinted(Th, card.bg, tok, alpha), what .. ": the fill is drawn in the surface's colour" .. (alpha and " (alpha " .. alpha .. ")" or ""))
	local e = card.edge
	ok(type(e) == "table" and type(e.parts) == "table", what .. ": the card has an edge")
	if not (e and e.parts) then return end
	eq(e.colour, "line", what .. ": the edge is the line token")
	ok(tinted(Th, e, "line"), what .. ": the edge is drawn in the line colour")
	for k, t in pairs(e.parts) do ok(H.visible(t), what .. ": edge part " .. k .. " shows") end
	-- a ring, not a filled shape: on a see-through card a filled edge under the fill showed as a solid lighter panel
	for k, t in pairs(e.parts) do
		local path = tostring(t:GetTextureFilePath())
		ok(path:find("rounded_edge$") ~= nil or path:find("v3\\edge$") ~= nil or path:find("v3\\edge_thick$") ~= nil, what .. ": edge part " .. k .. " is the outline texture, not a filled one")
	end
	local U, TL, BR = H.rect(card), H.rect(e.parts.TL), H.rect(e.parts.BR)
	local px = U.w / card:GetWidth()
	ok(near((U.l - TL.l) / px, 0) and near((TL.b + TL.h - U.b - U.h) / px, 0), what .. ": the edge lies on the card's top left")
	ok(near((BR.l + BR.w - U.l - U.w) / px, 0) and near((U.b - BR.b) / px, 0), what .. ": the edge lies on the card's bottom right")
	local _, eSub = e.parts.TL:GetDrawLayer()
	local _, fSub = card.bg.parts.M:GetDrawLayer()
	ok((eSub or 0) > (fSub or 0), what .. ": the edge draws over the fill (an opaque fill must not hide it)")
end

local function drv(env, name, dest, price)
	return { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
end

-- a rider with Home open, two drivers listed, Mia's ride as the usual and the "Heard in chat" block on with one seller
local function home()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	c.W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell/cards_test.lua
	local UI = c.W.UI
	c.W.db.heardSellers = true
	c.W.db.coach, c.W.db.tipsOn = true, false -- no first-open coach card or tip over the list (the mouse must reach the rows)
	local list = { drv(c.env, "Mia", "Thunder Bluff", 12000), drv(c.env, "Zed", "Undercity", 7500) }
	UI.Drivers = function() return list end
	UI.Driver = function(key)
		for _, d in ipairs(list) do if d.key == key then return d end end
	end
	c.W.Usual = function() return { dest = "Thunder Bluff", driverKey = "mia" } end
	c.W.AlreadyAt = function() return nil end
	UI.Toggle(true)
	w:advance(3)
	w:chatFrom("Dan Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w:advance(3)
	UI.Refresh(true)
	w:advance(2)
	return w, c, UI.state.screens.home
end

local function rider(name, o)
	local x = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do x[k] = v end
	return x
end

-- a driver with the console up (folded); queue: the stubbed DR.Sorted
local function console(queue)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.Theme.PICTURES = nil
	DR.Shards = function() return 12 end
	local cs = queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, x in ipairs(cs) do DR.customers[x.key] = x end
	DR.IsOpen = function() return true end
	if W.UI and W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	return w, a, W
end

local function threeRiders()
	return { rider("Dan Rider", { state = "joined" }), rider("Eve Night", { state = "arrived" }), rider("Gus Hill", { wantsPrice = true }) }
end

test("look260.flat cards: the Ride Home driver list, the heard block and Your usual are flat on the sheet", function()
	local w, c, s = home()
	local Th = c.W.Theme
	eq(s.sheet.bg.colour, "panel", "the sheet behind the list is the panel colour")
	-- (3.0.0) the drivers' rows lie on the sheet itself: no card at all until the mouse is over one
	local row = c.W.UI.state.cards.mia
	ok(H.visible(row) and not (row.card and row.card:IsShown()), "a driver's row has no card at rest")
	local u = s.usual
	ok(H.visible(u), "the usual card shows")
	eq(u.bg.colour, "panel", "Your usual: the fill is the sheet's colour")
	ok(tinted(Th, u.bg, "panel"), "Your usual: drawn in the sheet's colour")
	eq(u.edge and u.edge.colour, "accent", "Your usual keeps its accent edge (no second edge)")
	-- Heard in chat shows when no Wuber driver is open
	c.W.UI.Drivers = function() return {} end
	c.W.UI.Refresh(true)
	w:advance(1)
	ok(H.visible(s.heardRows), "the heard block shows when no driver is open")
	flat(Th, s.heardRows, "panel", nil, "the heard block")
	T.clean(w)
end)

test("look260.flat cards: a driver row's hover fill still changes; Your usual goes back to flat after a hover", function()
	local w, c, s = home()
	local Th = c.W.Theme
	local row = c.W.UI.state.cards.mia
	ok(row ~= nil and H.visible(row), "Mia's row shows")
	if not c:onScreen(row) then c:scrollIntoView(row) end
	eq(c:hoverOn(row), row, "the mouse is over Mia's row (the topmost frame there)")
	ok(row.card and H.visible(row.card) and row.cardKind == "plain", "hovered: the row lights up")
	c:moveMouse(1, 1)
	ok(not row.card:IsShown(), "left: the light is gone")
	local u = s.usual
	if not c:onScreen(u) then c:scrollIntoView(u) end
	eq(c:hoverOn(u), u, "the mouse is over Your usual")
	eq(u.bg.colour, "hover", "hovered: the usual card lights up")
	c:moveMouse(1, 1)
	eq(u.bg.colour, "panel", "left: back to the flat sheet colour, not the old card colour")
	T.clean(w)
end)

test("look260.flat cards: the Drive console's queue card and Your business are flat on the window, with a line edge", function()
	local w, a, W = console(threeRiders())
	local Th = W.Theme
	local v = W.Driver.ui.console
	local card = v.qcards[1]
	ok(card and card:IsVisible(), "the queue card shows")
	eq(card.surface.kind, "plain", "the queue card is one of the look's plain cards") -- (3.0: drawn anew)
	ok(H.visible(v.business), "Your business shows")
	eq(v.business.surface.kind, "plain", "Your business is one of the look's plain cards") -- (3.0: drawn anew)
	T.clean(w)
end)

test("look260.flat cards: the console's waiting-room and empty-queue cards are flat with a line edge", function()
	local w, a, W = console({})
	local Th = W.Theme
	local v = W.Driver.ui.console
	ok(v.stayCard and v.stayCard:IsVisible(), "the waiting-room card shows when open and empty")
	local face = v.stayCard.surface
	eq(face.kind, "plain", "the waiting-room card is one of the look's plain cards") -- (3.0: drawn anew)
	ok(tinted(Th, face.fill, Th.Look("plain.fill"), Th.Look("plain.alpha")), "its fill has the look's colour")
	for _, slice in ipairs({ face.fill, face.edge }) do
		ok(next(slice.parts) ~= nil, "a fill and a line")
		for k, t in pairs(slice.parts) do ok(H.visible(t), "the waiting-room card is drawn: part " .. k .. " shows") end
	end
	ok(not (v.empty and v.empty:IsVisible()), "the old empty-queue card is hidden while open")
	W.Drive.IsOpen = function() return false end
	W.Driver.RefreshNow()
	ok(v.empty and v.empty:IsVisible(), "the empty queue shows when closed")
	eq(v.empty.surface, nil, "the empty queue is a portal on the window, with no card of its own") -- (3.0: drawn anew)
	T.clean(w)
end)

test("look260.flat cards: under Daylight the fill and the edge follow that theme's tokens", function()
	local w, c, s = home()
	local Th = c.W.Theme
	c.W.UI.Drivers = function() return {} end -- (3.0.0: the drivers' rows have no card; the heard block still has one)
	c.W.UI.Refresh(true)
	w:advance(1)
	local cr, cg, cb = Th.RGB("line")
	Th.SetTheme("daylight")
	w:advance(1)
	local dr, dg, db = Th.RGB("line")
	ok(not (near(cr, dr) and near(cg, dg) and near(cb, db)), "Daylight's line differs from Classic's")
	flat(Th, s.heardRows, "panel", nil, "daylight: the heard block")
	ok(tinted(Th, s.usual.bg, "panel"), "daylight: Your usual is the sheet's colour")
	T.clean(w)
	local w2, a, W = console(threeRiders())
	W.Theme.SetTheme("daylight")
	w2:advance(1)
	eq(W.Driver.ui.console.business.surface.kind, "plain", "daylight: Your business")
	T.clean(w2)
end)
