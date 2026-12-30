-- Module: UI.Map.Base
-- Purpose: World-map constants, colours that read on the map, guarded helpers, OpenMap and Blizzard map positions, the driver
--   list for pins.
-- API: W.Map, M.focus
-- Internals: BadgeInfo, Beside, BlizzardPos, CHOSEN_LEVEL, CREATOR_LEVEL, CREATOR_SCALE, Canvas, Chosen, ClickOver, DOT, Driver,
--   Drivers, FLOW, GAP, GLIDE_ZOOM, IsFav, LEVEL_ABOVE, MAX_DOTS, MEDIA, MapFit, MapShown, MapXY, NewFrame, OM, OMHas, OnMap,
--   OpenMapPos, PIN, Pic, PinsOn, PriceRanks, Prominence, ROUTE, STATE_LEVEL, ScaleTo, Seed, ShownMapID, Stand, Stitched, TICK, Text,
--   World, WorldUV, XY, call, pins, plainIcon
-- Uses: (none: Core via W)
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: yes
-- Test: tests/ui/map/base_test.lua
-- From: Map.lua 1-381 (its pin and tick state locals, lines 68-71, moved to UI.Map.Map) (Wuber 2.2.1)
--
-- Wuber: drivers on the world map, both on Blizzard's map and on OpenMap's stitched map.
-- (3.0.0) Each driver is a small portal in a dark disc, turning, in the theme's colour: wide open while they are open, half shut while
-- busy, shut while paused. Round an open one runs a light; the cheaper, the stronger its glow (W.Prominence). A very low price is a plain
-- pin. The creator's pin is bigger, crowned and gold. Badges, favourite hearts; hidden drivers are not drawn. Hover: who, where to,
-- how much. Click: the Wuber window opens on Confirm for that driver; nothing else is closed. While a ride is under way
-- (requesting..portal) a dotted line flows from the rider to the destination.
--
-- W.Map.Refresh()            redraw the pins and the route (cheap; nothing while the map is closed)
-- W.Map.ShowDriver(key)      open the world map on that driver (OpenMap: glide there)
-- W.Map.Open([mapID])        the one way Wuber opens the world map: the game's safe opener, never in combat
-- W.Map.SetShown(on)         pins on or off (W.db.mapPins)
-- W.Map.RouteOnPanel(frame, fromXY, toXY [, opts])
--                            the same flowing dotted line on any frame (Home's mini map):
--                            fromXY/toXY = { x, y } (or { x = , y = }) as fractions 0..1 of
--                            the frame from its top-left corner; nil hides it. opts: dot, gap
--                            (pixels), level (above the frame), alpha, room (pixels: how far
--                            the light at its end may go). Returns a handle with
--                            :Hide(); also W.Map.HideRouteOnPanel(frame).
-- W.Map.PlaceUnderCursor([wide])  the W.PLACES entry under the cursor on the world map, or nil
--                            (wide: a click's wider search: the zone's nearest or main place)
-- W.Map.BookPlace(place|name)     opens Wuber on a place (UI's "book" screen, else Home + search)
-- Book from the map: hovering a known place shows "Ride here · 2 drivers · from 50s" by the
-- cursor and a "Ride here" button in the map's corner; Ctrl-click books it.

local _, W = ...
local Mod = W.Module("UI.Map.Base", {})

local M = {}
W.Map = M

local MEDIA = "Interface\\AddOns\\" .. tostring(W.ADDON or "Wuber") .. "\\Media\\"
local PIN = 24           -- the pin's size on the large map, whatever the zoom
-- (3.0.0) On a smaller map the pins are smaller: FIT.small of that in the game's own window (its map is 467 high) and in every smaller one,
-- whole from a map FIT.full high (the maximised one is 620 at the least, on a screen of 5 to 4), evenly between the two.
local FIT = { small = 2 / 3, window = 467, full = 619 }
local TICK = 0.1         -- 10 Hz while the map is open
local GLIDE_ZOOM = 4     -- OpenMap: at least this close when showing a driver
local LEVEL_ABOVE = 500  -- pins sit this far above the canvas (Blizzard's own pins stay below)

-- the rider's ride is under way in these states: its driver is the chosen one
local LIVE = { requesting = true, accepted = true, invited = true, ingroup = true, summoning = true,
	portal = true, arrived = true, paying = true }
-- the route line shows while the rider is still on the way
local ROUTE = { requesting = true, accepted = true, invited = true, ingroup = true, summoning = true, portal = true }

local DOT = 6            -- route dot size on screen (pixels)
local GAP = 16           -- route dot spacing on screen (pixels), more when the line is long
local MAX_DOTS = 40      -- route dots per line, at most
local FLOW = 0.7         -- seconds for the dots to flow one gap
local CREATOR_SCALE = 1.3

-- (3.0.0) What lies on the game's map lies on a picture nobody can choose, light in one place and dark in the next. So a pin, a ring and
-- the route have a dark line of their own round them, and their colour is the theme's hue at its brightest: OnMap("accent") -> r, g, b.
-- Gold is the gold of what stands on black (the look's island.tag): a light theme's own gold is a brown.
local function OnMap(role)
	local T = W.Theme
	local r, g, b
	if role == "gold" then
		local c = T.Look("island.tag")
		return c[1], c[2], c[3]
	end
	r, g, b = T.RGB(role)
	local hi = math.max(r, g, b, 0.01)
	return r / hi, g / hi, b / hi
end
-- Pic(frame, new, old, size, layer, sub): one of the version 3 pictures (Media/v3), until the game's restart the older one
local function Pic(frame, new, old, size, layer, sub)
	local t = frame:CreateTexture(nil, layer, nil, sub)
	t:SetTexture(MEDIA .. (new and W.Theme.HasArt() and "v3\\" .. new or old))
	if size then t:SetSize(size, size) end
	t:SetPoint("CENTER", frame, "CENTER", 0, 0)
	return t
end

-- open drivers draw above busy ones, busy above paused, the creator above them, the chosen on top
local STATE_LEVEL = { open = 12, busy = 6, paused = 0 } -- each pin uses six levels
local CREATOR_LEVEL, CHOSEN_LEVEL = 18, 24

local pins = {}          -- the pool: every pin frame ever made, reused for ever
local plainIcon = setmetatable({}, { __mode = "k" }) -- textures standing in for FX frames
local contCache = {}     -- uiMapID -> continentID or false

M.focus = nil            -- the driver ShowDriver last showed (highlighted until a ride says otherwise)

---------------------------------------------------------------------------
-- Small guarded helpers
---------------------------------------------------------------------------

-- a frame made with NO parent, then parented: with the game's Gamepad UI on, a frame created WITH a parent inside an
-- open game window (the world map) makes the game rebuild that window's navigation inside our code and taints it
local function NewFrame(kind, parent, template)
	local f = CreateFrame(kind, nil, nil, template)
	if parent ~= nil then f:SetParent(parent) end
	return f
end

-- With the game's Gamepad UI on (W.GamepadUI), Wuber's map frames carry no click or mouse script (the controller's
-- navigation reads them as buttons and blames the addon). A click is taken from the game-wide GLOBAL_MOUSE_DOWN / UP
-- events instead: left button, the pointer over the frame, pressed and released on the same frame; of the frames the
-- pointer is over, the topmost (strata, then level, then the later one) takes it. up(frame, button) is what OnClick did.
local STRATA_RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local clickable, clickList, pressedOn = {}, {}, nil

-- is the frame the one the game says the pointer is on (or an ancestor of it)? True when the game cannot say
local function PointerOn(f)
	local foci
	if type(GetMouseFoci) == "function" then
		local ok, list = pcall(GetMouseFoci)
		if ok and type(list) == "table" then foci = list end
	elseif type(GetMouseFocus) == "function" then
		local ok, one = pcall(GetMouseFocus)
		if ok and one ~= nil then foci = { one } end
	end
	if not foci or foci[1] == nil then return true end
	for _, focus in ipairs(foci) do
		local at, n = focus, 0
		while at ~= nil and n < 60 do
			if at == f then return true end
			at = type(at.GetParent) == "function" and at:GetParent() or nil
			n = n + 1
		end
	end
	return false
end

local function TopClickable()
	local best, bestKey
	for i = 1, #clickList do
		local f = clickList[i]
		if f:IsVisible() and f:IsMouseOver() and PointerOn(f) then
			local key = (STRATA_RANK[f:GetFrameStrata()] or 3) * 1e8 + (f:GetFrameLevel() or 0) * 1e4 + i
			if not bestKey or key > bestKey then best, bestKey = f, key end
		end
	end
	return best
end

local function ClickOver(frame, up, down)
	if clickable[frame] then clickable[frame] = { up = up, down = down } return end
	clickable[frame] = { up = up, down = down }
	clickList[#clickList + 1] = frame
	if #clickList > 1 then return end
	W.On("GLOBAL_MOUSE_DOWN", function(button)
		pressedOn = nil
		if W.Plain(button) ~= "LeftButton" then return end
		local f = TopClickable()
		pressedOn = f
		local h = f and clickable[f].down
		if h then W.Safe("map click", h, f, "LeftButton") end
	end)
	W.On("GLOBAL_MOUSE_UP", function(button)
		local was = pressedOn
		pressedOn = nil
		if W.Plain(button) ~= "LeftButton" or not was then return end
		local f = TopClickable()
		local h = f == was and clickable[f].up
		if h then W.Safe("map click", h, f, "LeftButton") end
	end)
end

local function call(obj, method, ...)
	if obj == nil then return false end
	local f = obj[method]
	if type(f) ~= "function" then return false end
	return pcall(f, obj, ...)
end

-- the x, y of a vector the game handed over (nil if secret or not a vector)
local function XY(vec)
	vec = W.Plain(vec)
	if type(vec) ~= "table" then return nil end
	local f = vec.GetXY
	if type(f) ~= "function" then return nil end
	local ok, x, y = pcall(f, vec)
	if not ok then return nil end
	x, y = W.Num(x), W.Num(y)
	if x and y then return x, y end
	return nil
end

local function Canvas()
	local map = WorldMapFrame
	local sc = map and map.ScrollContainer
	local child = sc and sc.Child
	if type(child) == "table" and type(child.GetWidth) == "function" then return child end
	return nil
end

local function MapShown()
	local ok, shown = call(WorldMapFrame, "IsShown")
	return ok and W.Plain(shown) and true or false
end

-- MapFit() -> how large the pins are on the map as it is drawn now (FIT.small to 1), and the scale of the map's window against the rest of
-- the screen (another addon may have one that is dragged larger by its scale). It goes by the part of the window that holds the map, its
-- shorter side, so a zoom into a zone changes nothing.
local function MapFit()
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if type(sc) ~= "table" then return 1, 1 end
	local okw, w = call(sc, "GetWidth")
	local okh, h = call(sc, "GetHeight")
	w, h = okw and W.Num(w), okh and W.Num(h)
	if not (w and h and w > 0 and h > 0) then return 1, 1 end
	local oks, s = call(sc, "GetEffectiveScale")
	local oku, u = call(UIParent, "GetEffectiveScale")
	s, u = oks and W.Num(s), oku and W.Num(u)
	local k = s and u and s > 0 and u > 0 and s / u or 1
	local t = (math.min(w, h) * k - FIT.window) / (FIT.full - FIT.window)
	return FIT.small + (1 - FIT.small) * math.max(0, math.min(1, t)), k
end

local function ShownMapID()
	local ok, id = call(WorldMapFrame, "GetMapID")
	return ok and W.Num(id) or nil
end

local function PinsOn()
	return not (W.db and W.db.mapPins == false)
end

---------------------------------------------------------------------------
-- OpenMap (optional): API major 1; ArtTopLevel from version 2
---------------------------------------------------------------------------

local function OM()
	local api = OpenMapAPI
	if type(api) == "table" and api.major == 1 then return api end
	return nil
end

local function OMHas(name, version)
	local api = OM()
	if not (api and type(api[name]) == "function") then return nil end
	if version and not (type(api.version) == "number" and api.version >= version) then return nil end
	return api
end

local function Stitched()
	local api = OMHas("IsStitched")
	if not api then return false end
	local ok, on = pcall(api.IsStitched)
	return ok and W.Plain(on) == true
end

local function WorldUV(mapID, x, y)
	local api = OMHas("WorldFromMap")
	if not api then return nil end
	local ok, u, v = pcall(api.WorldFromMap, mapID, x, y)
	if not ok then return nil end
	u, v = W.Num(u), W.Num(v)
	if u and v then return u, v end
	return nil
end

-- a driver's place on the stitched canvas (may lie outside 0..1: the view shows past the host map)
local function OpenMapPos(mapID, x, y, shown)
	local api = OMHas("MapFromWorld")
	if not api then return nil end
	local u, v = WorldUV(mapID, x, y)
	if not u then return nil end
	local ok, cx, cy = pcall(api.MapFromWorld, shown, u, v)
	if not ok then return nil end
	cx, cy = W.Num(cx), W.Num(cy)
	if cx and cy then return cx, cy end
	return nil
end

---------------------------------------------------------------------------
-- Blizzard's map: the driver's own map, or a map that holds it (through world coordinates)
---------------------------------------------------------------------------

-- continentID, world x, world y of a map position: W.WorldPos (Places.lua) when it is there,
-- else straight from C_Map
local function World(mapID, x, y)
	if type(W.WorldPos) == "function" then
		local ok, cont, wx, wy = pcall(W.WorldPos, mapID, x, y)
		if ok then
			cont = W.Num(cont)
			if type(W.Plain(wx)) == "table" then wx, wy = XY(wx) else wx, wy = W.Num(wx), W.Num(wy) end
			if cont and wx and wy then return cont, wx, wy end
		end
	end
	if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function" and type(CreateVector2D) == "function") then
		return nil
	end
	local ok, vec = pcall(CreateVector2D, x, y)
	if not ok or vec == nil then return nil end
	local ok2, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, vec)
	if not ok2 then return nil end
	cont = W.Num(cont)
	if not cont then return nil end
	local wx, wy = XY(pos)
	if not wx then return nil end
	return cont, wx, wy
end

local function ContinentOf(mapID)
	local c = contCache[mapID]
	if c == nil then
		c = World(mapID, 0.5, 0.5) or false
		contCache[mapID] = c
	end
	return c or nil
end

-- where a map position falls on the shown map (may lie outside 0..1); nil across continents
local function MapXY(mapID, x, y, shown)
	if mapID == shown then return x, y end
	if not (C_Map and type(C_Map.GetMapPosFromWorldPos) == "function" and type(CreateVector2D) == "function") then
		return nil
	end
	local cont, wx, wy = World(mapID, x, y)
	if not cont then return nil end
	local shownCont = ContinentOf(shown)
	if shownCont and shownCont ~= cont then return nil end -- another continent
	local okv, vec = pcall(CreateVector2D, wx, wy)
	if not okv or vec == nil then return nil end
	local ok, a, b = pcall(C_Map.GetMapPosFromWorldPos, cont, vec, shown)
	if not ok then return nil end
	-- the game returns uiMapID, position; take the vector wherever it is
	local px, py = XY(b)
	if not px then px, py = XY(a) end
	return px, py
end

local function BlizzardPos(mapID, x, y, shown)
	local px, py = MapXY(mapID, x, y, shown)
	if not px or px < 0 or px > 1 or py < 0 or py > 1 then return nil end
	return px, py
end

---------------------------------------------------------------------------
-- The drivers
---------------------------------------------------------------------------

local function Hidden(key)
	local h = W.db and W.db.hidden
	return key ~= nil and type(h) == "table" and h[key] and true or false
end

local function Drivers()
	local list
	if type(W.DriversSorted) == "function" then
		local ok, l = pcall(W.DriversSorted)
		if ok and type(l) == "table" then list = l end
	end
	if not list then
		list = {}
		if type(W.drivers) == "table" then
			for k, d in pairs(W.drivers) do
				if type(d) == "table" then list[#list + 1] = d end
			end
			table.sort(list, function(a, b) return tostring(a.key) < tostring(b.key) end)
		end
	end
	-- hidden drivers are never drawn (Net filters them too; this is the belt to its braces)
	local out = {}
	for i = 1, #list do
		local d = list[i]
		if type(d) == "table" and not Hidden(d.key) then out[#out + 1] = d end
	end
	return out
end

-- Stand(d) -> mapID, x, y, and whether that is only the place's own spot: where a driver stands. One who has not said it yet (known from
-- another player's list, or a message without it) stands at their place; nil when that is no place Wuber knows. The row itself is left
-- as it is: a position in it is always the driver's own word.
local function Stand(d)
	local mapID, x, y = W.Num(d.mapID), W.Num(d.x), W.Num(d.y)
	if mapID and mapID > 0 and x and y then return mapID, x, y, false end
	local name = W.Str(d.dest)
	local p = name and W.ExactPlace(name)
	if type(p) ~= "table" then return nil end
	if p.mapID then return p.mapID, p.x, p.y, true end
	if p.at then return p.at[1], p.at[2], p.at[3], true end -- (a flight master's town: its spot on the zone's map)
	-- a town with nothing but its flight master's world position: the game knows the map under it
	local cont, wx, wy = W.PlaceWorld(p)
	if not (cont and C_Map and type(C_Map.GetMapPosFromWorldPos) == "function" and type(CreateVector2D) == "function") then return nil end
	local ok, id, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(wx, wy))
	id = ok and W.Num(id)
	x, y = XY(pos)
	if id and x then return id, x, y, true end
	return nil
end

-- Beside(n) -> dx, dy in pin widths (right, down): where the nth driver more goes who stands on the very same spot. The first of them
-- (n = 0) is on it, the others lie round it, each to be seen and clicked.
local function Beside(n)
	if n < 1 then return 0, 0 end
	local r, a = 0.6 * math.sqrt(n + 1), (n - 1) * 2.4
	return r * math.cos(a), r * math.sin(a)
end

local function IsCreator(d)
	if type(W.IsCreator) ~= "function" then return false end
	local ok, yes = pcall(W.IsCreator, d.key or d.name)
	if ok and yes == true then return true end
	if d.name and d.name ~= d.key then
		ok, yes = pcall(W.IsCreator, d.name)
		return ok and yes == true
	end
	return false
end

local function IsFav(key)
	if key == nil then return false end
	if type(W.IsFav) == "function" then
		local ok, yes = pcall(W.IsFav, key)
		if ok then return yes and true or false end
	end
	local f = W.db and W.db.favs
	return type(f) == "table" and f[key] and true or false
end

-- price ranks among open drivers (for the glow when W.Prominence isn't there)
local function PriceRanks(list)
	local prices, seen = {}, {}
	for i = 1, #list do
		local d = list[i]
		local p = W.Num(d.price)
		if d.state == "open" and p and not seen[p] then
			seen[p] = true
			prices[#prices + 1] = p
		end
	end
	table.sort(prices)
	local rank = {}
	for i, p in ipairs(prices) do rank[p] = i end
	return rank, #prices
end

-- glow 0..1 and whether this is the creator: W.Prominence (Net), else the same rule here:
-- the cheaper the open driver, the stronger (others at most 0.7), the creator always 1.0
local function Prominence(d, rank, n)
	if type(W.Prominence) == "function" then
		local ok, glow, creator = pcall(W.Prominence, d)
		glow = ok and W.Num(glow)
		if glow then return math.max(0, math.min(1, glow)), creator == true end
	end
	local creator = IsCreator(d)
	if creator then return d.state == "open" and 1 or 0.5, true end
	if d.state ~= "open" then return 0, false end
	local r = rank[W.Num(d.price) or -1]
	if not r or n <= 1 then return 0.7, false end
	return 0.15 + 0.55 * (1 - (r - 1) / (n - 1)), false
end

-- a small number from a name, so three crowns don't spin in step
local function Seed(text)
	text = tostring(text or "")
	local h = 0
	for i = 1, #text do h = (h * 31 + text:byte(i)) % 9973 end
	return h
end

-- a badge id -> { id, name, tex } from W.BADGES (a list or a map; unknown ids: nil)
local function BadgeInfo(id)
	id = W.Str(id)
	if not id or id == "" or type(W.BADGES) ~= "table" then return nil end
	local e = W.BADGES[id]
	if e == nil then
		for _, x in ipairs(W.BADGES) do
			if type(x) == "table" and x.id == id then e = x break end
		end
	end
	if e == nil then return nil end
	if type(e) ~= "table" then e = { name = W.Str(e) } end
	local tex = e.tex or e.texture or e.icon
	-- W.BADGES names a bare file ("badge_skull"): make it a full Media path, or the pin draws blank (white)
	if type(tex) == "string" and tex ~= "" and not tex:find("[\\/]") then tex = "Interface\\AddOns\\Wuber\\Media\\" .. tex end
	return { id = id, name = W.Str(e.name) or id, tex = tex }
end

local function Driver(key)
	if key == nil or type(W.drivers) ~= "table" then return nil end
	local d = W.drivers[key]
	if type(d) == "table" then return d end
	return nil
end

-- (3.0.2) Pins that lie on each other: whichever was drawn last got every click. Crowd(pin, list, size) -> the place and its drivers under this
-- pin, cheapest first, or nil when it stands by itself. A click then opens the place's list, and the player chooses. size: how wide a pin is
-- drawn; two of them lie on each other when their middles are closer than OVER of that. Only drivers to the same place who are not paused.
local OVER = 0.6
local function Middle(f)
	local x, y = f:GetCenter()
	x, y = W.Num(x), W.Num(y)
	local s = W.Num(f:GetEffectiveScale()) or 1
	if x and y then return x * s, y * s, s end
end
local function Crowd(pin, list, size)
	local d = Driver(pin.key)
	if not d or not W.Str(d.dest) then return nil end
	local x, y, s = Middle(pin)
	if not x then return nil end
	local near, all = (size * s * OVER) ^ 2, { d }
	for _, p in ipairs(list) do
		local o = p ~= pin and p.key ~= nil and p.key ~= W.myKey and p:IsShown() and Driver(p.key) or nil
		if o and o.state ~= "paused" and W.Str(o.dest) and (o.dest == d.dest or W.SamePlace(o.dest, d.dest)) then
			local ox, oy = Middle(p)
			if ox and (ox - x) ^ 2 + (oy - y) ^ 2 < near then all[#all + 1] = o end
		end
	end
	if #all < 2 or pin.key == W.myKey then return nil end
	table.sort(all, function(a, b)
		local pa, pb = W.Num(a.price) or 0, W.Num(b.price) or 0
		if pa ~= pb then return pa < pb end
		return a.key < b.key
	end)
	return d.dest, all
end
-- the lines of such a pin's card: everybody there with their fare (the first CROWD_LINES), and what a click does
local CROWD_LINES = 8
local function CrowdLines(all)
	local lines = {}
	for i = 1, math.min(#all, CROWD_LINES) do
		local d = all[i]
		local fare = W.GuildRideWith(d) and W.L["On the house"] or W.Money(W.Num(d.price) or 0)
		lines[i] = { W.ShowName(Mod.Text(d.name, "?"), "driver", "as") .. " · " .. fare .. (d.state == "busy" and W.L[" · busy"] or ""), "white" }
	end
	if #all > CROWD_LINES then lines[#lines + 1] = { "...", "muted" } end
	lines[#lines + 1] = { W.L["Click to see every driver here."], "glow" }
	return lines
end

local function Chosen()
	local ride = W.ride
	if type(ride) == "table" and LIVE[ride.state] and ride.driverKey then return ride.driverKey end
	if M.focus and Driver(M.focus) then return M.focus end
	return nil
end

local function Text(v, fallback)
	return W.Str(v) or fallback
end

local function ScaleTo(a, from, to)
	local f = a.SetScaleFrom or a.SetFromScale
	local t = a.SetScaleTo or a.SetToScale
	if f then f(a, from, from) end
	if t then t(a, to, to) end
end

-- internals other modules use (bound at load by later modules, or called late)
Mod.BadgeInfo = BadgeInfo
Mod.BlizzardPos = BlizzardPos
Mod.Beside = Beside
Mod.CHOSEN_LEVEL = CHOSEN_LEVEL
Mod.CREATOR_LEVEL = CREATOR_LEVEL
Mod.CREATOR_SCALE = CREATOR_SCALE
Mod.Canvas = Canvas
Mod.Chosen = Chosen
Mod.Crowd = Crowd
Mod.CrowdLines = CrowdLines
Mod.ClickOver = ClickOver
Mod.DOT = DOT
Mod.Driver = Driver
Mod.Drivers = Drivers
Mod.FLOW = FLOW
Mod.GAP = GAP
Mod.GLIDE_ZOOM = GLIDE_ZOOM
Mod.IsFav = IsFav
Mod.LEVEL_ABOVE = LEVEL_ABOVE
Mod.MAX_DOTS = MAX_DOTS
Mod.MEDIA = MEDIA
Mod.MapFit = MapFit
Mod.MapShown = MapShown
Mod.MapXY = MapXY
Mod.NewFrame = NewFrame
Mod.OM = OM
Mod.OMHas = OMHas
Mod.OnMap = OnMap
Mod.OpenMapPos = OpenMapPos
Mod.PIN = PIN
Mod.Pic = Pic
Mod.PinsOn = PinsOn
Mod.PriceRanks = PriceRanks
Mod.Prominence = Prominence
Mod.ROUTE = ROUTE
Mod.STATE_LEVEL = STATE_LEVEL
Mod.ScaleTo = ScaleTo
Mod.Seed = Seed
Mod.ShownMapID = ShownMapID
Mod.Stand = Stand
Mod.Stitched = Stitched
Mod.TICK = TICK
Mod.Text = Text
Mod.World = World
Mod.WorldUV = WorldUV
Mod.XY = XY
Mod.call = call
Mod.pins = pins
Mod.plainIcon = plainIcon
