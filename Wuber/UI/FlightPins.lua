-- Module: UI.FlightPins
-- Purpose: Summon price tags on the flight master's map (TaxiFrame or FlightMapFrame): a marker centred on each
--   flight point an open driver summons to, and a clickable price tag beside it. Neither is drawn over Wuber's
--   window (a marker whose ring meets it is hidden; a tag steps to a clear side, else hides).
-- API: Mod.Refresh, Mod.Hide, Mod.Pins, Mod.Why
-- Internals: mapFrame, aboveStrata, anyNodePlaced, rectOf, hits, hitsAny, onScreen, shownRect, windowRects, shortName, placeKey, driverName,
--   Data, Acts, tooltipLine, getHolder, buildMarker, buildTag, placeTag, onOpen, onResize, onHidden, onWinChange,
--   onWinResize, hookWin (hooks the window, phone, status bar, pill and Wuber's small frames), windowRects (the shown Wuber rectangles), hookMaps
-- Uses: UI.Kit
-- Later: UI.Map.Pins (Mod.Ring, Mod.PriceTag, and what a click goes by: Says, Under, Press, Whose, Laid), Theme.Flow (Mod.mark)
-- Events: listens On TAXIMAP_OPENED, On TAXIMAP_CLOSED, On ADDON_LOADED, On PLAYER_LOGIN, On PLAYER_ENTERING_WORLD,
--   Listen DRIVERS, Listen SETTINGS (what the tags say), Listen FOLD, Listen PAGE (the window moved or changed shape: place the tags again); fires (none)
-- Standalone: no
-- Test: tests/v24/flightpins_test.lua
-- Also tested in: tests/v3_maps/data_test.lua, tests/v3_maps/under_the_mouse_test.lua
-- From: new in Wuber 2.4 (part 4)

local _, W = ...
local Mod = W.Module("UI.FlightPins", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local money = KitMod.money
local myKey = KitMod.myKey
local safeScript = KitMod.safeScript
local T = W.Theme
local UI = W.UI

local CFG = {
	markerInner = 14,
	markerSize = 38,
	markerHalf = 19,
	btnHalf = 9,
	tagH = 20, -- (UI.Map.Pins' price tag)
	tagGap = 4,
	hitPad = 1,
	check = 0.25, -- (r49 D) how often the map watch looks at the Wuber frames: the mini card follows the window a moment after a fold
	step = 12, steps = 7, reach = 150, -- how far from its point a tag may go on a crowded map
	fresh = 0.5, -- seconds until a change among the drivers shows
	levelOffset = 20,
	ringChrome = 24, -- the ring's frame is its inner size plus this (UI.Map.Pins, Ring)
	ringMinInner = 4, -- a ring smaller than this is not drawn
}

local holder
local pool = {}
local active = {}
local watchToken, openToken, resizePending, winResizePending, lastWinKey
local laidOut = {} -- everything the tags were last placed by, one value after another (Changed); on: they still stand so
local hooked = {}
local winHooked = {}
local hookWin
local MAP_NAMES = { "TaxiFrame", "FlightMapFrame" }
local REFRESH_AFTER = { 0.1, 0.5, 1 } -- (run 1, item 3) Daylight UI re-lays the map out after it shows

-- The game's flight map that is showing: TaxiFrame, else the newer FlightMapFrame (as UI.Bird).
local function mapFrame()
	for _, name in ipairs(MAP_NAMES) do
		local f = _G[name]
		if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then return f end
	end
	return nil
end

local STRATA_UP = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN",
	FULLSCREEN = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "TOOLTIP", TOOLTIP = "TOOLTIP" }
-- One strata above the map's, so a skin's art on the map (Daylight UI) never covers the tags.
local function aboveStrata(strata) return STRATA_UP[strata] or "HIGH" end

-- A frame's rectangle in UIParent units (l, r, t, b), or nil when it cannot be read.
local function rectOf(f)
	if type(f) ~= "table" or type(f.GetLeft) ~= "function" then return nil end
	local l, r, t, b = N((call(f.GetLeft, f))), N((call(f.GetRight, f))), N((call(f.GetTop, f))), N((call(f.GetBottom, f)))
	if not (l and r and t and b) then return nil end
	local fs = N((call(f.GetEffectiveScale, f))) or 1
	local us = N((call(UIParent.GetEffectiveScale, UIParent))) or 1
	local k = us > 0 and fs / us or 1
	return { l = l * k, r = r * k, t = t * k, b = b * k }
end

local function hits(a, b, pad)
	local p = pad or 0
	return a.l < b.r + p and b.l < a.r + p and a.b < b.t + p and b.b < a.t + p
end

local function hitsAny(rect, list, pad)
	for i = 1, #list do
		if hits(rect, list[i], pad) then return true end
	end
	return false
end

local function onScreen(rect, sw, sh)
	if sw <= 0 or sh <= 0 then return true end
	return rect.l >= 0 and rect.r <= sw and rect.b >= 0 and rect.t <= sh
end

-- (r49 D) Every shown Wuber frame a pin must not lie over: the window (whichever of win, phone, top shows) and the
-- small named frames the player sees beside it (the drive button and its mini card, the crew offer, the bell).
local WUBER_FRAMES = { "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberCrewOffer", "WuberBell" }

local function shownRect(f)
	if type(f) ~= "table" or type(f.IsVisible) ~= "function" then return nil end
	if W.Plain(call(f.IsVisible, f)) ~= true then return nil end
	local r = rectOf(f)
	if not r or r.r <= r.l or r.t <= r.b then return nil end
	return r
end

local function windowRects()
	local ui = KitMod.ui
	local out = {}
	if type(ui) == "table" then
		local wins = { ui.win, ui.phone, ui.top }
		for i = 1, 3 do
			local r = shownRect(wins[i])
			if r then out[#out + 1] = r end
		end
	end
	for _, name in ipairs(WUBER_FRAMES) do
		local r = shownRect(rawget(_G, name))
		if r then out[#out + 1] = r end
	end
	return out
end

local function winRectKey(list)
	local parts = {}
	for i = 1, #(list or {}) do
		local r = list[i]
		parts[i] = math.floor(r.l + 0.5) .. "," .. math.floor(r.r + 0.5) .. "," .. math.floor(r.b + 0.5) .. "," .. math.floor(r.t + 0.5)
	end
	return table.concat(parts, ";")
end

-- Strips the ", <Zone>" suffix from a taxi node name and trims whitespace.
local function shortName(raw)
	local s = S(raw)
	if not s then return nil end
	local head = s:match("^([^,]+)") or s
	head = head:match("^%s*(.-)%s*$")
	if head == "" then return nil end
	return head
end

-- Canonical place key used to match a driver's destination against a flight point name.
local function placeKey(raw)
	local head = shortName(raw)
	if not head then return nil end
	local p = type(W.FindPlace) == "function" and call(W.FindPlace, head) or nil
	if type(p) ~= "table" and raw ~= head and type(W.FindPlace) == "function" then
		p = call(W.FindPlace, raw)
	end
	local name = (type(p) == "table" and S(p.name)) or head
	if type(W.NormPlace) == "function" then
		local nk = S((call(W.NormPlace, name)))
		if nk and nk ~= "" then return nk end
	end
	return string.lower(name)
end

local function driverName(d)
	local svc = S(d.service) and W.ShowService(S(d.service), S(d.name))
	if svc and svc ~= "" then return svc end
	local nm = S(d.who) or (S(d.name) and W.ShowName(S(d.name), "driver", "as"))
	if nm and nm ~= "" then return nm end
	local sh = S(d.short)
	if sh and sh ~= "" then return sh end
	return "?"
end

-- [data]
-- What the price tags say: Mod.Data({ { name = "Crossroads, The Barrens", kind = "REACHABLE" }, ... }, out) -> out: one entry for each
-- of these flight points that an open driver summons to, in their order:
--   id (the flight point's name), at (its place in the list given), driver (the key a click opens), price, cantFly, quiet
--   who, place, wait (seconds until the summon), fly (minutes the flight takes; nil: not known, or no flight)
-- The open driver a booking there asks first (W.LowerFare: the cheapest) is on a place's tag, never me. One with a very low price only where nobody else goes: at the true price.
local function Data(points, out)
	out = out or {}
	local quiet = W.DriverList and W.DriverList.Quiet
	local me, best = myKey(), {}
	for _, d in ipairs(UI.Drivers() or {}) do
		if type(d) == "table" and d.state == "open" and d.key ~= me then
			local pk, price = placeKey(d.dest), N(d.price)
			if pk and price then
				local low, cur = quiet ~= nil and quiet(d) == true, best[pk]
				if not cur or (cur.low and not low) or (cur.low == low and W.LowerFare(d, cur.d)) then best[pk] = { d = d, price = price, low = low } end
			end
		end
	end
	local n = 0
	for i, point in ipairs(points) do
		local pk = point.name and placeKey(point.name)
		local top = pk and best[pk]
		if top then
			best[pk] = nil -- (a place with two flight points: one tag)
			n = n + 1
			local d, it = top.d, UI.ItemAt(out, n, point.name)
			it.at, it.driver, it.price, it.quiet = i, d.key, top.price, top.low
			it.cantFly = point.kind ~= nil and point.kind ~= "" and point.kind ~= "CURRENT" and point.kind ~= "REACHABLE"
			it.who, it.place = driverName(d), S(d.dest) or shortName(point.name) or "?"
			local wait = type(UI.SummonWait) == "function" and N((call(UI.SummonWait))) or 30
			it.wait = math.max(1, math.floor(wait + 0.5))
			local secs = not it.cantFly and type(W.FlightTime) == "function" and N((call(W.FlightTime, nil, it.place))) or nil
			it.fly = secs and secs > 0 and math.max(1, math.floor(secs / 60 + 0.5)) or nil
		end
	end
	return UI.CutAfter(out, n)
end

-- [acts]
local Acts = {}
-- a click on a tag: Wuber opens on that driver, the flight map stays. The player picked them: the first click on the button of the page
-- that opens counts at once. said: a driver's key, or what the tag says, { key =, price =, place = }: then nothing opens when the driver
-- is gone, dearer or goes elsewhere by now -> false, "gone", "price" or "place" (the rule of the slots).
function Acts.open(said)
	local key = said
	if type(said) == "table" then key = said.key end
	local d = key and UI.Driver(key)
	if type(said) == "table" then
		if not d then return false, "gone" end
		if W.myKey and key == W.myKey then return false, "self" end
		if d.state == "paused" then return false, "paused" end
		if (N(d.price) or 0) > (said.price or 0) then return false, "price" end
		if S(d.dest) ~= said.place then return false, "place" end
	elseif d then
		if W.myKey and key == W.myKey then return false, "self" end
		if d.state == "paused" then return false, "paused" end
	end
	if not key then return false, "nobody" end
	UI.Picked("request")
	if not UI.IsShown() then UI.Toggle(true) end
	UI.Show("confirm", key)
	return true
end
Mod.Data, Mod.Acts = Data, Acts

-- [draw]

local function tooltipLine(v)
	-- (decisions H, the author's words) the price beside the wait: the time first with no "about", then "costing" and
	-- the gold price. The flying sentence after it is a time alone and keeps "about".
	local line = W.Lf("%s · summon to %s · %s sec · costing %s", v.who, W.PlaceLabel(v.place), v.wait, T.Code("fare") .. money(v.price) .. "|r")
	if v.cantFly then return line .. ". " .. W.L["No flight discovered here yet."] end
	if v.fly then return line .. ". " .. W.Lf("Flying: about %s min.", v.fly) end
	return line
end

local function getHolder()
	if not holder then
		holder = CreateFrame("Frame", "WuberFlightPins", UIParent)
		holder:EnableMouse(false)
		holder:Hide()
	end
	return holder
end

-- the ring round a flight point: hollow, the game's own point stands in it
local function buildMarker(parent)
	local m = CreateFrame("Frame", nil, parent)
	m:SetSize(CFG.markerSize, CFG.markerSize)
	m:EnableMouse(false)
	m.aura = W.Mod("UI.Map.Pins").Ring(m, CFG.markerInner)
	m.aura:Hide()
	m:Hide()
	return m
end

-- the price beside it
local function buildTag(parent)
	local Pins = W.Mod("UI.Map.Pins")
	local tag = Pins.PriceTag(parent, "Button", true)
	tag.face = true -- (its price can be read without the mouse on it)
	tag:EnableMouse(true)
	tag:RegisterForClicks("LeftButtonUp")
	safeScript(tag, "OnClick", function() Pins.Press(tag, Mod, Mod.Refresh) end)
	local function mouse(on)
		return function(self)
			self:Lit(on)
			Pins.Under(self, on)
		end
	end
	tag:HookScript("OnEnter", mouse(true))
	tag:HookScript("OnLeave", mouse(false))
	tag:HookScript("OnHide", mouse(false))
	tag:Hide()
	return tag
end
-- one flight point's ring and tag, for as long as a driver goes there
local function newSlot()
	local h = getHolder()
	return { marker = buildMarker(h), tag = buildTag(h) }
end
local function putAway(slot)
	slot.marker.aura:Hide()
	slot.marker:Hide()
	slot.tag:Hide()
	slot.tag.driverKey = nil
	W.Mod("UI.Map.Pins").Forget(slot.tag)
end

-- Tries right, left, above, then below the flight point; rejects any side overlapping a flight button or Wuber's window.
-- area: the map's picture. A tag stays whole on it when one of the places close to its point allows that.
local function placeTag(cx, cy, mh, btnRect, tw, th, obstacles, placedTags, sw, sh, area)
	local gap = CFG.tagGap -- (mh: half the ring as it is drawn; beside a neighbour it is smaller, and the tag may come closer)
	local leftEdge = math.min(btnRect.l, cx - mh)
	local rightEdge = math.max(btnRect.r, cx + mh)
	local botEdge = math.min(btnRect.b, cy - mh)
	local topEdge = math.max(btnRect.t, cy + mh)
	local cands = {
		{ l = rightEdge + gap, r = rightEdge + gap + tw, b = cy - th / 2, t = cy + th / 2 },
		{ l = leftEdge - gap - tw, r = leftEdge - gap, b = cy - th / 2, t = cy + th / 2 },
		{ l = cx - tw / 2, r = cx + tw / 2, b = topEdge + gap, t = topEdge + gap + th },
		{ l = cx - tw / 2, r = cx + tw / 2, b = botEdge - gap - th, t = botEdge - gap },
	}
	-- (r3 D) more sides when the four are taken by other pins' rings or tags: the corners, then a row further out
	local function add(l, b) cands[#cands + 1] = { l = l, r = l + tw, b = b, t = b + th } end
	add(rightEdge + gap, topEdge + gap)
	add(rightEdge + gap, botEdge - gap - th)
	add(leftEdge - gap - tw, topEdge + gap)
	add(leftEdge - gap - tw, botEdge - gap - th)
	add(rightEdge + gap, cy + th / 2 + gap)
	add(rightEdge + gap, cy - th * 1.5 - gap)
	add(leftEdge - gap - tw, cy + th / 2 + gap)
	add(leftEdge - gap - tw, cy - th * 1.5 - gap)
	add(cx - tw / 2, topEdge + gap * 2 + th)
	add(cx - tw / 2, botEdge - gap * 2 - th * 2)
	for i = 1, #cands do
		local c = cands[i]
		if c.l >= area.l and c.r <= area.r and c.b >= area.b and c.t <= area.t and onScreen(c, sw, sh)
			and not hitsAny(c, obstacles, CFG.hitPad) and not hitsAny(c, placedTags, CFG.hitPad) then return c end
	end
	-- (r51 P) still crowded: the same eight spots further out, step by step, so a tag need not lie over another's price (3.0.0: never so
	-- far that it looks like another flight point's)
	for k = 1, CFG.steps do
		local dx, dy = CFG.step * k, CFG.step * k
		add(rightEdge + gap + dx, cy - th / 2)
		add(leftEdge - gap - tw - dx, cy - th / 2)
		add(cx - tw / 2, topEdge + gap + dy)
		add(cx - tw / 2, botEdge - gap - th - dy)
		add(rightEdge + gap + dx, topEdge + gap + dy)
		add(rightEdge + gap + dx, botEdge - gap - th - dy)
		add(leftEdge - gap - tw - dx, topEdge + gap + dy)
		add(leftEdge - gap - tw - dx, botEdge - gap - th - dy)
	end
	local bestOnScreen, bestClearTags, bestAny
	for i = 1, #cands do
		local c = cands[i]
		if not hitsAny(c, obstacles, CFG.hitPad) then
			local scr = onScreen(c, sw, sh)
			local clearTags = not hitsAny(c, placedTags, CFG.hitPad)
			if scr and clearTags then return c end
			if scr and not bestOnScreen then bestOnScreen = c end
			if clearTags and not bestClearTags then bestClearTags = c end
			if not bestAny then bestAny = c end
		end
	end
	if bestOnScreen then return bestOnScreen end
	-- (gauntlet #41) nothing fits on the screen: the nearest spot near the pin, on the screen, clear of the buttons, rings, windows and
	-- other tags (a tag far from its pin would mislead); none: the tag is left off (never drawn off the screen over a window)
	if sw and sh and sw >= tw and sh >= th then
		local reach = CFG.reach ^ 2
		local step, bestG, bestD = math.max(4, math.floor(th / 2)), nil, nil
		for y = 0, sh - th, step do
			for x = 0, sw - tw, step do
				local d = (x + tw / 2 - cx) ^ 2 + (y + th / 2 - cy) ^ 2
				if d <= reach and (not bestD or d < bestD) then
					local s = { l = x, r = x + tw, b = y, t = y + th }
					if not hitsAny(s, obstacles, CFG.hitPad) and not hitsAny(s, placedTags, CFG.hitPad) then bestG, bestD = s, d end
				end
			end
		end
		if bestG then return bestG end
		return nil
	end
	return bestClearTags or bestAny
end

function Mod.Hide()
	watchToken = nil
	laidOut.on = nil
	active = {}
	for i = 1, #pool do putAway(pool[i]) end
	if holder then holder:Hide() end
end

-- Notes one value of what the tags are placed by -> the next one's number, and whether anything has changed so far
local function Noted(i, value, changed)
	if type(value) == "number" then value = math.floor(value * 10 + 0.5) end
	if laidOut[i] == value then return i + 1, changed end
	laidOut[i] = value
	return i + 1, true
end
local function NotedBox(i, r, changed)
	i, changed = Noted(i, r.l, changed)
	i, changed = Noted(i, r.r, changed)
	i, changed = Noted(i, r.b, changed)
	return Noted(i, r.t, changed)
end
-- Has anything the tags are placed by, or say, changed since they were last placed? The map and its layer, the screen, the flight points,
-- Wuber's windows, the offers, the look of the words. (Looking for free spots is by far the dearest part of a redraw.)
local WORDS = { "id", "at", "driver", "price", "cantFly", "quiet", "who", "place", "wait", "fly" }
local function Changed(mr, strata, level, screenW, screenH, boxes, list)
	local i, changed = 1, not laidOut.on
	i, changed = NotedBox(i, mr, changed)
	i, changed = Noted(i, strata, changed)
	i, changed = Noted(i, level, changed)
	i, changed = Noted(i, screenW, changed)
	i, changed = Noted(i, screenH, changed)
	i, changed = Noted(i, W.Mod("Theme.Flow").mark, changed)
	i, changed = Noted(i, #boxes, changed)
	for _, r in ipairs(boxes) do i, changed = NotedBox(i, r, changed) end
	i, changed = Noted(i, #list, changed)
	for _, v in ipairs(list) do
		for _, k in ipairs(WORDS) do i, changed = Noted(i, v[k] == nil and "" or v[k], changed) end
	end
	return changed
end

-- [end]

local offers -- what the tags say (Mod.Data), the same table at every redraw
local shownNow = 0 -- how many tags show
Mod.placings = 0 -- (tests) how often the tags were given their places
-- Builds or updates the flight map pins; returns the number of price tags shown.
function Mod.Refresh()
	if W.db and W.db.flightOffers == false then
		Mod.Hide()
		return 0
	end
	local map = mapFrame()
	if not map then
		Mod.Hide()
		return 0
	end
	local mr = rectOf(map)
	if not mr or mr.r <= mr.l or mr.t <= mr.b then
		Mod.Hide()
		return 0
	end
	local count = type(NumTaxiNodes) == "function" and N((call(NumTaxiNodes))) or 0
	count = math.min(count, 200)
	if count <= 0 then
		Mod.Hide()
		return 0
	end

	-- Map area for TaxiNodePosition fallback (TaxiRouteMap, or FlightMapFrame's ScrollContainer, when shown, else the map).
	local mapArea = mr
	local routeMap = _G["TaxiRouteMap"]
	if map ~= _G["TaxiFrame"] then routeMap = map.ScrollContainer end
	-- (run 1) Daylight UI puts the map art (InsetBg) inside a bigger window under a header: use it when no route map shows
	-- (r52) a nil routeMap must not hide InsetBg: ipairs stops at the first nil in Lua 5.1, so the list is walked by index
	local areas = { routeMap, map.InsetBg }
	for ai = 1, 2 do
		local area = areas[ai]
		if type(area) == "table" and type(area.IsShown) == "function" and W.Plain(call(area.IsShown, area)) == true then
			local rr = rectOf(area)
			if rr and rr.r > rr.l and rr.t > rr.b then mapArea = rr break end
		end
	end

	-- Read every flight point's button rect (as an obstacle), then ask which of them an open driver summons to.
	local obstacles, points, places = {}, {}, {}
	for i = 1, count do
		local nodeName = type(TaxiNodeName) == "function" and S((call(TaxiNodeName, i))) or nil
		local cx, cy, btnRect
		local btn = _G["TaxiButton" .. i]
		if type(btn) == "table" and type(btn.IsShown) == "function" and W.Plain(call(btn.IsShown, btn)) == true then
			local br = rectOf(btn)
			if br and br.r > br.l and br.t > br.b then
				cx, cy, btnRect = (br.l + br.r) / 2, (br.b + br.t) / 2, br
			end
		end
		if not btnRect and type(TaxiNodePosition) == "function" then
			local nx, ny = call(TaxiNodePosition, i)
			nx, ny = N(nx), N(ny)
			if nx and ny and not (nx == 0 and ny == 0) and nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1 then
				cx = mapArea.l + nx * (mapArea.r - mapArea.l)
				cy = mapArea.t - ny * (mapArea.t - mapArea.b)
				btnRect = { l = cx - CFG.btnHalf, r = cx + CFG.btnHalf, t = cy + CFG.btnHalf, b = cy - CFG.btnHalf }
			end
		end
		if btnRect then
			obstacles[#obstacles + 1] = btnRect
			if nodeName then
				local kind = type(TaxiNodeGetType) == "function" and S((call(TaxiNodeGetType, i))) or nil
				points[#points + 1] = { name = nodeName, kind = kind }
				places[#points] = { cx = cx, cy = cy, btnRect = btnRect }
			end
		end
	end
	offers = Data(points, offers)
	local matches = {}
	for i = 1, #offers do
		local m = places[offers[i].at]
		m.v = offers[i]
		matches[i] = m
	end

	if #matches == 0 then
		Mod.Hide()
		return 0
	end

	local winRects = windowRects()
	lastWinKey = winRectKey(winRects)
	for i = 1, #winRects do obstacles[#obstacles + 1] = winRects[i] end
	hookWin()

	local h = getHolder()
	local strata = aboveStrata(S((call(map.GetFrameStrata, map))) or "MEDIUM")
	local level = (N((call(map.GetFrameLevel, map))) or 1) + CFG.levelOffset
	local screenW = N((call(UIParent.GetWidth, UIParent))) or 0
	local screenH = N((call(UIParent.GetHeight, UIParent))) or 0
	if not Changed(mr, strata, level, screenW, screenH, obstacles, offers) and h:IsShown() and watchToken then return shownNow end
	Mod.placings, laidOut.on = Mod.placings + 1, nil
	-- anchored to the map itself (it follows a move or a resize), one strata above it
	h:ClearAllPoints()
	h:SetAllPoints(map)
	h:SetFrameStrata(strata)
	h:SetFrameLevel(level)
	h:EnableMouse(false)

	active = {}
	local placedTags = {}
	local tagsShown = 0
	-- (r3 D) every shown pin ring is an obstacle for every tag: a tag never lies over another flight point's ring
	-- (r3 D2) a ring that would meet a neighbouring pin's ring is drawn smaller to fit (never moved off its point), or not at all
	for idx = 1, #matches do
		local m = matches[idx]
		local s = CFG.markerSize
		for j = 1, #matches do
			if j ~= idx then
				local n = matches[j]
				s = math.min(s, math.max(math.abs(n.cx - m.cx), math.abs(n.cy - m.cy)))
			end
		end
		m.ringSize = s
		m.ringInner = s - CFG.ringChrome
	end
	for idx = 1, #matches do
		local m = matches[idx]
		local rh = math.min(CFG.markerHalf, m.ringSize / 2)
		local ring = { l = m.cx - rh, r = m.cx + rh, b = m.cy - rh, t = m.cy + rh }
		if m.ringInner >= CFG.ringMinInner and not hitsAny(ring, winRects, 0) then obstacles[#obstacles + 1] = ring end
	end

	local Pins = W.Mod("UI.Map.Pins")
	Pins.Whose(pool, offers, newSlot, putAway) -- (each flight point keeps its tag, also when the list changes order under the mouse)
	for idx = 1, #matches do
		local m = matches[idx]
		local marker, tag, v = pool[idx].marker, pool[idx].tag, m.v
		marker:ClearAllPoints()
		marker:SetPoint("CENTER", h, "TOPLEFT", m.cx - mr.l, m.cy - mr.t)
		marker:EnableMouse(false)
		-- (r49 D) the ring is a box too: where Wuber's window lies over the flight point it is not drawn on the window
		local mh = math.min(CFG.markerHalf, m.ringSize / 2)
		local noRing = m.ringInner < CFG.ringMinInner
		if noRing or hitsAny({ l = m.cx - mh, r = m.cx + mh, b = m.cy - mh, t = m.cy + mh }, winRects, 0) then
			marker.aura:Hide()
			marker:Hide()
		else
			local size = math.min(CFG.markerSize, m.ringSize) -- (as large as the ring in it)
			marker:SetSize(size, size)
			marker:Show()
			marker.aura:SetSize(math.min(CFG.markerInner, m.ringInner))
			marker.aura:SetTone(v.quiet and "plain" or "open")
			marker.aura:Start()
		end

		local tagText = v.cantFly and T.Code("quiet") .. W.Lf("%s · no flight", T.Code("fare") .. money(v.price) .. "|r" .. T.Code("quiet")) .. "|r" or money(v.price)
		local tw, th = tag:Say(tagText), CFG.tagH
		local rect = placeTag(m.cx, m.cy, math.min(CFG.markerHalf, m.ringSize / 2), m.btnRect, tw, th, obstacles, placedTags, screenW, screenH, mapArea)
		local shownTag
		if rect then
			tag:ClearAllPoints()
			tag:SetPoint("TOPLEFT", h, "TOPLEFT", rect.l - mr.l, rect.t - mr.t)
			tag.driverKey = v.driver
			Pins.Says(tag, v.driver, v.price, v.place)
			local tip = tooltipLine(v)
			if tag._tipLine ~= tip then
				tag._tipLine = tip
				T.Tip(tag, tip)
				T.RefreshTip(tag) -- (the card under the mouse says it too)
			end
			tag:Show()
			placedTags[#placedTags + 1] = rect
			tagsShown = tagsShown + 1
			shownTag = tag
		else
			tag.driverKey = nil
			tag:Hide()
			Pins.Forget(tag)
		end

		active[#active + 1] = {
			node = v.id,
			driver = v.driver,
			price = v.price,
			cantFly = v.cantFly,
			tag = shownTag,
			marker = marker,
		}
	end

	h:Show()
	Pins.Laid()
	shownNow, laidOut.on = tagsShown, true
	local tok = {}
	watchToken = tok
	local function watch()
		if watchToken ~= tok then return end
		if not mapFrame() then Mod.Hide() return end
		hookWin()
		if winRectKey(windowRects()) ~= lastWinKey then
			W.Safe("flightpins", Mod.Refresh)
			if watchToken ~= tok then return end
		end
		W.After(CFG.check, watch)
	end
	W.After(CFG.check, watch)
	return tagsShown
end

function Mod.Pins()
	local out = {}
	for i = 1, #active do
		local p = active[i]
		out[i] = { node = p.node, driver = p.driver, price = p.price, cantFly = p.cantFly, tag = p.tag, marker = p.marker }
	end
	return out
end

-- True when at least one flight point has a shown button or a map position Wuber can place a tag by.
local function anyNodePlaced()
	local count = type(NumTaxiNodes) == "function" and N((call(NumTaxiNodes))) or 0
	for i = 1, math.min(count, 200) do
		local btn = _G["TaxiButton" .. i]
		if type(btn) == "table" and type(btn.IsShown) == "function" and W.Plain(call(btn.IsShown, btn)) == true then return true end
		if type(TaxiNodePosition) == "function" then
			local nx, ny = call(TaxiNodePosition, i)
			nx, ny = N(nx), N(ny)
			if nx and ny and not (nx == 0 and ny == 0) then return true end
		end
	end
	return false
end

function Mod.Why()
	if W.db and W.db.flightOffers == false then
		return W.L["Flight map prices: off in Settings (Riding, Flight offers)."]
	end
	local map = mapFrame()
	if map then
		if holder and holder:IsShown() and #active > 0 then return nil end
		if not rectOf(map) or not anyNodePlaced() then return W.L["Flight map prices: this flight map is not one Wuber knows."] end
		return W.L["Flight map prices: no open driver summons to a place on this flight map."]
	end
	return nil
end

-- The map opened (TAXIMAP_OPENED, or the map frame's OnShow: the real client never fired the event):
-- refresh now and a few times after, while a skin re-lays the map out. Both signals share one token.
local function onOpen()
	local tok = {}
	openToken = tok
	W.Safe("flightpins", Mod.Refresh)
	for _, t in ipairs(REFRESH_AFTER) do
		W.After(t, function()
			if openToken ~= tok then return end
			if mapFrame() then W.Safe("flightpins", Mod.Refresh) end
		end)
	end
end

-- The map changed size (Daylight's layout): place the tags again a moment later, once its buttons moved.
local function onResize()
	if resizePending or not mapFrame() then return end
	resizePending = true
	W.After(0.05, function()
		resizePending = nil
		if mapFrame() then W.Safe("flightpins", Mod.Refresh) end
	end)
end

local function onHidden()
	if mapFrame() then return end
	openToken = nil
	Mod.Hide()
end

local function onWinChange()
	if mapFrame() then W.Safe("flightpins", Mod.Refresh) end
end

local function onWinResize()
	if winResizePending or not mapFrame() then return end
	winResizePending = true
	W.After(0.05, function()
		winResizePending = nil
		if mapFrame() then W.Safe("flightpins", Mod.Refresh) end
	end)
end

hookWin = function()
	local ui = KitMod.ui
	if type(ui) ~= "table" then return end
	local win = ui.win
	if type(win) == "table" and not winHooked[win] and type(win.HookScript) == "function" then
		winHooked[win] = true
		call(win.HookScript, win, "OnShow", function()
			hookWin()
			onWinChange()
		end)
		call(win.HookScript, win, "OnHide", onWinChange)
		call(win.HookScript, win, "OnSizeChanged", onWinResize)
	end
	-- (r50 E) any drag of the window re-checks at drag stop: the header, the phone, its status bar and its pill
	local ph = type(ui.phone) == "table" and ui.phone or {}
	local list = { ui.top, ui.phone, ph.status, ph.island }
	for i = 1, 4 do -- fixed count: a missing frame must not skip the later ones
		local f = list[i]
		if type(f) == "table" and not winHooked[f] and type(f.HookScript) == "function" then
			winHooked[f] = true
			call(f.HookScript, f, "OnDragStop", onWinChange)
		end
	end
	-- (r49 D) the small named frames: a pin steps aside the moment one shows, hides or changes size, not a second later
	for _, name in ipairs(WUBER_FRAMES) do
		local f = rawget(_G, name)
		if type(f) == "table" and not winHooked[f] and type(f.HookScript) == "function" then
			winHooked[f] = true
			call(f.HookScript, f, "OnShow", onWinChange)
			call(f.HookScript, f, "OnHide", onWinChange)
			call(f.HookScript, f, "OnSizeChanged", onWinResize)
		end
	end
end

-- Hooks each flight map frame once, as soon as it exists (TaxiFrame at login, FlightMapFrame with its addon).
-- Neither is a secure frame; HookScript keeps the game's own scripts.
local function hookMaps()
	hookWin()
	for _, name in ipairs(MAP_NAMES) do
		local f = _G[name]
		if type(f) == "table" and not hooked[f] and type(f.HookScript) == "function" then
			hooked[f] = true
			call(f.HookScript, f, "OnShow", function() onOpen() end)
			call(f.HookScript, f, "OnHide", function() onHidden() end)
			call(f.HookScript, f, "OnSizeChanged", function() onResize() end)
		end
	end
end
hookMaps()

W.Listen("FOLD", onWinChange)
W.Listen("PAGE", onWinChange)

-- (3.0.0) A driver opened, closed or changed the price, or a setting changed, while the flight map is open: the tags say so within half a
-- second (many of these come at once: one look for all of them).
local again
local function refreshSoon()
	if again or not mapFrame() then return end
	again = true
	W.After(CFG.fresh, function()
		again = nil
		if mapFrame() then W.Safe("flightpins", Mod.Refresh) end
	end)
end
W.Listen("DRIVERS", refreshSoon)
W.Listen("SETTINGS", refreshSoon)

W.On("ADDON_LOADED", function() hookMaps() end)
W.On("PLAYER_LOGIN", function() hookMaps() end)
W.On("PLAYER_ENTERING_WORLD", function() hookMaps() end)

W.On("TAXIMAP_OPENED", function()
	onOpen()
	hookMaps() -- after the first open's refresh, so a map frame made now is not refreshed twice at once
end)

W.On("TAXIMAP_CLOSED", function()
	openToken = nil
	Mod.Hide()
end)
