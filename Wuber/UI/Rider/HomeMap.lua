-- Module: UI.Rider.HomeMap
-- Purpose: a panel with the map of the zone you are in: you, the drivers near you (a click opens one), your own pin as a driver, and
--   the way of your ride. It stands in the wide window's side pane on Ride home and on a driver's page, and as a strip over other pages.
-- API: Mod.Data, Mod.PinTip, Mod.Acts, UI.MapPanel, UI.RouteOnMap, Mod.buildMapPanel, Mod.updateMap, Mod.NewPanel, Mod.UpdatePanel,
--   Mod.Dock, Mod.Undock
-- Internals: mapArt, playerSpot, placeOnMap, wayTo, pinsInto, land, pinAt, paintPins, ownPin, clearOf, visBottom, riderMid, paint
-- Uses: UI.Kit
-- Later: UI.Map.Base (where a driver stands), UI.Rider.Cards (what a pin said, and the page that opens), UI.Secure (UI.Picked), UI.Window (UI.SelectTab), UI.Map (W.Map.RouteOnPanel draws the way)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/v3_home/map_test.lua
-- From: UI.lua 1080-1406 (Wuber 2.2.1); drawn anew in 3.0.0
--
-- The map ends in nothing: at its upper and lower edge the picture itself loses its strength (land), so whatever lies behind it, glass
-- or a card, simply goes on. There is no dark band over it, and no frame round a strip. In a side pane it lies on a card of its own.
--
-- What a page may set on a panel m (buildMapPanel, NewPanel), read each time it is drawn:
--   m.strip      true: a strip of a page: no zone, no "Can't send", no pin of your own
--   m.routeDest  a place: the way there, while no ride of yours is under way; m.destPin a frame that stands where the way ends
--   m.avoid      { l, r, t, b }, or a list of such boxes (an entry may be a function that gives its box now): no pin lies there
--   m.visBottom  a number, or a function giving (bottom, above): where the page's own sheet begins, and the top of what sits just over
--                it: tips and the way's ends stay above the one, you stay above the other. m.meMin: you are never higher than this
--   m.noPulse    true: the ring round you stands still
-- m.layout = { mapID, ox, up, cw, ch, px, py } after each drawing (nil without a map): a page can put pins of its own on m.canvas.
local _, W = ...
local Mod = W.Module("UI.Rider.HomeMap", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N, S, WIN_W = KitMod.N, KitMod.S, KitMod.WIN_W
local call, clamp, money = KitMod.call, KitMod.clamp, KitMod.money
local onNetwork, prominence, rideActive, rideView, RIDE_RANK = KitMod.onNetwork, KitMod.prominence, KitMod.rideActive, KitMod.rideView, KitMod.RIDE_RANK
local safeScript, setShown, ui = KitMod.safeScript, KitMod.setShown, KitMod.ui
local T, UI = W.Theme, W.UI
local A, Try = T.Animate, T.Try

-- the way on a panel is drawn by UI.Map (from, to: nil takes it away)
local function drawWay(m, from, to)
	local draw = W.Map and W.Map.RouteOnPanel
	if type(draw) == "function" then return call(draw, m, from, to, from and { level = 3 } or nil) end
end
-- the Pioneer's words for a pin's tooltip (the shipped list only)
local function pioneer(key)
	local look = T.PioneerLook(key)
	if look then return T.PioneerTip(key, look) or T.PIONEER[look].tip, T.PIONEER[look].colour end
end

-- [data]
local function mapArt(mapID)
	if not (type(C_Map) == "table" and mapID) then return nil end
	local layers = call(C_Map.GetMapArtLayers, mapID)
	local info = type(layers) == "table" and layers[1]
	if type(info) ~= "table" then return nil end
	local lw, lh = N(info.layerWidth), N(info.layerHeight)
	local tw, th = N(info.tileWidth), N(info.tileHeight)
	if not (lw and lh and tw and th) or lw <= 0 or lh <= 0 or tw <= 0 or th <= 0 then return nil end
	local files = call(C_Map.GetMapArtLayerTextures, mapID, 1)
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

local function playerSpot()
	if type(C_Map) ~= "table" then return nil end
	local mapID = N(call(C_Map.GetBestMapForUnit, "player"))
	if not mapID then return nil end
	local x, y
	local pos = call(C_Map.GetPlayerMapPosition, mapID, "player")
	if pos then
		local ok, px, py = pcall(pos.GetXY, pos)
		if ok then x, y = N(px), N(py) end
	end
	local name
	local info = call(C_Map.GetMapInfo, mapID)
	if type(info) == "table" then name = S(info.name) end
	return mapID, x, y, name
end

-- Where a place is on a map (0..1), through world positions when it is on another map.
local function placeOnMap(name, mapID)
	local p = type(W.ExactPlace) == "function" and call(W.ExactPlace, name) or nil
	if type(p) ~= "table" and type(W.FindPlace) == "function" then p = call(W.FindPlace, name) end
	if type(p) ~= "table" then return nil end
	if N(p.mapID) == mapID then return N(p.x), N(p.y) end
	if type(W.PlaceWorld) ~= "function" or type(C_Map) ~= "table" or type(CreateVector2D) ~= "function" then return nil end
	local cont, wx, wy = call(W.PlaceWorld, p)
	if not (N(cont) and N(wx) and N(wy)) then return nil end
	-- returns (uiMapID, position) on this client; (position) on some others
	local ok, a, b = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(wx, wy), mapID)
	local pos = type(b) == "table" and b or a
	if not (ok and type(pos) == "table" and type(pos.GetXY) == "function") then return nil end
	local okXY, x, y = pcall(pos.GetXY, pos)
	if not okXY then return nil end
	return N(x), N(y)
