-- Module: UI.Map.Map
-- Purpose: Pin pool layout (Release, HideAll, PinLevel, Layout), book-from-the-map hover and clicks
--   (M.PlaceUnderCursor, M.BookPlace), M.Refresh, the tick, OpenMap setup, M.Open (the one map opener), M.ShowDriver and wiring.
-- API: M.PlaceUnderCursor, M.DriversTo, M.TagText, M.BookPlace, M.UpdateHover, M.Refresh, M.SetShown,
--   M.ShowDriver, M.Open, M.OpenFor, M.Veil, M.OnlyPill, M.redraws, M.RedrawSoon; (2.9.5) the nearest driver on OpenMap's dungeon
--   card and the right-click on Wuber's button there (both given to OpenMap's own API, nothing hooked on the map)
-- Internals: PinLevel
-- Uses: UI.Map.Base, UI.Map.Pins, UI.Map.Route
-- Events: listens Listen DRIVERS, Listen DRIVE, Listen RIDE, Listen SETTINGS, On ADDON_LOADED, login; fires SETTINGS
-- Standalone: no
-- Test: tests/ui/map/map_test.lua
-- Also tested in: tests/v3_maps/data_test.lua, tests/v3_maps/under_the_mouse_test.lua, tests/perf/map_hover_test.lua
-- From: Map.lua 864-907, 1201-1827 (and lines 68-71: the pin and tick state locals) (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Map.Map", { "UI.Map.Base", "UI.Map.Pins", "UI.Map.Route" })
local BaseMod = W.Mod("UI.Map.Base")
local PinsMod = W.Mod("UI.Map.Pins")
local RouteMod = W.Mod("UI.Map.Route")
local Beside = BaseMod.Beside
local BlizzardPos = BaseMod.BlizzardPos
local CHOSEN_LEVEL = BaseMod.CHOSEN_LEVEL
local CREATOR_LEVEL = BaseMod.CREATOR_LEVEL
local Canvas = BaseMod.Canvas
local BaseChosen = BaseMod.Chosen
local Driver = BaseMod.Driver
local Drivers = BaseMod.Drivers
local GLIDE_ZOOM = BaseMod.GLIDE_ZOOM
local ClickOver = BaseMod.ClickOver
local LEVEL_ABOVE = BaseMod.LEVEL_ABOVE
local MEDIA = BaseMod.MEDIA
local MapFit = BaseMod.MapFit
local MapShown = BaseMod.MapShown
local NewFrame = BaseMod.NewFrame
local OM = BaseMod.OM
local OMHas = BaseMod.OMHas
local OpenMapPos = BaseMod.OpenMapPos
local PinsOn = BaseMod.PinsOn
local PriceRanks = BaseMod.PriceRanks
local Prominence = BaseMod.Prominence
local STATE_LEVEL = BaseMod.STATE_LEVEL
local ShownMapID = BaseMod.ShownMapID
local Stitched = BaseMod.Stitched
local TICK = BaseMod.TICK
local World = BaseMod.World
local Stand = BaseMod.Stand
local WorldUV = BaseMod.WorldUV
local XY = BaseMod.XY
local call = BaseMod.call
local pins = BaseMod.pins
local CanvasMetrics = PinsMod.CanvasMetrics
local NewPin = PinsMod.NewPin
local Draw = PinsMod.Draw
local PlaceAll = PinsMod.PlaceAll
local SetLevels = PinsMod.SetLevels
local StopCreator = PinsMod.StopCreator
local StopPulse = PinsMod.StopPulse
local HideRoute = RouteMod.HideRoute
local UpdateRoute = RouteMod.UpdateRoute
local M = W.Map
local T, FX, UI = W.Theme, W.FX, W.UI

local used = 0           -- pins[1..used] show a driver now
local shownAt            -- when the map was last opened (M.OpenFor)
local ticker             -- the 10 Hz frame (a child of WorldMapFrame: runs only while it shows)
local hooked, omDone = false, false
local lastMap, lastStitched, lastW, lastH, lastS, lastFit, lastWide
local veil, onlyPill

-- a pin put away: nobody's, with nothing on it that a new theme, a setting or the end of a fight could wake
local function Release(pin)
	T.TipHide(pin)
	pin:Hide()
	PinsMod.Under(pin, false)
	PinsMod.Forget(pin)
	pin.key, pin.data, pin.chosen, pin.face, pin.placed = nil, nil, false, nil, nil
	StopPulse(pin)
	StopCreator(pin)
	pin.creator = false
end

local function HideAll()
	for i = 1, used do Release(pins[i]) end
	used = 0
	if veil then veil:Hide() end
	if onlyPill then onlyPill:Hide() end
	-- a tip of the pill goes with it, as a pin's does in Release (Wuber's own tip card, T.TipOwner)
	local owner = T.TipOwner()
	if owner and owner == onlyPill then T.TipHide(owner) end
end

local function PinLevel(child, stitched)
	local ok, base = call(child, "GetFrameLevel")
	base = ok and W.Num(base) or 1
	local level = base + LEVEL_ABOVE
	local api = stitched and OMHas("ArtTopLevel", 2)
	if api then
		local okt, top = pcall(api.ArtTopLevel)
		top = okt and W.Num(top)
		if top and top + 10 > level then level = top + 10 end
	end
	return math.floor(math.min(level, 9000))
end

-- puts every pin where it belongs on the canvas, as large as suits the map; only does work when the canvas changed size or zoom, or the
-- map's window its size (or when forced)
local function Layout(force)
	local child = Canvas()
	if not child or used == 0 then return end
	local w, h, s = CanvasMetrics(child)
	if not w then return end
	local fit, wide = MapFit()
	if not force and w == lastW and h == lastH and s == lastS and fit == lastFit and wide == lastWide then return end
	lastW, lastH, lastS, lastFit, lastWide = w, h, s, fit, wide
	PlaceAll(pins, used, child, w, h, s, fit, wide)
	PinsMod.Laid()
end

---------------------------------------------------------------------------
-- Book from the map: any known place, not only driver pins. Hovering a place shows a small card by the cursor (its name, how many
-- drivers go there, from what price) and a gold "Ride here" button in the map's
-- corner; only that button opens Wuber on the place. Clicks on the map itself are the game's (2.9.5: Ctrl-click
-- places the player's own pin, so Wuber no longer hooks the map's clicks).
---------------------------------------------------------------------------

