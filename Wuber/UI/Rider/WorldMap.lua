-- Module: UI.Rider.WorldMap
-- Purpose: the whole-world map in an unfolded side pane: Kalimdor and the Eastern Kingdoms side by
--   side, each cropped to its land and pushed together (game art probed at run time, else the stylised
--   fallback), dashed flight routes, boats, driver pins, bounty coins and the rider's dot; the continent
--   you are on gets the focus; the pane's Here/World control.
-- API: WorldMap.Build, WorldMap.Show, WorldMap.Refresh, WorldMap.Wanted, WorldMap.Control, WorldMap.Probe, WorldMap.Project,
--   WorldMap.Box, WorldMap.CutEdge, WorldMap.Data, WorldMap.Acts
-- Internals: layout, arrange, sync (when the crops are made again), placeLand (the art melting into the card), spread (pins of
--   near places), firstClear (what gives way to what), drawRoute, drawOwn, drawPrices, drawLegend
-- One glass card. In it, back to front: the land (one sea from edge to edge, melting into the glass above and below), the quiet
-- lines of your side and its flight masters, the way of your ride in the accent, coins, pins, you, and Wuber's portal where you want
-- to go. The names stand at the card's top, the legend at its foot. All colours are the look's ("map.*") or a role.
-- (BRIEF25 M1, round 26) crop (each continent's whole land: its coastline box WM.LAND, the flight masters and what stands on the
-- map, plus WM.CROP.yards, inside the art) and arrange (the two crops side by side, WM.GAP apart, at one scale: the same pixels per
-- yard on both, as large as fits WM.AREA less WM.CROP.fit, centred). The continent you are on is not larger: only brighter.
-- What gives way: pins of near places are pushed apart (never the ringed one); then the words on the sea, your own word and the prices, in
-- that order, each to its first free side. A price without one is left out: the pin's tooltip has it.
-- Uses: UI.Kit
-- Later: UI.Fold, UI.Rider.Cards (what a pin said, and the page that opens), UI.Rider.SeaRoute (the arrow and words of a crossing on your route)
-- Events: listens (from the first Build: Listen DRIVERS, Listen BOUNTY, Listen FLIGHTS, Listen SETTINGS, Listen RESIZE); fires (none)
-- Standalone: no
-- Test: tests/ui/rider/worldmap_test.lua
-- Also tested in: tests/v3_world/data_test.lua, tests/v3_world/screen_test.lua
-- From: new in Wuber 2.3.0; drawn anew in 3.0.0
--
-- Callers (C's `ride` and `confirm` pages) reach it through the handle:
--   local WorldMod = W.Mod("UI.Rider.WorldMap")
--   WorldMod.Build(holder, opts) -> the world view frame inside holder (360 x 544; the Here/World
--       control at the top of holder). opts.here: the frame "Here" shows (the docked HomeMap panel,
--       UI.Rider.HomeMap's Mod.Dock); opts.mode: "here" or "world" (default: Wanted()); opts.onMode(mode).
--       Cheap: the map itself is drawn on the first Show("world") while unfolded. Hooks holder's
--       OnShow (HookScript): a pane that shows again redraws what it missed while hidden.
--   WorldMod.Show(mode, opts): mode "here" | "world" (nil: keep); opts.holder (which built map;
--       default the last one), opts.route = { from = place name or nil (here), to = place name }
--       (the flight the rider would take), opts.focus = place name (the portal opens there).
--   WorldMod.Wanted() -> "world" | "here": the view a pane opens on (round 12, item 9): the player's last
--       pick on the Here/World control (W.db.mapView, per account), else "world". Build (without
--       opts.mode) opens on it every time a page unfolds; a click on the control saves it.
--   WorldMod.Control() -> the Here/World control of the map built last (a tip rings it).
--   WorldMod.Refresh() redraws a shown world view (what it listens to: 0.5 s debounced).
--   WorldMod.Probe() -> "cmap" | "legacy" | "fallback" (the art in use this session).
--   WorldMod.Project(cont, wx, wy) -> x, y in the pane (nil: off the map / not projected).
--   WorldMod.Box(cont) -> x, y, w, h: continent cont's cropped box in the pane (top-left origin, y down;
--       nil when it is not drawn). Kalimdor (1) is on the left, the Eastern Kingdoms (0) on the right.
--   WorldMod.CutEdge(cont) -> x, top, bottom, dir: the box's inner edge (the cut sea between the two),
--       its y range, and dir +1 when the other continent lies to the right (Kalimdor), -1 to the left.
--       For a "continues by boat / zeppelin" arrow drawn at the cut. Pane coordinates as Project.
-- Never drawn while folded (UI.Fold.IsUnfolded() false) or hidden; nothing redraws while hidden.
-- Art: C_Map continent art (uiMapIDs found under Azeroth 947), else the legacy
-- WorldMap tiles, else a plain fill in the theme's panel colour. Coordinates (3.3): C_Map's map corners, else the calibration
-- learned at flight masters (Core.FlightTimes, W.db.mapCal), else W.TAXI_BOUNDS (fallback art
-- only). Routes (3.4): W.TaxiPath for this side's legs, Line objects with Media/dash (the dash
-- phase carried along each polyline), else pooled dash sprites; at most WM.BUDGET textures.

