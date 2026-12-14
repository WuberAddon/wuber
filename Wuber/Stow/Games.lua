-- Module: Stow.Games
-- Purpose: the two pickup games as pure state machines (no frames, no clock of their own): "lift" (Give it a lift) and
--   "address" (Repeat the address). The screen draws what they say and feeds them the player's mouse.
-- API: Stow.NewGame
-- Internals: CFG, NONE, HEIGHTS, base, miss, lift, address
-- Uses: Stow.Core, Stow.Timetable
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/stow/games_test.lua
-- From: new in Wuber 2.7.0 (feel and timings from the browser prototype)
--
-- g = Stow.NewGame(kind, rarity, seed, { easy = bool, reduce = bool })
--   g:tick(dt), g:press(), g:release(), g:click(rune) -> a list of events: "hit", "perfect", "miss", "eased", "done"
--   g:pause(), g:resume()   (a fight: nothing moves or counts, what was won stays)
--   g.done, g.misses, g.clean (no miss yet), g.eased, g.seconds (time played)
--   lift: g.creature and g.pad (0 bottom .. 1 top of the shaft), g.progress (the ring, 0..1), g.held, g.contact
--   address: g.length, g.sequence, g.phase ("wait", "say", "swap", "listen", "done"), g.pos (runes already given back),
--     g.lit (the rune glowing now, or nil), g.place[rune] (its corner 1..4), g:hint() (the next rune, eased only)
-- Three misses ease the game once (wider and slower) and lose the clean star; no limit, no wait. Easy pickups: eased from
-- the start (the star can still be earned). Reduce motion: the lift creature jumps between five fixed heights and runes stay
-- lit instead of flashing.
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("Stow.Games", { "Stow.Core", "Stow.Timetable" })
if not Stow.ENABLED then return end

local NONE = {} -- (shared: a tick with nothing to say makes no table)

-- lift, in the prototype's units (a shaft SHAFT tall): need: seconds of contact for a full ring; speed: the creature's;
-- tol: how far off the pad may be; pause: rest between moves; dart: longer faster moves; feint: a fake move first
local SHAFT = 388
local LIFT = {
	common = { need = 3.5, speed = 90, tol = 42, rest = { 0.5, 1.1 } },
	uncommon = { need = 4.5, speed = 120, tol = 36, rest = { 0.4, 0.9 } },
	rare = { need = 5.5, speed = 170, tol = 30, rest = { 0.25, 0.6 }, dart = true, feint = true },
}
local LOW, HIGH, UNDER = 52, 336, 44             -- the creature's range, and how far below it the pad's middle sits
local HEIGHTS = { 80, 140, 200, 260, 320 }       -- Reduce motion: the five fixed heights
local ADDRESS = {
	common = { n = 4, step = 0.75 },
	uncommon = { n = 4, step = 0.65 },
	rare = { n = 6, step = 0.45, swap = true },
}
local MISSES_TO_EASE = 3
local SUB = 0.05 -- the largest step of the physics

