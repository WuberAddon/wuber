-- Wuber Lab Bar (developer only, never ship): AutoHuh.lua - "auto Huh".
-- The tester should not have to press Huh for every odd moment. This module watches the Lab's own timeline while he plays and
-- writes a Huh-style mark ("huh" line + one screenshot when the Lab can take it) when the state is contradictory or unusual.
-- It only READS: it listens to the lines the Lab already writes (L.listeners: ride, ridef, trail, msg, whsp, click, fire ...),
-- looks at Wuber's saved trips (W.db.rides) and hooks W.Error after the fact. It sends nothing, presses nothing, changes nothing
-- in Wuber and never marks a demo (fake) ride or while the Lab's Auto check runs.
--
-- The rules (code = the word after "AUTO" in the mark; play-report.py lists them):
--   declined_after_invite   a ride that had an invite / summon / portal (or that we had already accepted) ends as "declined"
--   sorry_while_driver_active  the Sorry screen (Ride/sorry) shows while a ride is invited / summoning / portal / arrived
--   no_trip_row             a ride reached arrived or paying (never declined) and, TRIP_WAIT seconds later, W.db.rides has no row with its id
--   button_nothing          a watched button (Order, Request summon) was clicked and nothing happened within BUTTON_WAIT seconds
--   caught_error            Wuber caught an error (W.Error: a handler under pcall)
-- A mark line reads: "HH:MM:SS AUTO <code>: <detail> -- last 30 s: <the trail summary>"; the same code and detail again within
-- SAME_GAP seconds is dropped, and a session makes at most MAX_MARKS marks.
-- WuberLabAutoHuh.new(env) is the pure engine (tests/lab/auto_huh_test.lua); the wiring at the bottom uses the Lab.
local _, _ = ...

local A = {}
WuberLabAutoHuh = A

