-- Module: Net.Heading
-- Purpose: local-only "Next stop" heading layer (2.6.3): holds reader precedence, safety rules,
--   short-hop filtering, and change throttling for up to six destination readers. Never sends or stores anything.
-- API: W.Heading
-- Internals: ORDER, ORDERED_IDS, READ_TTL, MIN_READ_GAP, LIVE_PIN_TTL, WORTH_SECONDS,
--   now, readReader, startWatch, flushListeners, onSignal, savesTime; (rxp) onlyTownOn, hearthWait, travelGoal
-- Uses: Core.Base, Core.Runtime, Core.Places
-- Later: reader steps 04c/04d/04f/04g/04h/04i, UI.Rider.Home card (05d)
-- Events: listens PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/net/heading_layer_test.lua
-- From: new in Wuber 2.6.3

local _, W = ...
local Mod = W.Module("Net.Heading", { "Core.Base", "Core.Runtime", "Core.Places" })

local plain, num = W.Plain, W.Num

-- Fixed reader precedence (only place this order lives).
-- Why this order: a guide step the player is on right now comes before a saved arrow or pin,
-- because arrows and pins stay where they were put and go stale (so an arrow or pin older than
-- ten minutes never outranks a guide step, not even with a driver open there); among guides,
-- the ones with a promised, versioned call (Polestar, Shortest Path Forever) come before the
-- ones read from an addon's own arrow frame (RestedXP, Guidelime); Polestar is first because
-- its answer also says "this is a hand-in" and "a flight or boat is ahead"; TomTom's arrow
-- comes before the map pin because an arrow is being followed, a pin may only mark a spot.
local ORDER = {
	polestar = 10,
	spf = 20,
	rxp = 30,
	guidelime = 40,
	tomtom = 50,
	pin = 60,
}
local ORDERED_IDS = { "polestar", "spf", "rxp", "guidelime", "tomtom", "pin" }

local READ_TTL = 10
local MIN_READ_GAP = 2
local LIVE_PIN_TTL = 600
local WORTH_SECONDS = 120
local GONE_KEEP = 600 -- a step that went away and came back within this, with no signal and no other place between, is the same step

local readers = {}
local listeners = {}
local watchArmed = false
local loggedIn = false
local notifyScheduled = false
local pendingCombatNotify = false
local lastNotifyAt = -1000

W.Heading = {}

local function now()
	if type(GetTime) == "function" then
		return num(GetTime()) or 0
	end
	return 0
end

local function flushListeners()
	notifyScheduled = false
	if W.InCombat() then
		pendingCombatNotify = true
		return
	end
	local t = now()
	lastNotifyAt = t
	pendingCombatNotify = false
	if type(W.ForYouInvalidate) == "function" then
		pcall(W.ForYouInvalidate)
	end
	for i = 1, #listeners do
		pcall(listeners[i])
	end
	if not notifyScheduled then
		local maxWait = 0
		for _, id in ipairs(ORDERED_IDS) do
			local e = readers[id]
			if e and e.stale and not e.disabled and (t - e.lastReadAt) < MIN_READ_GAP then
				local rem = e.lastReadAt + MIN_READ_GAP - t
				if rem > maxWait then maxWait = rem end
			end
		end
		if maxWait > 0 then
			notifyScheduled = true
			W.After(math.max(MIN_READ_GAP, maxWait), flushListeners)
		end
	end
end

local function onSignal(entry)
	entry.stale = true
	entry.sawSignal = true
	if W.InCombat() then
		pendingCombatNotify = true
		return
	end
	if not notifyScheduled then
		notifyScheduled = true
		local t = now()
		local wait = math.max(0, lastNotifyAt + MIN_READ_GAP - t, entry.lastReadAt + MIN_READ_GAP - t)
		W.After(wait, flushListeners)
	end
end

local function startWatch(entry)
	if entry.watched or entry.watchDisabled or type(entry.watch) ~= "function" then return end
	entry.watched = true
	local ok, err = pcall(entry.watch, function()
		onSignal(entry)
	end)
	if not ok then
		entry.watchDisabled = true
		W.Debug("heading", "watch " .. entry.id .. " error: " .. tostring(err))
	end
end

local function startAllWatches()
	watchArmed = true
	for _, id in ipairs(ORDERED_IDS) do
		local entry = readers[id]
		if entry then startWatch(entry) end
	end
end

W.OnLogin(function()
	loggedIn = true
	if #listeners > 0 then
		startAllWatches()
	end
end)

W.On("PLAYER_REGEN_ENABLED", function()
	if pendingCombatNotify then
		pendingCombatNotify = false
		flushListeners()
	end
end)

