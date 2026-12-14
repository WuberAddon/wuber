-- Wuber Lab (developer only, never ship): StowFacts.lua, the facts Stowaways (2.7.0) needs from the real game.
-- All passive, or inside the Auto check: never a click, never a game played for the player, nothing sent.
--   a_stow_stage_lift / _address  Auto check screens: the stage with a demo creature (W.Stow.ShowDemo(kind), never saved),
--                   each game 3 s: frame rate before and during, cut text ("skip" in a Wuber without the stage)
--   a_stow_clock    Auto check: GetServerTime, the PC clock and the day number
--   a_stow_faction  Auto check: the faction and today's timetable for it (W.Stow.Spots)
--   stow_here       passive, at each zone change: what W.DestHere and Stow.Here say
--   stow_cursor     passive, every 0.5 s with the mouse over Wuber's window: cursor, scales, rect (only with W.Stow)
--   stow_hold       passive: mouse down and up of real Give it a lift games, through Stow.NewGame (only with W.Stow)
-- Saved: WuberLabDB.stow[<character>][<check>] = the last 20 records. tools\labreport prints "== Stowaways facts".
-- New file: restart the game once.

local _, L = ...

local CAP = 20
local DEMO_SECONDS = 3
local str, num, plain = L.str, L.num, L.plain

local function stow()
	local W = L.W()
	local S = type(W) == "table" and W.Stow or nil
	return type(S) == "table" and S or nil, W
end

local function now() return num(L.call(rawget(_G, "GetTime"))) or 0 end