local _, W = ...
local Mod = W.Module("UI.Rider.WorldMap", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N, S, call, clamp, money = KitMod.N, KitMod.S, KitMod.call, KitMod.clamp, KitMod.money
local safeScript = KitMod.safeScript
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

local WM = {
	PANE_W = KitMod.WIN_W, PANE_H = KitMod.BODY_H,
	SEG_W = 184, SEG_H = 28, SEG_Y = 14, SEG_X = 16,
	BOX = { [1] = { left = true }, [0] = {} }, -- the continents' names are set just under (W.LWords)
	-- the glass card in the pane (as the side card of the other wide pages: from the head row down, its right edge T.Look("pad.page")
	-- from the pane's), and in it the strip of the two names at its top and the legend's at its foot
	CARD = { x = 4, y = UI.HEAD_ROW + 12, foot = 22 }, HEAD = 32, LEGEND = 44, INSET = 12,
	-- what is left between the two strips: both crops stand in it (area() sets it from the window's height). GAP: the cut between
	-- them (none: they touch); fit: their margin in it, pane units; yards: the crop's margin past the land
	AREA = { x = 4, y = 88, w = 338, h = 390 }, GAP = 0,
	CROP = { yards = 250, fit = 6 },
	-- (round 26) each continent's whole land, world yards { minX, minY, maxX, maxY } (x north, y west): Kalimdor
	-- from Tanaris' south coast to Teldrassil, Feralas' isles to Azshara; the Eastern Kingdoms from the
	-- Stranglethorn cape to Quel'Thalas, the west coast to the east of the Plaguelands. Drawn whatever the art.
	LAND = { [1] = { -9800, -7700, 11100, 4200 }, [0] = { -15000, -8000, 10400, 3200 } },
	-- the art: its strength; how long it takes to melt into the glass above and below, how wide the two seas run into each other
	ART_ALPHA = 0.9, MELT = 58, SEAM = 22, STEPS = 18, MARGIN = 0.06,
	-- (round 13, I21) the game's art has the continents' names written across it: a soft haze in the land's own tone over the
	-- letters (v on the art: its middle and half its height), the names at the card's top say it. Not on a map without art.
	HAZE = { [1] = { 0.5, 0.035 }, [0] = { 0.6, 0.07 }, soft = 14, alpha = 0.68, tone = 0.74 },
	PIN = 22, COIN = 18, TAG_H = 20, TAG_SIZE = "caption", ME = 10, RING = 38,
	-- lines: a flight's thin and whole, a crossing's dashed; the way of your ride stronger, with a soft light under it. CALM and REST:
	-- what the other lines keep of the look's strength, and while a way is shown
	THICK = 1.25, BOAT_THICK = 1.5, GOLD_THICK = 2.5, GLOW_THICK = 6, GLOW = 0.14, CALM = 0.75, REST = 0.35,
	PERIOD = 16, BOAT_PERIOD = 8, SPACING = 8, BUDGET = 700, EPS = 1,
	CONT_MAPS = { [1] = 1414, [0] = 1415 }, AZEROTH = 947, CONTINENT_TYPE = 2,
	LEGACY = { [1] = "Interface\\WorldMap\\Kalimdor\\Kalimdor", [0] = "Interface\\WorldMap\\Azeroth\\Azeroth" },
	DEBOUNCE = 0.5, TAGS = 3, COINS = 40, NODE_HIT = 10, PIN_FOOT = 2, TAG_AIR = 3,
	CROWN = 14, CROWN_SIT = 2, -- (a crown over a pin, and how deep it sits on it)
	HEAD_UP = 11, -- (from a pin's spot up to the middle of its round head: its number and its price stand on that line)
}
Mod.WM = WM
W.LWords(function() WM.BOX[1].name, WM.BOX[0].name = W.L["Kalimdor"], W.L["Eastern Kingdoms"] end)

-- session caches: the art probe, each continent's projection, the built maps and what the last redraw was told (Mod.Data)
local CACHE = { maps = {}, last = nil, data = nil, wired = false, pending = false }

---------------------------------------------------------------------------
-- Probes: the continents, their art and how world positions land on them
---------------------------------------------------------------------------

local function fold() return UI and UI.Fold end
local function unfolded()
	local F = fold()
	return type(F) == "table" and type(F.IsUnfolded) == "function" and call(F.IsUnfolded) == true
end

local function side()
	local s = W.Faction and W.Faction() or nil
	if s == "H" or s == "A" then return s end
	return nil
end

local function vec(x, y)
	if type(CreateVector2D) ~= "function" then return nil end
	local ok, v = pcall(CreateVector2D, x, y)
	return ok and v or nil
end

local function vxy(v)
	v = W.Plain(v)
	if type(v) ~= "table" and type(v) ~= "userdata" then return nil end
	local ok, a, b = pcall(function() if v.GetXY then return v:GetXY() end return v.x, v.y end)
	if not ok then return nil end
	return N(a), N(b)
end

-- The world position of a point of a continent map: cont, wx, wy.
local function worldOf(mapID, u, v)
	if type(C_Map) ~= "table" or type(C_Map.GetWorldPosFromMapPos) ~= "function" then return nil end
	local p = vec(u, v)
	if not p then return nil end
	local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, p)
	if not ok then return nil end
	local wx, wy = vxy(pos)
	if not (N(cont) and wx) then return nil end
	return N(cont), wx, wy
end

-- Continent uiMapIDs by continent id: the children of Azeroth (947) of type continent, so
-- Forever's own geography comes with it; else Classic's 1414 / 1415.
local function continents()
	if CACHE.conts then return CACHE.conts end
	local out = {}
	local kids = type(C_Map) == "table" and call(C_Map.GetMapChildrenInfo, WM.AZEROTH) or nil
	kids = W.Plain(kids)
	if type(kids) == "table" then
		for i, info in ipairs(kids) do
			if i > 40 then break end
			info = W.Plain(info)
			local id = type(info) == "table" and N(info.mapID)
			if id and N(info.mapType) == WM.CONTINENT_TYPE then
				local cont = worldOf(id, 0.5, 0.5)
				if cont and WM.BOX[cont] and not out[cont] then out[cont] = id end
			end
		end
	end
	for cont, id in pairs(WM.CONT_MAPS) do
		if not out[cont] then out[cont] = id end
	end
	CACHE.conts = out
	return out
end

-- C_Map's art for a map: { lw, lh, tw, th, cols, rows, files } or nil (as HomeMap's mapArt).
local function cmapArt(mapID)
	if type(C_Map) ~= "table" then return nil end
	local layers = W.Plain(call(C_Map.GetMapArtLayers, mapID))
	local info = type(layers) == "table" and W.Plain(layers[1])
	if type(info) ~= "table" then return nil end
	local lw, lh, tw, th = N(info.layerWidth), N(info.layerHeight), N(info.tileWidth), N(info.tileHeight)
	if not (lw and lh and tw and th) or lw <= 0 or lh <= 0 or tw <= 0 or th <= 0 then return nil end
	local files = W.Plain(call(C_Map.GetMapArtLayerTextures, mapID, 1))
	if type(files) ~= "table" then return nil end
	local cols, rows = math.ceil(lw / tw), math.ceil(lh / th)
	if cols * rows > 64 or cols * rows < 1 then return nil end
	local list = {}
	for i = 1, cols * rows do
		local f = W.Plain(files[i])
		if f == nil then return nil end
		list[i] = f
	end
	return { lw = lw, lh = lh, tw = tw, th = th, cols = cols, rows = rows, files = list }
end

-- The legacy tiles (4 x 3 of 256 covering 1002 x 668), when every one of them loads.
local function legacyArt(cont, probeParent)
	local base = WM.LEGACY[cont]
	if not base or not probeParent then return nil end
	local t = probeParent:CreateTexture(nil, "BACKGROUND")
	t:Hide()
	local list = {}
	for i = 1, 12 do
		local path = base .. i
		local ok, set = pcall(t.SetTexture, t, path)
		local got = ok and set ~= false and Try(t, "GetTexture")
		if got == nil or got == false then return nil end
		list[i] = path
	end
	pcall(t.SetTexture, t, nil)
	return { lw = 1002, lh = 668, tw = 256, th = 256, cols = 4, rows = 3, files = list }
end

-- Which art this session uses: "cmap", "legacy" or "fallback"; the art per continent.
local function probe(parent)
	if CACHE.kind then return CACHE.kind, CACHE.art end
	local art, conts = {}, continents()
	local kind = "cmap"
	for cont in pairs(WM.BOX) do
		art[cont] = conts[cont] and cmapArt(conts[cont])
		if not art[cont] then kind = nil end
	end
	if not kind then
		kind, art = "legacy", {}
		for cont in pairs(WM.BOX) do
			art[cont] = legacyArt(cont, parent)
			if not art[cont] then kind = nil end
		end
	end
	if not kind then kind, art = "fallback", {} end
	CACHE.kind, CACHE.art = kind, art
	return kind, art
end
function Mod.Probe(parent) return (probe(parent or (CACHE.last and CACHE.last.view))) end

-- world -> continent-map u, v for continent `cont`: the map's corners first, else the
-- flight-master calibration; nil when neither is known. kind says which.
local function affineOf(cont)
	CACHE.corners = CACHE.corners or {}
	local hit = CACHE.corners[cont]
	if hit == nil then
		hit = false
		local id = continents()[cont]
		local c0, x0, y0 = worldOf(id, 0, 0)
		local c1, x1, y1 = worldOf(id, 1, 0)
		local c2, x2, y2 = worldOf(id, 0, 1)
		if c0 and c0 == cont and c1 == cont and c2 == cont then
			-- world = P0 + u (P1 - P0) + v (P2 - P0): invert the 2 x 2
			local ax, ay, bx, by = x1 - x0, y1 - y0, x2 - x0, y2 - y0
			local det = ax * by - bx * ay
			if math.abs(det) > 1e-9 then
				hit = { a = by / det, b = -bx / det, d = -ay / det, e = ax / det, x0 = x0, y0 = y0 }
			end
		end
		CACHE.corners[cont] = hit
	end
	if hit then
		return function(wx, wy)
			local dx, dy = wx - hit.x0, wy - hit.y0
			return hit.a * dx + hit.b * dy, hit.d * dx + hit.e * dy
		end, "corners"
	end
	local FT = W.Mod("Core.FlightTimes")
	local cal = type(FT) == "table" and type(FT.MapCal) == "function" and FT.MapCal(cont) or nil
	if cal then
		return function(wx, wy) return cal.a * wx + cal.b * wy + cal.c, cal.d * wx + cal.e * wy + cal.f end, "cal"
	end
	return nil
end

-- The fallback: the continent's node box, u along -Y and v along -X (as the game's maps).
local function boundsOf(cont)
	local b = type(W.TAXI_BOUNDS) == "table" and W.TAXI_BOUNDS[cont] or nil
	if type(b) ~= "table" or not (N(b[1]) and N(b[2]) and N(b[3]) and N(b[4])) or b[3] <= b[1] or b[4] <= b[2] then return nil end
	return function(wx, wy) return (b[4] - wy) / (b[4] - b[2]), (b[3] - wx) / (b[3] - b[1]) end, b
end

-- (round 26) yards of world per unit of u, per unit of v, and per unit of uv area (the uv functions are affine)
local function yardsOf(uv)
	local u0, v0 = uv(0, 0)
	local ux, vx = uv(1000, 0)
	local uy, vy = uv(0, 1000)
	if not (u0 and v0 and ux and vx and uy and vy) then return nil end
	local a, b, d, e = (ux - u0) / 1000, (uy - u0) / 1000, (vx - v0) / 1000, (vy - v0) / 1000
	local det = math.abs(a * e - b * d)
	if det < 1e-15 then return nil end
	return math.sqrt(e * e + d * d) / det, math.sqrt(a * a + b * b) / det, 1 / det
end

-- (BRIEF25 M1, round 26) Each continent's crop: uv function, art (or nil) and the uv window of its whole land
-- (WM.LAND's corners, the nodes and the extra pins, plus WM.CROP.yards, kept inside the art). The window's
-- aspect is the land's own; yw, yh: the box's size at one pixel per yard (arrange() scales both alike).
local function layout(cont, kind, art, d)
	local uv, how = nil, nil
	if kind ~= "fallback" then uv, how = affineOf(cont) end
	local aw, ah
	if uv and art then
		aw, ah = art.lw, art.lh
	else
		local b
		uv, b = boundsOf(cont)
		if not uv then return nil end
		how, art = "bounds", nil
		aw, ah = b[4] - b[2], b[3] - b[1]
	end
	local u0, v0, u1, v1
	local function take(e)
		if not e or e.cont ~= cont then return end
		local u, v = uv(e.wx, e.wy)
		if u and v then
			u0, u1 = math.min(u0 or u, u), math.max(u1 or u, u)
			v0, v1 = math.min(v0 or v, v), math.max(v1 or v, v)
		end
	end
	for _, e in ipairs(d.points) do take(e) end
	if not u0 or u1 - u0 <= 0 or v1 - v0 <= 0 then return nil end
	-- where you stand, and the driver, own and bounty pins, count as land too
	take(d.me)
	take(d.own)
	for _, e in ipairs(d.drivers) do take(e) end
	for _, e in ipairs(d.wishes) do take(e) end
	-- (round 26) the whole land: the coastline's corners (the flight masters alone cut the coasts)
	local pu0, pu1, pv0, pv1 = u0, u1, v0, v1
	local land = WM.LAND[cont]
	if type(land) == "table" then
		for _, c in ipairs({ { land[1], land[2] }, { land[1], land[4] }, { land[3], land[2] }, { land[3], land[4] } }) do
			local u, v = uv(c[1], c[2])
			if u and v then
				u0, u1 = math.min(u0, u), math.max(u1, u)
				v0, v1 = math.min(v0, v), math.max(v1, v)
			end
		end
	end
	local yu, yv, area = yardsOf(uv)
	local mu, mv
	if yu then
		mu, mv = WM.CROP.yards / yu, WM.CROP.yards / yv
	else
		mu, mv = (u1 - u0) * WM.MARGIN, (v1 - v0) * WM.MARGIN
	end
	if art then
		-- never past the art's own edge (a node outside it keeps its place inside the window)
		u0, u1 = math.max(math.min(0, pu0), u0 - mu), math.min(math.max(1, pu1), u1 + mu)
		v0, v1 = math.max(math.min(0, pv0), v0 - mv), math.min(math.max(1, pv1), v1 + mv)
	else
		u0, u1, v0, v1 = u0 - mu, u1 + mu, v0 - mv, v1 + mv
	end
	local aspect = ((u1 - u0) * aw) / ((v1 - v0) * ah)
	-- the box at one pixel per yard (the geometric mean of the two ways, so art drawn at its own aspect
	-- keeps it); without a usable uv, one pixel per art pixel
	local yw = area and math.sqrt(aspect * (u1 - u0) * (v1 - v0) * area) or nil
	return { cont = cont, uv = uv, how = how, art = art, u0 = u0, u1 = u1, v0 = v0, v1 = v1, aw = aw, ah = ah,
		aspect = aspect, yw = yw, yh = yw and yw / aspect or nil }
end

-- (BRIEF25 M1, round 26) The boxes: Kalimdor left, the Eastern Kingdoms right, WM.GAP apart (the sea cut out),
-- at one scale s (pixels per yard, the same on both): s = min((AREA.w - GAP - 2 fit) / (Kw + Ew),
-- (AREA.h - 2 fit) / max(Kh, Eh)) from each crop's size in yards, the pair centred in WM.AREA. Each box keeps
-- its crop's aspect, so art and projection share one scale. The focus only tints (drawn elsewhere).
local function arrange(out, focus)
	local A, gap, m = WM.AREA, WM.GAP, WM.CROP.fit
	local Lk, Le = out[1], out[0]
	local yards = true
	for _, L in pairs(out) do if not L.yw then yards = false end end
	for _, L in pairs(out) do
		L.bw = yards and L.yw or (L.u1 - L.u0) * L.aw
		L.bh = L.bw / L.aspect
	end
	local function size(L, s) L.w, L.h = L.bw * s, L.bh * s end
	if Lk and Le then
		local s = math.min((A.w - gap - 2 * m) / (Lk.bw + Le.bw), (A.h - 2 * m) / math.max(Lk.bh, Le.bh))
		size(Lk, s)
		size(Le, s)
		local x = A.x + (A.w - (Lk.w + gap + Le.w)) / 2
		Lk.x, Le.x = x, x + Lk.w + gap
	else
		local L = Lk or Le
		if not L then return end
		size(L, math.min((A.w - 2 * m) / L.bw, (A.h - 2 * m) / L.bh))
		L.x = A.x + (A.w - L.w) / 2
	end
	for _, L in pairs(out) do
		L.y = A.y + (A.h - L.h) / 2
		L.focus = focus ~= nil and L.cont == focus or false
	end
end
Mod.arrange = arrange

-- world -> pane x, y (top-left origin, y down) through a continent's view.
local function toPane(L, wx, wy)
	if not L then return nil end
	local u, v = L.uv(wx, wy)
	if not (u and v) then return nil end
	return L.x + (u - L.u0) / (L.u1 - L.u0) * L.w, L.y + (v - L.v0) / (L.v1 - L.v0) * L.h
end

-- the continent the player is on (nil: neither, an instance or unknown): it gets the focus
local function hereCont()
	local cont = type(W.WorldPos) == "function" and type(W.MyPosition) == "function" and N((call(W.WorldPos, call(W.MyPosition)))) or nil
	return cont and WM.BOX[cont] and cont or nil
end

-- the room between the names and the legend, in a window of any height
local function area()
	local R, C = WM.AREA, WM.CARD
	R.x, R.w = C.x, WM.PANE_W - C.x - T.Look("pad.page")
	R.y = C.y + WM.HEAD
	R.h = KitMod.BodyH() - C.foot - WM.LEGEND - R.y
end

-- both crops as they stand now; made again after sync() found a reason, a new window height or Reset
local function views()
	if CACHE.views then return CACHE.views end
	local d = CACHE.data
	if not (d and d.points) then d = Mod.Data({ mode = "world" }) end
	local kind, art = probe(CACHE.last and CACHE.last.view)
	local out = {}
	for cont in pairs(WM.BOX) do
		out[cont] = layout(cont, kind, art[cont], d)
		-- game art that can't be aligned: the fallback art for that box
	end
	area()
	arrange(out, CACHE.focus)
	CACHE.views = out
	return out
end

-- what a redraw was told, d, may ask for other crops: you came to the other continent, a flight master taught the map more, or
-- something stands outside of what is shown (once for the same places, so the art's own edge can't loop)
local function sync(d)
	local here, cal, out = nil, "", {}
	for _, c in ipairs(d.continents) do
		if c.where == "here" then here = c.id end
		cal = cal .. "|" .. tostring(c.calKey)
	end
	local V = CACHE.views
	local function look(e)
		local L = e and V and V[e.cont]
		if not L then return end
		local u, v = L.uv(e.wx, e.wy)
		if u and v and (u < L.u0 or u > L.u1 or v < L.v0 or v > L.v1) then out[#out + 1] = ("%d:%.4f:%.4f"):format(e.cont, u, v) end
	end
	look(d.me)
	look(d.own)
	for _, e in ipairs(d.drivers) do look(e) end
	for _, e in ipairs(d.wishes) do look(e) end
	local outside = table.concat(out, " ")
	CACHE.data = d
	if here ~= CACHE.focus or cal ~= CACHE.cal or (outside ~= "" and outside ~= CACHE.outside) then CACHE.views = nil end
	CACHE.focus, CACHE.cal = here, cal
	if outside ~= "" then CACHE.outside = outside end
end

function Mod.Project(cont, wx, wy)
	cont, wx, wy = N(cont), N(wx), N(wy)
	if not (cont and wx and wy) then return nil end
	return toPane(views()[cont], wx, wy)
end

function Mod.Box(cont)
	local L = views()[N(cont) or -1]
	if not L then return nil end
	return L.x, L.y, L.w, L.h
end

function Mod.CutEdge(cont)
	local L = views()[N(cont) or -1]
	if not L then return nil end
	local left = WM.BOX[L.cont].left == true
	return left and (L.x + L.w) or L.x, L.y, L.y + L.h, left and 1 or -1
end

---------------------------------------------------------------------------
-- Lines and what the data half asks
---------------------------------------------------------------------------

-- Douglas-Peucker in pane pixels: { x1, y1, x2, y2, ... } -> the same, fewer points.
local function simplify(pts, eps)
	local n = #pts / 2
	if n <= 2 then return pts end
	local keep = { [1] = true, [n] = true }
	local stack = { { 1, n } }
	while #stack > 0 do
		local seg = table.remove(stack)
		local i, j = seg[1], seg[2]
		local ax, ay, bx, by = pts[2 * i - 1], pts[2 * i], pts[2 * j - 1], pts[2 * j]
		local dx, dy = bx - ax, by - ay
		local l2 = dx * dx + dy * dy
		local best, bestD = nil, eps
		for k = i + 1, j - 1 do
			local px, py = pts[2 * k - 1], pts[2 * k]
			local t = l2 > 0 and clamp(((px - ax) * dx + (py - ay) * dy) / l2, 0, 1) or 0
			local qx, qy = ax + t * dx - px, ay + t * dy - py
			local d = math.sqrt(qx * qx + qy * qy)
			if d > bestD then best, bestD = k, d end
		end
		if best then
			keep[best] = true
			stack[#stack + 1] = { i, best }
			stack[#stack + 1] = { best, j }
		end
	end
	local out = {}
	for k = 1, n do
		if keep[k] then
			out[#out + 1] = pts[2 * k - 1]
			out[#out + 1] = pts[2 * k]
		end
	end
	return out
end
Mod.simplify = simplify

-- (r33, HUNT-55) the wishes riders pinned are shown only while Settings > Driving "Show what riders want" is on
local function watching()
	local d = W.db and W.db.drive
	return not (type(d) == "table" and type(d.opts) == "table" and d.opts.watchBounty == false)
end

local function placeWorld(name)
	local p = type(W.ExactPlace) == "function" and call(W.ExactPlace, name) or nil
	if type(p) ~= "table" and type(W.FindPlace) == "function" then p = call(W.FindPlace, name) end
	if type(p) ~= "table" then return nil end
	local cont, wx, wy = call(W.PlaceWorld, p)
	if not (N(cont) and N(wx) and N(wy)) then return nil end
	return N(cont), N(wx), N(wy), p
end

local function waitLine(d)
	local q = N(d.queue)
	if q == 0 then return W.L["No queue"] end
	if q then return W.Lf("%s in the queue", q) end
	return nil
end

-- The zeppelin towers (W.TAXI node ids): a crossing between two of them is a zeppelin, any other a boat
local ZEPPELIN = { [11] = true, [20] = true, [23] = true }

-- What the view shows as plain data, what its clicks do, and the drawing of it.
-- Tests: tests/v3_world/data_test.lua, tests/v3_world/screen_test.lua
-- [data]
-- A pin's click as an offer. A pin has no words of its own: its label is the tooltip's title.
local function pinOffer(e, label, tip, act, arg)
	local o = e.offer or {}
	e.offer = o
	o.label, o.tip, o.act, o.arg = label, tip, act, arg
end

local function at(e, cont, wx, wy) e.cont, e.wx, e.wy = cont, wx, wy end

-- A place on a continent this map draws: cont, wx, wy, the place; nil when it is unknown or elsewhere.
local function placeHere(name)
	local cont, wx, wy, p = placeWorld(name)
	if cont and WM.BOX[cont] then return cont, wx, wy, p end
end

-- Both continents, Kalimdor first. where: "here" (you are on it), "other", or "unknown" for both when the game can't say.
-- bounds and cal are what the map is laid out with (see layout and affineOf); calKey changes when cal does.
local function continentsOf(out, here)
	local list = out.continents or {}
	out.continents = list
	local FT = W.Mod("Core.FlightTimes")
	for i, cont in ipairs({ 1, 0 }) do
		local e = UI.ItemAt(list, i, cont)
		e.name = WM.BOX[cont].name
		e.where = here == nil and "unknown" or here == cont and "here" or "other"
		e.tone = here == cont and "accent" or "muted"
		local b = type(W.TAXI_BOUNDS) == "table" and W.TAXI_BOUNDS[cont] or nil
		e.bounds = type(b) == "table" and (e.bounds or { b[1], b[2], b[3], b[4] }) or nil
		local c = type(FT) == "table" and type(FT.MapCal) == "function" and call(FT.MapCal, cont) or nil
		local key = type(c) == "table" and ("%.9g %.9g %.9g %.9g %.9g %.9g"):format(c.a, c.b, c.c, c.d, c.e, c.f) or nil
		if key ~= e.calKey then e.calKey, e.cal = key, key and { a = c.a, b = c.b, c = c.c, d = c.d, e = c.e, f = c.f } or nil end
	end
end

local function forSide(n, s) return type(n) == "table" and type(n[5]) == "string" and n[5]:find(s, 1, true) ~= nil end

-- The part that only the side decides: lines (flight legs by id, then the crossings) and points (every flight master:
-- the map is cropped to all of them; shown: the ones your side uses). Made once a side.
local function staticOf(out, s)
	local lines, points = {}, {}
	out.lines, out.points, out.linesFor = lines, points, s
	local nodes = type(W.TAXI) == "table" and W.TAXI.nodes or {}
	for key in pairs(type(W.TAXI_PATHS) == "table" and W.TAXI_PATHS or {}) do
		local a, b = key:match("^(%d+):(%d+)$")
		local na, nb = nodes[tonumber(a or "")], nodes[tonumber(b or "")]
		if forSide(na, s) and forSide(nb, s) and WM.BOX[na[2]] then
			local pts = W.TaxiPath(key)
			if pts and #pts >= 4 then lines[#lines + 1] = { id = key, kind = "flight", cont = na[2], to = na[2], pts = pts } end
		end
	end
	table.sort(lines, function(x, y) return x.id < y.id end)
	local B = type(W.TAXI) == "table" and type(W.TAXI.boats) == "table" and W.TAXI.boats or {}
	for i = 1, #B - 2, 3 do
		local na, nb = nodes[B[i]], nodes[B[i + 1]]
		if B[i + 2] == s and forSide(na, s) and forSide(nb, s) and WM.BOX[na[2]] and WM.BOX[nb[2]] then
			lines[#lines + 1] = { id = B[i] .. "~" .. B[i + 1], kind = "boat", cont = na[2], to = nb[2],
				pts = { na[3], na[4], nb[3], nb[4] } }
		end
	end
	for id, n in pairs(nodes) do
		if WM.BOX[n[2]] then
			points[#points + 1] = { id = id, cont = n[2], wx = n[3], wy = n[4], place = n[1], shown = forSide(n, s) }
		end
	end
	table.sort(points, function(x, y) return x.id < y.id end)
end

-- Which pin each driver of the list belongs to: driver -> { id, cont, wx, wy }; none for a driver this map can't place.
-- At a place Wuber doesn't know, drivers share a pin when they stand within SPOT yards of the first of them by key. That
-- pin is named after the place (a second one there gets a number): who joins, leaves or walks a step does not change its id.
local SPOT = 70 -- (about a pixel)
local function pinsOf(list)
	local pinOf, loose, spots, named = {}, {}, {}, {}
	for _, d in ipairs(list) do
		if type(d) == "table" and S(d.dest) then
			local cont, wx, wy, p = placeWorld(d.dest)
			if not cont and d.mapID and d.x and d.y then cont, wx, wy = W.WorldPos(d.mapID, d.x, d.y) end
			if N(cont) and WM.BOX[cont] and N(wx) and N(wy) then
				pinOf[d] = { id = p and W.NormPlace(p.name) or nil, cont = cont, wx = wx, wy = wy }
				if not p then loose[#loose + 1] = d end
			end
		end
	end
	table.sort(loose, function(a, b) return a.key < b.key end)
	for _, d in ipairs(loose) do
		local me, shared = pinOf[d], nil
		for _, s in ipairs(spots) do
			if not shared and s.cont == me.cont and (s.wx - me.wx) ^ 2 + (s.wy - me.wy) ^ 2 <= SPOT ^ 2 then shared = s end
		end
		if not shared then
			local name = "at:" .. W.NormPlace(d.dest)
			named[name] = (named[name] or 0) + 1
			me.id = named[name] > 1 and name .. "#" .. named[name] or name
			spots[#spots + 1] = me
		end
		pinOf[d] = shared or me
	end
	return pinOf
end

local STATE_RANK = { open = 1, busy = 2 } -- (paused, or not known: 3)

-- One pin a place, for every driver the list shows (open, busy, paused).
local function driversOf(out)
	local list = type(UI.Drivers) == "function" and call(UI.Drivers) or nil
	if type(list) ~= "table" then list = {} end
	local pinOf, groups, order = pinsOf(list), {}, {}
	local quiet = type(W.DriverList) == "table" and W.DriverList.Quiet or nil -- (a very low fare leads nothing: no tag, no place's voice)
	for _, d in ipairs(list) do
		local pin = pinOf[d]
		if pin then
			local g = groups[pin.id]
			if not g then
				g = { id = pin.id, cont = pin.cont, wx = pin.wx, wy = pin.wy, weight = -1 } -- weight: of the strongest driver there
				groups[pin.id] = g
				order[#order + 1] = g
			end
			g[#g + 1] = d
			-- who speaks for the place: an open driver before a busy one before a paused one, then who is asked first (2.9.8: W.PickBefore),
			-- then the most prominent
			local v = type(UI.Prominence) == "function" and N((call(UI.Prominence, d, list))) or 0
			local low = type(quiet) == "function" and call(quiet, d) == true
			if d.state == "open" then v = v + (low and 500 or 1000) end
			local first = not g.best
			if g.best then
				local rd, rb = STATE_RANK[d.state] or 3, STATE_RANK[g.best.state] or 3
				if rd ~= rb then first = rd < rb else first = W.PickBefore(d, g.best) end
				if first == nil then first = v > g.voice end
			end
			if first then g.best, g.voice, g.quiet = d, v, low end
			if v > g.weight then g.weight = v end
		end
	end
	-- the three strongest places get a price tag, whoever speaks for them (the drawing leaves one out where it would cover something)
	table.sort(order, function(a, b)
		if a.weight ~= b.weight then return a.weight > b.weight end
		local pa, pb = W.OrderPrice(a.best), W.OrderPrice(b.best) -- (2.9.6: a lowered price settles first)
		if pa ~= pb then return pa < pb end
		return a.id < b.id
	end)
	for rank, g in ipairs(order) do g.rank = rank end
	table.sort(order, function(a, b) return a.id < b.id end)
	local function fare(d) return W.GuildRideWith(d) and W.L["On the house"] or money(d.price) end
	local pins, n = out.drivers or {}, #order -- (every place that has a driver: one left out would look as if nobody were there)
	out.drivers = pins
	for i = 1, n do
		local g = order[i]
		local e, d, open = UI.ItemAt(pins, i, g.id), g.best, g.best.state == "open"
		at(e, g.cont, g.wx, g.wy)
		e.key, e.place, e.state, e.price = d.key, d.dest, d.state, N(d.price) or 0
		e.tone, e.dim = d.creator and "gold" or open and "accent" or "muted", not open
		e.crown = d.creator and "creator" or d.vig and "vig" or nil
		e.count = #g > 1 and tostring(#g) or nil
		e.quiet = g.quiet or nil
		e.tag = g.rank <= WM.TAGS and not g.quiet and fare(d) or nil
		local lines = {}
		for _, o in ipairs(g) do
			local wait = o.state == "open" and waitLine(o)
			lines[#lines + 1] = o.short .. " · " .. fare(o)
				.. (o.state == "paused" and W.L[" · paused"] or o.state ~= "open" and W.L[" · busy"] or wait and " · " .. wait or "")
		end
		-- (3.0.2) several drivers: the click opens the place's list, never the page of the one who speaks for it
		local many = #g > 1
		lines[#lines + 1] = many and W.L["Click to see every driver here."] or open and W.Lf("Click to book %s.", d.short) or W.L["Click to see this driver."]
		pinOffer(e, W.Lf("To %s", W.PlaceLabel(d.dest)), table.concat(lines, "\n"), many and "place" or "driver", many and d.dest or d.key)
	end
	UI.CutAfter(pins, n)
end

-- Your own pin while riders can see you as a driver (never for a private beacon: b.only).
local function ownOf(out)
	local b = type(W.DriverBeacon) == "function" and call(W.DriverBeacon) or nil
	local cont, wx, wy
	if type(b) == "table" and not b.only then
		if S(b.dest) then cont, wx, wy = placeWorld(b.dest) end
		if not cont and N(b.mapID) and N(b.x) and N(b.y) then cont, wx, wy = W.WorldPos(b.mapID, b.x, b.y) end
	end
	if not (N(cont) and WM.BOX[cont]) then out.own = nil return end
	local e = out.own or { id = "own" }
	out.own = e
	at(e, cont, wx, wy)
	e.tag = W.L["You"]
	pinOffer(e, W.L["You, as a driver"], W.Lf("Riders see you in %s for %s.", W.PlaceLabel(S(b.destShown) or S(b.dest)) or W.L["your place"],
		money(N(b.price) or 0)) .. " " .. W.L["You can't book yourself. Click to open the Drive tab."], "drive")
end

-- The wishes ("bounties"): one coin a place. others: riders beside you; mine: you want to go there too.
local function mineTip(e) return e.mine and W.L["You asked for it. "] or "" end
local function wishesOf(out)
	local list, n = out.wishes or {}, 0
	out.wishes = list
	local function add(place, riders, mine)
		local cont, wx, wy, p = placeHere(place)
		if not cont then return end
		local id = W.NormPlace(p.name)
		for i = 1, n do
			if list[i].id == id then
				list[i].others, list[i].mine = list[i].others + (mine and 0 or riders), list[i].mine or mine
				return
			end
		end
		if n >= WM.COINS then return end
		n = n + 1
		local e = UI.ItemAt(list, n, id)
		at(e, cont, wx, wy)
		e.place, e.others, e.mine = place, mine and 0 or riders, mine
	end
	local B = type(W.Bounty) == "table" and W.Bounty or {}
	local wanted = watching() and type(B.Demand) == "function" and call(B.Demand) or nil
	for _, w in ipairs(type(wanted) == "table" and wanted or {}) do
		if type(w) == "table" and S(w.place) then add(S(w.place), N(w.riders) or 1, false) end
	end
	local my = type(B.Mine) == "function" and call(B.Mine) or nil
	if type(my) == "table" and S(my.place) then add(S(my.place), 1, true) end
	UI.CutAfter(list, n)
	for _, e in ipairs(list) do
		e.count = tostring(math.min(99, e.others + (e.mine and 1 or 0)))
		e.title = W.Lf("Wanted: %s", W.PlaceLabel(e.place))
		e.tip = mineTip(e)
			.. (e.others == 1 and W.L["1 rider wants to go here. "] or e.others > 1 and W.Lf("%s riders want to go here. ", e.others) or "")
			.. W.L["Nothing is paid now."]
	end
end

-- The flight you would take, leg by leg in world yards; nil without a place to go or a way there. A crossing's first point
-- is on cont, its last on to. crossing: the id of the first leg over the sea, with the words for the arrow at the cut.
local function routeOf(out, from, to)
	local ids = to and type(W.FlightRoute) == "function" and call(W.FlightRoute, from, to) or nil
	if type(ids) ~= "table" then out.route = nil return end
	local nodes = type(W.TAXI) == "table" and W.TAXI.nodes or {}
	local r, id = out.route or { legs = {} }, table.concat(ids, ">")
	local n = r.id == id and #r.legs or 0 -- (the same way as last time: its legs stand)
	for i = 1, r.id == id and 0 or #ids - 1 do
		local a, b = ids[i], ids[i + 1]
		local na, nb = nodes[a], nodes[b]
		if na and nb and WM.BOX[na[2]] and WM.BOX[nb[2]] then
			local p = type(W.TaxiPath) == "function" and W.TaxiPath(math.min(a, b) .. ":" .. math.max(a, b)) or nil
			local pts
			if p then
				pts = {}
				for k = 1, #p - 1, 2 do
					local q = a > b and #p - #p % 2 - k or k -- (a saved path runs from the lower id to the higher)
					pts[k], pts[k + 1] = p[q], p[q + 1]
				end
			else
				pts = { na[3], na[4], nb[3], nb[4] }
			end
			if #pts >= 4 then
				n = n + 1
				local e = UI.ItemAt(r.legs, n, a .. ":" .. b)
				e.kind = p and "flight" or (ZEPPELIN[a] and ZEPPELIN[b]) and "zeppelin" or "boat"
				e.cont, e.to, e.pts = na[2], nb[2], pts
			end
		end
	end
	UI.CutAfter(r.legs, n)
	if n == 0 then out.route = nil return end
	out.route = r
	r.id = id
	local SeaMod = W.Mod("UI.Rider.SeaRoute")
	local split = type(SeaMod) == "table" and SeaMod.Split(r.legs, r.legs[1].cont) or {}
	r.crossing = split.cross and split.cross.id or nil
	r.onward = split.cross and (split.word == "zeppelin" and W.L["continues by zeppelin"] or W.L["continues by boat"]) or nil
end

-- (a flight master's words when you point at one)
local function nodeTip() return W.L["A flight master."] end

-- Mod.Data(arg, out) -> out: all the world view shows, in words and world yards (cont 1 Kalimdor, 0 the Eastern Kingdoms;
-- wx north, wy west). Where a yard falls in the pane, and what gives way to what, is the drawing's (Project, spread).
-- arg: { route = { from =, to = }, focus = place name, mode = "here" | "world" }, each optional. mode is for a pane told what
-- to show (a tip's "Show me"); without it the player's saved pick counts.
--   mode; views   the Here/World control: { id, on, offer }
-- and while mode is "world" (nil otherwise):
--   continents    { id, name, where, tone, bounds, cal, calKey }
--   side          "H" or "A" (unknown counts as Horde); lines { id, kind, cont, to, pts } and points { id, cont, wx, wy, place,
--                 shown, title, tip }: their number and places change only with side
--   drivers       { id, cont, wx, wy, key, place, state, price, tone, dim, crown, count, quiet, tag,
--                 offer }
--   own, me       your pin as a driver { cont, wx, wy, tag, offer }; where you stand { cont, wx, wy }
--   wishes        { id, cont, wx, wy, place, count, others, mine, title, tip }
--   route         { id, legs = { id, kind, cont, to, pts }, crossing, onward }
--   focus         { id, cont, wx, wy, wish }: the ringed place; id as in drivers and wishes, wish: a coin lies there
--   legend        { id, text }
function Mod.Data(arg, out)
	arg, out = type(arg) == "table" and arg or {}, out or {}
	local mode = arg.mode
	if mode ~= "here" and mode ~= "world" then mode = Mod.Wanted() end
	out.mode = mode
	local V = out.views or {}
	out.views = V
	for i, id in ipairs({ "here", "world" }) do
		local e = UI.ItemAt(V, i, id)
		e.on = id == mode
		pinOffer(e, id == "here" and W.L["Here"] or W.L["World"], id == "here" and W.L["The zone you're in, with drivers near you."]
			or W.L["Both continents: flight routes, drivers and wanted places."], "view", id)
	end
	if mode == "here" then
		out.continents, out.side, out.lines, out.points, out.linesFor, out.legend = nil, nil, nil, nil, nil, nil
		out.drivers, out.own, out.wishes, out.me, out.route, out.focus = nil, nil, nil, nil, nil, nil
		return out
	end
	continentsOf(out, hereCont())
	local known = side()
	out.side = known or "H"
	if out.linesFor ~= out.side then staticOf(out, out.side) end
	for _, e in ipairs(out.points) do
		if e.shown then e.title, e.tip = W.PlaceLabel(e.place), nodeTip() end
	end
	driversOf(out)
	ownOf(out)
	wishesOf(out)
	local cont, wx, wy = W.WorldPos(W.MyPosition())
	if N(cont) and WM.BOX[cont] and N(wx) and N(wy) then
		out.me = out.me or { id = "me" }
		at(out.me, cont, wx, wy)
	else
		out.me = nil
	end
	local r = type(arg.route) == "table" and arg.route or {}
	routeOf(out, S(r.from), S(r.to))
	local to = S(arg.focus) or S(r.to)
	local fc, fx, fy, fp
	if to then fc, fx, fy, fp = placeHere(to) end
	if fc then
		local f = out.focus or {}
		out.focus = f
		f.id = W.NormPlace(fp.name)
		at(f, fc, fx, fy)
		f.wish = false
		for _, w in ipairs(out.wishes) do if w.id == f.id then f.wish = true end end
	else
		out.focus = nil
	end
	local L = out.legend or {}
	out.legend = L
	UI.ItemAt(L, 1, "flight").text = W.L["Flight"]
	UI.ItemAt(L, 2, "boat").text = known == "H" and W.L["Boat or zeppelin"] or W.L["Boat"]
	UI.ItemAt(L, 3, "driver").text = W.L["Driver"]
	UI.ItemAt(L, 4, "bounty").text = W.L["Wanted"]
	return out
end

-- [acts]
Mod.Acts = {
	-- the Here/World control: the pick is saved for the whole account
	view = function(mode)
		if mode ~= "here" and mode ~= "world" then return false, "view" end
		if type(W.db) ~= "table" then return false, "saved" end
		W.db.mapView = mode
		return true
	end,
	-- a driver's pin: her page. Books nothing
	-- said: her key, or what the pin said (Mod.Shown of UI.Rider.Cards): the page says it first when that is not true any more
	driver = function(said)
		local key = said
		if type(said) == "table" then key = said.key end
		if not S(key) then return false, "driver" end
		local d = UI.Driver(key)
		if d and d.state ~= "paused" then -- (a paused one's page asks nobody)
			local Cards = W.Mod("UI.Rider.Cards")
			return Cards.Acts.open(Cards.StillShown(type(said) == "table" and said or nil, d))
		end
		UI.Picked("request") -- (the driver on the next page's button is this one: the player chose)
		if UI.Show("confirm", key) == false then return false, "closed" end
		return true
	end,
	-- a pin of several drivers: the list of that place
	place = function(place)
		if not S(place) then return false, "place" end
		if UI.Show("book", place) == false then return false, "closed" end
		return true
	end,
	-- your own pin
	drive = function()
		if UI.SelectTab("Drive") == false then return false, "closed" end
		return true
	end,
}
-- [draw]
-- a colour of the look (T.LOOKS, "map.*") as numbers, at a part of its strength
local function shade(name, k)
	local r, g, b, a = T.RGB(T.Look(name))
	return { r, g, b, a * (k or 1) }
end

local function newPool(parent, kind, layer)
	return { parent = parent, kind = kind, layer = layer or "ARTWORK", list = {}, used = 0 }
end

local function take(pool)
	pool.used = pool.used + 1
	local t = pool.list[pool.used]
	if not t then
		if pool.kind == "line" then
			t = pool.parent:CreateLine(nil, pool.layer)
		else
			t = pool.parent:CreateTexture(nil, pool.layer)
		end
		pool.list[pool.used] = t
	end
	t:Show()
	return t
end

local function release(pool, from)
	for i = (from or 0) + 1, #pool.list do pool.list[i]:Hide() end
	pool.used = from or 0
end

-- A line of the data in the pane, simplified: a crossing starts on one continent and ends on the other.
local function polyline(e, eps)
	local V, pts, n = views(), {}, #e.pts
	for i = 1, n - 1, 2 do
		local x, y = toPane(V[i > 1 and i == n - 1 and e.to or e.cont], e.pts[i], e.pts[i + 1])
		if x then pts[#pts + 1], pts[#pts + 2] = x, y end
	end
	return simplify(pts, eps)
end

-- One polyline into pool, colour = { r, g, b, a }. solid: whole. Else dashed: Lines carry the dash phase in their texcoords. A client
-- without Lines gets dash sprites every `spacing` px (rotated when it can), else dots.
local function drawPolyline(wm, pool, pts, colour, thick, period, spacing, solid)
	local phase = 0
	for i = 1, #pts - 3, 2 do
		local x1, y1, x2, y2 = pts[i], pts[i + 1], pts[i + 2], pts[i + 3]
		local dx, dy = x2 - x1, y2 - y1
		local len = math.sqrt(dx * dx + dy * dy)
		if len > 0 then
			if wm.hasLines then
				local l = take(pool)
				l:SetStartPoint("TOPLEFT", wm.view, x1, -y1)
				l:SetEndPoint("TOPLEFT", wm.view, x2, -y2)
				Try(l, "SetThickness", thick)
				if solid then
					l:SetVertexColor(1, 1, 1, 1)
					l:SetAlpha(1)
					l:SetColorTexture(colour[1], colour[2], colour[3], colour[4])
				else
					l:SetTexture(T.MEDIA .. "dash", "REPEAT", "CLAMP")
					l:SetTexCoord(phase, phase + len / period, 0, 1)
					-- (a line used again keeps strength 1 in its colour; the line's own is the region's)
					l:SetVertexColor(colour[1], colour[2], colour[3], 1)
					l:SetAlpha(colour[4])
				end
				l.wuberPhase = phase
				phase = (phase + len / period) % 1
			else
				local step = solid and math.max(2, spacing / 3) or spacing
				local at = (phase * step) % step
				while at <= len and pool.used < WM.BUDGET - #wm.tiles - 1 do
					local d = take(pool)
					d:ClearAllPoints()
					d:SetPoint("CENTER", wm.view, "TOPLEFT", x1 + dx * at / len, -(y1 + dy * at / len))
					if wm.canRotate and not solid then
						d:SetTexture(T.MEDIA .. "dash")
						d:SetTexCoord(0, 0.5, 0, 1)
						d:SetSize(6, math.max(1, thick + 0.5))
						d:SetRotation(math.atan2(-dy, dx))
					else
						d:SetTexture(T.MEDIA .. "circle")
						d:SetTexCoord(0, 1, 0, 1)
						d:SetSize(solid and thick + 1 or 2, solid and thick + 1 or 2)
					end
					d:SetVertexColor(colour[1], colour[2], colour[3], colour[4])
					at = at + step
				end
				phase = ((at - len) / step) % 1
			end
		end
	end
end

---------------------------------------------------------------------------
-- The land
---------------------------------------------------------------------------

-- a gradient on a piece of art or haze, tinted: strength a0 at its left or lower edge, a1 at the other
local function melt(t, way, c, a0, a1)
	if type(CreateColor) == "function" and t.SetGradient
		and pcall(t.SetGradient, t, way, CreateColor(c[1], c[2], c[3], a0), CreateColor(c[1], c[2], c[3], a1)) then return end
	t:SetVertexColor(c[1], c[2], c[3], (a0 + a1) / 2)
end

-- where one continent's art is drawn in the pane: to the card's own edges and, at the cut, a little into the other's sea
local function windowOf(L, both)
	local R, art, left = WM.AREA, L.art, WM.BOX[L.cont].left
	local k = L.w / ((L.u1 - L.u0) * art.lw)
	local ax, ay = L.x - L.u0 * art.lw * k, L.y - L.v0 * art.lh * k
	local top, foot = WM.CARD.y + 1, KitMod.BodyH() - WM.CARD.foot - 1
	local x0, x1 = R.x + 1, R.x + R.w - 1
	local seam = left and L.x + L.w or L.x
	local s0, s1 = seam - WM.SEAM / 2, seam + WM.SEAM / 2
	if both then
		if left then x1 = s1 else x0 = s0 end
	end
	return { x0 = math.max(x0, ax), x1 = math.min(x1, ax + art.lw * k), y0 = math.max(top, ay), y1 = math.min(foot, ay + art.lh * k),
		k = k, ax = ax, ay = ay, s1 = both and not left and s1 or nil }
end

-- the strips the art is cut into, { from, to, strength at from, strength at to }: whole in the middle, melting at both ends
local function strips(a, b, long, first, last)
	local out, m = {}, math.min(long, (b - a) / 2)
	if first then out[1] = { a, a + m, 0, 1 } end
	out[#out + 1] = { first and a + m or a, last and b - m or b, 1, 1 }
	if last then out[#out + 1] = { b - m, b, 1, 0 } end
	return out
end

local function placeLand(wm)
	local kind = probe(wm.view)
	local V = views()
	local both = V[1] ~= nil and V[0] ~= nil
	for cont, box in pairs(wm.boxes) do
		local L = V[cont]
		local art = L and L.art
		local n, tint = 0, shade(L and L.focus and "map.here" or CACHE.focus ~= nil and "map.other" or "map.unknown")
		-- one piece of one tile: px, py the piece in the pane, tx, ty the tile's corner
		local function piece(w, i, x0, x1, y0, y1, way, a0, a1)
			local col, row = (i - 1) % art.cols, math.floor((i - 1) / art.cols)
			local tx, ty, tw, th = w.ax + col * art.tw * w.k, w.ay + row * art.th * w.k, art.tw * w.k, art.th * w.k
			local l, r, t, b = math.max(x0, tx), math.min(x1, tx + tw), math.max(y0, ty), math.min(y1, ty + th)
			if r - l < 0.01 or b - t < 0.01 then return end
			n = n + 1
			local p = box.tiles[n]
			if not p then
				-- (the right-hand continent over the left one, into whose sea it melts)
				p = wm.landLayer:CreateTexture(nil, "BORDER", nil, WM.BOX[cont].left and 0 or 1)
				Try(p, "SetDesaturated", true)
				box.tiles[n] = p
				wm.tiles[#wm.tiles + 1] = p
			end
			p:SetTexture(art.files[i])
			p:SetTexCoord((l - tx) / tw, (r - tx) / tw, (t - ty) / th, (b - ty) / th)
			p:ClearAllPoints()
			p:SetPoint("TOPLEFT", wm.view, "TOPLEFT", l, -t)
			p:SetSize(r - l, b - t)
			-- the strength at this piece's own ends
			if way == "HORIZONTAL" then
				melt(p, way, tint, WM.ART_ALPHA * (a0 + (a1 - a0) * (l - x0) / (x1 - x0)), WM.ART_ALPHA * (a0 + (a1 - a0) * (r - x0) / (x1 - x0)))
			else
				melt(p, "VERTICAL", tint, WM.ART_ALPHA * (a0 + (a1 - a0) * (b - y0) / (y1 - y0)), WM.ART_ALPHA * (a0 + (a1 - a0) * (t - y0) / (y1 - y0)))
			end
			p:Show()
		end
		if art then
			local w = windowOf(L, both)
			local down = strips(w.y0, w.y1, WM.MELT, true, true)
			for i = 1, art.cols * art.rows do
				for _, d in ipairs(down) do
					piece(w, i, w.s1 or w.x0, w.x1, d[1], d[2], "VERTICAL", d[3], d[4])
					if w.s1 then
						-- the strip over the other's sea melts sideways; where it melts both ways, in a few steps
						local steps = d[3] == d[4] and 1 or WM.STEPS
						for q = 1, steps do
							local a, b = d[1] + (d[2] - d[1]) * (q - 1) / steps, d[1] + (d[2] - d[1]) * q / steps
							local mid = d[3] + (d[4] - d[3]) * (q - 0.5) / steps
							piece(w, i, w.x0, w.s1, a, b, "HORIZONTAL", 0, mid)
						end
					end
				end
			end
			-- the haze over the art's own lettering
			local h = WM.HAZE
			local c, from, to = { tint[1] * h.tone, tint[2] * h.tone, tint[3] * h.tone }, w.s1 or w.x0, w.s1 and w.x1 or both and w.x1 - WM.SEAM or w.x1
			local mid, half, y = h[cont][1], h[cont][2], w.ay
			local a, b = y + (mid - half) * art.lh * w.k, y + (mid + half) * art.lh * w.k
			for q, d in ipairs({ { a - h.soft, a, 0, 1 }, { a, b, 1, 1 }, { b, b + h.soft, 1, 0 } }) do
				local t = box.haze[q]
				if not t then
					t = wm.landLayer:CreateTexture(nil, "BORDER", nil, 2)
					t:SetColorTexture(1, 1, 1, 1)
					box.haze[q] = t
				end
				t:ClearAllPoints()
				t:SetPoint("TOPLEFT", wm.view, "TOPLEFT", from, -d[1])
				t:SetSize(math.max(1, to - from), math.max(1, d[2] - d[1]))
				melt(t, "VERTICAL", c, h.alpha * d[4], h.alpha * d[3])
			end
		end
		for i = n + 1, #box.tiles do box.tiles[i]:Hide() end
		for _, t in ipairs(box.haze) do t:SetShown(art ~= nil) end
	end
	wm.kind = kind
end

-- The names at the card's top, each over its own land: bright and bold where you are, quiet otherwise.
local NAME_FIELDS = { "name", "where" }
local function placeNames(wm, d)
	local V = views()
	wm.labelRects = {}
	for _, e in ipairs(d.continents) do
		local box = wm.boxes[e.id]
		local fs, left = box.label, WM.BOX[e.id].left
		if T.Changed(box, e, NAME_FIELDS) then
			local here = e.where == "here"
			T.SetFont(fs, "sub", here and "bold" or "medium")
			fs:SetTextColor(T.RGB(here and "white" or "quiet"))
			fs:SetText(e.name)
		end
		local w, h = math.ceil(T.FlowNeed(fs)) + 2, T.DrawnSize("sub") + 4
		local x = left and WM.AREA.x + WM.INSET or WM.AREA.x + WM.AREA.w - WM.INSET - w
		fs:SetWidth(w)
		T.PlaceOnce(fs, "TOPLEFT", wm.view, "TOPLEFT", x, -(WM.CARD.y + 11))
		fs:SetShown(V[e.id] ~= nil)
		if V[e.id] then wm.labelRects[e.id] = { x, WM.CARD.y + 11, w, h } end
	end
end

---------------------------------------------------------------------------
-- What stands still: the land, every line of your side, the flight masters
---------------------------------------------------------------------------

local function segments(list)
	local n = 0
	for _, r in ipairs(list) do n = n + #r.pts / 2 - 1 end
	return n
end

local NODE_FIELDS = { "id", "title", "tip" }
local function nodeFor(wm, i)
	local b = wm.nodes[i]
	if b then return b end
	b = CreateFrame("Button", nil, wm.nodeLayer)
	b:SetSize(WM.NODE_HIT, WM.NODE_HIT)
	b.dot = T.Circle(b, 4, "white", "ARTWORK")
	b.dot:SetAlpha(0.6)
	wm.nodes[i] = b
	return b
end

local function drawStatic(wm, d)
	local calm = d.route ~= nil
	-- another arrangement of the continents is another views table; a new look or theme clears staticFor
	if wm.staticFor == d.side and wm.staticViews == views() and wm.staticCalm == calm then return end
	wm.staticFor, wm.staticViews, wm.staticCalm = d.side, views(), calm
	placeLand(wm)
	release(wm.lines)
	release(wm.dots)
	-- fewer points until the budget holds
	local V, eps, list = views(), WM.EPS, nil
	for _ = 1, 8 do
		list = {}
		for _, e in ipairs(d.lines) do
			if V[e.cont] and V[e.to] then
				local pts = polyline(e, eps)
				if #pts >= 4 then list[#list + 1] = { pts = pts, kind = e.kind } end
			end
		end
		if not wm.hasLines or segments(list) + #wm.tiles <= WM.BUDGET - 40 then break end
		eps = eps * 2
	end
	local spacing = WM.SPACING
	if not wm.hasLines then
		local total = 0
		for _, r in ipairs(list) do
			for i = 1, #r.pts - 3, 2 do
				total = total + math.sqrt((r.pts[i + 2] - r.pts[i]) ^ 2 + (r.pts[i + 3] - r.pts[i + 1]) ^ 2)
			end
		end
		spacing = math.max(spacing, total / math.max(1, WM.BUDGET - #wm.tiles - 40))
	end
	local pool = wm.hasLines and wm.lines or wm.dots
	local k = calm and WM.REST or WM.CALM
	local flight, crossing = shade("map.flight", k), shade("map.crossing", k)
	for _, r in ipairs(list) do
		if r.kind == "boat" then
			drawPolyline(wm, pool, r.pts, crossing, WM.BOAT_THICK, WM.BOAT_PERIOD, spacing * 1.5)
		else
			drawPolyline(wm, pool, r.pts, flight, WM.THICK, WM.PERIOD, spacing, wm.hasLines)
		end
	end
	wm.routeCount = #list
	local i = 0
	for _, e in ipairs(d.points) do
		local x, y = toPane(e.shown and V[e.cont] or nil, e.wx, e.wy)
		if x then
			i = i + 1
			local b = nodeFor(wm, i)
			b.at = { x, y }
			T.PlaceOnce(b.dot, "CENTER", wm.view, "TOPLEFT", x, -y) -- (the button itself: freeNodes)
			if T.Changed(b, e, NODE_FIELDS) then T.Tip(b, e.title, e.tip) end
			b:Show()
		end
	end
	for q = i + 1, #wm.nodes do wm.nodes[q]:Hide() end
end

---------------------------------------------------------------------------
-- What gives way to what. A rect is { x, y, w, h } in the pane
---------------------------------------------------------------------------

-- (round 31) pins of places so close that they would overlap (Ratchet and the Crossroads) are pushed apart, each half the overlap
-- on the axis that needs less, until none overlaps; a pin that moved stays inside its continent's box. The list's own order: the
-- same drivers give the same picture. The pin of the ringed place (fixed) never moves: the other one moves all of it instead.
local function spread(gs)
	local D = WM.PIN
	for _ = 1, 16 do
		local moved = false
		for i = 1, #gs - 1 do
			for j = i + 1, #gs do
				local a, b = gs[i], gs[j]
				local dx, dy = b.x - a.x, b.y - a.y
				local ox, oy = D - math.abs(dx), D - math.abs(dy)
				if ox > 0 and oy > 0 then
					local share = (a.fixed or b.fixed) and 1 or 0.5
					local mx, my = 0, 0
					if ox <= oy then mx = (dx < 0 and -1 or 1) * (ox * share + 0.5) else my = (dy < 0 and -1 or 1) * (oy * share + 0.5) end
					if not a.fixed then a.x, a.y, a.moved = a.x - mx, a.y - my, true end
					if not b.fixed then b.x, b.y, b.moved = b.x + mx, b.y + my, true end
					moved = true
				end
			end
		end
		for _, g in ipairs(gs) do
			local bx, by, bw, bh = Mod.Box(g.cont)
			if g.moved and bx then
				g.x = clamp(g.x, bx + D / 2, bx + bw - D / 2)
				g.y = clamp(g.y, by + D, by + bh - D / 2)
			end
		end
		if not moved then break end
	end
end

local function clearOf(keep, r, own)
	for _, k in ipairs(keep) do
		if k ~= own and r[1] < k[1] + k[3] and k[1] < r[1] + r[3] and r[2] < k[2] + k[4] and k[2] < r[2] + r[4] then return false end
	end
	return true
end

local function inside(r, x, y, w, h)
	return r[1] >= x and r[1] + r[3] <= x + w and r[2] >= y and r[2] + r[4] <= y + h
end

-- the first of these places (each { rect }) that is clear of everything in keep and lies in the room
local function firstClear(keep, places, own, x, y, w, h)
	for _, p in ipairs(places) do
		if inside(p[1], x, y, w, h) and clearOf(keep, p[1], own) then return p end
	end
end

-- a pin hangs over its spot: its picture stands from about 20 over it to 2 under it, and its crown over that
local function pinRect(x, y, crown)
	local up = crown and WM.CROWN - WM.CROWN_SIT or 0
	return { x - WM.PIN / 2 + 2, y - WM.PIN + WM.PIN_FOOT - up, WM.PIN - 4, WM.PIN + up }
end
-- the room of a tag, with air round it: two tags never touch
local function aired(r) return { r[1] - WM.TAG_AIR, r[2] - WM.TAG_AIR, r[3] + 2 * WM.TAG_AIR, r[4] + 2 * WM.TAG_AIR } end

---------------------------------------------------------------------------
-- Pins, coins, you
---------------------------------------------------------------------------

local function onPin(self)
	local o = self.wuberShown and self.wuberShown.offer
	if not o then return end
	UI.Act(Mod, o.act, o.act == "driver" and self.said or o.arg)
end
local function tipTitle(self) return self.wuberShown and self.wuberShown.offer.label end
local function tipText(self) return self.wuberShown.offer.tip end

local function newPin(wm, level)
	local p = CreateFrame("Button", nil, wm.pinLayer)
	p:SetSize(WM.PIN, WM.PIN) -- (it stands over its spot, as its picture does: see placePin)
	p:SetFrameLevel((N(wm.pinLayer:GetFrameLevel()) or 0) + level)
	-- (an edge and a middle in the page's own ground: it stands out from land of any colour)
	p.edge = T.Icon(p, "pin", WM.PIN + 4, "card", "BACKGROUND")
	p.icon = T.Icon(p, "pin", WM.PIN, "accent", "BORDER")
	p.icon:SetPoint("BOTTOM", p, "BOTTOM", 0, 0)
	p.edge:SetPoint("CENTER", p.icon, "CENTER", 0, 0)
	p.middle = T.Circle(p, 8, "card", "ARTWORK")
	p.middle:SetPoint("CENTER", p.icon, "CENTER", 0, 2)
	p:RegisterForClicks("LeftButtonUp")
	safeScript(p, "OnClick", onPin)
	T.Press(p)
	T.Tip(p, tipTitle, tipText)
	return p
end

-- a pin's foot is PIN_FOOT under its spot
local function placePin(wm, p, x, y) T.PlaceOnce(p, "BOTTOM", wm.view, "TOPLEFT", x, -(y + WM.PIN_FOOT)) end

-- (what belongs to a pin but stands outside it is the layer's, over every pin)
local function newTag(wm, colour)
	local tag = T.Tag(wm.pinLayer, "", { h = WM.TAG_H, size = WM.TAG_SIZE, pad = 7, fill = "card", text = colour })
	tag:SetFrameLevel((N(wm.pinLayer:GetFrameLevel()) or 0) + 7)
	T.LookAgain(wm, Mod.Refresh)
	return tag
end

-- its width with these words. Asked at each draw: the words are wider once the game has loaded their font, or in another text size.
local function tagWidth(tag, words)
	tag:SetTag(words)
	return N(tag:GetWidth()) or 40
end

-- the crown over a pin: the creator's, or a VIG's; made when first needed
local function crownOf(wm, p, field, on, key, look)
	if on and not p[field] then
		p[field] = T.Crown(wm.pinLayer, WM.CROWN, key, look)
		if p[field] then p[field]:SetPoint("BOTTOM", p.icon, "TOP", 0, -WM.CROWN_SIT) end
	end
	if p[field] then p[field]:SetShown(on) end
end

local function hidePin(p)
	p:Hide()
	for _, k in ipairs({ "tag", "crown", "vigCrown" }) do if p[k] then p[k]:Hide() end end
	T.Forget(p) -- (shown again, it asks for its crown again)
end

local PIN_FIELDS = { "id", "key", "tone", "dim", "crown", "count", "tag", "offer" }
local function pinFor(wm, i, e)
	local p = wm.pins[i]
	if not p then
		p = newPin(wm, 4) -- (round 13, I21) above the coins
		p.count = T.Text(p, "caption", "ink", "CENTER", "bold", "OVERLAY")
		p.count:SetPoint("CENTER", p.icon, "CENTER", 0, 2)
		wm.pins[i] = p
	end
	if T.Changed(p, e, PIN_FIELDS) then
		p.key = e.key
		local d = UI.Driver(e.key)
		p.said = W.Mod("UI.Rider.Cards").Shown(p.said, { key = e.key, price = e.price, dest = e.place, raw = d and d.raw }) -- (what its tip says of her)
		p.icon:SetVertexColor(T.RGB(e.tone, e.dim and 0.8 or 1))
		p.count:SetText(e.count or "")
		-- (several drivers: the pin is whole and carries their number)
		p.middle:SetVertexColor(T.RGB(e.count and e.tone or "card"))
		crownOf(wm, p, "crown", e.crown == "creator", e.key)
		crownOf(wm, p, "vigCrown", e.crown == "vig", e.key, "gold")
		if e.tag then
			p.tag = p.tag or newTag(wm, "gold")
		end
	end
	return p
end

local COIN_FIELDS = { "id", "count", "title", "tip" }
local function coinFor(wm, i, e)
	local c = wm.coins[i]
	if not c then
		c = CreateFrame("Frame", nil, wm.pinLayer)
		c:SetSize(WM.COIN, WM.COIN)
		-- (round 13, I21) under the driver pins: a coin never hides a pin
		c:SetFrameLevel((N(wm.pinLayer:GetFrameLevel()) or 0) + 1)
		-- (a round edge with the number in it, in colours that read on land of any theme)
		for i, part in ipairs({ { 2, "card", "BACKGROUND" }, { 0, "quiet", "BORDER" }, { -3, "card", "ARTWORK" } }) do
			local disc = T.Circle(c, WM.COIN + part[1], part[2], part[3])
			disc:SetPoint("CENTER", c, "CENTER")
			if i == 2 then c.icon = disc end
		end
		c.count = T.Text(c, "caption", "white", "CENTER", "bold", "OVERLAY")
		c.count:SetPoint("CENTER", c, "CENTER", 0, 0)
		c:EnableMouse(true) -- (AUD-150) a tooltip needs the mouse; the coin is not clickable
		wm.coins[i] = c
	end
	if T.Changed(c, e, COIN_FIELDS) then
		c.count:SetText(e.count)
		T.Tip(c, e.title, e.tip)
	end
	return c
end

-- The coins; at[id] = where one lies, and what must keep off it. Each beside its place, where it lies under no pin, yours too (or
-- where it is covered least).
local BESIDE = { { 9, -9 }, { -9, -9 }, { 14, -8 }, { -14, -8 }, { 19, 0 }, { -19, 0 }, { 14, 8 }, { -14, 8 } }
local function covered(pins, x, y)
	local sum, h = 0, WM.COIN / 2
	for _, g in ipairs(pins) do
		local r = g.rect
		local w, t = math.min(x + h, r[1] + r[3]) - math.max(x - h, r[1]), math.min(y + h, r[2] + r[4]) - math.max(y - h, r[2])
		if w > 0 and t > 0 then sum = sum + w * t end
	end
	return sum
end
local function drawWishes(wm, d, keep, pins)
	local n, at = 0, {}
	for _, e in ipairs(d.wishes) do
		local x, y = Mod.Project(e.cont, e.wx, e.wy)
		if x then
			n = n + 1
			local c = coinFor(wm, n, e)
			local best, least
			for _, o in ipairs(BESIDE) do
				local under = covered(pins, x + o[1], y + o[2])
				if not least or under < least - 1 then best, least = o, under end
			end
			x, y = x + best[1], y + best[2]
			at[e.id] = { x, y }
			T.PlaceOnce(c, "CENTER", wm.view, "TOPLEFT", x, -y)
			keep[#keep + 1] = { x - WM.COIN / 2, y - WM.COIN / 2, WM.COIN, WM.COIN }
			c:Show()
		end
	end
	for i = n + 1, #wm.coins do wm.coins[i]:Hide() end
	wm.coinCount, wm.coinAt = n, at
end

local function drawMe(wm, d, keep)
	local me = wm.me
	local x, y
	if d.me then x, y = Mod.Project(d.me.cont, d.me.wx, d.me.wy) end
	if x then
		-- the dot never floats outside its continent's box
		local bx, by, bw, bh = Mod.Box(d.me.cont)
		x, y = clamp(x, bx, bx + bw), clamp(y, by, by + bh)
		T.PlaceOnce(me, "CENTER", wm.view, "TOPLEFT", x, -y)
		keep[#keep + 1] = { x - WM.ME / 2 - 1, y - WM.ME / 2 - 1, WM.ME + 2, WM.ME + 2 }
		if not me:IsShown() then
			me:Show()
			if me.pulse then me.pulse:Start() end
		end
	elseif me:IsShown() then
		if me.pulse then me.pulse:Stop() end
		me:Hide()
	end
end

-- The place you want to go to: Wuber's portal opens there, on the coin when one lies there.
local function drawFocus(wm, d, keep)
	local f, ring = d.focus, wm.focusRing
	local x, y
	if f then x, y = Mod.Project(f.cont, f.wx, f.wy) end
	local coin = x and f.wish and wm.coinAt[f.id]
	if coin then x, y = coin[1], coin[2] end
	if x then
		T.PlaceOnce(ring, "CENTER", wm.view, "TOPLEFT", x, -y)
		keep[#keep + 1] = { x - WM.RING / 2 + 3, y - WM.RING / 2 + 3, WM.RING - 6, WM.RING - 6 }
		ring:Show()
		if ring.Set and wm.ringOf ~= f.id then
			ring:Set({ open = 0.15 })
			ring:Set({ open = 1 })
		end
		wm.ringOf = f.id
	else
		ring:Hide()
		wm.ringOf = nil
	end
end

---------------------------------------------------------------------------
-- The way of your ride
---------------------------------------------------------------------------

-- Every leg, and where one goes over the sea an arrow on it at the cut between the continents, with the words how it goes on. They
-- lie where they cover nothing: over or under the arrow, else just past a pin in the way (at most 40 from the arrow).
local function drawRoute(wm, d, keep)
	release(wm.gold)
	release(wm.glow)
	local SeaMod, V = W.Mod("UI.Rider.SeaRoute"), views()
	SeaMod.Hide(wm.seaArrow)
	wm.seaSpec = nil
	if not d.route then return end
	local way, light = shade("map.route"), shade("map.route", WM.GLOW)
	local legs = {}
	for _, e in ipairs(d.route.legs) do
		local pts = V[e.cont] and V[e.to] and polyline(e, WM.EPS) or {}
		if #pts >= 4 then
			local flight = e.kind == "flight"
			if wm.hasLines then drawPolyline(wm, wm.glow, pts, light, WM.GLOW_THICK, WM.PERIOD, 4, true) end
			drawPolyline(wm, wm.gold, pts, way, WM.GOLD_THICK, flight and WM.PERIOD or WM.BOAT_PERIOD, 4, flight)
			legs[#legs + 1] = { cont = e.cont, to = e.to, kind = e.kind, pts = pts }
		end
	end
	local split = SeaMod.Split(legs, legs[1] and legs[1].cont)
	local edge = split.cross and Mod.CutEdge(split.cross.cont)
	local spec = edge and SeaMod.Arrow(split, { x = edge, along = true })
	if not spec then return end
	spec.label = d.route.onward or spec.label
	wm.seaArrow = SeaMod.Draw(wm.view, spec, way, wm.seaArrow)
	local tag = wm.seaArrow.tag
	local w, h = N(tag:GetWidth()) or 60, WM.TAG_H
	local R = WM.AREA
	-- (centred on the arrow, held in the card)
	local x = clamp(spec.x2 - w / 2, R.x + WM.INSET, R.x + R.w - WM.INSET - w)
	local over, under = spec.y2 - 8 - h, spec.y2 + 8
	local places = { { { x, over, w, h } }, { { x, under, w, h } } }
	local more = {}
	for _, k in ipairs(keep) do
		if k[1] < x + w and x < k[1] + k[3] then
			for _, y in ipairs({ k[2] - h - 3, k[2] + k[4] + 3 }) do
				local far = math.min(math.abs(y - over), math.abs(y - under))
				if far <= 40 then more[#more + 1] = { { x, y, w, h }, far } end
			end
		end
	end
	table.sort(more, function(a, b) return a[2] < b[2] or a[2] == b[2] and a[1][2] < b[1][2] end)
	for _, p in ipairs(more) do places[#places + 1] = p end
	local at = (firstClear(keep, places, nil, R.x, WM.CARD.y, R.w, WM.HEAD + R.h) or places[1])[1]
	SeaMod.PlaceWords(wm.seaArrow, wm.view, at[1], at[2])
	spec.words = at
	keep[#keep + 1] = aired(at)
	wm.seaSpec = spec
end

---------------------------------------------------------------------------
-- Drivers, and you as one
---------------------------------------------------------------------------

local OWN_FIELDS = { "tag", "offer" }
-- Your own pin, with its word on the first free side of it
local function drawOwn(wm, d, keep, g)
	local p = wm.ownPin
	if not g then
		if p then hidePin(p) end
		wm.ownTagRect = nil
		return
	end
	if not p then
		p = newPin(wm, 5)
		p.tag = newTag(wm, "white")
		wm.ownPin = p
	end
	T.Changed(p, d.own, OWN_FIELDS) -- (what a click on it does and its tip says)
	local x, y, own = g.x, g.y, g.rect
	placePin(wm, p, x, y)
	local half, w, h = WM.PIN / 2, tagWidth(p.tag, d.own.tag), WM.TAG_H
	keep[#keep + 1] = own
	local places = {
		{ { x - w / 2, y + WM.PIN_FOOT + WM.TAG_AIR, w, h } }, { { x - w / 2, y - WM.PIN - 3 - h, w, h } },
		{ { x - half - w, y - WM.HEAD_UP - h / 2, w, h } }, { { x + half, y - WM.HEAD_UP - h / 2, w, h } },
	}
	local bx, by, bw, bh = Mod.Box(d.own.cont)
	local C, R = WM.CARD, WM.AREA
	local at = (firstClear(keep, places, own, bx + 2, by + 2, bw - 4, bh - 4) or firstClear(keep, places, own, R.x, C.y, R.w, WM.HEAD + R.h) or places[1])[1]
	T.PlaceOnce(p.tag, "TOPLEFT", wm.view, "TOPLEFT", at[1], -at[2])
	wm.ownTagRect = at
	p.tag:Show()
	keep[#keep + 1] = aired(at)
	p:Show()
end

-- A price beside each pin that has one: right, else left, else none (the tooltip has it).
local function drawPrices(wm, gs, keep)
	for i, g in ipairs(gs) do
		local p, at = wm.pins[i], nil
		if g.e.tag then
			local w, h, half = tagWidth(p.tag, g.e.tag), WM.TAG_H, WM.PIN / 2
			local bx, by, bw, bh = Mod.Box(g.cont)
			local y = g.y - WM.HEAD_UP - h / 2
			-- (at the ringed place: beside the ring)
			if g.fixed then half, y = WM.RING / 2 + WM.TAG_AIR, g.y - h / 2 end
			at = firstClear(keep, { { { g.x + half, y, w, h } }, { { g.x - half - w, y, w, h } } }, g.rect, bx + 2, by - h, bw - 4, bh + 2 * h)
		end
		if at then
			T.PlaceOnce(p.tag, "TOPLEFT", wm.view, "TOPLEFT", at[1][1], -at[1][2])
			keep[#keep + 1] = aired(at[1])
		end
		if p.tag then p.tag:SetShown(at ~= nil) end
	end
end

local function drawDrivers(wm, d)
	local gs = {}
	for _, e in ipairs(d.drivers) do
		local x, y = Mod.Project(e.cont, e.wx, e.wy)
		if x then gs[#gs + 1] = { x = x, y = y, cont = e.cont, e = e, fixed = d.focus ~= nil and d.focus.id == e.id } end
	end
	-- (2.3.2, B4) your own pin, a little to the left of its place: another driver's may stand there
	local own
	if d.own then
		local x, y = Mod.Project(d.own.cont, d.own.wx, d.own.wy)
		own = x and { x = x - 12, y = y, cont = d.own.cont }
	end
	gs[#gs + 1] = own
	spread(gs)
	if own then
		gs[#gs] = nil
		own.rect = pinRect(own.x, own.y)
	end
	for i, g in ipairs(gs) do
		local p = pinFor(wm, i, g.e)
		g.rect = pinRect(g.x, g.y, g.e.crown)
		placePin(wm, p, g.x, g.y)
		p:Show()
	end
	for i = #gs + 1, #wm.pins do hidePin(wm.pins[i]) end
	wm.pinCount = #gs
	return gs, own
end

---------------------------------------------------------------------------
-- The legend
---------------------------------------------------------------------------

local LEGEND_FIELDS = { "text" }
local SIGN = { -- (its colour, a name of the look or a role, and T.Legend's sign)
	flight = { "map.flight", "line" }, boat = { "map.crossing", "line" }, driver = { "accent", "pin" }, bounty = { "quiet", "coin" },
}
local function signColour(name) return name:find("^map%.") and T.Look(name) or name end
-- One centred line, or two columns where a language's words are too long for it
local function drawLegend(wm, d)
	local moved, sum, gap = false, 0, 14
	for i, e in ipairs(d.legend) do
		local f, sign = wm.legendParts[i], SIGN[e.id]
		if not f then
			f = T.Legend(wm.view, "", signColour(sign[1]), sign[2])
			if e.id == "boat" then -- (dashed, as it is drawn)
				f.swatch:SetWidth(5)
				f.dash = f:CreateTexture(nil, "ARTWORK")
				f.dash:SetSize(5, 2)
				f.dash:SetPoint("LEFT", f, "LEFT", 9, 0)
			end
			wm.legendParts[i], wm.legend[i] = f, f.label
		end
		if T.Changed(f, e, LEGEND_FIELDS) then
			f:SetLegend(e.text, signColour(sign[1]))
			if f.dash then f.dash:SetColorTexture(T.RGB(f.colour)) end
			moved = true
		end
		sum = sum + (N(f:GetWidth()) or 0) + (i > 1 and gap or 0)
	end
	local R, top = WM.AREA, WM.AREA.y + WM.AREA.h
	if not moved and wm.legendTop == top then return end
	wm.legendTop = top
	local parts, room = wm.legendParts, R.w - 2 * WM.INSET
	if sum <= room then
		local x = R.x + (R.w - sum) / 2
		for _, f in ipairs(parts) do
			T.PlaceOnce(f, "TOPLEFT", wm.view, "TOPLEFT", x, -(top + 18))
			x = x + f:GetWidth() + gap
		end
	else
		-- (a line is 2 wider than a pin or a coin: the words stand under each other)
		local first = math.max(parts[1]:GetWidth(), parts[3]:GetWidth() + 2)
		local wide = first + 22 + math.max(parts[2]:GetWidth(), parts[4]:GetWidth() + 2)
		local x = R.x + (R.w - wide) / 2
		for i, f in ipairs(parts) do
			T.PlaceOnce(f, "TOPLEFT", wm.view, "TOPLEFT", (i % 2 == 1 and x or x + first + 22) + (i > 2 and 2 or 0), -(top + (i > 2 and 24 or 6)))
		end
	end
end

---------------------------------------------------------------------------
-- The whole view
---------------------------------------------------------------------------

-- The flight masters' buttons, for the mouse. One whose middle lies where a pin or a coin takes the mouse leaves it
-- to them; one that they touch at its side is as much smaller; every other is whole.
local function freeNodes(wm, pins)
	local over, half, coin, hit = {}, WM.PIN / 2, WM.COIN / 2, WM.NODE_HIT / 2
	for _, g in ipairs(pins) do over[#over + 1] = { g.x - half, g.x + half, g.y + WM.PIN_FOOT - WM.PIN, g.y + WM.PIN_FOOT } end
	for _, c in pairs(wm.coinAt) do over[#over + 1] = { c[1] - coin, c[1] + coin, c[2] - coin, c[2] + coin } end
	for _, b in ipairs(wm.nodes) do
		if b:IsShown() and b.at then
			local x, y, free = b.at[1], b.at[2], true
			local l, r, t, f = x - hit, x + hit, y - hit, y + hit
			for _, k in ipairs(over) do
				if k[1] < r and k[2] > l and k[3] < f and k[4] > t then
					-- cut where the middle is furthest outside
					local left, right, up, down = x - k[2], k[1] - x, y - k[4], k[3] - y
					local most = math.max(left, right, up, down)
					if most < 0 then free = false
					elseif most == left then l = k[2]
					elseif most == right then r = k[1]
					elseif most == up then t = k[4]
					else f = k[3] end
				end
			end
			if not free then l, r, t, f = x - hit, x + hit, y - hit, y + hit end
			T.PlaceOnce(b, "CENTER", wm.view, "TOPLEFT", (l + r) / 2, -(t + f) / 2)
			b:SetSize(r - l, f - t)
			if b.free ~= free then
				b.free = free
				b:EnableMouse(free)
			end
		end
	end
end

local function paint(wm, d)
	drawStatic(wm, d)
	placeNames(wm, d)
	-- what must not be covered by a price, a word or your own pin's: everything that is put down goes on this list
	local keep = {}
	for _, r in pairs(wm.labelRects) do keep[#keep + 1] = { r[1] - 2, r[2] - 2, r[3] + 4, r[4] + 4 } end
	drawMe(wm, d, keep)
	local gs, own = drawDrivers(wm, d)
	local pins = { own }
	for _, g in ipairs(gs) do
		keep[#keep + 1] = g.rect
		pins[#pins + 1] = g
	end
	drawWishes(wm, d, keep, pins)
	drawFocus(wm, d, keep)
	drawRoute(wm, d, keep)
	drawOwn(wm, d, keep, own)
	drawPrices(wm, gs, keep)
	drawLegend(wm, d)
	freeNodes(wm, pins)
end

local function buildView(wm)
	local v = wm.view
	Try(v, "SetClipsChildren", true)
	v.noEdgeFade = "map" -- the map, not a list (S6's check skips it)
	wm.hasLines = type(v.CreateLine) == "function"
	local probeTex = v:CreateTexture(nil, "BACKGROUND")
	wm.canRotate = type(probeTex.SetRotation) == "function"
	probeTex:Hide()
	wm.card = CreateFrame("Frame", nil, v)
	wm.card:SetPoint("TOPLEFT", v, "TOPLEFT", WM.CARD.x, -WM.CARD.y)
	wm.card:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -T.Look("pad.page"), WM.CARD.foot)
	T.Surface(wm.card, "plain")
	local base = N(v:GetFrameLevel()) or 0
	local function layer(up)
		local f = CreateFrame("Frame", nil, v)
		f:SetAllPoints(v)
		f:SetFrameLevel(base + up)
		return f
	end
	wm.landLayer, wm.routeLayer, wm.nodeLayer, wm.pinLayer = layer(2), layer(3), layer(4), layer(6)
	wm.boxes, wm.tiles = {}, {}
	for cont in pairs(WM.BOX) do
		wm.boxes[cont] = { tiles = {}, haze = {}, label = T.Text(wm.nodeLayer, "sub", "quiet", WM.BOX[cont].left and "LEFT" or "RIGHT", "medium", "OVERLAY") }
	end
	local kind = wm.hasLines and "line" or "tex"
	wm.lines, wm.dots = newPool(wm.routeLayer, kind), newPool(wm.routeLayer, "tex")
	wm.gold, wm.glow = newPool(wm.routeLayer, kind, "OVERLAY"), newPool(wm.routeLayer, kind, "ARTWORK")
	wm.nodes, wm.pins, wm.coins, wm.legend, wm.legendParts = {}, {}, {}, {}, {}
	-- (a client that can't draw the portal gets the flat ring)
	wm.focusRing = W.FX.Portal(wm.pinLayer, WM.RING, { disc = true })
	if not wm.focusRing then
		wm.focusRing = T.Tex(wm.pinLayer, "ring", "OVERLAY")
		wm.focusRing:SetSize(26, 26)
		wm.focusRing:SetVertexColor(T.RGB(T.Look("map.ring")))
	end
	Try(wm.focusRing, "SetFrameLevel", N(wm.pinLayer:GetFrameLevel()) or 0) -- (under the coins: a wish's number lies over the portal)
	wm.focusRing:Hide()
	wm.me = CreateFrame("Frame", nil, wm.pinLayer)
	wm.me:SetSize(WM.ME, WM.ME)
	wm.me:SetFrameLevel(base + 9)
	wm.me.edge = T.Circle(wm.me, WM.ME + 4, "card", "ARTWORK")
	wm.me.edge:SetPoint("CENTER", wm.me, "CENTER")
	wm.me.dot = T.Circle(wm.me, WM.ME, "white", "OVERLAY")
	wm.me.dot:SetPoint("CENTER", wm.me, "CENTER")
	wm.me.pulse = A.Pulse(wm.me, { size = 40, colour = "glow", alpha = 0.3, period = 3, rings = 1, texture = "ring" }) -- flat rings, not the blurred pulse
	wm.me:Hide()
	T.OnTheme(v, function()
		wm.staticFor = nil
		Mod.Refresh()
	end)
	wm.built = true
end
-- [end]

---------------------------------------------------------------------------
-- When it is drawn: only shown, in the wide window, on World
---------------------------------------------------------------------------

local function redraw(wm)
	if not (wm and wm.built and wm.mode == "world" and wm.view:IsVisible() and unfolded()) then return false end
	wm.data = Mod.Data({ mode = "world", route = wm.route, focus = wm.focus }, wm.data)
	sync(wm.data)
	paint(wm, wm.data)
	wm.redraws = (wm.redraws or 0) + 1
	return true
end

function Mod.Refresh()
	local any = false
	for _, wm in pairs(CACHE.maps) do any = redraw(wm) or any end
	return any
end

local function soon()
	if CACHE.pending then return end
	CACHE.pending = true
	W.After(WM.DEBOUNCE, function()
		CACHE.pending = false
		Mod.Refresh()
	end)
end

local function applyMode(wm)
	local world = wm.mode == "world"
	if world and not wm.built and unfolded() then buildView(wm) end
	world = world and wm.built == true
	local came = not wm.view:IsShown()
	KitMod.setShown(wm.view, world)
	-- (Here only while it is docked in this pane: an undocked panel is its page's own again)
	if wm.here and wm.here:GetParent() == wm.holder then KitMod.setShown(wm.here, not world) end
	if wm.seg and wm.seg.value ~= wm.mode then wm.seg:SetValue(wm.mode) end
	if world and redraw(wm) and came and A.FadeIn then A.FadeIn(wm.view, 0.18) end
end

local function wire()
	if CACHE.wired then return end
	CACHE.wired = true
	W.Listen("DRIVERS", soon)
	W.Listen("BOUNTY", soon)
	W.Listen("FLIGHTS", soon) -- (a flight master was visited: what he taught may place the map better, see sync)
	W.Listen("SETTINGS", soon) -- (hidden names, "Show what riders want")
	W.On("ZONE_CHANGED_NEW_AREA", soon) -- (the player's own dot)
	W.On("PLAYER_ENTERING_WORLD", soon)
	W.Listen("RESIZE", function()
		CACHE.views = nil
		for _, wm in pairs(CACHE.maps) do wm.view:SetSize(WM.PANE_W, KitMod.BodyH()) end
		Mod.Refresh()
	end)
end

-- (round 12, item 9) World first; the player's last pick after that (W.db.mapView, per account)
function Mod.Wanted()
	local v = W.db and W.db.mapView
	return v == "here" and "here" or "world"
end

-- Mod.Control() -> the Here/World control of the map built last (a tip rings it), or nil
function Mod.Control() return CACHE.last and CACHE.last.seg or nil end

-- holder: a side pane's holder (one per page). Returns the world view frame.
function Mod.Build(holder, opts)
	if not holder then return nil end
	opts = opts or {}
	local wm = CACHE.maps[holder]
	if not wm then
		wm = { holder = holder, mode = Mod.Wanted() }
		wm.view = CreateFrame("Frame", nil, holder)
		wm.view:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
		wm.view:SetSize(WM.PANE_W, KitMod.BodyH())
		wm.view:Hide()
		local choices = {}
		for i, e in ipairs(Mod.Data({ mode = "here" }).views) do choices[i] = { value = e.id, label = e.offer.label, tip = e.offer.tip } end
		wm.seg = T.Segmented(holder, choices, wm.mode, function(v)
			UI.Act(Mod, "view", v)
			wm.mode = v
			applyMode(wm)
			if type(wm.onMode) == "function" then W.Safe("map mode", wm.onMode, v) end
		end, WM.SEG_W, WM.SEG_H)
		-- (design 2, C) at the pane's top left, on the line of the window's buttons (they are over this pane's
		-- top right while the window is wide) and ending before them
		wm.seg:SetPoint("TOPLEFT", holder, "TOPLEFT", WM.SEG_X, -WM.SEG_Y)
		wm.seg:SetFrameLevel((N(wm.view:GetFrameLevel()) or 0) + 20)
		CACHE.maps[holder] = wm
		-- the pane shows (a page unfolds, or the Fold switches to this page): draw what it missed
		-- while hidden (a hook: the holder's own scripts stay the caller's)
		if type(holder.HookScript) == "function" then
			pcall(holder.HookScript, holder, "OnShow", function()
				if wm.mode == "world" then W.Safe("world map", applyMode, wm) end
			end)
		end
		wire()
	end
	if opts.here then wm.here = opts.here end
	if opts.onMode then wm.onMode = opts.onMode end
	if opts.mode then wm.mode = opts.mode == "world" and "world" or "here" else wm.mode = Mod.Wanted() end
	CACHE.last = wm
	applyMode(wm)
	return wm.view
end

-- mode: "here" | "world" | nil (keep); opts.holder, opts.route, opts.focus.
function Mod.Show(mode, opts)
	opts = opts or {}
	local wm = (opts.holder and CACHE.maps[opts.holder]) or CACHE.last
	if not wm then return nil end
	CACHE.last = wm
	if mode == "here" or mode == "world" then wm.mode = mode end
	if opts.route ~= nil then wm.route = opts.route or nil end
	if opts.focus ~= nil then wm.focus = opts.focus or nil end
	applyMode(wm)
	return wm.view
end

-- (tests) the session's caches start over: the probe, the projections, the built maps
function Mod.Reset()
	CACHE.kind, CACHE.art, CACHE.views, CACHE.corners, CACHE.conts, CACHE.focus, CACHE.cal, CACHE.outside, CACHE.data = nil, nil, nil, nil, nil, nil, nil, nil, nil
	for _, wm in pairs(CACHE.maps) do wm.staticFor = nil end
end
Mod.cache = CACHE