function W.Heading.Register(reader)
	if type(reader) ~= "table" or type(reader.id) ~= "string" or not ORDER[reader.id] then
		W.Debug("heading", "register refused: unknown id")
		return false
	end
	if readers[reader.id] then
		W.Debug("heading", "register refused: duplicate id " .. reader.id)
		return false
	end
	if type(reader.read) ~= "function" then
		W.Debug("heading", "register refused: missing read for " .. reader.id)
		return false
	end
	local entry = {
		id = reader.id,
		rank = ORDER[reader.id],
		read = reader.read,
		watch = type(reader.watch) == "function" and reader.watch or nil,
		disabled = false,
		watchDisabled = false,
		watched = false,
		hasRead = false,
		lastReadAt = -1000,
		stale = true,
		cached = nil,
		lastPlace = nil,
		since = nil,
		sawSignal = false,
		gone = nil, -- { place, since, at }: the step a reader with nothing to say just had (an arrow hidden while dead)
	}
	readers[reader.id] = entry
	if watchArmed then
		startWatch(entry)
	end
	return true
end

local function readReader(entry, t)
	if entry.disabled then return nil end
	local needRead = not entry.hasRead
		or (entry.stale and (t - entry.lastReadAt) >= MIN_READ_GAP)
		or ((t - entry.lastReadAt) >= READ_TTL)
	if not needRead then
		return entry.cached
	end

	local isFirstRead = not entry.hasRead
	local ok, res = pcall(entry.read)
	entry.hasRead = true
	entry.lastReadAt = t
	entry.stale = false

	if not ok then
		entry.disabled = true
		entry.cached = nil
		entry.lastPlace = nil
		entry.since = nil
		W.Debug("heading", "reader " .. entry.id .. " error: " .. tostring(res))
		return nil
	end

	if res == nil then
		if entry.lastPlace then entry.gone = { place = entry.lastPlace, since = entry.since, at = t } end
		entry.cached = nil
		entry.lastPlace = nil
		entry.since = nil
		entry.sawSignal = false
		return nil
	end

	if type(res) ~= "table" then
		entry.disabled = true
		entry.cached = nil
		entry.lastPlace = nil
		entry.since = nil
		W.Debug("heading", "reader " .. entry.id .. " returned non-table")
		return nil
	end

	local rawMap, rawX, rawY = plain(res.map), plain(res.x), plain(res.y)
	if type(rawMap) ~= "number" or type(rawX) ~= "number" or type(rawY) ~= "number" then
		entry.disabled = true
		entry.cached = nil
		entry.lastPlace = nil
		entry.since = nil
		W.Debug("heading", "reader " .. entry.id .. " non-numeric coords")
		return nil
	end

	local validMap = rawMap == rawMap and rawMap > 0 and math.floor(rawMap) == rawMap
	local validX = rawX == rawX and rawX >= 0 and rawX <= 1
	local validY = rawY == rawY and rawY >= 0 and rawY <= 1
	if not (validMap and validX and validY) then
		entry.cached = nil
		entry.lastPlace = nil
		entry.since = nil
		entry.gone = nil
		entry.sawSignal = false
		return nil
	end

	local place = W.PlaceAt(rawMap, rawX, rawY)
	if not place then
		entry.cached = nil
		entry.lastPlace = nil
		entry.since = nil
		entry.gone = nil
		entry.sawSignal = false
		return nil
	end

	local handin = plain(res.handin) == true
	local far = plain(res.far) == true
	local seconds = num(res.seconds)
	local mark = plain(res.mark) == true
	local old = plain(res.old) == true

	if old then
		entry.since = nil
	elseif isFirstRead and not entry.sawSignal then
		entry.since = nil
	elseif isFirstRead and entry.sawSignal then
		entry.since = t
	elseif entry.lastPlace ~= place.name or (entry.since == nil and entry.sawSignal) then
		local g = entry.gone
		if g and not entry.sawSignal and g.place == place.name and t - g.at <= GONE_KEEP then
			entry.since = g.since
		else
			entry.since = t
		end
	end
	entry.gone = nil
	entry.lastPlace = place.name
	entry.sawSignal = false

	entry.cached = {
		id = entry.id,
		place = place,
		handin = handin,
		far = far,
		seconds = seconds,
		mark = mark,
		since = entry.since,
	}
	return entry.cached
end

local function savesTime(placeName)
	local saved = num(W.TravelSaved(placeName))
	return saved ~= nil and saved >= WORTH_SECONDS
end

local function isWorthIt(group, placeName)
	for i = 1, #group do
		local c = group[i]
		if c.far then return true end
		if c.seconds ~= nil then
			return c.seconds >= WORTH_SECONDS
		end
	end
	return savesTime(placeName)
end