-- one record of a check for this character, the last CAP kept
local function record(check, e)
	local db = L.db
	if type(db) ~= "table" or not L.me then return end
	if type(db.stow) ~= "table" then db.stow = {} end
	local mine = db.stow[L.me]
	if type(mine) ~= "table" then
		mine = {}
		db.stow[L.me] = mine
	end
	if type(mine[check]) ~= "table" then mine[check] = {} end
	local list = mine[check]
	e.at = L.Epoch()
	list[#list + 1] = e
	while #list > CAP do table.remove(list, 1) end
	return e
end

-- a method of a game object, or nil (missing, erroring or secret)
local function m(o, name, ...)
	if type(o) ~= "table" or type(o[name]) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(o[name], o, ...)
	if not ok then return nil end
	return plain(a), plain(b), plain(c), plain(d)
end

local function result(name, status, detail) return { name = name, status = status, detail = detail } end

local function serverDay()
	local server = num(L.call(rawget(_G, "GetServerTime")))
	return server, server and math.floor(server / 86400) or nil
end

---------------------------------------------------------------------------
-- The Auto check screens
---------------------------------------------------------------------------

local SCREENS = L.AUTO_SCREENS
local function screen(s)
	s.auto, s.side, s.maxWait = true, "rider", s.maxWait or 4
	SCREENS[#SCREENS + 1] = s
end

-- the demo stage closes when a later screen starts, and by itself once the Auto check is over (or was stopped)
local demoUp, watch = false, nil
local function closeDemo()
	if watch then
		watch:Cancel()
		watch = nil
	end
	if not demoUp then return end
	demoUp = false
	local S = stow()
	if S then L.call(S.HideDemo) end
end

local function fps() return num(L.call(rawget(_G, "GetFramerate"))) end

-- shown font strings under a frame that the game says are cut
local function cut(f, depth, out)
	if type(f) ~= "table" or depth > 6 then return out end
	for _, getter in ipairs({ "GetRegions", "GetChildren" }) do
		if type(f[getter]) == "function" then
			local got = { pcall(f[getter], f) }
			for i = 2, got[1] and #got or 0 do
				local r = got[i]
				if m(r, "IsShown") ~= false then
					if m(r, "IsTruncated") == true then out[#out + 1] = tostring(m(r, "GetText")):sub(1, 60) end
					if getter == "GetChildren" then cut(r, depth + 1, out) end
				end
			end
		end
	end
	return out
end

local function stageScreen(kind, game)
	local d
	screen({ id = "a_stow_stage_" .. kind, maxWait = DEMO_SECONDS + 5,
		title = "Stowaways facts: the stage with a demo creature, " .. game .. " for 3 s (frame rate, cut text)",
		run = function()
			closeDemo()
			d = { before = fps(), samples = {} }
			local S = stow()
			if not S or type(S.ShowDemo) ~= "function" then
				d.why = S and "this Wuber's Stowaways has no demo stage (Stow.ShowDemo)" or "Wuber's Stow files are not loaded"
				return true
			end
			local ok, frame = pcall(S.ShowDemo, kind)
			if not ok then
				d.broke = tostring(plain(frame)):sub(1, 200)
				return true
			end
			d.frame, d.t0, demoUp = frame, now(), true
			watch = L.Every(1, function()
				if not (L.AutoRunning and L.AutoRunning()) then closeDemo() end
			end)
			return true
		end,
		ready = function()
			if not d or not d.t0 then return true end
			d.samples[#d.samples + 1] = fps()
			return now() - d.t0 >= DEMO_SECONDS
		end,
		verify = function()
			if not d then return "skip", "the stage was never opened" end
			if d.why then return "skip", d.why end
			if d.broke then return { result("stage " .. kind, "look", "Stow.ShowDemo broke: " .. d.broke) } end
			local sum, low = 0, nil
			for _, v in ipairs(d.samples) do
				sum = sum + v
				if not low or v < low then low = v end
			end
			local during = #d.samples > 0 and sum / #d.samples or fps()
			local lines = cut(d.frame, 0, {})
			record("stage", { game = kind, before = d.before, during = during, low = low, cut = #lines, cutText = lines[1] })
			local detail = ("frame rate %s before, %s during (lowest %s); %d cut texts"):format(
				d.before and ("%.0f"):format(d.before) or "?", during and ("%.0f"):format(during) or "?",
				low and ("%.0f"):format(low) or "?", #lines)
			return { result("stage " .. kind, #lines > 0 and "look" or "info", detail) }
		end })
end

stageScreen("lift", "Give it a lift")
stageScreen("address", "Repeat the address")

screen({ id = "a_stow_clock",
	title = "Stowaways facts: the server clock and the day number (measured, nothing judged)",
	run = function() closeDemo() return true end,
	ready = function() return true end,
	verify = function()
		local server, day = serverDay()
		local pc = num(L.call(rawget(_G, "time")))
		record("clock", { server = server, pc = pc, day = day })
		return { result("clock", server and "info" or "look", ("server %s, PC %s, day %s"):format(tostring(server), tostring(pc), tostring(day))) }
	end })

-- "H", "A" or "B": the side the pool gives a place, "?" when it cannot be told
local function poolSide(S, place)
	for _, p in ipairs(type(S.POOL) == "table" and S.POOL or {}) do
		if p.name == place then return str(p.side) or "?" end
	end
	return "?"
end

local function slotLine(S, s)
	return table.concat({ tostring(s.id), tostring(s.creature), tostring(s.rarity), tostring(s.from), tostring(s.to), tostring(s.place),
		poolSide(S, s.place) }, "|")
end

screen({ id = "a_stow_faction",
	title = "Stowaways facts: this character's faction and today's timetable for it (measured, nothing judged)",
	run = function() closeDemo() return true end,
	ready = function() return true end,
	verify = function()
		local S = stow()
		local _, day = serverDay()
		local e = { faction = str(L.call(rawget(_G, "UnitFactionGroup"), "player")), day = day }
		if S then
			e.side = str(L.call(S.Side))
			local spots = e.side and day and plain(L.call(S.Spots, day, e.side)) or nil
			if type(spots) == "table" and type(spots.slots) == "table" then
				e.slots = {}
				for i, s in ipairs(spots.slots) do e.slots[i] = slotLine(S, s) end
			end
		end
		record("faction", e)
		local detail = ("%s, day %s, %s"):format(tostring(e.faction), tostring(day),
			e.slots and (#e.slots .. " slots") or (S and "no timetable" or "Wuber's Stow files are not loaded"))
		return { result("faction", S and not e.slots and "look" or "info", detail) }
	end })

---------------------------------------------------------------------------
-- stow_here: at each zone change
---------------------------------------------------------------------------

local function hereLines(S)
	local out = {}
	local side = str(L.call(S.Side))
	local t = num(L.call(S.Now))
	local day = t and num(L.call(S.Day, t))
	local spots = side and day and plain(L.call(S.Spots, day, side)) or nil
	local open = spots and plain(L.call(S.Open, spots, t)) or nil
	if type(open) ~= "table" then return out end
	for i, spot in ipairs(open) do
		if i > 16 then break end
		local h = plain(L.call(S.Here, spot))
		if type(h) == "table" then
			local yards = num(h.yards)
			out[#out + 1] = ("%s|%s|%s"):format(tostring(spot.place), h.here and "here" or (str(h.reason) or "away"),
				yards and ("%.0f"):format(yards) or "-")
		end
	end
	return out
end

local lastHere
local function lookHere()
	local S, W = stow()
	if type(W) ~= "table" then return end
	local e = { dest = str(L.call(W.DestHere)), zone = str(L.call(rawget(_G, "GetRealZoneText"))),
		sub = str(L.call(rawget(_G, "GetSubZoneText"))) }
	if S then e.spots = hereLines(S) end
	-- the same place and the same verdicts again (the yards aside) is not a new record
	local key = table.concat({ tostring(L.me), tostring(e.dest), tostring(e.zone), tostring(e.sub),
		(table.concat(e.spots or {}, ";"):gsub("|[%d%-]+", "")) }, "/")
	if key == lastHere then return end
	lastHere = key
	record("here", e)
end

local pending = false
local function zoneChanged()
	if pending then return end
	pending = true
	L.After(1, function() -- Wuber and the map have caught up
		pending = false
		lookHere()
	end)
end

---------------------------------------------------------------------------
-- stow_cursor: the mouse over Wuber's window
---------------------------------------------------------------------------

local lastCursor
local function cursorTick()
	if not stow() or (L.AutoRunning and L.AutoRunning()) then return end
	local f = rawget(_G, "WuberFrame")
	if m(f, "IsVisible") ~= true or m(f, "IsMouseOver") ~= true then return end
	local get = rawget(_G, "GetCursorPosition")
	if type(get) ~= "function" then return end
	local ok, x, y = pcall(get)
	x, y = ok and num(x) or nil, ok and num(y) or nil
	if not x or not y then return end
	local key = tostring(L.me) .. ":" .. x .. ":" .. y
	if key == lastCursor then return end -- a resting mouse is one record
	lastCursor = key
	local left, bottom, width, height = m(f, "GetRect")
	record("cursor", { x = x, y = y, ui = num(m(rawget(_G, "UIParent"), "GetEffectiveScale")), scale = num(m(f, "GetEffectiveScale")),
		left = num(left), bottom = num(bottom), width = num(width), height = num(height) })
end

---------------------------------------------------------------------------
-- stow_hold: the real games of Give it a lift
---------------------------------------------------------------------------

-- the game's own press and release, watched: each instance only, always calling the original
local function watchGame(args, g)
	if args[1] ~= "lift" or type(g) ~= "table" or (L.AutoRunning and L.AutoRunning()) then return end
	local down, downAt
	local function lost(why)
		if not downAt then return end
		record("hold", { down = down, held = now() - downAt, lost = why })
		downAt = nil
	end
	L.Wrap(g, "press", function()
		lost("no mouse up")
		down, downAt = L.Epoch(), now()
	end)
	L.Wrap(g, "release", function()
		if not downAt then return end
		record("hold", { down = down, up = L.Epoch(), held = now() - downAt })
		downAt = nil
	end)
	L.Wrap(g, "pause", function() lost("paused") end)
end

-- every 0.5 s; without Wuber's Stow files it does nothing
local function tick()
	local S = stow()
	if not S then return end
	L.Wrap(S, "NewGame", nil, watchGame) -- once per Stow table
	cursorTick()
end

L.OnLogin(function()
	for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }) do L.On(event, zoneChanged) end
	local S = stow()
	if S then L.Wrap(S, "NewGame", nil, watchGame) end
	L.Every(0.5, tick)
end)