end

-- where the way of the ride under way ends on this map (0..1), else the one to dest; nil: none
local function wayTo(mapID, dest)
	local rv = rideView()
	if rv and rideActive(rv) and rv.rank < RIDE_RANK.arrived then dest = rv.dest end
	if dest and mapID then return placeOnMap(dest, mapID) end
end

local MOST_PINS = 24
-- (a driver who has not said where they stand is at their place, and beside it when another one is there already: UI.Map.Base)
local function pinsInto(pins, list, mapID)
	local n, Base, onSpot = 0, W.Mod("UI.Map.Base"), {}
	for _, d in ipairs(list) do
		local at, x, y, placed = Base.Stand(d)
		if at == mapID and n < MOST_PINS then
			n = n + 1
			local p = UI.ItemAt(pins, n, d.key)
			p.key, p.x, p.y, p.open = d.key, x, y, d.state == "open"
			p.dx, p.dy = 0, 0
			if placed then
				local spot = x .. ":" .. y
				p.dx, p.dy = Base.Beside(onSpot[spot] or 0)
				onSpot[spot] = (onSpot[spot] or 0) + 1
			end
			p.tone = p.open and "accent" or d.state == "busy" and "amber" or "off"
			p.founder, p.gold, p.glow = d.creator and true or false, d.vig and not d.creator or false, prominence(d, list)
		end
	end
	return UI.CutAfter(pins, n)
end

-- Mod.Data(arg, out): the map of where the player is. arg: { drivers = a list of drivers, own = true: the player's own pin too,
--   map = another map, me = { x, y } or false on it, was = the map whose picture art is }
--   map, art (its tiles; nil: no picture), x, y (you, 0..1), zone, offline, pins { id, key, x, y, dx, dy (beside the spot, in pin widths), tone, open, founder, gold, glow }, own { x, y }
function Mod.Data(arg, out)
	out = out or {}
	local mapID, x, y, zone = playerSpot()
	if arg.map and arg.map ~= mapID then mapID, x, y, zone = arg.map, nil, nil, nil end
	if arg.me == false then x, y = nil, nil elseif type(arg.me) == "table" then x, y = N(arg.me.x), N(arg.me.y) end
	out.art = mapID and (arg.was == mapID and arg.art or mapArt(mapID)) or nil
	out.map, out.x, out.y, out.zone = mapID, x, y, zone or W.L["Azeroth"]
	out.offline = not onNetwork()
	out.pins = pinsInto(out.pins or {}, mapID and arg.drivers or {}, mapID)
	local b = arg.own and mapID and type(W.DriverBeacon) == "function" and call(W.DriverBeacon) or nil
	local mine = type(b) == "table" and not b.only and N(b.mapID) == mapID and N(b.x) and N(b.y)
	out.own = mine and { x = N(b.x), y = N(b.y) } or nil
	return out
end