local RADIUS = 26        -- screen pixels around a place that count as "on" it (on a smaller map fewer, as its pins are smaller: MapFit)
local AFTER_PIN = 0.25   -- seconds the card by the cursor waits when the mouse has left a pin
local GRACE = 2          -- seconds the corner button stays after the cursor leaves a place
local placeData         -- what the card by the cursor says (Mod.PlaceData), filled again each time
local placeCache = {}    -- "<shown>:<stitched>" -> { { place, nx, ny }, ... }
local hover = { }        -- place, at (when last over one), tag, button; x, y (the cursor), ride, pill: the mouse is on that button

-- every place's spot on the shown map (worked out once per map)
local function PlaceSpots(shown, stitched)
	local key = tostring(shown) .. ":" .. tostring(stitched)
	local list = placeCache[key]
	if list then return list end
	list = {}
	if type(W.PLACES) == "table" then
		for _, p in ipairs(W.PLACES) do
			local m, x, y = type(p) == "table" and W.Num(p.mapID), type(p) == "table" and W.Num(p.x), type(p) == "table" and W.Num(p.y)
			if m and x and y and p.kind ~= "zone" then
				local nx, ny
				if stitched then nx, ny = OpenMapPos(m, x, y, shown) else nx, ny = BlizzardPos(m, x, y, shown) end
				-- (2.9.9) the fourth: an entrance inside a city (Ragefire Chasm) on a map that is not the city's own
				local city = p.r and shown ~= p.under and (stitched or shown ~= m) and W.ExactPlace(p.wire)
				if nx then list[#list + 1] = { p, nx, ny, city and city.kind == "city" } end
			end
		end
	end
	placeCache[key] = list
	return list
end

-- the cursor on the canvas (0..1 of the shown map; may lie past it on OpenMap), and on the
-- stitched world (u, v) when OpenMap says
local function CursorOnCanvas(child, shown, stitched)
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if type(sc) == "table" then
		local ok, over = call(sc, "IsMouseOver")
		if ok and W.Plain(over) == false then return nil end
	end
	if stitched then
		local api = OMHas("CursorPosition")
		local okc, u, v
		if api then okc, u, v = pcall(api.CursorPosition) end
		u, v = okc and W.Num(u), okc and W.Num(v)
		if u and v and OMHas("MapFromWorld") then
			local okm, cx, cy = pcall(OpenMapAPI.MapFromWorld, shown, u, v)
			cx, cy = okm and W.Num(cx), okm and W.Num(cy)
			if cx and cy then return cx, cy, u, v end
		end
	elseif type(sc) == "table" and type(sc.GetNormalizedCursorPosition) == "function" then
		local ok, x, y = pcall(sc.GetNormalizedCursorPosition, sc)
		x, y = ok and W.Num(x), ok and W.Num(y)
		if x and y then return x, y end
	end
	-- work it out from the cursor and the canvas's rectangle
	if type(GetCursorPosition) ~= "function" then return nil end
	local ok, mx, my = pcall(GetCursorPosition)
	mx, my = ok and W.Num(mx), ok and W.Num(my)
	local oke, es = call(child, "GetEffectiveScale")
	local okl, l = call(child, "GetLeft")
	local okt, t = call(child, "GetTop")
	es, l, t = oke and W.Num(es), okl and W.Num(l), okt and W.Num(t)
	local w, h = CanvasMetrics(child)
	if not (mx and my and es and es > 0 and l and t and w) then return nil end
	return (mx / es - l) / w, (t - my / es) / h
end

local function MapName(mapID)
	if not (C_Map and type(C_Map.GetMapInfo) == "function") then return nil end
	local ok, info = pcall(C_Map.GetMapInfo, mapID)
	info = ok and W.Plain(info)
	return type(info) == "table" and W.Str(info.name) or nil
end

-- the main place of a zone map: its city, else its own zone entry, else its first town
local function MainPlace(mapID)
	if not mapID or type(W.PLACES) ~= "table" then return nil end
	local zone = MapName(mapID)
	local town
	for _, p in ipairs(W.PLACES) do
		if p.kind == "city" and (p.mapID == mapID or (zone and p.zone == zone)) then return p end
	end
	for _, p in ipairs(W.PLACES) do
		if p.kind == "zone" and p.mapID == mapID then return p end
		if not town and p.kind == "town" and p.mapID == mapID then town = p end
	end
	return town
end

-- The known place under the cursor on the world map (W.PLACES entry), or nil. A place counts
-- within ~26 pixels of its spot; on a city's own map, anywhere. wide = true (a click) also
-- takes the nearest place on the zone under the cursor, then the zone's main place.
local function PlaceAtCursor(wide, child, shown, stitched) -- what the caller has read of the shown map
	local cx, cy, u, v = CursorOnCanvas(child, shown, stitched)
	if not cx then return nil end
	local w, h, s = CanvasMetrics(child)
	if not w then return nil end
	local oke, es = call(child, "GetEffectiveScale")
	es = oke and W.Num(es)
	if not (es and es > 0) then es = s end
	-- (2.9.9) a city and an entrance in it stand on one spot of a zone's or a continent's map: there the city is meant
	local radius = RADIUS * MapFit()
	local best, bestD, door, doorD
	for _, e in ipairs(PlaceSpots(shown, stitched)) do
		local dx, dy = (e[2] - cx) * w * es, (e[3] - cy) * h * es
		local d = math.sqrt(dx * dx + dy * dy)
		if d <= radius then
			if e[4] then
				if not doorD or d < doorD then door, doorD = e[1], d end
			elseif not bestD or d < bestD then
				best, bestD = e[1], d
			end
		end
	end
	if best or door then return best or door end
	local inside = cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1
	-- a city's own map is the city
	if inside and not stitched and type(W.PLACES) == "table" then
		for _, p in ipairs(W.PLACES) do
			if p.kind == "city" and p.mapID == shown then return p end
		end
	end
	if not wide then return nil end
	-- the zone under the cursor: its nearest place, else its main place
	local zoneMap, zx, zy
	if stitched then
		if u and OMHas("MapAt") then
			local ok, m = pcall(OpenMapAPI.MapAt, u, v)
			zoneMap = ok and W.Num(m)
			if zoneMap and OMHas("MapFromWorld") then
				local okm, x, y = pcall(OpenMapAPI.MapFromWorld, zoneMap, u, v)
				zx, zy = okm and W.Num(x), okm and W.Num(y)
			end
		end
	elseif inside then
		zoneMap, zx, zy = shown, cx, cy
		if C_Map and type(C_Map.GetMapInfoAtPosition) == "function" then
			local ok, info = pcall(C_Map.GetMapInfoAtPosition, shown, cx, cy)
			info = ok and W.Plain(info)
			local id = type(info) == "table" and W.Num(info.mapID)
			if id and id ~= shown then
				local x, y = nil, nil
				local cont, wx, wy = World(shown, cx, cy)
				if cont then
					local okv, vec = pcall(CreateVector2D, wx, wy)
					if okv and vec then
						local okp, a, b = pcall(C_Map.GetMapPosFromWorldPos, cont, vec, id)
						if okp then x, y = XY(b) if not x then x, y = XY(a) end end
					end
				end
				zoneMap, zx, zy = id, x, y
			end
		end
	end
	if not zoneMap then return nil end
	if zx and zy and type(W.PlaceAt) == "function" then
		local ok, p = pcall(W.PlaceAt, zoneMap, zx, zy)
		if ok and type(p) == "table" then return p end
	end
	return MainPlace(zoneMap)
end

function M.PlaceUnderCursor(wide)
	if not MapShown() then return nil end
	local child, shown = Canvas(), ShownMapID()
	if not (child and shown) then return nil end
	return PlaceAtCursor(wide, child, shown, Stitched())
end

-- [data]
local function Same(a, b)
	if type(W.SamePlace) == "function" then
		local ok, yes = pcall(W.SamePlace, a, b)
		if ok then return yes == true end
	end
	a, b = W.Str(a), W.Str(b)
	return a ~= nil and b ~= nil and a:lower() == b:lower()
end

-- a very low price stands on no headline: the driver is in the list, last, at the true price
local function Quiet(d)
	local list = W.DriverList
	return type(list) == "table" and type(list.Quiet) == "function" and list.Quiet(d) == true
end

-- drivers to a place (open or busy, not paused, not hidden, not me): count, and the fare to name (W.LowerFare: heard first-hand
-- before told, then the cheapest; nil: none that a headline may show)
-- (4.2.1) The map names the fare of the driver whom the place's button asks first: who is in the place itself, then who stands at an entrance in or near it.
local function DriversTo(place)
	local n, cheapest, cheapestOpen, entrance = 0, nil, nil, nil
	for _, d in ipairs(Drivers()) do
		if d.state ~= "paused" and not (W.myKey and d.key == W.myKey) and (Same(d.dest, place.name) or W.GoesTo(d.dest, place.name)) then
			n = n + 1
			local price = not Quiet(d) and W.Num(d.price) or nil
			if price then
				if W.LowerFare(d, cheapest) then cheapest = d end
				if d.state == "open" and W.AtEntrance(d.dest, place.name) and not W.GuildRideWith(d) then -- (4.2.1) at an entrance: asked after who is in the place itself
					if W.LowerFare(d, entrance) then entrance = d end
				elseif d.state == "open" and W.LowerFare(d, cheapestOpen) then cheapestOpen = d end
			end
		end
	end
	-- (4.2.1) as W.DriverList.PlaceFirst has it: not after one who let this player down, or who asks over 10g while the one at the entrance is cheaper
	local behind = entrance and cheapestOpen and (W.LetDown(cheapestOpen.key)
		or (W.Num(cheapestOpen.price) or 0) > math.max(W.USUAL_MOST, W.Num(entrance.price) or 0))
	local named = not behind and cheapestOpen or entrance or cheapestOpen or cheapest
	return n, named and W.Num(named.price)
end

-- What the map shows: Mod.Data({ at = function(mapID, x, y) -> where on the shown map (nil: not on it), chosen = the chosen driver's
-- key }, out) -> out: pins = the drivers on this map, each as UI.Map.Pins' Data gives them, with x, y (0 to 1); only: the rest of the
-- map is dimmed. A driver keeps their table from one redraw to the next. dx, dy: how far beside the spot, in pin widths (Base's Beside).
-- own: this pin is the player, as riders see them while they are open as a driver (their beacon's words; never a private one). It is no
-- driver of the list: nobody counts or ranks it, it opens nothing, and it stands a little to the left, for another driver may stand there.
local OWN_ASIDE = -0.75
local OWN_FIELDS = { "mapID", "x", "y", "state", "price", "service", "team", "seats", "queue", "badge", "rank" }
local ownRow, pinArg, onSpot = {}, {}, {}
local function Own()
	local b = W.myKey and W.DriverBeacon()
	if not b or b.only then return nil end
	for _, f in ipairs(OWN_FIELDS) do ownRow[f] = b[f] end
	ownRow.key, ownRow.name, ownRow.dest = W.myKey, W.Me(), b.destShown or b.dest
	return ownRow
end
local function Data(a, out)
	out = out or {}
	local list = Drivers()
	local rank, nRank = PriceRanks(list)
	local pinsOut, n = out.pins or {}, 0
	for spot in pairs(onSpot) do onSpot[spot] = nil end
	local own = Own()
	for i = 1, #list + 1 do
		local d = list[i]
		if i > #list then d = own end
		local key = type(d) == "table" and d.key
		if key == W.myKey and d ~= own then own = nil end -- (in the list after all: one pin)
		local mapID, x, y, placed
		if key then mapID, x, y, placed = Stand(d) end
		if mapID then
			local cx, cy = a.at(mapID, x, y)
			if cx then
				n = n + 1
				local it = UI.ItemAt(pinsOut, n, key)
				pinArg.d, pinArg.chosen = d, key == a.chosen
				pinArg.glow, pinArg.creator = Prominence(d, rank, nRank)
				if d == own then pinArg.glow = 0 end
				PinsMod.Data(pinArg, it)
				it.x, it.y, it.own = cx, cy, d == own and own or nil
				if d == own then
					it.dx, it.dy = OWN_ASIDE, 0
				elseif placed then
					local spot = mapID .. ":" .. x .. ":" .. y
					it.dx, it.dy = Beside(onSpot[spot] or 0)
					onSpot[spot] = (onSpot[spot] or 0) + 1
				else
					it.dx, it.dy = 0, 0
				end
			end
		end
	end
	out.pins = UI.CutAfter(pinsOut, n)
	out.only = W.db and W.db.mapOnly and true or false
	return out
end

-- What the tag by the cursor says about a place: name, n drivers, drivers (the words for them), from (the words for the price; nil: none)
local function PlaceData(place, out)
	out = out or {}
	local n, price = DriversTo(place)
	out.id, out.name, out.n = place.name, W.PlaceLabel(tostring(place.name)), n
	out.drivers = n == 0 and W.L["no drivers yet"] or W.Plural(n, "%d driver", "%d drivers")
	out.price = price
	return out
end

-- The open driver standing nearest to a place, on the same continent (among equals the first in the list's own order:
-- the cheapest; one heard first-hand before one known only from others' tables), or nil; one with a very low price only when nobody else is there. Never me, never a hidden, busy or paused driver.
local function NearestDriver(place)
	local cont, px, py = W.PlaceWorld(place)
	if not cont then return nil end
	local best, bestD, bestQuiet
	for _, d in ipairs(Drivers()) do
		if d.state == "open" and W.Num(d.price) and not (W.myKey and d.key == W.myKey) then
			local c, x, y
			if W.Num(d.mapID) and W.Num(d.x) and W.Num(d.y) then c, x, y = World(d.mapID, d.x, d.y) end
			if not c then
				local at = W.Str(d.dest) and W.ExactPlace(d.dest)
				if at then c, x, y = W.PlaceWorld(at) end
			end
			if c == cont then
				local dist = (x - px) ^ 2 + (y - py) ^ 2
				local quiet = Quiet(d)
				local own = best and W.OwnWordFirst(d, best)
				if own == nil and best and bestQuiet ~= quiet then own = bestQuiet end
				if not best or own or (own == nil and dist < bestD) then best, bestD, bestQuiet = d, dist, quiet end
			end
		end
	end
	return best
end

-- [acts]
local Acts = {}

-- opens Wuber on a place: the "book" screen (UI), else Home with the search filled
function Acts.book(place)
	if type(place) == "string" then
		local name = place
		place = nil
		if type(W.ExactPlace) == "function" then
			local ok, p = pcall(W.ExactPlace, name)
			if ok and type(p) == "table" then place = p end
		end
		place = place or { name = name }
	end
	if type(place) ~= "table" or not W.Str(place.name) then return false, "no place" end
	if W.InCombat and W.InCombat() then
		if W.UI and type(W.UI.Toast) == "function" then W.Safe("toast", W.UI.Toast, W.L["Leave combat first"], "warn") end
		return false, "combat"
	end
	if not (W.UI and type(W.UI.Show) == "function") then return false, "no window" end
	W.Sound("click")
	W.UI.Picked("request") -- the player picked this place: the first click on the button of its page counts at once
	local ok, res = W.Safe("book", W.UI.Show, "book", place.name)
	if ok and res ~= false then return true end
	-- no "book" screen yet: Home, with the place in the search box
	W.Safe("book home", W.UI.Show, "home")
	if type(W.UI.SetSearch) == "function" then W.Safe("book search", W.UI.SetSearch, place.name) end
	return true
end

-- The dimming on or off: the rest of the map dimmed
function Acts.only()
	if not W.db then return false, "no db" end
	W.db.mapOnly = not W.db.mapOnly or nil
	W.Sound("click")
	M.Refresh()
	W.Fire("SETTINGS", "mapOnly")
	return true
end

function Acts.window()
	if not (W.UI and type(W.UI.Toggle) == "function") then return false, "no window" end
	W.Safe("window", W.UI.Toggle, true)
	return true
end
Mod.Data, Mod.PlaceData, Mod.Acts = Data, PlaceData, Acts
M.DriversTo = DriversTo
function M.BookPlace(place) return W.UI.Act(Mod, "book", place) end
local function bookPlace(place) return M.BookPlace(place) end -- (the button goes by the public name: the test addon listens there)

-- [draw]

-- the tag's words in one line: "Ride here · Orgrimmar · 2 drivers · from 50s" (or "... · no drivers yet")
local tagData
local function TagText(place)
	tagData = PlaceData(place, tagData)
	local text = T.Code("link") .. W.L["Ride here"] .. "|r  ·  " .. tagData.name .. "  ·  " .. tagData.drivers
	if tagData.price then text = text .. "  ·  " .. W.Lf("from %s", T.Code("fare") .. W.Money(tagData.price) .. "|r") end
	return text
end

---------------------------------------------------------------------------
-- What stands on the map beside the pins: the card by the cursor, the two buttons in the corner, the dimming
---------------------------------------------------------------------------
local CARD = { h = 44, top = 7, foot = 8, side = 7, swirl = 30, gap = 9, pad = 16, up = 16 } -- the card by the cursor
local BTN = { h = 30, gap = 8, edge = 12, sign = 19 } -- the buttons; edge: from the map's edges, sign: the room of a tick

-- The card by the cursor (one frame on the canvas, the same size on screen at any zoom, never takes the mouse).
local FIELDS = { "name", "drivers", "price" }
local function HoverTag(child)
	local tag = hover.tag
	if tag and tag.host == child then return tag end
	tag = NewFrame("Frame", child)
	tag.host = child
	tag:SetSize(160, CARD.h)
	tag:EnableMouse(false)
	T.Surface(tag, "float")
	local x = CARD.pad
	tag.swirl = FX.Portal(tag, CARD.swirl, { disc = true, turn = PinsMod.PORTAL_TURN })
	if tag.swirl then
		tag.swirl:SetPoint("LEFT", tag, "LEFT", CARD.side, 0)
		x = CARD.side + CARD.swirl + CARD.gap
	end
	tag.text = T.Text(tag, "body", "white", "LEFT", "bold")
	tag.text:SetPoint("TOPLEFT", tag, "TOPLEFT", x, -CARD.top)
	tag.line = T.Text(tag, "caption", "quiet", "LEFT", "medium")
	tag.line:SetPoint("BOTTOMLEFT", tag, "BOTTOMLEFT", x, CARD.foot)
	tag.wordsAt = x
	tag:Hide()
	tag.up = false
	hover.tag = tag
	return tag
end
local function PaintTag(tag, v)
	if not T.Changed(tag, v, FIELDS) then return end
	local line = v.drivers
	if v.price then line = line .. "  ·  " .. T.Code("fare") .. W.Lf("from %s", W.Money(v.price)) .. "|r" end
	tag.text:SetText(v.name)
	tag.line:SetText(line)
	tag.w = math.ceil(tag.wordsAt + math.max(T.FitWidth(tag.text, v.name), T.FitWidth(tag.line, line)) + CARD.pad)
	-- (a font with tall letters makes it higher: its two lines never touch)
	tag.h = math.max(CARD.h, math.ceil(CARD.top + (W.Num(tag.text:GetStringHeight()) or 0) + (W.Num(tag.line:GetStringHeight()) or 0) + CARD.foot))
	tag:SetSize(tag.w, tag.h)
end

-- A button on the map: a T.Pill, made with no parent and then put there (NewFrame says why), on a piece of solid glass, for the map under
-- it may be snow. With the Gamepad UI on it carries no click or mouse script (PST-01 B).
-- Without it the caller sets the click itself (the known list of clicks under the map, tests/fixtures/map-taint-known.txt, names each).
local function MapButton(sc, words, style, width, click, tip)
	local b = T.Pill(nil, words, style, width, BTN.h)
	b:SetParent(sc)
	b:RegisterForClicks("LeftButtonUp")
	T.Surface(b, "float", "BACKGROUND", -5)
	if W.GamepadUI() then
		b:SetScript("OnMouseDown", nil)
		b:SetScript("OnMouseUp", nil)
		ClickOver(b, click)
	end
	b:HookScript("OnEnter", function(self) W.Safe("map button tip", tip, self) end)
	b:HookScript("OnLeave", function(self) W.Safe("map button tip", T.TipHide, self) end)
	b.h = BTN.h
	b:Hide()
	return b
end
local function Widen(b, words, more)
	b.w = math.ceil(T.FitWidth(b.label, words) + BTN.h + (more or 0))
	b:SetWidth(b.w)
end

-- the "Ride here" button in the map's corner (shown while over a place, and a moment after)
local function CornerButton()
	local b = hover.button
	if b then return b end
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if type(sc) ~= "table" then return nil end
	local function rideHere(self) W.Safe("ride here", function() if self.place then bookPlace(self.place) end end) end
	b = MapButton(sc, "", "primary", 150, rideHere, function(self)
		if not self.place then return end
		-- (design 4) Wuber's own tip card: a frame under UIParent, never under the game's map
		T.TipShow(self, W.L["Ride here"], W.Lf("Opens Wuber on %s: its drivers, cheapest first.", W.PlaceLabel(tostring(self.place.name))), "ANCHOR_TOP")
	end)
	if not W.GamepadUI() then
		b:SetScript("OnClick", function(self)
			rideHere(self)
		end)
	end
	T.SetFont(b.label, "sub", "bold")
	b.text = b.label
	b:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -BTN.edge, BTN.edge)
	b.up = false
	hover.button = b
	return b
end

local function PaintVeil()
	local c = T.Look("win.shadow")
	veil.tex:SetColorTexture(c[1], c[2], c[3], 0.6)
end
local function UpdateVeil(child, level, on)
	if not on then
		if veil then veil:Hide() end
		return
	end
	if not veil then
		veil = NewFrame("Frame", child)
		veil:SetAllPoints(child)
		veil:EnableMouse(false)
		veil.tex = veil:CreateTexture(nil, "BACKGROUND")
		veil.tex:SetAllPoints(veil)
		PaintVeil()
		T.OnTheme(veil, PaintVeil)
	end
	local vlevel = math.max(0, level - 1)
	if veil.level ~= vlevel then
		veil.level = vlevel
		veil:SetFrameLevel(vlevel)
	end
	veil:Show()
end

local function PlaceCornerButton(b)
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if not (b and type(sc) == "table") then return end
	local beside = onlyPill and onlyPill:IsShown() and true or false
	if b.beside == beside then return end
	b.beside = beside
	b:ClearAllPoints()
	if beside then
		if onlyPill.left then
			b:SetPoint("LEFT", onlyPill, "RIGHT", BTN.gap, 0)
		else
			b:SetPoint("RIGHT", onlyPill, "LEFT", -BTN.gap, 0)
		end
	else
		b:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -BTN.edge, BTN.edge)
	end
end

-- The button for it stands in the first corner of the map that is free, the lower right one first (none: there). Wuber's window can lie over a
-- corner, and a button under it takes no click; the game has things of its own in some corners (WorldMapFrame.overlayFrames).
local CORNERS = { { "BOTTOMRIGHT", -1, 1 }, { "BOTTOMLEFT", 1, 1 }, { "TOPRIGHT", -1, -1 }, { "TOPLEFT", 1, -1 } } -- point, the way in from it
local function Edge(f, how, scale)
	local ok, v = call(f, how)
	v = ok and W.Num(v)
	return v and v * scale
end
-- does this frame lie over the box, in screen units? (each edge is only read while the ones before it leave it open: ten times a second)
local function LiesOver(f, l, b, r, t)
	local ok, shown = call(f, "IsShown")
	if not (ok and W.Plain(shown) == true) then return false end
	local oke, scale = call(f, "GetEffectiveScale")
	scale = oke and W.Num(scale) or 1
	local v = Edge(f, "GetRight", scale)
	if not (v and v > l) then return false end
	v = Edge(f, "GetBottom", scale)
	if not (v and v < t) then return false end
	v = Edge(f, "GetTop", scale)
	if not (v and v > b) then return false end
	v = Edge(f, "GetLeft", scale)
	return v ~= nil and v < r
end
local function FreeCorner(b, sc)
	local oke, scale = call(sc, "GetEffectiveScale")
	scale = oke and W.Num(scale) or 1
	local sl, sr, sb, st = Edge(sc, "GetLeft", scale), Edge(sc, "GetRight", scale), Edge(sc, "GetBottom", scale), Edge(sc, "GetTop", scale)
	if not (sl and sr and sb and st) then return 1 end
	local edge, w, h = BTN.edge * scale, b.w * scale, b.h * scale
	local win, games = type(_G) == "table" and rawget(_G, "WuberFrame") or nil, WorldMapFrame.overlayFrames
	for i, c in ipairs(CORNERS) do
		local l = c[2] < 0 and sr - edge - w or sl + edge
		local low = c[3] > 0 and sb + edge or st - edge - h
		local free = not (win and LiesOver(win, l, low, l + w, low + h))
		if free and type(games) == "table" then
			for _, f in ipairs(games) do
				-- (one as wide as half the map is no button in a corner)
				if type(f) == "table" and LiesOver(f, l, low, l + w, low + h) and (Edge(f, "GetWidth", scale) or 0) < (sr - sl) / 2 then free = false break end
			end
		end
		if free then return i end
	end
	return 1
end

local function PlaceOnlyPill()
	local b = onlyPill
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if not (b and type(sc) == "table") then return end
	local corner = FreeCorner(b, sc)
	if b.corner == corner then return end
	b.corner = corner
	local c = CORNERS[corner]
	b.left = c[2] > 0
	b:ClearAllPoints()
	b:SetPoint(c[1], sc, c[1], c[2] * BTN.edge, c[3] * BTN.edge)
	if hover.button then hover.button.beside = nil end -- ("Ride here" goes with it)
end

local function EnsureOnlyPill()
	if onlyPill then return onlyPill end
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if type(sc) ~= "table" then return nil end
	local words = W.L["Wuber only"]
	local function flip() W.Safe("wuber only", UI.Act, Mod, "only") end
	local b = MapButton(sc, words, "dark", 92, flip, function(self)
		T.TipShow(self, W.L["Wuber only"], W.L["Dims the rest of the map so Wuber's pins stand out."], "ANCHOR_TOP")
	end)
	b:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -BTN.edge, BTN.edge)
	if not W.GamepadUI() then
		b:SetScript("OnClick", function()
			flip()
		end)
	end
	Widen(b, words, BTN.sign) -- (it keeps the room for its tick)
	b.text = b.label
	onlyPill = b
	return b
end

local function UpdateOnlyPill(on)
	local b = EnsureOnlyPill()
	if not b then return end
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	local okl, level = call(sc, "GetFrameLevel")
	level = okl and W.Num(level) or 1
	if b.level ~= level then
		b.level = level
		b:SetFrameLevel(math.min(9990, level + 600))
	end
	if b.on ~= on then
		b.on = on
		b:SetStyle(on and "violet" or "dark")
		b:SetSign(on and "check" or nil)
	end
	PlaceOnlyPill()
	b:Show()
	if hover.button and hover.button.up then PlaceCornerButton(hover.button) end
end

function M.Veil()
	return veil
end

function M.OnlyPill()
	return onlyPill
end

-- the tag and the corner button are shown and hidden here alone, so their own flag says which they are
local function SetHoverShown(f, on)
	if not f or f.up == on then return end
	f.up = on
	if on then f:Show() else f:Hide() end
end

local function HideHover()
	SetHoverShown(hover.tag, false)
	SetHoverShown(hover.button, false)
	hover.place, hover.at, hover.x, hover.y, hover.ride, hover.pill = nil, nil, nil, nil, nil, nil
end

-- The card stays inside the part of the map that is seen: x, y (the cursor, from the canvas's top left, in the card's own units) and the
-- card's width and height -> where its middle goes, and whether it hangs under the cursor (no room over it).
local function InView(child, x, y, width, height)
	local sc = WorldMapFrame.ScrollContainer
	local okl, cl = call(child, "GetLeft")
	local okt, ct = call(child, "GetTop")
	local oke, ce = call(child, "GetEffectiveScale")
	local sl, sr, st, se = W.Num(sc:GetLeft()), W.Num(sc:GetRight()), W.Num(sc:GetTop()), W.Num(sc:GetEffectiveScale())
	cl, ct, ce = okl and W.Num(cl), okt and W.Num(ct), oke and W.Num(ce)
	if not (cl and ct and ce and sl and sr and st and se and se > 0) then return x, y, false end
	local k = ce / se
	local from, to, top = sl - cl * k, sr - cl * k, ct * k - st -- the seen part, from the canvas's left and top
	local half = width / 2 + 4
	if to - from > 2 * half then x = math.max(from + half, math.min(to - half, x)) end
	return x, y, y - top < height + CARD.up + 4
end
-- The card by the cursor in its place: cx, cy = the cursor on the canvas (0 to 1). Where it stands already it is not placed again.
local function PlaceTag(tag, child, cx, cy)
	local w, h, s = CanvasMetrics(child)
	if not (cx and w) then return false end
	local x, y, under = InView(child, cx * w * s, cy * h * s, tag.w, tag.h)
	if tag.x == x and tag.y == y and tag.under == under and tag.s == s then return true end
	tag.x, tag.y, tag.under, tag.s = x, y, under, s
	tag:SetScale(1 / s)
	tag:ClearAllPoints()
	tag:SetPoint(under and "TOP" or "BOTTOM", child, "TOPLEFT", x, -y + (under and -(CARD.up + 12) or CARD.up))
	return true
end
-- [end]
M.TagText = TagText

-- is the mouse on this button of ours (shown: it is up)?
local function OnButton(b, shown)
	if not (b and shown) then return false end
	local ok, on = call(b, "IsMouseOver")
	return ok and W.Plain(on) == true
end

-- 10 Hz while the map shows: the tag by the cursor and the corner button (shown, stitched: the tick has read them)
local function UpdateHover(shown, stitched)
	local child = Canvas()
	if not (child and MapShown() and PinsOn()) then HideHover() return end
	if not shown then shown, stitched = ShownMapID(), Stitched() end
	local b = CornerButton()
	local place = shown and PlaceAtCursor(false, child, shown, stitched) or nil
	local cx, cy
	if place then cx, cy = CursorOnCanvas(child, shown, stitched) end
	-- The mouse on one of the two buttons is not on the map: "Ride here" keeps the place it names, whatever lies under it. (Asked while the
	-- place is not the button's, or when the mouse has moved over one: ten times a second.)
	if place ~= (b and b.place) or cx ~= hover.x or cy ~= hover.y then
		hover.x, hover.y = cx, cy
		hover.ride = OnButton(b, b and b.up)
		hover.pill = not hover.ride and place ~= nil and OnButton(onlyPill, onlyPill and onlyPill:IsShown())
	end
	if hover.ride or hover.pill then place = nil end
	if place then hover.place, hover.at = place, W.Now() end
	-- (a pin under the mouse has a card of its own, and from one pin to the next this one does not flash up between the two)
	if place and not PinsMod.MouseOn() and not (hover.left and GetTime() - hover.left < AFTER_PIN) then
		local tag = HoverTag(child)
		placeData = PlaceData(place, placeData)
		PaintTag(tag, placeData)
		if PlaceTag(tag, child, cx, cy) then
			local level = PinLevel(child, stitched) + 32
			if tag.level ~= level then
				tag.level = level
				tag:SetFrameLevel(math.min(9990, level))
			end
			SetHoverShown(tag, true)
		else
			SetHoverShown(tag, false)
		end
	else
		SetHoverShown(hover.tag, false)
	end
	if not b then return end
	-- over a place it stays; else (after one) while the cursor is on the shown button, or for GRACE seconds
	local keep = place
	if not keep and hover.place then keep = hover.ride or (hover.at and W.Now() - hover.at <= GRACE) end
	if keep then
		local p = place or hover.place
		if b.place ~= p then
			b.place = p
			local words = W.Lf("Ride here: %s", W.PlaceLabel(tostring(p.name))) -- (display only: b.place keeps the English name)
			b:SetLabel(words)
			Widen(b, words, 6)
		end
		local okl, level = call(WorldMapFrame.ScrollContainer, "GetFrameLevel")
		level = okl and W.Num(level) or 1
		if b.level ~= level then
			b.level = level
			b:SetFrameLevel(math.min(9990, level + 600))
		end
		PlaceCornerButton(b)
		SetHoverShown(b, true)
	else
		hover.place = nil
		SetHoverShown(b, false)
		b.place = nil
	end
end
M.UpdateHover = function() UpdateHover() end

local Setup

local function Chosen()
	local key = BaseChosen and BaseChosen()
	if key then return key end
	return nil
end

local mapData, dataArg = nil, {}
function dataArg.at(mapID, x, y)
	if dataArg.stitched then return OpenMapPos(mapID, x, y, dataArg.shown) end
	return BlizzardPos(mapID, x, y, dataArg.shown)
end

-- (a pin under the mouse has a card of its own: the place's goes at once, not at the next tick)
local function pinEntered() W.Safe("map pin", SetHoverShown, hover.tag, false) end
local function pinLeft() hover.left = GetTime() end
local function onePin()
	local pin = NewPin(Canvas())
	pin:HookScript("OnEnter", pinEntered)
	pin:HookScript("OnLeave", pinLeft)
	return pin
end

function M.Refresh()
	if Setup then Setup() end
	if not (MapShown() and PinsOn()) then
		HideAll()
		UpdateRoute()
		return
	end
	local child = Canvas()
	local shown = ShownMapID()
	if not (child and shown) then
		HideAll()
		UpdateRoute()
		return
	end
	local stitched = Stitched()
	lastMap, lastStitched = shown, stitched
	local level = PinLevel(child, stitched)
	dataArg.shown, dataArg.stitched, dataArg.chosen = shown, stitched, Chosen()
	mapData = Data(dataArg, mapData)
	UpdateVeil(child, level, mapData.only)
	UpdateOnlyPill(mapData.only)
	local n = #mapData.pins
	local moved = n ~= used -- (placed: not on a pin that is new or was put away)
	PinsMod.Whose(pins, mapData.pins, onePin, Release)
	for i = 1, n do
		local v, pin = mapData.pins[i], pins[i]
		-- (your own pin under everybody else's: a click there is the other driver's)
		local over = level + (v.own and 0 or v.chosen and CHOSEN_LEVEL or (v.creator and v.state ~= "paused" and CREATOR_LEVEL) or (STATE_LEVEL[v.state] or 0))
		if not pin.placed or pin.nx ~= v.x or pin.ny ~= v.y or pin.dx ~= v.dx or pin.dy ~= v.dy or pin.level ~= over or pin.chosen ~= v.chosen or pin.creator ~= v.creator then moved = true end
		pin.nx, pin.ny, pin.dx, pin.dy, pin.placed = v.x, v.y, v.dx, v.dy, true
		SetLevels(pin, over)
		Draw(pin, v)
		pin:Show()
	end
	used = n
	-- (a driver's row comes in several times a second, and mostly nobody has moved: then no pin is given its place again)
	Layout(moved)
	UpdateRoute() -- (it ends at the ring of the driver's pin)
	-- the card under the mouse says what a click opens now
	local owner = T.TipOwner()
	if owner and owner.key and owner.auraRing then PinsMod.Tooltip(owner) end
end

---------------------------------------------------------------------------
-- Following the map: hooks, the 10 Hz tick, OpenMap callbacks and menu
---------------------------------------------------------------------------

local function tickBody()
	local id, st = ShownMapID(), Stitched()
	if id ~= lastMap or st ~= lastStitched then
		M.Refresh()
	else
		Layout(false)
		UpdateRoute()
	end
	UpdateHover(id, st)
	PlaceOnlyPill()
	if hover.button and hover.button.up then PlaceCornerButton(hover.button) end
end

-- The card by the cursor goes with the mouse at every picture: moved ten times a second it stuttered behind it. What it says, and whether it
-- is there, is the tick's.
local function followBody()
	local child = Canvas()
	if child then PlaceTag(hover.tag, child, CursorOnCanvas(child, lastMap, lastStitched)) end
end
local function Tick(self, elapsed)
	if hover.tag and hover.tag.up then W.Safe("map tag", followBody) end
	self.wait = (self.wait or 0) + (tonumber(elapsed) or 0)
	if self.wait < TICK then return end
	self.wait = 0
	W.Safe("map tick", tickBody)
end

-- (2.9.5) OpenMap's dungeon card tells us the dungeon by the name the client shows (a wing: "Scarlet Monastery - Library",
-- or "<name> (Scarlet Monastery - Library)" in another language). The game names an instance by its id
-- (GetRealZoneText(id)), so the same id finds Wuber's own place for it in every language (W.INSTANCE_PLACE, Core.Places).
local function DungeonPlace(name)
	name = W.Str(name)
	if not name or name == "" then return nil end
	local p = W.ExactPlace(name)
	if p then return p.kind == "dungeon" and p or nil end
	if type(GetRealZoneText) ~= "function" then return nil end
	for id, place in pairs(W.INSTANCE_PLACE) do
		local ok, zone = pcall(GetRealZoneText, id)
		zone = ok and W.Str(zone) or nil
		if zone and zone ~= "" and name:find(zone, 1, true) then return W.ExactPlace(place) end
	end
	return nil
end

-- the section on OpenMap's dungeon card: a title and one line, or nil (nobody near, a dungeon Wuber has no place for, or
-- Wuber's drivers are switched off on the map). Asked by OpenMap whenever it fills the card.
local function DungeonSection(info)
	if not PinsOn() then return nil end
	local list = type(info) == "table" and info.instances
	if type(list) ~= "table" then return nil end
	for _, inst in ipairs(list) do
		local place = type(inst) == "table" and DungeonPlace(inst.name) or nil
		local d = place and NearestDriver(place)
		if d then
			local name = W.ShowName(W.Str(d.name) or "?", "driver", "as")
			return "Wuber", { W.Lf("Nearest driver: %s · %s · %s", name, W.PlaceLabel(W.Str(d.dest) or "?"),
				T.Code("fare") .. W.Money(W.Num(d.price)) .. "|r") }
		end
	end
	return nil
end

local function OpenWuber() W.UI.Act(Mod, "window") end

local function SetupOpenMap()
	if omDone then return end
	local api = OM()
	if not api then return end
	omDone = true
	if type(api.RegisterMenuToggle) == "function" then
		W.Safe("map menu", api.RegisterMenuToggle, "Wuber", {
			id = "drivers",
			label = W.L["Wuber drivers"],
			icon = MEDIA .. "pin",
			get = function() return PinsOn() end,
			set = function(on) M.SetShown(on) end,
			-- (2.9.5; OpenMap's API version 5, an older one does not look at these two) on Wuber's button on its map
			onRightClick = OpenWuber,
			rightClickTip = W.L["open Wuber"],
		})
	end
	if type(api.RegisterDungeonSection) == "function" then
		W.Safe("map dungeon card", api.RegisterDungeonSection, "Wuber", function(info)
			local ok, title, lines = pcall(DungeonSection, info)
			if ok then return title, lines end
			return nil
		end)
	end
	if type(api.RegisterCallback) == "function" then
		pcall(api.RegisterCallback, M, "OpenMap_ViewChanged", function()
			W.Safe("map view", M.Refresh)
		end)
		pcall(api.RegisterCallback, M, "OpenMap_StitchedChanged", function()
			W.Safe("map stitched", M.Refresh)
		end)
	end
end

-- (3.0.0) For how many seconds the map has been open with the pins on, or nil: Net.Discovery looks for drivers for a map that stays open.
-- (OpenMap draws on the game's own map, so this is both.)
function M.OpenFor()
	if not (hooked and PinsOn() and MapShown()) then return nil end
	return math.max(0, (W.Num(GetTime()) or 0) - (W.Num(shownAt) or 0))
end

Setup = function()
	SetupOpenMap()
	if hooked then return end
	local map = WorldMapFrame
	if not (map and type(map.HookScript) == "function" and Canvas()) then return end
	hooked = true
	ticker = NewFrame("Frame", map)
	ticker:SetScript("OnUpdate", Tick)
	map:HookScript("OnShow", function() shownAt = GetTime() W.Safe("map show", M.Refresh) end)
	map:HookScript("OnHide", function() W.Safe("map hide", function() HideAll() HideRoute() HideHover() end) end)
	if type(hooksecurefunc) == "function" and type(map.OnMapChanged) == "function" then
		pcall(hooksecurefunc, map, "OnMapChanged", function() W.Safe("map change", M.Refresh) end)
	end
end

function M.SetShown(on)
	if not W.db then return end
	W.db.mapPins = on and true or false
	M.Refresh()
	W.Fire("SETTINGS", "mapPins")
end

-- The ONE place Wuber opens the world map, or moves an open one to another map (mapID optional). It asks the game
-- to do it (C_Map.OpenWorldMap), so none of the map's own Lua runs in Wuber's name: opening it with ShowUIPanel,
-- OpenWorldMap, ToggleWorldMap, :Show() or :SetMapID() from addon code can leave the map refusing to open in a
-- fight, or without quest pins, until a reload. Never in combat (the safe opener is refused then too). Only a game
-- with no C_Map.OpenWorldMap falls back to the old way. True when the map shows afterwards.
function M.Open(mapID)
	if W.GamepadUI() then return false end -- (PST-01 B) with the Gamepad UI on the addon never opens the map
	if W.InCombat and W.InCombat() then return false end
	mapID = W.Num(mapID)
	if not (mapID and mapID > 0) then mapID = nil end
	local open = type(C_Map) == "table" and C_Map.OpenWorldMap
	if type(open) == "function" then
		if mapID then pcall(open, mapID) else pcall(open) end
		return MapShown() == true
	end
	local map = WorldMapFrame -- fallback: this game has no safe opener
	if not map then return false end
	if not MapShown() and type(ShowUIPanel) == "function" then pcall(ShowUIPanel, map) end
	if not MapShown() then return false end
	if mapID then call(map, "SetMapID", mapID) end
	return true
end

-- Opens the world map on a driver. With OpenMap's stitched map: glides there.
function M.ShowDriver(key)
	-- opening or moving the world map from addon code in combat can be blocked and taint it
	if W.InCombat and W.InCombat() then
		if W.UI and W.UI.Toast then W.UI.Toast(W.L["Leave combat first, then open the map."], "warn") end
		return false
	end
	local d = Driver(key)
	if not d then return false end
	local mapID, x, y = W.Num(d.mapID), W.Num(d.x), W.Num(d.y)
	if not (mapID and mapID > 0) then return false end
	local map = WorldMapFrame
	if not map then return false end
	if W.GamepadUI() and not MapShown() then return false end -- (PST-01 B) it will not open the map
	M.focus = key
	Setup()
	local wasShown = MapShown()
	if not wasShown then M.Open() end
	local function go()
		if not MapShown() then return end
		local api = Stitched() and OMHas("ShowWorld")
		local u, v
		if api and x and y then u, v = WorldUV(mapID, x, y) end
		if u then
			local zoom = GLIDE_ZOOM
			if OMHas("GetView") then
				local ok, _, _, now = pcall(api.GetView)
				now = ok and W.Num(now)
				if now and now > zoom then zoom = now end
			end
			pcall(api.ShowWorld, u, v, zoom)
		else
			M.Open(mapID)
		end
		M.Refresh()
	end
	if not wasShown and OM() then
		W.After(0.05, go) -- OpenMap decides stitched or not as the map opens
	else
		go()
	end
	return true
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------

-- DRIVERS can fire dozens of times a second when many beacons land (review #10): the pins
-- redraw at most every quarter second, once after the burst (a ride change redraws at once).
local REDRAW_GAP = 0.25
local redrawAt, redrawDue = 0, false
M.redraws = 0 -- (tests)
local function redrawSoon()
	if not MapShown() then return end
	if redrawDue then return end
	local t = W.Num(GetTime()) or 0
	local wait = REDRAW_GAP - (t - redrawAt)
	if wait <= 0 then
		redrawAt = t
		M.redraws = M.redraws + 1
		M.Refresh()
		return
	end
	redrawDue = true
	W.After(wait, function()
		redrawDue = false
		redrawAt = W.Num(GetTime()) or 0
		if MapShown() then
			M.redraws = M.redraws + 1
			W.Safe("map redraw", M.Refresh)
		end
	end)
end
M.RedrawSoon = redrawSoon

-- (3.0.3) the drivers' own pins and prices: twice a second at most
local PINS_EVERY = 0.5
local pinsDue = false
W.Listen("DRIVERS", function()
	if pinsDue or not MapShown() then return end
	local wait = PINS_EVERY - ((W.Num(GetTime()) or 0) - redrawAt)
	if wait <= 0 then return redrawSoon() end
	pinsDue = true
	W.After(wait, function()
		pinsDue = false
		redrawSoon()
	end)
end)
W.Listen("DRIVE", redrawSoon) -- (the player's own pin)
W.Listen("RIDE", function() if MapShown() then M.Refresh() end end)
W.Listen("SETTINGS", function() if MapShown() or used > 0 then M.Refresh() end end)

W.On("ADDON_LOADED", function(name)
	name = W.Plain(name)
	if name == "Blizzard_WorldMap" or name == "OpenMap" then Setup() end
end)

W.OnLogin(function() Setup() end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.PinLevel = PinLevel
Mod.hover = hover -- (for tests and the gallery: the card by the cursor and the button)
