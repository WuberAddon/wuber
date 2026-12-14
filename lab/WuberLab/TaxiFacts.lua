-- Wuber Lab (developer only, never ship): TaxiFacts.lua, the flight map facts for the 2.6.6 flight map card.
-- All passive, or inside the Auto check: never a click, never a flight, never the flight map opened for the player, nothing sent.
--   a_taxi_closed   Auto check screen: what the taxi calls answer with NO flight map open (B)
--   flight map open (TAXIMAP_OPENED, TaxiFrame / FlightMapFrame OnShow, de-duplicated as Wuber's Core/Flights.lua does it):
--                   every slot, every C_TaxiMap.GetAllTaxiNodes row with every key, and whether each slot name has
--                   exactly one row of the same name, which is the id join the addon will use (A, C, E)
--   UI_INFO_MESSAGE the game's ERR_NEWTAXIPATH: the nearest flight master and whether a map opened within 2 s (D)
--   every 2 s       the fastest ground speed seen (the 14 yd/s constant)
-- With a Wuber that keeps W.Char().fly: a comparison of the open map with what Wuber saved.
-- Saved: WuberLabDB.taxi[<character>] = { opens = the last 10, paths = the last 20, speed, closed }.
-- tools\labreport prints "== Flight map facts". New file: restart the game once.

local _, L = ...

local OPENS, PATHS = 10, 20
local CONTINENTS = { 1414, 1415 } -- Kalimdor, Eastern Kingdoms
local str, num, plain = L.str, L.num, L.plain

local function secret(v) return v ~= nil and plain(v) == nil end

local function mine()
	local db = L.db
	if type(db) ~= "table" or not L.me then return nil end
	if type(db.taxi) ~= "table" then db.taxi = {} end
	local t = db.taxi[L.me]
	if type(t) ~= "table" then
		t = {}
		db.taxi[L.me] = t
	end
	if type(t.opens) ~= "table" then t.opens = {} end
	if type(t.paths) ~= "table" then t.paths = {} end
	return t
end

local function keep(list, entry, cap)
	list[#list + 1] = entry
	while #list > cap do table.remove(list, 1) end
end

-- a game value as something the saved file can hold (tables two deep, never a function or a secret)
local function copy(v, depth)
	if secret(v) then return "<secret>" end
	local t = type(v)
	if t == "number" or t == "boolean" then return v end
	if t == "string" then return v:sub(1, 200) end
	if t ~= "table" then return "{" .. t .. "}" end
	if depth <= 0 then return "{table}" end
	local out = {}
	for k, x in pairs(v) do
		if (type(k) == "string" or type(k) == "number") and type(x) ~= "function" then out[k] = copy(x, depth - 1) end
	end
	return out
end

-- a global or "Table.field" function, or nil
local function gfn(path)
	local t, f = path:match("^([%w_]+)%.([%w_]+)$")
	if not t then return rawget(_G, path) end
	local tab = rawget(_G, t)
	return type(tab) == "table" and tab[f] or nil
end

---------------------------------------------------------------------------
-- B: the calls with no flight map open (the Auto check)
---------------------------------------------------------------------------

local function mapFrameShown()
	for _, name in ipairs({ "TaxiFrame", "FlightMapFrame" }) do
		local f = rawget(_G, name)
		if type(f) == "table" and type(f.IsShown) == "function" then
			local ok, shown = pcall(f.IsShown, f)
			if ok and plain(shown) == true then return true end
		end
	end
	return false
end

-- one call, as one short line: its value, or for a list the row count and the first row's keys
local function ask(path, ...)
	local fn = gfn(path)
	if type(fn) ~= "function" then return "no such call" end
	local ok, v = pcall(fn, ...)
	if not ok then return "error: " .. tostring(plain(v) or "<secret>"):sub(1, 120) end
	if secret(v) then return "<secret>" end
	if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
	local count = 0
	for _ in pairs(v) do count = count + 1 end
	local first, keys = v[1], {}
	if type(first) == "table" then
		for k in pairs(first) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
	end
	return ("%d rows; first row keys: %s"):format(count, #keys > 0 and table.concat(keys, " ") or "none")
end

local CLOSED_CALLS = {
	{ "NumTaxiNodes()", "NumTaxiNodes" },
	{ "GetTaxiMapID()", "GetTaxiMapID" },
	{ "GetAllTaxiNodes(1414)", "C_TaxiMap.GetAllTaxiNodes", 1414 },
	{ "GetTaxiNodesForMap(1414)", "C_TaxiMap.GetTaxiNodesForMap", 1414 },
	{ "GetTaxiNodesForMap(1415)", "C_TaxiMap.GetTaxiNodesForMap", 1415 },
	{ "ShouldMapShowTaxiNodes(1414)", "C_TaxiMap.ShouldMapShowTaxiNodes", 1414 },
}

local function closedCensus()
	local out = {}
	for _, c in ipairs(CLOSED_CALLS) do out[#out + 1] = { call = c[1], answer = ask(c[2], c[3]) } end
	return out
end

local SCREENS = L.AUTO_SCREENS
SCREENS[#SCREENS + 1] = { id = "a_taxi_closed", side = "rider", auto = true, maxWait = 4,
	title = "Flight map facts: what the taxi calls answer with no flight map open (measured, nothing judged)",
	run = function() return true end,
	ready = function() return true end,
	verify = function()
		if mapFrameShown() then return "skip", "a flight map is open" end
		local rows = closedCensus()
		local t = mine()
		if t then t.closed = { at = L.Epoch(), rows = rows } end
		local out = {}
		for _, r in ipairs(rows) do out[#out + 1] = { name = r.call, status = "info", detail = r.answer } end
		return out
	end }

---------------------------------------------------------------------------
-- A, C, E: an open flight map
---------------------------------------------------------------------------

local function readSlots()
	local out = {}
	local n = num(L.call(rawget(_G, "NumTaxiNodes"))) or 0
	for i = 1, math.min(n, 200) do
		out[i] = {
			slot = i,
			name = str(L.call(rawget(_G, "TaxiNodeName"), i)),
			type = str(L.call(rawget(_G, "TaxiNodeGetType"), i)),
			cost = num(L.call(rawget(_G, "TaxiNodeCost"), i)),
		}
	end
	return out
end

local function readRows(mapID)
	local out = {}
	local nodes = mapID and plain(L.call(gfn("C_TaxiMap.GetAllTaxiNodes"), mapID)) or nil
	if type(nodes) ~= "table" then return out end
	for i, node in ipairs(nodes) do
		if i > 200 then break end
		out[i] = copy(node, 2)
	end
	return out
end

-- per slot name: how many rows carry it; slot.rows is that count and slot.id the node id when there is exactly one
local function join(slots, rows)
	local one = 0
	for _, s in ipairs(slots) do
		local n, id = 0, nil
		for _, r in ipairs(rows) do
			if type(r) == "table" and s.name and r.name == s.name then n, id = n + 1, r.nodeID end
		end
		s.rows = n
		if n == 1 then one, s.id = one + 1, id end
	end
	return { one = one, slots = #slots }
end

local function town(name)
	return type(name) == "string" and (name:match("^([^,]+)") or name):lower() or nil
end

-- the open map against what Wuber saved (only with a Wuber that keeps W.Char().fly)
local function compare(slots)
	local W = L.W()
	if not W or type(W.Char) ~= "function" or type(W.TAXI) ~= "table" or type(W.TAXI.nodes) ~= "table" then return nil end
	local ok, c = pcall(W.Char)
	local fly = ok and type(c) == "table" and c.fly or nil
	if type(fly) ~= "table" or type(fly.known) ~= "table" then return nil end
	local out = { can = 0, known = 0, missing = {}, unmatched = {}, outside = {} }
	for _, s in ipairs(slots) do
		if s.type == "CURRENT" or s.type == "REACHABLE" then
			out.can = out.can + 1
			local id = s.id and W.TAXI.nodes[s.id] and s.id or nil
			if not id then
				for k, node in pairs(W.TAXI.nodes) do
					if town(node[1]) == town(s.name) and (not id or fly.known[k]) then id = k end
				end
			end
			if not id then out.unmatched[#out.unmatched + 1] = s.name or "?"
			elseif fly.known[id] then out.known = out.known + 1
			else out.missing[#out.missing + 1] = s.name or "?" end
		end
	end
	for id in pairs(fly.known) do
		if not W.TAXI.nodes[id] then out.outside[#out.outside + 1] = tostring(id) end
	end
	return out
end

local function fill(e)
	e.map = num(L.call(rawget(_G, "GetTaxiMapID")))
	e.nodes = readSlots()
	e.rows = readRows(e.map)
	e.join = join(e.nodes, e.rows)
end

local lastOpenAt, newPath
local function mapRead()
	lastOpenAt = L.Now()
	if newPath and lastOpenAt - newPath.seenAt <= 2 then newPath.entry.opened = true end
	local t = mine()
	if not t then return end
	local e = { at = L.Epoch() }
	fill(e)
	keep(t.opens, e, OPENS)
	-- a moment later: rows that were not there yet, and Wuber has read the same map by then
	L.After(0.5, function()
		if #e.nodes == 0 or #e.rows == 0 then
			local again = {}
			fill(again)
			if #again.nodes > 0 then e.map, e.nodes, e.rows, e.join = again.map, again.nodes, again.rows, again.join end
		end
		e.compare = compare(e.nodes)
		L.Log("probe", ("flight map facts: %d slots, %d rows, %d with one row of the same name"):format(#e.nodes, #e.rows, e.join.one))
	end)
end

local mapOpen, shownAt, hooked = false, 0, {}
local function mapShown()
	if mapOpen then return end
	mapOpen, shownAt = true, L.Now()
	mapRead()
end
local function hookMaps()
	for _, name in ipairs({ "TaxiFrame", "FlightMapFrame" }) do
		local f = rawget(_G, name)
		if type(f) == "table" and not hooked[f] and type(f.HookScript) == "function" then
			hooked[f] = true
			pcall(f.HookScript, f, "OnShow", function() L.Safe("taxi facts shown", mapShown) end)
			pcall(f.HookScript, f, "OnHide", function() mapOpen = false end)
		end
	end
end

---------------------------------------------------------------------------
-- D: a new flight path
---------------------------------------------------------------------------

local function nearestMaster()
	local W = L.W()
	if not W or type(W.TAXI) ~= "table" or type(W.TAXI.nodes) ~= "table" then return nil end
	if type(W.MyPosition) ~= "function" or type(W.WorldPos) ~= "function" then return nil end
	local ok, map, x, y = pcall(W.MyPosition)
	if not ok then return nil end
	local ok2, cont, wx, wy = pcall(W.WorldPos, map, x, y)
	if not ok2 or not cont or not wx then return nil end
	local best, yards, bestID
	for id, node in pairs(W.TAXI.nodes) do
		if node[2] == cont then
			local d = math.sqrt((node[3] - wx) ^ 2 + (node[4] - wy) ^ 2)
			if not yards or d < yards then best, yards, bestID = node[1], d, id end
		end
	end
	if not best then return nil end
	return bestID, best, math.floor(yards + 0.5)
end

local function infoMessage(a, b)
	local want = str(rawget(_G, "ERR_NEWTAXIPATH"))
	if not want or (plain(a) ~= want and plain(b) ~= want) then return end
	local t = mine()
	if not t then return end
	local id, name, yards = nearestMaster()
	local e = { at = L.Epoch(), id = id, name = name, yards = yards, opened = false, wasOpen = mapOpen or mapFrameShown() }
	keep(t.paths, e, PATHS)
	newPath = { seenAt = L.Now(), entry = e }
	L.Log("probe", ("new flight path heard: nearest flight master %s, %s yd"):format(tostring(name), tostring(yards)))
end

---------------------------------------------------------------------------
-- The fastest ground speed
---------------------------------------------------------------------------

local function yes(name, ...) return plain(L.call(rawget(_G, name), ...)) == true end

local function speedTick()
	if yes("UnitOnTaxi", "player") or yes("IsFlying") or yes("UnitIsDeadOrGhost", "player") then return end
	local v = num(L.call(rawget(_G, "GetUnitSpeed"), "player"))
	local t = v and v > 0 and mine()
	if not t then return end
	if not t.speed or v > (num(t.speed.v) or 0) then
		t.speed = { v = v, at = L.Epoch(), zone = str(L.call(rawget(_G, "GetZoneText"))) }
	end
end

L.OnLogin(function()
	L.On("TAXIMAP_OPENED", function()
		hookMaps()
		if shownAt > 0 and L.Now() - shownAt < 1 then return end -- (the show came first: already read)
		mapOpen = true
		mapRead()
	end)
	L.On("TAXIMAP_CLOSED", function() mapOpen = false end)
	L.On("ADDON_LOADED", hookMaps)
	L.On("PLAYER_ENTERING_WORLD", hookMaps)
	L.On("UI_INFO_MESSAGE", infoMessage)
	hookMaps()
	L.Every(2, speedTick)
end)