local function out(list, ev)
	list = list or {}
	list[#list + 1] = ev
	return list
end

local Game = {}
Game.__index = Game

function Game.miss(self, list)
	self.misses, self.clean = self.misses + 1, false
	list = out(list, "miss")
	if not self.eased and self.misses >= MISSES_TO_EASE then
		self.eased = true
		list = out(list, "eased")
	end
	return list
end

function Game.pause(self)
	self.paused, self.held = true, false
end

function Game.resume(self)
	if not self.paused then return end
	self.paused = false
	if self.kind == "address" and (self.phase == "say" or self.phase == "swap") then
		self:say() -- say it again from the start: the player missed it
	end
end

-- lift -------------------------------------------------------------------------
local function between(rng, a, b) return a + rng() * (b - a) end
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end

local Lift = setmetatable({}, { __index = Game })
Lift.__index = Lift

function Lift.plan(self)
	local cfg, assist = self.cfg, self.eased and 1 or 0
	if self.reduce then
		local next = self.rng(#HEIGHTS - 1)
		if HEIGHTS[next] >= self.y then next = next + 1 end
		self.y = HEIGHTS[next]
		self.rest = self.eased and 1.5 or 1.2
		return
	end
	local speed = cfg.speed * (1 - 0.15 * assist)
	local dir = self.rng() < 0.5 and -1 or 1
	if self.y < LOW + 60 then dir = 1 elseif self.y > HIGH - 60 then dir = -1 end
	local far = between(self.rng, 80, 170) * (cfg.dart and 1.25 or 1)
	if cfg.dart then speed = speed * between(self.rng, 1, 1.7) end
	if cfg.feint and self.rng() < 0.55 then
		self.queue = { { to = clamp(self.y - dir * between(self.rng, 90, 150), LOW, HIGH), speed = speed * 1.4 } }
		self:move(clamp(self.y + dir * far * 0.4, LOW, HIGH), speed * 1.2)
	else
		self:move(clamp(self.y + dir * far, LOW, HIGH), speed)
	end
end

function Lift.move(self, to, speed)
	self.seg = { from = self.y, to = to, t = 0, d = math.max(0.16, math.abs(to - self.y) / speed) }
end

function Lift.step(self, dt, list)
	local cfg = self.cfg
	-- the creature
	local seg = self.seg
	if seg then
		seg.t = seg.t + dt
		local u = clamp(seg.t / seg.d, 0, 1)
		self.y = seg.from + (seg.to - seg.from) * (u * u * (3 - 2 * u))
		if u >= 1 then
			local nxt = self.queue and table.remove(self.queue, 1)
			if nxt then
				self:move(nxt.to, nxt.speed)
			else
				self.seg = nil
				self.rest = between(self.rng, cfg.rest[1], cfg.rest[2]) * (self.eased and 1.3 or 1)
			end
		end
	else
		self.rest = self.rest - dt
		if self.rest <= 0 then self:plan() end
	end
	-- the pad: holding lifts it, letting go sinks it
	self.speed = self.speed + (self.held and 700 or -700) * dt
	self.speed = clamp(self.speed - self.speed * 3.2 * dt, -260, 280)
	self.h = self.h + self.speed * dt
	if self.h < 0 then self.h = 0 if self.speed < 0 then self.speed = 0 end end
	if self.h > SHAFT then self.h = SHAFT if self.speed > 0 then self.speed = 0 end end
	-- the ring
	local tol = cfg.tol + (self.eased and 8 or 0)
	self.contact = math.abs(self.h - (self.y - UNDER)) < tol
	if self.contact then
		self.progress = self.progress + dt / cfg.need
	else
		self.progress = self.progress - dt / cfg.need * 0.4 * (self.eased and 0.75 or 1)
		self.lost = true
	end
	self.progress = clamp(self.progress, 0, 1)
	self.creature, self.pad = self.y / SHAFT, self.h / SHAFT
	if self.progress > 0.25 then self.armed = true end
	local quarter = math.floor(self.progress * 4 + 1e-6)
	if quarter > self.quarter then
		self.quarter = quarter
		if quarter < 4 then
			list = out(list, self.lost and "hit" or "perfect")
			self.lost = false
		end
	elseif self.quarter > 0 and self.progress < (self.quarter - 1) * 0.25 then
		self.quarter = self.quarter - 1
	end
	if self.progress <= 0 and self.armed then
		self.armed, self.quarter = false, 0
		list = self:miss(list)
	end
	if self.progress >= 1 then
		self.done, self.held = true, false
		list = out(list, "done")
	end
	return list
end

function Lift.tick(self, dt)
	dt = W.Num(dt)
	if self.done or self.paused or not dt or dt <= 0 then return NONE end
	dt = math.min(dt, 0.25)
	local list
	while dt > 1e-9 and not self.done do
		local step = math.min(dt, SUB)
		self.seconds = self.seconds + step
		list = self:step(step, list)
		dt = dt - step
	end
	return list or NONE
end

function Lift.press(self) if not (self.done or self.paused) then self.held = true end return NONE end
function Lift.release(self) self.held = false return NONE end
function Lift.click(self) return NONE end

-- address ----------------------------------------------------------------------
local Address = setmetatable({}, { __index = Game })
Address.__index = Address

function Address.stepTime(self)
	if self.reduce then return self.eased and 1.3 or 1.0 end
	return self.cfg.step * (self.eased and 1.3 or 1)
end

function Address.litTime(self)
	if self.reduce then return 0.8 end
	return self:stepTime() * 0.6
end

function Address.say(self)
	self.phase, self.said, self.t, self.lit = "wait", 0, 0.6, nil
end

function Address.listen(self)
	self.phase, self.lit, self.pos = "listen", nil, self.pos or 0
end

function Address.hint(self)
	if self.eased and self.phase == "listen" then return self.sequence[self.pos + 1] end
	return nil
end

function Address.tick(self, dt)
	dt = W.Num(dt)
	if self.done or self.paused or not dt or dt <= 0 then return NONE end
	dt = math.min(dt, 0.25)
	self.seconds = self.seconds + dt
	if self.flash then
		self.flash = self.flash - dt
		if self.flash <= 0 then self.flash, self.lit = nil, nil end
	end
	if self.phase == "wait" then
		self.t = self.t - dt
		if self.t <= 0 then
			self.phase, self.said, self.t = "say", 1, 0
			self.lit, self.flash = self.sequence[1], self:litTime()
		end
	elseif self.phase == "say" then
		self.t = self.t + dt
		if self.t >= self:stepTime() then
			self.t = 0
			self.said = self.said + 1
			if self.said <= self.length then
				self.lit, self.flash = self.sequence[self.said], self:litTime()
			elseif self.cfg.swap and not self.swapped then
				self.phase, self.swapped, self.t, self.lit, self.flash = "swap", true, 1.1, nil, nil
				local a = self.rng(4)
				local b = self.rng(3)
				if b >= a then b = b + 1 end
				self.swapping = { a, b }
				self.place[a], self.place[b] = self.place[b], self.place[a]
			else
				self:listen()
			end
		end
	elseif self.phase == "swap" then
		self.t = self.t - dt
		if self.t <= 0 then
			self.swapping = nil
			self:listen()
		end
	end
	return NONE
end

function Address.click(self, rune)
	if self.done or self.paused or self.phase ~= "listen" then return NONE end
	rune = W.Num(rune)
	if not rune or rune < 1 or rune > 4 then return NONE end
	local list
	self.lit, self.flash = rune, 0.25
	if rune == self.sequence[self.pos + 1] then
		self.pos = self.pos + 1
		if self.pos >= self.length then
			self.done, self.phase = true, "done"
			list = out(out(list, self.clean and "perfect" or "hit"), "done")
		else
			list = out(list, "hit")
		end
	else
		self.pos = 0
		list = self:miss(list)
		self:say() -- the same sequence again
		self.lit, self.flash, self.t = rune, 0.4, 1.0
	end
	return list
end

function Address.press(self) return NONE end
function Address.release(self) return NONE end

-- Stow.NewGame(kind, rarity, seed, opts): a new game, or nil for a kind it does not know.
function Stow.NewGame(kind, rarity, seed, opts)
	opts = opts or {}
	local class = kind == "lift" and Lift or kind == "address" and Address or nil
	if not class then return nil end
	local table_ = class == Lift and LIFT or ADDRESS
	local g = setmetatable({
		kind = kind, rarity = table_[rarity] and rarity or "common", rng = Stow.Rng(W.Num(seed) or 1),
		reduce = opts.reduce and true or false, eased = opts.easy and true or false,
		misses = 0, clean = true, done = false, paused = false, held = false, seconds = 0,
	}, class)
	g.cfg = table_[g.rarity]
	if class == Lift then
		g.y, g.h, g.speed, g.progress, g.quarter, g.rest = 200, 0, 0, 0, 0, 0.6
		g.armed, g.contact, g.lost = false, false, false
		g.creature, g.pad = g.y / SHAFT, 0
	else
		g.length, g.sequence, g.pos, g.place = g.cfg.n, {}, 0, { 1, 2, 3, 4 }
		for i = 1, g.length do
			local k = g.rng(4)
			-- never the same rune three times running
			if i > 2 and g.sequence[i - 1] == k and g.sequence[i - 2] == k then k = k % 4 + 1 end
			g.sequence[i] = k
		end
		g:say()
	end
	return g
end