-- noPins: true leaves the player's own map pin out (2.9.5: the Next stop card, which comes by itself, never follows one)
function W.Heading.Targets(noPins)
	if W.InCombat() or W.InInstance() then return {} end
	local pm, px, py = W.MyPosition()
	pm, px, py = num(pm), num(px), num(py)
	if not pm then return {} end

	local myPlace = (px and py) and W.PlaceAt(pm, px, py) or nil
	local t = now()

	local placeOrder = {}
	local byPlace = {}

	for _, id in ipairs(ORDERED_IDS) do
		local entry = readers[id]
		if entry and not (noPins and id == "pin") then
			local c = readReader(entry, t)
			if c then
				local place = c.place
				local samePlace = myPlace and myPlace.name == place.name
				-- a place in the player's own zone is mostly a short walk: only one the summon really saves time to
				-- (a guide's own "far" or seconds do not count here)
				local sameMap = (place.mapID or (place.at and place.at[1])) == pm
				if not samePlace and (not sameMap or savesTime(place.name)) then
					local group = byPlace[place.name]
					if not group then
						group = {}
						byPlace[place.name] = group
						placeOrder[#placeOrder + 1] = place.name
					end
					group[#group + 1] = c
				end
			end
		end
	end

	local out = {}
	for i = 1, #placeOrder do
		local name = placeOrder[i]
		local group = byPlace[name]
		if isWorthIt(group, name) then
			local handin = false
			local mark = true
			local newestSince = nil
			local began = nil -- when the first of the readers naming this place did so: a second reader joining is no new step
			for j = 1, #group do
				local c = group[j]
				if c.handin then handin = true end
				if not c.mark then mark = false end
				if c.since ~= nil and (newestSince == nil or c.since > newestSince) then
					newestSince = c.since
				end
				if c.since ~= nil and (began == nil or c.since < began) then began = c.since end
			end
			out[#out + 1] = {
				source = group[1].id,
				place = name,
				handin = handin,
				mark = mark,
				since = newestSince,
				began = began,
			}
		end
	end

	return out
end

function W.Heading.Best(openDriverFor, noPins)
	local list = W.Heading.Targets(noPins)
	if #list == 0 then return nil end

	local t = now()
	local liveWithDriver, liveFirst, otherWithDriver, otherFirst

	for i = 1, #list do
		local e = list[i]
		local live = (not e.mark) or (e.since ~= nil and (t - e.since) <= LIVE_PIN_TTL)
		local hasDrv = false
		if type(openDriverFor) == "function" then
			local ok, d = pcall(openDriverFor, e.place)
			hasDrv = ok and d ~= nil and d ~= false
		end
		if live then
			if not liveFirst then liveFirst = e end
			if hasDrv and not liveWithDriver then liveWithDriver = e end
		else
			if not otherFirst then otherFirst = e end
			if hasDrv and not otherWithDriver then otherWithDriver = e end
		end
	end

	return liveWithDriver or liveFirst or otherWithDriver or otherFirst
end

function W.Heading.OnChange(fn)
	if type(fn) ~= "function" then return end
	listeners[#listeners + 1] = fn
	if loggedIn or W.loggedIn then
		loggedIn = true
		startAllWatches()
	end
end

-- [reader:polestar] step 04c writes between these two lines and nowhere else
do
	local TRAVEL_KINDS = {
		fly = true,
		boat = true,
		zeppelin = true,
		airship = true,
		tram = true,
		portal = true,
		hearth = true,
		teleport = true,
	}

	local function rawField(tbl, key)
		return tbl[key]
	end

	local function safeGet(tbl, key)
		if type(tbl) ~= "table" then return nil end
		local ok, v = pcall(rawField, tbl, key)
		if not ok then return nil end
		return plain(v)
	end

	local function polestarLoaded()
		local f = (type(C_AddOns) == "table" and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		if type(f) ~= "function" then return false end
		local ok, a, b = pcall(f, "Polestar")
		if not ok then return false end
		if b ~= nil then return plain(a) == true and plain(b) == true end
		return plain(a) == true
	end

	local function validNum(v)
		v = plain(v)
		if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
		return v
	end

	local function validMap(v)
		local m = validNum(v)
		if m and m > 0 and math.floor(m) == m then return m end
		return nil
	end

	local function validCont(v)
		local c = validNum(v)
		if c and c >= 0 and math.floor(c) == c then return c end
		return nil
	end

	local function validUnit(v)
		local n = validNum(v)
		if n and n >= 0 and n <= 1 then return n end
		return nil
	end

	local function normCoords(rawX, rawY)
		local x, y = validNum(rawX), validNum(rawY)
		if not (x and y) then return nil end
		if x > 1 or y > 1 then
			x, y = x / 100, y / 100
		end
		if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			return x, y
		end
		return nil
	end

	local function placeCoords(p)
		if type(p) ~= "table" then return nil end
		local m, x, y = validMap(p.mapID), validUnit(p.x), validUnit(p.y)
		if m and x and y then return m, x, y end
		if type(p.at) == "table" then
			m, x, y = validMap(p.at[1]), validUnit(p.at[2]), validUnit(p.at[3])
			if m and x and y then return m, x, y end
		end
		return nil
	end

	local function isUsablePlace(p)
		if type(p) ~= "table" then return false end
		if not placeCoords(p) then return false end
		local ok, usable = pcall(W.PlaceUsable, p)
		return ok and plain(usable) == true
	end

	local function vecXY(v)
		v = plain(v)
		if v == nil then return nil end
		local tv = type(v)
		if tv ~= "table" and tv ~= "userdata" then return nil end
		local ok, a, b = pcall(function()
			if type(v.GetXY) == "function" then return v:GetXY() end
			return v.x, v.y
		end)
		if ok then
			local x, y = validNum(a), validNum(b)
			if x and y then return x, y end
		end
		return nil
	end

	local function worldToMap(P, c, wx, wy, mapID)
		local compat = safeGet(P, "Compat")
		local fn = safeGet(compat, "WorldToMap")
		if mapID and type(fn) == "function" then
			local ok, x, y = pcall(fn, c, wx, wy, mapID)
			if ok then
				x, y = validNum(x), validNum(y)
				if x and y then
					x, y = x / 100, y / 100
					if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
						return mapID, x, y
					end
				end
			end
		end
		local cm = rawget(_G, "C_Map")
		local createVec = rawget(_G, "CreateVector2D")
		if type(cm) == "table" and type(cm.GetMapPosFromWorldPos) == "function" and type(createVec) == "function" then
			local okv, vec = pcall(createVec, wx, wy)
			if okv and vec ~= nil then
				local ok, a, b = pcall(cm.GetMapPosFromWorldPos, c, vec, mapID)
				if ok then
					local px, py = vecXY(b)
					local rm = validMap(a)
					if not px then
						px, py = vecXY(a)
						rm = mapID
					end
					if (rm or mapID) and px and py and px >= 0 and px <= 1 and py >= 0 and py <= 1 then
						return rm or mapID, px, py
					end
				end
			end
		end
		return nil
	end

	local function polestarZone(nav, toMap, c, wx, wy)
		local travel = safeGet(nav, "travel")
		local fn = safeGet(travel, "ZoneOf")
		if type(fn) ~= "function" then return nil end
		local ok, z = pcall(fn, toMap, c, wx, wy)
		if not ok then return nil end
		return validMap(z)
	end

	local function onlyTownOn(map)
		local found
		for _, p in ipairs(W.PLACES) do
			if p.kind == "city" and p.mapID == map then
				return isUsablePlace(p) and p or nil
			end
			if p.kind == "town" then
				local pm = p.mapID or (p.at and p.at[1])
				if pm == map and isUsablePlace(p) then
					if found then return nil end
					found = p
				end
			end
		end
		return found
	end

	local function nearestTownWorld(c, wx, wy)
		local best, bestD2
		for _, p in ipairs(W.PLACES) do
			if (p.kind == "city" or p.kind == "town") and isUsablePlace(p) then
				local ok, pc, px, py = pcall(W.PlaceWorld, p)
				if ok then
					pc, px, py = validNum(pc), validNum(px), validNum(py)
					if pc ~= nil and px ~= nil and py ~= nil and pc == c then
						local dx, dy = px - wx, py - wy
						local d2 = dx * dx + dy * dy
						if not bestD2 or d2 < bestD2 then
							best, bestD2 = p, d2
						end
					end
				end
			end
		end
		return best
	end

	local function mapStopToPlace(finalMap, finalX, finalY, wc, wx, wy)
		if finalMap and finalX and finalY then
			local ok, p = pcall(W.PlaceAt, finalMap, finalX, finalY)
			if ok and isUsablePlace(p) then return p end
		end
		local c, px, py = wc, wx, wy
		if c == nil and finalMap and finalX and finalY then
			local ok, sc, sx, sy = pcall(W.WorldPos, finalMap, finalX, finalY)
			if ok then
				c, px, py = validCont(sc), validNum(sx), validNum(sy)
			end
		end
		if c ~= nil and px ~= nil and py ~= nil then
			local p = nearestTownWorld(c, px, py)
			if p then return p end
		end
		if finalMap then
			return onlyTownOn(finalMap)
		end
		return nil
	end

	local function resolveRouteStop(P, nav, tMap)
		local getRoute = safeGet(nav, "GetRoute")
		if type(getRoute) ~= "function" then return nil end
		local ok, legs = pcall(getRoute)
		if not ok or type(legs) ~= "table" then return nil end
		local okn, n = pcall(function() return #legs end)
		if not okn or type(n) ~= "number" or n < 1 or n > 200 then return nil end
		local last = safeGet(legs, n)
		local to = safeGet(last, "to")
		if type(to) ~= "table" then return nil end

		local c = validCont(safeGet(to, "c"))
		local wx = validNum(safeGet(to, "wx"))
		local wy = validNum(safeGet(to, "wy"))
		local hasWorld = c ~= nil and wx ~= nil and wy ~= nil
		local toMap = validMap(safeGet(to, "map"))
		local finalMap, finalX, finalY

		if hasWorld then
			local seen = {}
			local cands = { toMap, polestarZone(nav, toMap, c, wx, wy), tMap }
			for i = 1, 3 do
				local cm = cands[i]
				if cm and not seen[cm] then
					seen[cm] = true
					local rm, rx, ry = worldToMap(P, c, wx, wy, cm)
					if rm and rx and ry then
						finalMap, finalX, finalY = rm, rx, ry
						break
					end
				end
			end
			if not finalMap then
				local rm, rx, ry = worldToMap(P, c, wx, wy, nil)
				if rm and rx and ry then
					finalMap, finalX, finalY = rm, rx, ry
				end
			end
		end

		if not finalMap and toMap then
			local dx, dy = normCoords(safeGet(to, "x"), safeGet(to, "y"))
			if dx and dy then
				finalMap, finalX, finalY = toMap, dx, dy
			else
				finalMap = toMap
			end
		end

		if not finalMap and not hasWorld then
			return nil
		end
		return finalMap, finalX, finalY, hasWorld and c or nil, hasWorld and wx or nil, hasWorld and wy or nil
	end

	local function resolveWaypointStop(P)
		local eng = safeGet(P, "Engine")
		local getWp = safeGet(eng, "GetWaypoint")
		if type(getWp) ~= "function" then return nil end
		local ok, wp = pcall(getWp)
		if not ok or type(wp) ~= "table" then return nil end
		local m = validMap(safeGet(wp, "map"))
		if not m then return nil end
		local x, y = normCoords(safeGet(wp, "x"), safeGet(wp, "y"))
		if not (x and y) then return nil end
		return m, x, y
	end

	local function resolveTravelPlace(P, nav, t)
		local tMap = validMap(safeGet(t, "map"))
		local finalMap, finalX, finalY, c, wx, wy = resolveRouteStop(P, nav, tMap)
		if finalMap or c ~= nil then
			local p = mapStopToPlace(finalMap, finalX, finalY, c, wx, wy)
			if p then return p end
		end
		local wpMap, wpX, wpY = resolveWaypointStop(P)
		if wpMap and wpX and wpY then
			return mapStopToPlace(wpMap, wpX, wpY)
		end
		return nil
	end

	W.Heading.Register({
		id = "polestar",
		read = function()
			if not polestarLoaded() then return nil end
			local P = rawget(_G, "Polestar")
			if type(P) ~= "table" then return nil end
			local nav = P.Nav
			if type(nav) ~= "table" then return nil end
			local navApi = nav.API
			if type(navApi) ~= "table" or navApi.version ~= 1 then return nil end
			if type(navApi.minor) ~= "number" or not (navApi.minor >= 1) then return nil end
			if type(navApi.Target) ~= "function" then return nil end
			local t = navApi.Target()
			if t == nil then return nil end
			if type(t) ~= "table" then return t end
			local kind = plain(t.kind)
			local hasNext = type(plain(t.next)) == "table"
			local isTravel = hasNext or (type(kind) == "string" and TRAVEL_KINDS[kind] == true)
			if isTravel then
				local fin = safeGet(t, "final")
				if type(fin) == "table" then
					local fm = validMap(safeGet(fin, "map"))
					local fx, fy = normCoords(safeGet(fin, "x"), safeGet(fin, "y"))
					if fm and fx and fy then
						local okp, p = pcall(W.PlaceAt, fm, fx, fy)
						if okp and isUsablePlace(p) then
							local pm, px, py = placeCoords(p)
							if pm and px and py then
								return {
									map = pm,
									x = px,
									y = py,
									handin = (kind == "turnin") or nil,
									far = true,
								}
							end
						end
					end
				end
				local okp, p = pcall(resolveTravelPlace, P, nav, t)
				if okp and p then
					local pm, px, py = placeCoords(p)
					if pm and px and py then
						return {
							map = pm,
							x = px,
							y = py,
							handin = (kind == "turnin") or nil,
							far = true,
						}
					end
				end
			end
			if isTravel and not hasNext then return nil end
			-- (3.0.0: a number missing or hidden for a moment is no stop just now; handed on, it would switch this reader off until a /reload)
			local map, x, y = plain(t.map), plain(t.x), plain(t.y)
			if map == nil or x == nil or y == nil then return nil end
			return {
				map = map,
				x = x,
				y = y,
				handin = (kind == "turnin") or nil,
				far = hasNext or nil,
			}
		end,
		watch = function(fire)
			if not polestarLoaded() then return end
			local P = rawget(_G, "Polestar")
			if type(P) ~= "table" then return end
			local api = P.API
			if type(api) ~= "table" or api.version ~= 1 then return end
			if type(P.On) == "function" then
				P.On("STEP_CHANGED", fire)
			end
		end,
	})
end
-- [/reader:polestar]
--
--
-- [reader:spf] step 04g writes between these two lines and nowhere else
do
	local unsub = nil
	local subscribed = false

	local function stopWatch()
		local fn = unsub
		unsub = nil
		if type(fn) == "function" then
			pcall(fn)
		end
	end

	local function spfLoaded()
		local f = (type(C_AddOns) == "table" and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		if type(f) ~= "function" then return false end
		local ok, a, b = pcall(f, "ShortestPathForever")
		if not ok then return false end
		if b ~= nil then return plain(a) == true and plain(b) == true end
		return plain(a) == true
	end

	local function spfApi()
		if not spfLoaded() then return nil end
		local spf = rawget(_G, "ShortestPathForever")
		if type(spf) ~= "table" then return nil end
		local api = spf.API
		if type(api) ~= "table" then return nil end
		local v = plain(api.version)
		if v ~= 1 and v ~= 2 then return nil end
		return api
	end

	local function isDeadOrGhost()
		local fn = rawget(_G, "UnitIsDeadOrGhost")
		if type(fn) == "function" then
			local ok, dead = pcall(fn, "player")
			if ok and plain(dead) then return true end
		end
		return false
	end

	local function readSpf()
		local api = spfApi()
		if not api or type(api.Journey) ~= "function" then return nil end
		if isDeadOrGhost() then return nil end
		local ok, j = pcall(api.Journey)
		if not ok then
			stopWatch()
			error(j)
		end
		if type(j) ~= "table" then return nil end
		if plain(j.guided) ~= true then return nil end
		local goal = j.goal
		if type(goal) ~= "table" then return nil end
		local gm, gx, gy = plain(goal.map), plain(goal.x), plain(goal.y)
		if gm == nil or gx == nil or gy == nil then return nil end -- (3.0.0: as above)
		if type(gm) ~= "number" or type(gx) ~= "number" or type(gy) ~= "number" then
			stopWatch()
			return { map = gm, x = gx, y = gy }
		end
		local out = { map = gm, x = gx, y = gy }
		local sec = num(j.secondsLeft)
		if sec and sec > 0 then
			out.seconds = sec
		end
		local owner = plain(j.owner)
		if type(owner) == "string" and (owner == "TomTom" or owner:sub(-4) == ":Pin") then
			out.mark = true
		end
		return out
	end

	local function watchSpf(fire)
		if subscribed then return end
		local api = spfApi()
		if not api or type(api.Subscribe) ~= "function" then return end
		subscribed = true
		local u = api.Subscribe(function(changes)
			if type(changes) ~= "table" then return end
			if plain(changes.started) or plain(changes.changed) or plain(changes.ended) then
				fire()
			end
		end)
		if type(u) == "function" then
			unsub = u
		end
	end

	W.Heading.Register({ id = "spf", read = readSpf, watch = watchSpf })
end
-- [/reader:spf]
--
--
-- [reader:rxp] step 04h writes between these two lines and nowhere else
do
	-- A travel step's arrow shows where the trip begins (the flight master you leave from, the dock, the zone's edge), not
	-- where it ends, so its spot is never the target. Where it ends is taken only from what is no guide text: the zone
	-- number a "zone" step carries, the one zone a "fly" step is skipped in (you are there already), and for a hearthstone
	-- step the game's own bind point. Not known that way, or not one single town: nothing is said.
	local RXP_HOP_TAGS = {
		fly = true,
		zone = true,
		zoneskip = true,
		hs = true,
		deathskip = true,
	}
	local HEARTH_ITEM = 6948

	-- The place a trip to this map ends at: the city whose map it is, or the only town of the player's side in the zone
	-- (any spot in the zone ends the step); nil with none or several.
	local function onlyTownOn(map)
		local found
		for _, p in ipairs(W.PLACES) do
			if p.kind == "city" and p.mapID == map then return W.PlaceUsable(p) and p or nil end
			if p.kind == "town" and (p.mapID or (p.at and p.at[1])) == map and W.PlaceUsable(p) then
				if found then return nil end
				found = p
			end
		end
		return found
	end

	-- Seconds until the hearthstone is ready (0: ready, or not known: the player just uses it).
	local function hearthWait()
		local get = rawget(_G, "GetItemCooldown")
			or (type(C_Container) == "table" and C_Container.GetItemCooldown)
			or (type(C_Item) == "table" and C_Item.GetItemCooldown)
		if type(get) ~= "function" then return 0 end
		local ok, start, dur = pcall(get, HEARTH_ITEM)
		start, dur = ok and num(start), ok and num(dur)
		if not start or not dur or start <= 0 then return 0 end
		return math.max(0, start + dur - now())
	end

	-- Where a travel step ends (a place), or nil. hop = { fly, zone, hs, deathskip: true; zoneMap: the zone step's map;
	-- skips: the maps the step is skipped in, odd: one of them could not be read }
	local function travelGoal(hop)
		if hop.deathskip then return nil end
		local goal
		if hop.hs then
			if hop.fly or hop.zone or hearthWait() < WORTH_SECONDS then return nil end
			local f = rawget(_G, "GetBindLocation")
			local ok, bind = pcall(type(f) == "function" and f or tostring)
			bind = ok and plain(bind)
			goal = type(bind) == "string" and W.ExactPlace(bind) or nil
			if goal and goal.kind ~= "city" and goal.kind ~= "town" then goal = nil end
			return goal
		end
		local map
		if hop.zone then
			map = hop.zoneMap
		elseif hop.fly and not hop.odd and #hop.skips == 1 then
			map = hop.skips[1]
		end
		map = num(map)
		if not map or map == num((W.MyPosition())) then return nil end
		return onlyTownOn(map)
	end

	local function rxpLoaded()
		local f = (type(C_AddOns) == "table" and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		if type(f) ~= "function" then return false end
		local ok, a, b = pcall(f, "RXPGuides")
		if not ok then return false end
		if b ~= nil then return plain(a) == true and plain(b) == true end
		return plain(a) == true
	end

	W.Heading.Register({
		id = "rxp",
		read = function()
			if not rxpLoaded() then return nil end

			local af = rawget(_G, "RXPG_ARROW")
			if type(af) ~= "table" or type(af.IsShown) ~= "function" then return nil end
			if plain(af:IsShown()) ~= true then return nil end

			local deadFn = rawget(_G, "UnitIsDeadOrGhost")
			if type(deadFn) == "function" and plain(deadFn("player")) then
				return nil
			end

			local el = af.element
			if type(el) ~= "table" then return nil end
			if not plain(el.arrow) then return nil end

			local gen = plain(el.generated)
			if gen ~= nil and gen ~= 0 then return nil end

			if plain(el.skip) or plain(el.hidden) or plain(el.completed) then return nil end

			local step = el.step
			if type(step) ~= "table" or plain(step.active) ~= true then return nil end

			local parent = el.parent
			if type(parent) == "table" and (plain(parent.completed) or plain(parent.skip)) then
				return nil
			end

			local handin = false
			local hop = nil
			local elems = step.elements
			if type(elems) == "table" then
				local n = #elems
				if n > 40 then return nil end
				for i = 1, n do
					local e = elems[i]
					if type(e) == "table" then
						if not plain(e.completed) and not plain(e.skip) then
							local tag = plain(e.tag)
							if type(tag) == "string" then
								if RXP_HOP_TAGS[tag] then
									hop = hop or { skips = {} }
									hop[tag] = true
									if tag == "zone" then
										hop.zoneMap = plain(e.map)
									elseif tag == "zoneskip" and not plain(e.reverse) then
										local maps = plain(e.map)
										if type(maps) ~= "table" or #maps > 10 then
											hop.odd = true
										else
											for k = 1, #maps do
												local m = num(maps[k])
												if m then hop.skips[#hop.skips + 1] = m else hop.odd = true end
											end
										end
									end
								end
								if tag == "turnin" then handin = true end
							end
						end
					end
				end
			end

			if hop then
				local goal = travelGoal(hop)
				if not goal then return nil end
				if goal.mapID then return { map = goal.mapID, x = goal.x, y = goal.y } end
				if not goal.at then return nil end
				return { map = goal.at[1], x = goal.at[2], y = goal.at[3] }
			end

			local map, x, y = plain(el.zone), plain(el.x), plain(el.y)
			if map == nil or x == nil or y == nil then return nil end -- (3.0.0: as above)
			if type(x) == "number" and type(y) == "number" then x, y = x / 100, y / 100 end
			return { map = map, x = x, y = y, handin = handin }
		end,
	})
end
-- [/reader:rxp]
--
--
-- [reader:guidelime] step 04i writes between these two lines and nowhere else
-- [/reader:guidelime]
--
--
-- [reader:tomtom] step 04d writes between these two lines and nowhere else
do
	local attached = false
	local inWorld = false
	local kept = nil
	local keptOld = false
	local notify = nil
	local owner = {}

	local function tomtomLoaded()
		local f = (type(C_AddOns) == "table" and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		if type(f) ~= "function" then return false end
		local ok, a, b = pcall(f, "TomTom")
		if not ok then return false end
		if b ~= nil then return plain(a) == true and plain(b) == true end
		return plain(a) == true
	end

	local function realTomTom()
		if not tomtomLoaded() then return nil end
		local tt = rawget(_G, "TomTom")
		if type(tt) ~= "table" then return nil end
		if type(tt.IsCrazyArrowEmpty) ~= "function" then return nil end
		return tt
	end

	local function onTarget(uid)
		if type(uid) == "table" and not plain(uid.corpse) and plain(uid.from) ~= "TomTom/poi" then
			kept = uid
			keptOld = not inWorld
		else
			kept = nil
			keptOld = false
		end
		if type(notify) == "function" then
			notify()
		end
	end

	local function handler(_, uid)
		local e = readers.tomtom
		if e and e.disabled then return end
		W.Safe("tomtom heading", onTarget, uid)
	end

	local function attach()
		if attached then return end
		local tt = realTomTom()
		if not tt then return end
		if type(tt.RegisterCallback) == "function" then
			local ok = pcall(tt.RegisterCallback, owner, "ArrowTargetChanged", handler)
			if ok then attached = true end
		elseif type(tt.SetCrazyArrow) == "function" and type(hooksecurefunc) == "function" then
			local ok = pcall(hooksecurefunc, tt, "SetCrazyArrow", function(_, uid)
				handler(nil, uid)
			end)
			if ok then attached = true end
		end
	end

	W.On("PLAYER_ENTERING_WORLD", function()
		inWorld = true
	end)

	W.Heading.Register({
		id = "tomtom",
		read = function()
			if not kept then return nil end
			if not tomtomLoaded() then return nil end
			local tt = rawget(_G, "TomTom")
			if type(tt) ~= "table" then return nil end
			if type(tt.IsCrazyArrowEmpty) == "function" and plain(tt:IsCrazyArrowEmpty()) == true then
				kept = nil
				keptOld = false
				return nil
			end
			if type(tt.CrazyArrowIsHijacked) == "function" and plain(tt:CrazyArrowIsHijacked()) == true then
				return nil
			end
			if type(tt.IsValidWaypoint) == "function" and plain(tt:IsValidWaypoint(kept)) == false then
				kept = nil
				keptOld = false
				return nil
			end
			local map, x, y = plain(kept[1]), plain(kept[2]), plain(kept[3])
			if map == nil or x == nil or y == nil then return nil end -- (3.0.0: as above)
			return {
				map = map,
				x = x,
				y = y,
				mark = true,
				old = keptOld,
			}
		end,
		watch = function(fire)
			notify = fire
		end,
	})

	attach()
	W.OnLogin(attach)
end
-- [/reader:tomtom]
--
--
-- [reader:pin] step 04f writes between these two lines and nowhere else
do
	local pinInitDone = false
	local pinLoginMap, pinLoginX, pinLoginY = nil, nil, nil
	local pinMoved = false
	local pinFire = nil

	local function readRawPin()
		if type(C_Map) ~= "table" or type(C_Map.GetUserWaypoint) ~= "function" then
			return nil
		end
		local rawP = C_Map.GetUserWaypoint()
		if rawP == nil then return nil end
		local p = plain(rawP)
		if p == nil then return nil end
		if type(p) ~= "table" then
			return { map = nil, x = nil, y = nil }
		end
		local rawMap = p.uiMapID
		local map = plain(rawMap)
		if rawMap ~= nil and map == nil then return nil end
		local rawPos = p.position
		if rawPos == nil then
			return { map = map, x = nil, y = nil }
		end
		local pos = plain(rawPos)
		if pos == nil then return nil end
		if type(pos) ~= "table" then
			return { map = map, x = nil, y = nil }
		end
		local rawX, rawY = pos.x, pos.y
		local x, y = plain(rawX), plain(rawY)
		if (rawX ~= nil and x == nil) or (rawY ~= nil and y == nil) then
			return nil
		end
		return { map = map, x = x, y = y }
	end

	W.On("PLAYER_ENTERING_WORLD", function()
		if pinInitDone then return end
		pinInitDone = true
		if W.InCombat() or W.InInstance() then return end
		local ok, res = pcall(readRawPin)
		if ok and res and type(res.map) == "number" and type(res.x) == "number" and type(res.y) == "number"
			and res.x == res.x and res.y == res.y then
			pinLoginMap, pinLoginX, pinLoginY = res.map, res.x, res.y
		end
	end)

	W.On("USER_WAYPOINT_UPDATED", function()
		pinMoved = true
		pinLoginMap, pinLoginX, pinLoginY = nil, nil, nil
		if pinFire then pinFire() end
	end)

	W.Heading.Register({
		id = "pin",
		read = function()
			local res = readRawPin()
			if not res then
				pinLoginMap, pinLoginX, pinLoginY = nil, nil, nil
				return nil
			end
			local isOld = false
			if not pinMoved and pinLoginMap ~= nil
				and res.map == pinLoginMap and res.x == pinLoginX and res.y == pinLoginY then
				isOld = true
			elseif pinLoginMap ~= nil then
				pinMoved = true
				pinLoginMap, pinLoginX, pinLoginY = nil, nil, nil
			end
			return {
				map = res.map,
				x = res.x,
				y = res.y,
				mark = true,
				old = isOld or nil,
			}
		end,
		watch = function(fire)
			pinFire = fire
		end,
	})
end
-- [/reader:pin]
--
--