A.BUTTON_WAIT = 5   -- seconds a clicked button gets to do anything
A.TRIP_WAIT = 10    -- seconds after landing before the trip row must exist
A.SAME_GAP = 60     -- the same mark (code + detail) is not repeated inside this
A.MAX_MARKS = 60    -- marks in one session
A.SNAP_GAP = 20     -- seconds between two screenshots (a mark inside the gap is a line only)
-- buttons that must always do something (lower-case labels, as the trail names them)
A.WATCHED = { ["order"] = true, ["request summon"] = true }
-- ride states that mean the driver is already with us
A.ACTIVE = { invited = true, ingroup = true, summoning = true, portal = true, arrived = true, paying = true }
-- the trail's lines that are a real effect (a screen, tab, window or setting changed)
A.TRAIL_EFFECT = { screen = true, tab = true, open = true, close = true, setting = true, type = true }
-- Lab timeline kinds that are an effect by themselves
A.KIND_EFFECT = { ride = true, ridef = true, ["msg>"] = true, whsp = true, click = true, try = true, fx = true }
-- "fire" lines (Wuber's own events) that are a real reaction to a button: an Eats step, a page, a setting, a fold, a request.
-- Everything else Wuber fires all the time (DRIVERS, DRIVE, BUSYZONES, COMMUNITY, FLIGHTS ...) is background and proves nothing.
A.FIRE_EFFECT = { "^EATS", "^PAGE", "^SETTINGS", "^FOLD", "^DRIVE_REQUEST", "^DRIVE_OFFER", "^DRIVE_PAID", "^DRIVE_STATE" }

local function fields(text)
	local out, n = {}, 0
	for part in tostring(text):gmatch("[^;]+") do
		n = n + 1
		if n == 1 then out.id = part
		elseif n == 2 then out.state = part
		else
			local k, v = part:match("^([%w_]+)=(.*)$")
			if k then out[k] = v end
		end
	end
	return out
end
A.fields = fields

local function isReaction(text)
	for _, p in ipairs(A.FIRE_EFFECT) do
		if tostring(text):find(p) then return true end
	end
	return false
end

local Engine = {}
Engine.__index = Engine

-- env.mark(code, detail, at)       writes the mark (required)
-- env.tripExists(id)               true / false / nil (unknown: no check is made)
-- env.schedule(seconds)            asks for a tick() that long from now (optional)
-- env.muted()                      true while marks must not be made (optional)
function A.new(env)
	local e = setmetatable({}, Engine)
	e.env = env or {}
	e.rides = {}     -- [id] = { state, seen = {}, joined, fake, drv }
	e.last = nil     -- the newest ride id
	e.screen = nil
	e.pending = {}   -- { kind = "click"|"trip", at, due, label|id }
	e.lastAt = {}    -- [code .. detail] = at
	e.marks, e.dropped = 0, 0
	e.history = {}   -- { code, detail, at } of every mark made (for the tests)
	return e
end

function Engine:emit(code, detail, at)
	local env = self.env
	if env.muted and env.muted() then return false end
	detail = tostring(detail or "")
	local key = code .. ":" .. detail
	local prev = self.lastAt[key]
	if prev and at - prev < A.SAME_GAP then self.dropped = self.dropped + 1 return false end
	if self.marks >= A.MAX_MARKS then self.dropped = self.dropped + 1 return false end
	self.lastAt[key] = at
	self.marks = self.marks + 1
	self.history[#self.history + 1] = { code = code, detail = detail, at = at }
	if env.mark then env.mark(code, detail, at) end
	return true
end

function Engine:later(item, seconds)
	self.pending[#self.pending + 1] = item
	if self.env.schedule then self.env.schedule(seconds) end
end

-- something real happened at 'at': every watched click made before it did something
function Engine:effect(at)
	local keep = {}
	for _, p in ipairs(self.pending) do
		if not (p.kind == "click" and p.at <= at) then keep[#keep + 1] = p end
	end
	self.pending = keep
end

local function who(r) return (r and r.drv and r.drv ~= "" and r.drv ~= "nil") and r.drv or "the driver" end

function Engine:onRide(text, at)
	if tostring(text):find("^%-;") then return end
	local f = fields(text)
	if not f.id or not f.state then return end
	local r = self.rides[f.id]
	if not r then
		r = { seen = {}, id = f.id }
		self.rides[f.id] = r
	end
	r.fake = f.fake == "yes"
	r.drv = f.drv or r.drv
	r.state = f.state
	r.seen[f.state] = at
	self.last = f.id
	if r.fake then return end
	if f.state == "declined" then
		local was
		for s in pairs(A.ACTIVE) do if r.seen[s] then was = s break end end
		if was or r.joined then
			self:emit("declined_after_invite", ("%s declined (%s) after %s"):format(who(r), f.reason or "no reason", was or "we had joined"), at)
		end
	end
	if (f.state == "arrived" or f.state == "paying") and not r.landed and not r.seen.declined then
		r.landed = at
		if self.env.tripExists then
			self:later({ kind = "trip", at = at, due = at + A.TRIP_WAIT, id = f.id }, A.TRIP_WAIT)
		end
	end
end

-- "id;flag=value[;eta=..]"
function Engine:onFlag(text, at)
	local id, flag = tostring(text):match("^([^;]+);([%w_]+)=")
	local r = id and self.rides[id]
	if not r then return end
	if flag == "acceptedAt" or flag == "inviter" or flag == "autoAccepted" then r.joined = true end
end

function Engine:activeRide()
	local r = self.last and self.rides[self.last]
	if r and not r.fake and A.ACTIVE[r.state or ""] then return r end
end

function Engine:onTrail(text, at)
	local body = tostring(text):match("^%d+:%d+:%d+ (.*)$")
	if not body then return false end
	body = body:gsub(" @ [^@]*$", "")
	local word = body:match("^(%S+)")
	if word == "screen" then
		local scr = body:match("^screen (%S+)")
		self.screen = scr
		if scr == "Ride/sorry" then
			local r = self:activeRide()
			if r then self:emit("sorry_while_driver_active", ("Sorry screen while the ride with %s is %s"):format(who(r), r.state), at) end
		end
		return true
	elseif word == "click" then
		local label = body:match('^click "(.-)"') or body:match("^click (.*)$") or "?"
		if A.WATCHED[label:lower()] then
			self:later({ kind = "click", at = at, due = at + A.BUTTON_WAIT, label = label }, A.BUTTON_WAIT)
		end
		return false -- a click is not its own effect
	end
	return A.TRAIL_EFFECT[word] == true
end

-- one Lab timeline line (kind, text, epoch seconds)
function Engine:feed(kind, text, at)
	at = tonumber(at) or 0
	local effect = false
	if kind == "ride" then
		self:onRide(text, at)
		effect = true
	elseif kind == "ridef" then
		self:onFlag(text, at)
		effect = true
	elseif kind == "trail" then
		effect = self:onTrail(text, at)
	elseif A.KIND_EFFECT[kind] then
		effect = true
	elseif kind == "fire" then
		effect = isReaction(text)
	end
	-- a click's own line is fed first (effect false), so only later lines clear it
	if effect then self:effect(at) end
end

-- called at (or after) the time something was due
function Engine:tick(now)
	now = tonumber(now) or 0
	local keep, due = {}, {}
	for _, p in ipairs(self.pending) do
		if p.due <= now then due[#due + 1] = p else keep[#keep + 1] = p end
	end
	self.pending = keep
	for _, p in ipairs(due) do
		if p.kind == "click" then
			self:emit("button_nothing", ("'%s' clicked, nothing happened in %d s"):format(p.label, A.BUTTON_WAIT), p.at)
		elseif p.kind == "trip" then
			local r = self.rides[p.id]
			if not (r and r.seen.declined) then
				local ok, exists = pcall(self.env.tripExists, p.id)
				if ok and exists == false then
					self:emit("no_trip_row", ("the ride with %s landed %d s ago and has no trip row"):format(who(r), A.TRIP_WAIT), p.at)
				end
			end
		end
	end
end

-- Wuber caught an error (W.Error)
function Engine:error(where, text, at)
	local t = tostring(text):gsub("%s+", " ")
	if #t > 60 then t = t:sub(1, 57) .. "..." end
	self:emit("caught_error", tostring(where) .. ": " .. t, tonumber(at) or 0)
end

---------------------------------------------------------------------------
-- The wiring: the Lab's timeline, one W.Error hook, the Lab's own Huh
---------------------------------------------------------------------------

function A.install(L)
	if A.engine or type(L) ~= "table" or type(L.listeners) ~= "table" then return false end
	local lastSnap = -1000
	local function tripExists(id)
		local W = L.W and L.W()
		local list = type(W) == "table" and type(W.db) == "table" and W.db.rides
		if type(list) ~= "table" then return nil end
		for i = #list, 1, -1 do
			if type(list[i]) == "table" and list[i].id == id then return true end
		end
		return false
	end
	local engine
	engine = A.new({
		tripExists = tripExists,
		muted = function() return L.AutoRunning and L.AutoRunning() == true end,
		schedule = function(sec)
			L.After(sec + 0.2, function() engine:tick(L.Epoch()) end)
		end,
		mark = function(code, detail, at)
			-- not inside the listener loop that called us
			L.After(0.05, function()
				local words = ("AUTO %s: %s"):format(code, detail)
				local now = L.Now()
				if now - lastSnap >= A.SNAP_GAP and L.Huh then
					lastSnap = now
					L.Huh(words) -- the Lab's own Huh: the line, the last 30 s of the trail, one screenshot
				else
					local clock = L.TrailClock and L.TrailClock() or "??:??:??"
					local sum = L.TrailSummary and L.TrailSummary(30) or "no trail"
					L.Log("huh", ("%s %s -- last 30 s: %s"):format(clock, words, sum))
				end
			end)
		end,
	})
	A.engine = engine
	L.listeners[#L.listeners + 1] = function(kind, text, at)
		local ok, err = pcall(engine.feed, engine, kind, text, at)
		if not ok then L.Bug("auto huh", err) end
	end
	local W = L.W and L.W()
	if type(W) == "table" and type(W.Error) == "function" then
		L.Hook(W, "Error", function(where, err)
			engine:error(where, err, L.Epoch())
		end)
	end
	return true
end

local L0 = rawget(_G, "WuberLab")
if type(L0) == "table" and type(L0.OnLogin) == "function" then
	L0.OnLogin(function() L0.Safe("auto huh", A.install, L0) end)
end