-- a pin's tooltip -> its title and lines, or nil: that driver is gone
function Mod.PinTip(key)
	local d = key and UI.Driver(key)
	if not d then return nil end
	local lines = {}
	if d.creator then lines[1] = { W.L["Wuber founder"], "gold" } end
	local words, tone = pioneer(d.key)
	if words then lines[#lines + 1] = { words, tone } end
	if d.vig then lines[#lines + 1] = { W.L["Very Important Geezer"], "amber" } end
	lines[#lines + 1] = W.Lf("%s · to %s", d.who or d.name, W.PlaceLabel(d.dest))
	lines[#lines + 1] = { W.GuildRideWith(d) and W.L["On the house"] or money(d.price), "gold" }
	lines[#lines + 1] = { d.state == "open" and W.L["Click to request"] or W.L["Click to see this driver"], "glow" }
	return d.service, lines
end

-- [acts]
Mod.Acts = {
	-- a driver's pin: their page (which says so when they have gone). said: the driver's key, or what the pin's card says of them
	-- (Mod.Shown of UI.Rider.Cards). The rider's own click, so the button there counts from the first one, unless the page says
	-- something that the card did not: then as from a row of the list.
	open = function(said)
		local key = said
		if type(said) == "table" then key = said.key end
		if not key then return false end
		local d = UI.Driver(key)
		if d and d.state ~= "paused" then -- (a paused one's page asks nobody)
			local Cards = W.Mod("UI.Rider.Cards")
			return Cards.Acts.open(Cards.StillShown(type(said) == "table" and said or nil, d))
		end
		UI.Picked("request")
		UI.Show("confirm", key)
		return true
	end,
	-- (3.0.2) several drivers on one spot: the list of that place
	place = function(place)
		if not S(place) then return false, "place" end
		return UI.Show("book", place) ~= false
	end,
	drive = function()
		UI.SelectTab("Drive")
		return true
	end,
}

-- [draw]
-- edge: how far in from its upper and lower edge the picture comes to its full strength; zoom: how much of the map's width shows;
-- card: the panel's place in a side pane (as the World view's), round: where a card's corners end; me: you and the room round you
local MAP = { edge = 34, zoom = 0.42, strength = 0.92, strip = 160, me = 14, meClear = 13, over = 14,
	card = { x = 4, under = 12, foot = 22 }, round = 44, pin = 22, founder = 30, own = 26 }

local function tone()
	return T.RGB(T.Look("map.here"))
end

-- one piece of a picture, with its own strength at its upper and its lower edge
local low, high
local function melt(t, r, g, b, up, down)
	if not low then low, high = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1) end
	low:SetRGBA(r, g, b, down)
	high:SetRGBA(r, g, b, up)
	t:SetGradient("VERTICAL", low, high)
end

-- The picture, cut at the panel's edges and where it melts. pieces: the textures (made as needed); at(n) says for the nth tile which
-- file it is, where it stands on the panel (x, y, w, h) and its part of the file (u0, u1, v0, v1).
local function land(m, pieces, host, tiles, at)
	local wide, high1 = m.mapW or WIN_W, m.visH or m.mapH
	local inset = m.docked and 1 or 0
	local edge = math.min(m.docked and MAP.round or MAP.edge, high1 / 3)
	local r, g, b = tone()
	local n = 0
	for i = 1, tiles do
		local file, x, y, w, h, u0, u1, v0, v1 = at(i)
		local x0, x1 = math.max(x, inset), math.min(x + w, wide - inset)
		for band = 1, 3 do
			local from = band == 1 and inset or band == 2 and edge or high1 - edge
			local to = band == 1 and edge or band == 2 and high1 - edge or high1 - inset
			local y0, y1 = math.max(y, from), math.min(y + h, to)
			if x1 - x0 > 0.01 and y1 - y0 > 0.01 then
				n = n + 1
				local t = pieces[n]
				if not t then
					t = host:CreateTexture(nil, "ARTWORK")
					pieces[n] = t
				end
				if t.file ~= file then
					t.file = file
					t:SetTexture(file)
				end
				Try(t, "SetDesaturated", pieces.grey == true)
				t:SetTexCoord(u0 + (u1 - u0) * (x0 - x) / w, u0 + (u1 - u0) * (x1 - x) / w, v0 + (v1 - v0) * (y0 - y) / h, v0 + (v1 - v0) * (y1 - y) / h)
				t:SetSize(x1 - x0, y1 - y0)
				T.PlaceOnce(t, "TOPLEFT", m, "TOPLEFT", x0, -y0)
				local function strength(py)
					local k = band == 1 and py / edge or band == 2 and 1 or (high1 - py) / edge
					return MAP.strength * clamp(k, 0, 1)
				end
				melt(t, r, g, b, strength(y0), strength(y1))
				t:Show()
			end
		end
	end
	for i = n + 1, #pieces do pieces[i]:Hide() end
end

-- without a map (a dungeon, a client that has none): the portal of Wuber's own picture, never the gold lettering below it
local function paintHero(m)
	local v0, v1 = 0.04, 0.70
	local w, h = m.mapW or WIN_W, m.visH or m.mapH
	local cut = (1 - (512 * (v1 - v0) * w / h) / 1024) / 2
	land(m, m.hero.pieces, m.hero, 1, function() return T.MEDIA .. "header", 0, 0, w, h, cut, 1 - cut, v0, v1 end)
end

-- buildMapPanel(parent, height, visible) -> m. height: how tall the panel is (nil: as tall as a side pane's); visible: how much of it
-- shows over the page's own sheet (you stand in the middle of that part, and the picture ends there).
local function buildMapPanel(home, height, visible)
	local m = CreateFrame("Frame", nil, home)
	m:SetPoint("TOPLEFT", home, "TOPLEFT", 0, 0)
	m.mapH = height or KitMod.MAP_H
	m.visH = visible or m.mapH
	m:SetSize(WIN_W, m.mapH)
	Try(m, "SetClipsChildren", true)
	m.noEdgeFade = "map" -- a picture cut to its window, not a list (S6's check skips it)
	m.hero = CreateFrame("Frame", nil, m)
	m.hero:SetAllPoints(m)
	m.hero.pieces = {}
	-- (the canvas is as large as the whole map: what stands on it is placed by its share of the map)
	m.canvas = CreateFrame("Frame", nil, m)
	m.canvas:SetSize(WIN_W, m.mapH)
	m.canvas:SetPoint("TOPLEFT", m, "TOPLEFT", 0, 0)
	m.tiles = { grey = true }
	m.dots = CreateFrame("Frame", nil, m)
	m.dots:SetAllPoints(m)
	m.dots:SetFrameLevel(m.canvas:GetFrameLevel() + 4)
	-- where you are: the zone's name over the part where the picture begins
	m.zone = T.Tag(m.dots, "", { fill = { 0, 0, 0, 0 }, text = "white", dot = "accent", h = 26, size = "body", weight = "bold", pad = 4 })
	m.net = T.Chip(m.dots, W.L["Can't send"], "amber")
	m.net:Hide()
	m.me = CreateFrame("Frame", nil, m.dots)
	m.me:SetSize(MAP.me, MAP.me)
	m.me.dot = T.Circle(m.me, MAP.me, "white", "OVERLAY")
	m.me.dot:SetPoint("CENTER", m.me, "CENTER")
	m.me.pulse = A.Pulse(m.me, { size = 64, colour = "glow", alpha = 0.3, period = 3, rings = 1, texture = "ring" }) -- flat rings
	m.me:Hide()
	m.pins = {}
	T.PlaceOnce(m.zone, "TOPLEFT", m, "TOPLEFT", 10, -10)
	T.PlaceOnce(m.net, "TOPRIGHT", m, "TOPRIGHT", -10, -10)
	T.OnTheme(m, function() if m.redraw then m.redraw() end end)
	return m
end

-- The card of the pin under the mouse, and p.said: what it says of the driver (for Mod.Acts.open). Said again at each redraw, for the
-- driver, the price or the place can change under a still mouse.
local function sayPin(p)
	local title, lines = Mod.PinTip(p.key)
	if not title then
		p.said = nil
		return T.TipHide(p)
	end
	local came = p.said == nil
	p.said = W.Mod("UI.Rider.Cards").Shown(p.said, UI.Driver(p.key))
	if came then p.said.newAt = nil end -- (the mouse has just come to it: nothing changed)
	local Base = W.Mod("UI.Map.Base")
	local place, all = Base.Crowd(p, p.among, MAP.pin)
	p.crowd = place
	if place then title, lines = W.Lf("To %s", W.PlaceLabel(place)), Base.CrowdLines(all) end
	T.TipShow(p, title, lines, "ANCHOR_RIGHT")
end

local function pinAt(m, i)
	local p = m.pins[i]
	if p then return p end
	p = CreateFrame("Button", nil, m.dots)
	p:SetSize(MAP.pin, MAP.pin)
	p.halo = T.Tex(p, "glow", "BACKGROUND")
	p.halo:SetPoint("CENTER", p, "CENTER")
	Try(p.halo, "SetBlendMode", "ADD")
	p.ring, p.dot = T.Circle(p, MAP.pin - 2, "white", "ARTWORK", 0), T.Circle(p, MAP.pin - 8, "accent", "ARTWORK", 1)
	p.ring:SetPoint("CENTER", p, "CENTER")
	p.dot:SetPoint("CENTER", p, "CENTER")
	p.glyph = T.Icon(p, "summon", 10, "white", "OVERLAY")
	p.glyph:SetPoint("CENTER", p, "CENTER")
	p.pulse = A.Pulse(p, { size = 60, colour = "magenta", alpha = 0.4, period = 3, rings = 1, start = false })
	p:RegisterForClicks("LeftButtonUp")
	p.among = m.pins
	safeScript(p, "OnClick", function(self)
		if self.said and self.crowd then return UI.Act(Mod, "place", self.crowd) end -- (what its card says)
		UI.Act(Mod, "open", self.said or self.key)
	end)
	safeScript(p, "OnEnter", function(self)
		self.said = nil
		sayPin(self)
	end)
	safeScript(p, "OnLeave", function(self)
		self.said = nil
		T.TipHide(self)
	end)
	T.Press(p)
	m.pins[i] = p
	return p
end

-- a crown over a pin, made when it is first needed: the founder's, or the gold one
local function crown(p, field, on, key, kind)
	if on and not p[field] then
		p[field] = T.Crown(p, 18, key, kind)
		p[field]:SetPoint("BOTTOM", p, "TOP", 0, -4)
	end
	if p[field] then p[field]:SetShown(on) end
end

local function hidePins(m, from)
	for i = from, #m.pins do
		local p = m.pins[i]
		if p:IsShown() then
			p.pulse:Stop()
			p:Hide()
		end
	end
end

-- your own pin while you are open as a driver: "You", and a click opens the Drive tab, never a booking
local function paintOwn(m, own, cw, ch)
	local p = m.ownPin
	if not own then
		if p then p:Hide() end
		return
	end
	if not p then
		p = CreateFrame("Button", nil, m.dots)
		p:SetSize(MAP.own, MAP.own)
		p.halo = T.Tex(p, "glow", "BACKGROUND")
		p.halo:SetSize(60, 60)
		p.halo:SetPoint("CENTER", p, "CENTER")
		p.halo:SetVertexColor(T.RGB("accent", 0.8))
		Try(p.halo, "SetBlendMode", "ADD")
		p.dot = T.Circle(p, MAP.own - 2, "accent", "ARTWORK", 0)
		p.dot:SetPoint("CENTER", p, "CENTER")
		p.glyph = T.Icon(p, "summon", 12, "ink", "OVERLAY")
		p.glyph:SetPoint("CENTER", p, "CENTER")
		p.tag = T.Tag(p, W.L["You"], { h = 18, size = "caption", pad = 7, fill = "card", text = "white" })
		p.tag:SetPoint("TOP", p, "BOTTOM", 0, -2)
		p:RegisterForClicks("LeftButtonUp")
		T.Press(p)
		safeScript(p, "OnClick", function() UI.Act(Mod, "drive") end)
		T.Tip(p, W.L["You, as a driver"], W.L["This is where riders see you. You can't book yourself. Click to open the Drive tab."])
		m.ownPin = p
	end
	T.PlaceOnce(p, "CENTER", m.canvas, "TOPLEFT", own.x * cw, -own.y * ch)
	p:SetFrameLevel((N(m.dots:GetFrameLevel()) or 0) + 6)
	p:Show()
end

-- the boxes of m.avoid as they are now
local function avoidBoxes(a)
	if a.l then return { a } end
	local out = {}
	for _, e in ipairs(a) do
		if type(e) == "function" then e = call(e) end
		if type(e) == "table" and N(e.l) and N(e.r) and N(e.t) and N(e.b) then out[#out + 1] = e end
	end
	return out
end

-- Returns how far to move a pin centred at sx, sy (panel pixels, y down) right (dx) and down (dy, less than 0:
-- up) to clear every box: past a box it meets by the shorter of two moves, right past it (when the pin then still fits
-- in the panel) or up over it (when the pin's top then stays on the panel), right on a tie or when neither fits, so a pin
-- south-west of the rider's dot is not thrown across it. soft (a box,
-- optional: the you dot) is kept clear only by a pin that had to move (or was moved already: moved): giving way never
-- puts it there.
local function clearOf(m, sx, sy, halfW, above, below, soft, moved)
	local a = m.avoid
	if type(a) ~= "table" or m.docked then return 0, 0 end
	local boxes = avoidBoxes(a)
	if moved and soft then boxes[#boxes + 1], soft = soft, nil end
	local hard = #boxes
	if soft then boxes[hard + 1] = soft end
	local x, y, right = sx, sy, m.mapW or WIN_W
	for _ = 1, #boxes + 1 do
		local moved = false
		for i, b in ipairs(boxes) do
			if (i <= hard or x ~= sx or y ~= sy) and x + halfW > b.l and x - halfW < b.r and y + below > b.t and y - above < b.b then
				moved = true
				-- (the gap over a box shrinks from 6 to what is left, so the pin still goes up when it fits the strip at all)
				local gap = math.max(0, math.min(6, b.t - below - above))
				local rightOk, upOk = b.r + 6 + 2 * halfW <= right, b.t - below - above >= 0
				local dx, dy = b.r + 6 + halfW - x, y - (b.t - gap - below)
				if upOk and (not rightOk or dy < dx) then
					y = b.t - gap - below
				else
					x = b.r + 6 + halfW
				end
			end
		end
		if not moved then break end
	end
	return x - sx, y - sy
end

-- How far down the map a pin's tip may go (a page's sheet has a round top, which begins a little over the strip's end; a panel in a
-- side pane shows all), and the top of what sits just over that, or nil.
local function visBottom(m)
	local v = m.visH or m.mapH
	if m.strip and not m.docked then
		v = v - MAP.over
		local slot = m.visBottom
		local b, above
		if type(slot) == "function" then
			local ok, x, y = pcall(slot)
			if ok then b, above = N(x), N(y) end
		else
			b = N(slot)
		end
		if b then return b, above end
	end
	return v
end
-- where you stand, down the panel: mid-way down the part that shows, or higher when something sits over that
local function riderMid(m)
	local mid = m.visH / 2
	local _, above = visBottom(m)
	if above then mid = math.min(mid, above - MAP.meClear) end
	if N(m.meMin) then mid = math.max(mid, m.meMin) end
	return mid
end
-- the pin where the way ends (46 x 54, its tip at x, y) whole on a folded strip: off neither side nor the top
local PIN_W, PIN_H, PIN_EDGE = 46, 54, 4
local function pinOnStrip(m, x, y)
	if not m.strip or m.docked then return x, y end
	local w = m.mapW or WIN_W
	return clamp(x, PIN_W / 2 + PIN_EDGE, w - PIN_W / 2 - PIN_EDGE), math.max(y, PIN_H + PIN_EDGE)
end

-- The flowing dotted line from you to where the ride goes. ox: the picture's left offset; up: how far it is slid up; cw, ch: its size.
function UI.RouteOnMap(m, mapID, px, py, ox, up, cw, ch)
	local from, to
	if mapID and px and py then
		local dx, dy = wayTo(mapID, S(m.routeDest))
		if dx and dy then
			local w, h = m.mapW or WIN_W, N(m:GetHeight()) or m.mapH
			local vb = visBottom(m)
			local function frac(x, y)
				return { clamp((ox + x * cw) / w, 0.03, 0.97), clamp((y * ch - up) / h, 0.05, math.min(0.95, (vb - 6) / h)) }
			end
			from, to = frac(px, py), frac(dx, dy)
		end
	end
	-- the pin where it ends, clear of m.avoid; the way ends at the pin
	local pin = m.destPin
	local pinX, pinY
	if from and pin then
		local w = m.mapW or WIN_W
		local ph = N(m:GetHeight()) or m.mapH
		pinX, pinY = to[1] * w, to[2] * ph
		local me = px and py and { l = ox + px * cw - 9, r = ox + px * cw + 9, t = py * ch - up - 9, b = py * ch - up + 9 }
		-- (whole on the strip; a pin moved there gives way to you too)
		local sx, sy = pinOnStrip(m, pinX, pinY)
		local moved = sx ~= pinX or sy ~= pinY
		pinX, pinY = sx, sy
		local dx, dy = clearOf(m, pinX, pinY - 27, 23, 27, 27, me, moved)
		if moved or dx ~= 0 or dy ~= 0 then
			pinX, pinY = pinX + dx, pinY + dy
			to = { pinX / w, pinY / ph }
		end
	end
	if from then
		m.route = drawWay(m, from, to)
	elseif m.route or m.routed then
		drawWay(m)
	end
	m.routed = from ~= nil
	if pin then
		if from then
			pin:ClearAllPoints()
			pin:SetPoint("BOTTOM", m, "TOPLEFT", pinX, -pinY)
			if not pin:IsShown() then A.FadeIn(pin, 0.3) end
		else
			pin:Hide()
		end
	end
end

-- the pins, where the picture's own size (cw, ch) puts them and clear of what m.avoid names
local function paintPins(m, pins, ox, up, cw, ch)
	for i, d in ipairs(pins) do
		local p = pinAt(m, i)
		p.key = d.key
		if p.said then sayPin(p) end
		local x, y = d.x * cw + d.dx * MAP.pin, d.y * ch + d.dy * MAP.pin
		local dx, dy = clearOf(m, ox + x, y - up, 15, 15, 15)
		T.PlaceOnce(p, "CENTER", m.canvas, "TOPLEFT", x + dx, -y - dy)
		local size = d.founder and MAP.founder or MAP.pin
		p:SetSize(size, size)
		p.ring:SetSize(size - 2, size - 2)
		p.dot:SetSize(size - 8, size - 8)
		p.dot:SetVertexColor(T.RGB(d.tone))
		p.ring:SetVertexColor(T.RGB(d.founder and "gold" or "white"))
		p.halo:SetSize(size * 2.4, size * 2.4)
		p.halo:SetVertexColor(T.RGB(d.founder and "gold" or "magenta", d.founder and 0.9 or d.glow * 0.8))
		crown(p, "crown", d.founder, d.key)
		crown(p, "vigCrown", d.gold, d.key, "gold")
		p:SetFrameLevel((N(m.dots:GetFrameLevel()) or 0) + (d.founder and 5 or 1))
		if d.open and not p.pulse.running then p.pulse:Start() elseif not d.open and p.pulse.running then p.pulse:Stop() end
		p:Show()
	end
	hidePins(m, #pins + 1)
end

local function paint(m, d)
	if not m.strip then
		m.zone:SetTag(d.zone)
		setShown(m.net, d.offline)
	end
	local art = d.art
	setShown(m.hero, not art)
	setShown(m.canvas, art ~= nil)
	if not art then
		m.layout = nil
		paintHero(m)
		m.me:Hide()
		paintOwn(m)
		hidePins(m, 1)
		UI.RouteOnMap(m, nil)
		return
	end
	local mw, px, py = m.mapW or WIN_W, d.x, d.y
	local k = mw / (MAP.zoom * art.lw)
	local cw, ch, tw, th = art.lw * k, art.lh * k, art.tw * k, art.th * k
	-- you in the middle of the part that shows, as far as the picture reaches
	local ox = clamp(mw / 2 - (px or 0.5) * cw, math.min(0, mw - cw), 0)
	local mid = riderMid(m)
	local up = clamp((py or 0.5) * ch - mid, 0, math.max(0, math.max(0, ch - m.mapH) + m.visH / 2 - mid))
	m.canvas:SetSize(cw, ch)
	T.PlaceOnce(m.canvas, "TOPLEFT", m, "TOPLEFT", ox, up)
	land(m, m.tiles, m.canvas, art.cols * art.rows, function(i)
		return art.files[i], ox + (i - 1) % art.cols * tw, math.floor((i - 1) / art.cols) * th - up, tw, th, 0, 1, 0, 1
	end)
	if px and py then
		T.PlaceOnce(m.me, "CENTER", m.canvas, "TOPLEFT", px * cw, -py * ch)
		if not m.me:IsShown() then
			m.me:Show()
			if not m.noPulse then m.me.pulse:Start() end
		end
	else
		m.me:Hide()
	end
	paintPins(m, d.pins, ox, up, cw, ch)
	paintOwn(m, d.own, cw, ch)
	UI.RouteOnMap(m, d.map, px, py, ox, up, cw, ch)
	m.layout = { mapID = d.map, ox = ox, up = up, cw = cw, ch = ch, px = px, py = py }
end

-- updateMap(m, drivers, view): draws it anew. view: { map =, me = } for another map or another place than where you are.
-- (m.artFor nil: the picture is asked for again)
local ask = {}
local function updateMap(m, list, view)
	ask.drivers, ask.own, ask.was, ask.art = list, not m.strip, m.artFor, m.art
	ask.map, ask.me = view and view.map, view and view.me
	local d = Mod.Data(ask, m.data)
	m.data, m.artFor, m.art = d, d.map, d.art
	m.redraw = m.redraw or function() if m.data and m:IsVisible() then paint(m, m.data) end end
	paint(m, d)
end

---------------------------------------------------------------------------
-- In a side pane, and back
---------------------------------------------------------------------------

-- Every frame inside m, with its level above m's (a move to another parent levels m anew; what lies over the picture must stay there).
local function subLevels(m)
	local out, base = {}, N(m:GetFrameLevel()) or 0
	local function walk(f, depth)
		if depth > 4 then return end
		for _, c in ipairs({ f:GetChildren() }) do
			out[#out + 1] = { c, (N(c:GetFrameLevel()) or base) - base }
			walk(c, depth + 1)
		end
	end
	walk(m, 1)
	return out
end

local function restoreLevels(m, list)
	local base = N(m:GetFrameLevel()) or 0
	for _, e in ipairs(list) do e[1]:SetFrameLevel(math.max(0, math.min(10000, base + e[2]))) end
end

-- Dock(m, holder, opts): m stands in the side pane's holder, on a card of its own, you in the middle of it. opts: x, top, w, h (else the
-- place the World view's card has there). Undock(m): back as it was, shown or hidden as it was. Both can be called again; draw m after.
local function Dock(m, holder, opts)
	if not (m and holder) then return nil end
	opts = opts or {}
	if not m.undocked then
		local pts = {}
		for i = 1, (N(m:GetNumPoints()) or 0) do pts[i] = { m:GetPoint(i) } end
		m.undocked = { parent = m:GetParent(), points = pts, w = m:GetWidth(), h = m:GetHeight(), mapW = m.mapW, mapH = m.mapH, visH = m.visH,
			shown = m:IsShown() }
	end
	local x, top = N(opts.x) or MAP.card.x, N(opts.top) or UI.HEAD_ROW + MAP.card.under
	local w = N(opts.w) or KitMod.WIDE_W - WIN_W - x - T.Look("pad.page")
	local h = N(opts.h) or KitMod.BodyH() - top - MAP.card.foot
	local lv = m.docked ~= holder and subLevels(m) or nil
	m:SetParent(holder)
	if lv then restoreLevels(m, lv) end
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", holder, "TOPLEFT", x, -top)
	m:SetSize(w, h)
	m.mapW, m.mapH, m.visH = w, h, h
	if not m.card then
		m.card = CreateFrame("Frame", nil, m)
		m.card:SetAllPoints(m)
		T.Surface(m.card, "plain")
	end
	m.card:SetFrameLevel(N(m:GetFrameLevel()) or 0)
	m.card:Show()
	m.docked = holder
	return m
end

local function Undock(m)
	local u = m and m.undocked
	if not u then return m end
	local lv = subLevels(m)
	m:SetParent(u.parent)
	restoreLevels(m, lv)
	m:ClearAllPoints()
	for _, p in ipairs(u.points) do m:SetPoint(unpack(p)) end
	m:SetSize(u.w, u.h)
	m.mapW, m.mapH, m.visH = u.mapW, u.mapH, u.visH
	if m.card then m.card:Hide() end
	setShown(m, u.shown ~= false)
	m.undocked, m.docked = nil, nil
	return m
end

-- NewPanel(parent, opts) -> a strip for any page. opts: w, h, still (the ring round you stands still). UpdatePanel(m) -> m.layout: draws
-- it for where you are, with no drivers on it.
local function NewPanel(parent, opts)
	opts = type(opts) == "table" and opts or {}
	local w, h = N(opts.w) or WIN_W, N(opts.h) or MAP.strip
	local m = buildMapPanel(parent, h, h)
	m.strip, m.mapW, m.noPulse = true, w, opts.still and true or nil
	m:SetSize(w, h)
	m.zone:Hide()
	return m
end
local function UpdatePanel(m)
	if type(m) ~= "table" or not m.canvas then return nil end
	updateMap(m, {})
	return m.layout
end

-- UI.MapPanel(parent, opts) -> p: the same strip, told what to show. p:Set{ map = a map (nil: where you are), me = { x, y } or false,
-- pins = drivers (UI.Drivers()), route = a place (the way there), clear = boxes no pin may lie on }
function UI.MapPanel(parent, opts)
	local p = NewPanel(parent, opts)
	local view = {}
	function p.Set(self, d)
		self.routeDest, self.avoid = d.route, d.clear
		view.map, view.me = d.map, d.me
		updateMap(self, d.pins or {}, view)
		return self.layout
	end
	return p
end

Mod.NewPanel, Mod.UpdatePanel, Mod.buildMapPanel, Mod.updateMap, Mod.Dock, Mod.Undock = NewPanel, UpdatePanel, buildMapPanel, updateMap, Dock, Undock
-- [end]
